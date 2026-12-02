import {
  Timestamp, collection, deleteDoc, doc, getDocs, limit, onSnapshot, orderBy,
  query, serverTimestamp, setDoc, where, writeBatch, type DocumentReference, type Unsubscribe,
} from 'firebase/firestore';
import { db } from './firebase';

export interface ChildLink { childUid: string; childName: string; pairingCode?: string }
export interface DeviceState {
  ready: boolean; inSession: boolean; monitoring: boolean; lastSeen: Date | null;
  /** Заряд телефона ребёнка 0..100 на момент lastSeen (если телефон его сообщил). */
  battery: number | null; charging: boolean;
  /** Когда включили мониторинг и с какими настройками (выбирает ребёнок на своём телефоне). */
  monitoringSince: Date | null; sensitivity: string | null; categories: string[] | null;
}
export interface SessionRec { id: string; childUid: string; status: string; createdAt: Date | null; acceptedAt: Date | null }
export interface EventRec {
  id: string; childUid: string; type: string; label: string; confidence: number;
  isTest: boolean; seen: boolean; createdAt: Date | null;
  /** Где был телефон ребёнка: только у «Нужна помощь», если место удалось определить. */
  loc: EventLoc | null;
}
export interface EventLoc { lat: number; lng: number; acc: number | null; at: Date | null }

/** Ссылка на точку в Google Картах. */
export function mapUrl(l: EventLoc): string {
  return `https://www.google.com/maps/search/?api=1&query=${l.lat.toFixed(6)},${l.lng.toFixed(6)}`;
}

/** «точность ~20 м · определено в 14:32». */
export function locCaption(l: EventLoc): string {
  const parts: string[] = [];
  if (l.acc != null && l.acc > 0) parts.push(l.acc >= 1000 ? `точность ~${(l.acc / 1000).toFixed(1)} км` : `точность ~${Math.round(l.acc)} м`);
  if (l.at) {
    const sameDay = l.at.toDateString() === new Date().toDateString();
    parts.push(`определено ${sameDay ? 'в ' + l.at.toLocaleTimeString('ru-RU', { hour: '2-digit', minute: '2-digit' })
      : l.at.toLocaleString('ru-RU', { day: 'numeric', month: 'long', hour: '2-digit', minute: '2-digit' })}`);
  }
  return parts.join(' · ');
}

/** Итог тренировки KidMove («Зарядка» на телефоне ребёнка). Только числа, видео не хранится. */
export interface WorkoutRec {
  id: string; childUid: string; exercise: string; mode: string; score: number; hits: number; stars: number;
  seconds: number; maxAmplitude: number; unit: 'deg' | 's'; record: boolean; createdAt: Date | null;
}

const ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // как в Flutter-приложении

export function generateCode(): string {
  const bytes = new Uint8Array(8);
  crypto.getRandomValues(bytes);
  // 256 кратно 32, поэтому остаток от деления не даёт смещения.
  return Array.from(bytes, (b) => ALPHABET[b % ALPHABET.length]).join('');
}

/** Новый код привязки на 15 минут. Нужен подтверждённый email (правила Firestore). */
export async function createPairing(parentUid: string, childName: string): Promise<string> {
  const code = generateCode();
  await setDoc(doc(db, 'pairings', code), {
    parentUid,
    childName: childName.trim().slice(0, 40),
    childUid: null,
    expiresAt: Timestamp.fromDate(new Date(Date.now() + 15 * 60_000)),
    createdAt: serverTimestamp(),
  });
  return code;
}

export function watchPairing(code: string, cb: (claimed: boolean) => void): Unsubscribe {
  return onSnapshot(doc(db, 'pairings', code), (s) => cb(!!s.data()?.childUid));
}

export function watchLinks(parentUid: string, cb: (l: ChildLink[]) => void): Unsubscribe {
  return onSnapshot(query(collection(db, 'links'), where('parentUid', '==', parentUid)), (s) =>
    cb(s.docs.map((d) => ({ childUid: d.id, childName: String(d.data().childName ?? 'Ребёнок'), pairingCode: d.data().pairingCode }))),
  );
}

export function watchDevice(childUid: string, cb: (d: DeviceState | null) => void): Unsubscribe {
  return onSnapshot(doc(db, 'devices', childUid), (s) => {
    const m = s.data();
    cb(m ? {
      ready: m.ready === true, inSession: m.inSession === true, monitoring: m.monitoring === true,
      lastSeen: m.lastSeen instanceof Timestamp ? m.lastSeen.toDate() : null,
      battery: typeof m.battery === 'number' ? m.battery : null, charging: m.charging === true,
      monitoringSince: m.monitoringSince instanceof Timestamp ? m.monitoringSince.toDate() : null,
      sensitivity: typeof m.sensitivity === 'string' ? m.sensitivity : null,
      categories: Array.isArray(m.categories) ? m.categories.map(String) : null,
    } : null);
  });
}

function toEvent(d: { id: string; data(): Record<string, unknown> }): EventRec {
  const m = d.data();
  return {
    id: d.id, childUid: String(m.childUid ?? ''), type: String(m.type ?? ''), label: String(m.label ?? ''),
    confidence: Number(m.confidence ?? 0), isTest: m.isTest === true, seen: m.seen === true,
    createdAt: m.createdAt instanceof Timestamp ? m.createdAt.toDate() : null,
    loc: typeof m.lat === 'number' && typeof m.lng === 'number'
      ? { lat: m.lat, lng: m.lng, acc: typeof m.locAcc === 'number' ? m.locAcc : null,
          at: m.locAt instanceof Timestamp ? m.locAt.toDate() : null }
      : null,
  };
}

