// Тесты правил Firestore (firestore.rules) в эмуляторе.
// Запуск из корня репозитория:  npm --prefix rules-test run emulator
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';
import {
  assertFails, assertSucceeds, initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  Timestamp, collection, deleteDoc, deleteField, doc, getDoc, getDocs, query,
  serverTimestamp, setDoc, updateDoc, where, writeBatch,
} from 'firebase/firestore';

const PARENT_A = 'parentA';
const PARENT_B = 'parentB';
const CHILD_A = 'childA';      // привязан к PARENT_A
const CHILD_B = 'childB';      // привязан к PARENT_B
const CHILD_NEW = 'childNew';  // ещё не привязан

let env;

const parentToken = (verified = true) => ({
  email: 'p@example.com', email_verified: verified, firebase: { sign_in_provider: 'password' },
});
const anonToken = { firebase: { sign_in_provider: 'anonymous' } };

const parent = (uid, verified = true) => env.authenticatedContext(uid, parentToken(verified)).firestore();
const child = (uid) => env.authenticatedContext(uid, anonToken).firestore();

const minutes = (m) => Timestamp.fromMillis(Date.now() + m * 60_000);

function eventData(over = {}) {
  return {
    parentUid: PARENT_A, childUid: CHILD_A, type: 'glass', label: 'Shatter', confidence: 0.8,
    createdAt: serverTimestamp(), modelVersion: 'yamnet:1', isTest: false, seen: false,
    expireAt: Timestamp.fromMillis(Date.now() + 30 * 86_400_000), ...over,
  };
}