/** Последние события. Нужен составной индекс (firestore.indexes.json). */
export function watchEvents(parentUid: string, cb: (e: EventRec[], added: EventRec[]) => void, onError?: (e: Error) => void): Unsubscribe {
  let first = true;
  return onSnapshot(
    query(collection(db, 'events'), where('parentUid', '==', parentUid), orderBy('createdAt', 'desc'), limit(100)),
    (s) => {
      const all = s.docs.map(toEvent);
      const added = first ? [] : s.docChanges().filter((c) => c.type === 'added' && !c.doc.metadata.hasPendingWrites).map((c) => toEvent(c.doc));
      first = false;
      cb(all, added);
    },
    onError,
  );
}

/** События за последние days дней (отчёт «Как прошла неделя»). */
export async function getEventsSince(parentUid: string, days: number): Promise<EventRec[]> {
  const from = Timestamp.fromMillis(Date.now() - days * 86_400_000);
  const s = await getDocs(query(collection(db, 'events'), where('parentUid', '==', parentUid),
    where('createdAt', '>=', from), orderBy('createdAt', 'desc'), limit(1000)));
  return s.docs.map(toEvent);
}

/** Сеансы «Слушать» за последние days дней: только время и результат. */
export async function getSessionsSince(parentUid: string, days: number): Promise<SessionRec[]> {
  const from = Date.now() - days * 86_400_000;
  const s = await getDocs(query(collection(db, 'sessions'), where('parentUid', '==', parentUid)));
  const ts = (v: unknown) => (v instanceof Timestamp ? v.toDate() : null);
  return s.docs
    .map((d) => ({ id: d.id, childUid: String(d.data().childUid ?? ''), status: String(d.data().status ?? ''),
      createdAt: ts(d.data().createdAt), acceptedAt: ts(d.data().acceptedAt) }))
    .filter((x) => x.createdAt && x.createdAt.getTime() >= from);
}

/** Последние тренировки зарядки KidMove. Нужен составной индекс (firestore.indexes.json). */
export function watchWorkouts(parentUid: string, cb: (w: WorkoutRec[]) => void, onError?: (e: Error) => void): Unsubscribe {
  return onSnapshot(
    query(collection(db, 'workouts'), where('parentUid', '==', parentUid), orderBy('createdAt', 'desc'), limit(100)),
    (s) => cb(s.docs.map((d) => {
      const m = d.data();
      const n = (v: unknown) => (typeof v === 'number' ? v : 0);
      return {
        id: d.id, childUid: String(m.childUid ?? ''), exercise: String(m.exercise ?? ''), mode: String(m.mode ?? ''),
        score: n(m.score), hits: n(m.hits), stars: n(m.stars), seconds: n(m.seconds), maxAmplitude: n(m.maxAmplitude),
        unit: m.unit === 's' ? 's' : 'deg', record: m.record === true,
        createdAt: m.createdAt instanceof Timestamp ? m.createdAt.toDate() : null,
      };
    })),
    onError,
  );
}

export async function markSeen(ids: string[]): Promise<void> {
  for (let i = 0; i < ids.length; i += 400) {
    const b = writeBatch(db);
    ids.slice(i, i + 400).forEach((id) => b.update(doc(db, 'events', id), { seen: true }));
    await b.commit();
  }
}

/** Отвязка: события и зарядки этого ребёнка, затем devices (правило смотрит на связь), затем сама связь. */
export async function unlinkChild(parentUid: string, childUid: string): Promise<void> {
  const events = await getDocs(query(collection(db, 'events'),
    where('parentUid', '==', parentUid), where('childUid', '==', childUid)));
  await deleteAll(events.docs);
  await deleteAll((await getDocs(query(collection(db, 'workouts'),
    where('parentUid', '==', parentUid), where('childUid', '==', childUid)))).docs);
  await deleteDoc(doc(db, 'devices', childUid)).catch(() => undefined);
  await deleteDoc(doc(db, 'links', childUid));
}

async function deleteAll(refs: { ref: DocumentReference }[]): Promise<void> {
  for (let i = 0; i < refs.length; i += 400) {
    const b = writeBatch(db);
    refs.slice(i, i + 400).forEach((r) => b.delete(r.ref));
    await b.commit();
  }
}

/** Удаляет данные родителя перед удалением аккаунта (как в приложении). */
export async function deleteParentData(uid: string): Promise<void> {
  const sessions = await getDocs(query(collection(db, 'sessions'), where('parentUid', '==', uid)));
  for (const s of sessions.docs) {
    for (const sub of ['childCandidates', 'parentCandidates']) {
      await deleteAll(await getDocs(collection(db, 'sessions', s.id, sub)).then((x) => x.docs));
    }
  }
  await deleteAll(sessions.docs);
  await deleteAll((await getDocs(query(collection(db, 'events'), where('parentUid', '==', uid)))).docs);
  await deleteAll((await getDocs(query(collection(db, 'workouts'), where('parentUid', '==', uid)))).docs);
  await deleteAll((await getDocs(query(collection(db, 'pairings'), where('parentUid', '==', uid)))).docs);
  const links = await getDocs(query(collection(db, 'links'), where('parentUid', '==', uid)));
  for (const l of links.docs) await deleteDoc(doc(db, 'devices', l.id)).catch(() => undefined);
  await deleteAll(links.docs);
}