/** Исходные данные пишутся в обход правил. */
async function seed(fn) {
  await env.withSecurityRulesDisabled(async (ctx) => fn(ctx.firestore()));
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-kidlink',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});

after(async () => { await env?.cleanup(); });

beforeEach(async () => {
  await env.clearFirestore();
  await seed(async (db) => {
    await setDoc(doc(db, 'links', CHILD_A), { parentUid: PARENT_A, childName: 'Аня', pairingCode: 'AAAAAAAA' });
    await setDoc(doc(db, 'links', CHILD_B), { parentUid: PARENT_B, childName: 'Боря', pairingCode: 'BBBBBBBB' });
    await setDoc(doc(db, 'pairings', 'AAAAAAAA'), { parentUid: PARENT_A, childName: 'Аня', childUid: CHILD_A, expiresAt: minutes(-60) });
    await setDoc(doc(db, 'devices', CHILD_A), { ready: false, inSession: false, monitoring: true, lastSeen: Timestamp.now() });
    await setDoc(doc(db, 'devices', CHILD_B), { ready: false, inSession: false, monitoring: true, lastSeen: Timestamp.now() });
    await setDoc(doc(db, 'events', 'evB'), { ...eventData({ parentUid: PARENT_B, childUid: CHILD_B }), createdAt: Timestamp.now() });
    await setDoc(doc(db, 'sessions', 'sB'), { parentUid: PARENT_B, childUid: CHILD_B, status: 'requested', childName: 'Боря' });
  });
});

describe('изоляция родителей', () => {
  test('родитель A не читает события, сеансы и устройство родителя B', async () => {
    const db = parent(PARENT_A);
    await assertFails(getDoc(doc(db, 'events', 'evB')));
    await assertFails(getDoc(doc(db, 'sessions', 'sB')));
    await assertFails(getDoc(doc(db, 'devices', CHILD_B)));
    await assertFails(getDocs(query(collection(db, 'events'), where('parentUid', '==', PARENT_B))));
  });

  test('родитель A читает своё устройство и свои события', async () => {
    const db = parent(PARENT_A);
    await assertSucceeds(getDoc(doc(db, 'devices', CHILD_A)));
    await assertSucceeds(getDocs(query(collection(db, 'events'), where('parentUid', '==', PARENT_A))));
  });

  test('ребёнок не создаёт событие с чужим parentUid', async () => {
    await assertFails(setDoc(doc(child(CHILD_A), 'events', 'e1'), eventData({ parentUid: PARENT_B })));
  });

  test('ребёнок не создаёт событие от имени другого ребёнка', async () => {
    await assertFails(setDoc(doc(child(CHILD_A), 'events', 'e1'), eventData({ childUid: CHILD_B })));
  });

  test('непривязанный ребёнок не создаёт события', async () => {
    await assertFails(setDoc(doc(child(CHILD_NEW), 'events', 'e1'), eventData({ childUid: CHILD_NEW })));
  });

  test('родитель не может создать событие', async () => {
    await assertFails(setDoc(doc(parent(PARENT_A), 'events', 'e1'), eventData()));
  });
});

describe('события: формат', () => {
  test('корректное настоящее событие принимается', async () => {
    await assertSucceeds(setDoc(doc(child(CHILD_A), 'events', 'e1'), eventData()));
  });

  test('корректное тестовое событие принимается', async () => {
    await assertSucceeds(setDoc(doc(child(CHILD_A), 'events', 'e1'), eventData({ type: 'test', isTest: true })));
  });

  test('isTest и type == test неразделимы', async () => {
    const db = child(CHILD_A);
    await assertFails(setDoc(doc(db, 'events', 'e1'), eventData({ type: 'test', isTest: false })));
    await assertFails(setDoc(doc(db, 'events', 'e2'), eventData({ type: 'glass', isTest: true })));
  });

  test('seen при создании только false', async () => {
    await assertFails(setDoc(doc(child(CHILD_A), 'events', 'e1'), eventData({ seen: true })));
  });

  test('поля вне списка отклоняются', async () => {
    await assertFails(setDoc(doc(child(CHILD_A), 'events', 'e1'), eventData({ audio: 'xxx' })));
  });

  test('неизвестный тип и уверенность вне [0,1] отклоняются', async () => {
    const db = child(CHILD_A);
    await assertFails(setDoc(doc(db, 'events', 'e1'), eventData({ type: 'dog' })));
    await assertFails(setDoc(doc(db, 'events', 'e2'), eventData({ confidence: 1.5 })));
  });

  test('createdAt должен быть серверным временем', async () => {
    await assertFails(setDoc(doc(child(CHILD_A), 'events', 'e1'), eventData({ createdAt: Timestamp.fromMillis(0) })));
  });

  test('expireAt не дальше 31 дня', async () => {
    await assertFails(setDoc(doc(child(CHILD_A), 'events', 'e1'),
      eventData({ expireAt: Timestamp.fromMillis(Date.now() + 365 * 86_400_000) })));
  });

  test('родитель меняет только seen', async () => {
    await seed((db) => setDoc(doc(db, 'events', 'evA'), { ...eventData(), createdAt: Timestamp.now() }));
    const db = parent(PARENT_A);
    await assertSucceeds(updateDoc(doc(db, 'events', 'evA'), { seen: true }));
    await assertFails(updateDoc(doc(db, 'events', 'evA'), { type: 'test' }));
  });
});

describe('привязка', () => {
  const CODE = 'NEWCODE2';
  const pairing = (over = {}) => ({
    parentUid: PARENT_A, childName: 'Вика', childUid: null, expiresAt: minutes(15), createdAt: serverTimestamp(), ...over,
  });
  const claim = (db, code = CODE, parentUid = PARENT_A) => {
    const b = writeBatch(db);
    b.update(doc(db, 'pairings', code), { childUid: CHILD_NEW });
    b.set(doc(db, 'links', CHILD_NEW), { parentUid, childName: 'Вика', pairingCode: code, createdAt: serverTimestamp() });
    return b.commit();
  };

  test('подтверждённый родитель создаёт код', async () => {
    await assertSucceeds(setDoc(doc(parent(PARENT_A), 'pairings', CODE), pairing()));
  });

  test('родитель с неподтверждённым email не создаёт код', async () => {
    await assertFails(setDoc(doc(parent(PARENT_A, false), 'pairings', CODE), pairing()));
  });

  test('ребёнок занимает код и создаёт связь одним батчем', async () => {
    await seed((db) => setDoc(doc(db, 'pairings', CODE), pairing()));
    await assertSucceeds(claim(child(CHILD_NEW)));
  });

  test('код одноразовый', async () => {
    await seed((db) => setDoc(doc(db, 'pairings', CODE), pairing({ childUid: 'someoneElse' })));
    await assertFails(claim(child(CHILD_NEW)));
  });

  test('истёкший код не занимается', async () => {
    await seed((db) => setDoc(doc(db, 'pairings', CODE), pairing({ expiresAt: minutes(-1) })));
    await assertFails(claim(child(CHILD_NEW)));
  });

  test('связь нельзя создать с чужим parentUid', async () => {
    await seed((db) => setDoc(doc(db, 'pairings', CODE), pairing()));
    await assertFails(claim(child(CHILD_NEW), CODE, PARENT_B));
  });

  test('после отвязки ребёнок не восстанавливает связь старым кодом', async () => {
    // Код AAAAAAAA занят CHILD_A и давно истёк. Родитель отвязал ребёнка.
    await seed((db) => deleteDoc(doc(db, 'links', CHILD_A)));
    await assertFails(setDoc(doc(child(CHILD_A), 'links', CHILD_A),
      { parentUid: PARENT_A, childName: 'Аня', pairingCode: 'AAAAAAAA' }));
  });

  test('список pairings недоступен ребёнку и чужому родителю', async () => {
    await seed((db) => setDoc(doc(db, 'pairings', CODE), pairing()));
    await assertFails(getDocs(collection(child(CHILD_NEW), 'pairings')));
    await assertFails(getDocs(collection(parent(PARENT_B), 'pairings')));
    await assertFails(getDocs(query(collection(parent(PARENT_B), 'pairings'), where('parentUid', '==', PARENT_A))));
  });

  test('родитель может получить список своих кодов (нужно для удаления аккаунта)', async () => {
    await seed((db) => setDoc(doc(db, 'pairings', CODE), pairing()));
    await assertSucceeds(getDocs(query(collection(parent(PARENT_A), 'pairings'), where('parentUid', '==', PARENT_A))));
  });
});

describe('сеансы: лимит запросов', () => {
  const request = (db, { withLink = true, id = 'sNew' } = {}) => {
    const b = writeBatch(db);
    if (withLink) b.update(doc(db, 'links', CHILD_A), { lastRequestAt: serverTimestamp() });
    b.set(doc(db, 'sessions', id), {
      parentUid: PARENT_A, childUid: CHILD_A, childName: 'Аня', status: 'requested', createdAt: serverTimestamp(),
    });
    return b.commit();
  };

  test('первый запрос проходит, второй сразу же отклоняется', async () => {
    const db = parent(PARENT_A);
    await assertSucceeds(request(db, { id: 's1' }));
    await assertFails(request(db, { id: 's2' }));
  });

  test('запрос через 30+ секунд проходит', async () => {
    await seed((db) => updateDoc(doc(db, 'links', CHILD_A), { lastRequestAt: Timestamp.fromMillis(Date.now() - 31_000) }));
    await assertSucceeds(request(parent(PARENT_A)));
  });

  test('батч без lastRequestAt отклоняется', async () => {
    await assertFails(request(parent(PARENT_A), { withLink: false }));
  });

  test('родитель с неподтверждённым email не создаёт сеанс', async () => {
    await assertFails(request(parent(PARENT_A, false)));
  });

  test('чужой родитель не создаёт сеанс', async () => {
    const db = parent(PARENT_B);
    const b = writeBatch(db);
    b.update(doc(db, 'links', CHILD_A), { lastRequestAt: serverTimestamp() });
    b.set(doc(db, 'sessions', 'x'), { parentUid: PARENT_B, childUid: CHILD_A, status: 'requested' });
    await assertFails(b.commit());
  });
});

describe('сеансы: статусы и очистка', () => {
  beforeEach(async () => {
    await seed((db) => setDoc(doc(db, 'sessions', 'sA'), { parentUid: PARENT_A, childUid: CHILD_A, status: 'requested' }));
  });

  test('ребёнок принимает и передаёт offer', async () => {
    await assertSucceeds(updateDoc(doc(child(CHILD_A), 'sessions', 'sA'), { status: 'accepted', offer: { sdp: 'x' } }));
  });

  test('ребёнок отклоняет', async () => {
    await assertSucceeds(updateDoc(doc(child(CHILD_A), 'sessions', 'sA'), { status: 'declined' }));
  });

  test('родитель не может сам перевести сеанс в accepted/active', async () => {
    await assertFails(updateDoc(doc(parent(PARENT_A), 'sessions', 'sA'), { status: 'accepted' }));
    await assertFails(updateDoc(doc(parent(PARENT_A), 'sessions', 'sA'), { status: 'active' }));
  });

  test('ребёнок не может вернуть сеанс в requested и менять чужие поля', async () => {
    await assertFails(updateDoc(doc(child(CHILD_A), 'sessions', 'sA'), { status: 'requested', answer: 'x' }));
    await assertFails(updateDoc(doc(child(CHILD_A), 'sessions', 'sA'), { parentUid: CHILD_A }));
  });

  test('после завершения можно только удалить offer/answer', async () => {
    await seed((db) => setDoc(doc(db, 'sessions', 'sA'),
      { parentUid: PARENT_A, childUid: CHILD_A, status: 'ended', offer: { sdp: 'o' }, answer: { sdp: 'a' } }));
    await assertSucceeds(updateDoc(doc(child(CHILD_A), 'sessions', 'sA'), { offer: deleteField(), answer: deleteField() }));
    await assertFails(updateDoc(doc(parent(PARENT_A), 'sessions', 'sA'), { status: 'active' }));
    await assertFails(updateDoc(doc(parent(PARENT_A), 'sessions', 'sA'), { answer: { sdp: 'new' } }));
  });

  test('ICE-кандидаты: пишет только своя сторона', async () => {
    await assertSucceeds(setDoc(doc(child(CHILD_A), 'sessions', 'sA', 'childCandidates', 'c1'), { c: 1 }));
    await assertFails(setDoc(doc(parent(PARENT_A), 'sessions', 'sA', 'childCandidates', 'c2'), { c: 1 }));
    await assertFails(setDoc(doc(parent(PARENT_B), 'sessions', 'sA', 'parentCandidates', 'c3'), { c: 1 }));
  });
});

describe('удаление данных', () => {
  test('родитель удаляет устройство, пока связь есть, а после удаления связи - уже нет', async () => {
    const db = parent(PARENT_A);
    await assertSucceeds(deleteDoc(doc(db, 'devices', CHILD_A)));
    await seed((s) => setDoc(doc(s, 'devices', CHILD_A), { ready: false }));
    await assertSucceeds(deleteDoc(doc(db, 'links', CHILD_A)));
    await assertFails(deleteDoc(doc(db, 'devices', CHILD_A)));
  });

  test('чужой родитель не удаляет устройство и связь', async () => {
    const db = parent(PARENT_B);
    await assertFails(deleteDoc(doc(db, 'devices', CHILD_A)));
    await assertFails(deleteDoc(doc(db, 'links', CHILD_A)));
  });

  test('родитель удаляет события своего ребёнка при отвязке', async () => {
    await seed((db) => setDoc(doc(db, 'events', 'evA'), { ...eventData(), createdAt: Timestamp.now() }));
    const db = parent(PARENT_A);
    const q = query(collection(db, 'events'), where('parentUid', '==', PARENT_A), where('childUid', '==', CHILD_A));
    const snap = await assertSucceeds(getDocs(q));
    for (const d of snap.docs) await assertSucceeds(deleteDoc(d.ref));
  });
});
