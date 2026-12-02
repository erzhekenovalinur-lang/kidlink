// Тесты правил Firestore (firestore.rules) в эмуляторе.
// Запуск из корня репозитория:  npm --prefix rules-test run emulator
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';
import {
  assertFails, assertSucceeds, initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  Timestamp, collection, deleteDoc, deleteField, doc, getDoc, getDocs, increment, query,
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

/** Шаг счётчика лимита событий так же, как делает приложение: новое окно или +1. */
async function counterStep(deviceUid, eventId, { forceReset = false } = {}) {
  let state;
  await seed(async (db) => { state = (await getDoc(doc(db, 'devices', deviceUid))).data(); });
  return state?.evWindowStart && !forceReset
    ? { evCount: increment(1), evLast: eventId }
    : { evWindowStart: serverTimestamp(), evCount: 1, evLast: eventId };
}

/** Событие создаётся одним батчем со шагом счётчика в devices/{deviceUid}. */
async function addEvent(db, deviceUid, id, data, { withCounter = true, forceReset = false } = {}) {
  const b = writeBatch(db);
  b.set(doc(db, 'events', id), data);
  if (withCounter) b.set(doc(db, 'devices', deviceUid), await counterStep(deviceUid, id, { forceReset }), { merge: true });
  return b.commit();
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
    await assertFails(addEvent(child(CHILD_A), CHILD_A, 'e1', eventData({ parentUid: PARENT_B })));
  });

  test('ребёнок не создаёт событие от имени другого ребёнка', async () => {
    await assertFails(addEvent(child(CHILD_A), CHILD_A, 'e1', eventData({ childUid: CHILD_B })));
  });

  test('непривязанный ребёнок не создаёт события', async () => {
    await assertFails(addEvent(child(CHILD_NEW), CHILD_NEW, 'e1', eventData({ childUid: CHILD_NEW })));
  });

  test('родитель не может создать событие', async () => {
    await assertFails(addEvent(parent(PARENT_A), CHILD_A, 'e1', eventData()));
  });
});

describe('события: формат', () => {
  test('корректное настоящее событие принимается', async () => {
    await assertSucceeds(addEvent(child(CHILD_A), CHILD_A, 'e1', eventData()));
  });

  test('корректное тестовое событие принимается', async () => {
    await assertSucceeds(addEvent(child(CHILD_A), CHILD_A, 'e1', eventData({ type: 'test', isTest: true })));
  });

  test('isTest и type == test неразделимы', async () => {
    const db = child(CHILD_A);
    await assertFails(addEvent(db, CHILD_A, 'e1', eventData({ type: 'test', isTest: false })));
    await assertFails(addEvent(db, CHILD_A, 'e2', eventData({ type: 'glass', isTest: true })));
  });

  test('seen при создании только false', async () => {
    await assertFails(addEvent(child(CHILD_A), CHILD_A, 'e1', eventData({ seen: true })));
  });

  test('поля вне списка отклоняются', async () => {
    await assertFails(addEvent(child(CHILD_A), CHILD_A, 'e1', eventData({ audio: 'xxx' })));
  });

  test('неизвестный тип и уверенность вне [0,1] отклоняются', async () => {
    const db = child(CHILD_A);
    await assertFails(addEvent(db, CHILD_A, 'e1', eventData({ type: 'dog' })));
    await assertFails(addEvent(db, CHILD_A, 'e2', eventData({ confidence: 1.5 })));
  });

  test('createdAt должен быть серверным временем', async () => {
    await assertFails(addEvent(child(CHILD_A), CHILD_A, 'e1', eventData({ createdAt: Timestamp.fromMillis(0) })));
  });

  test('expireAt не дальше 31 дня', async () => {
    await assertFails(addEvent(child(CHILD_A), CHILD_A, 'e1',
      eventData({ expireAt: Timestamp.fromMillis(Date.now() + 365 * 86_400_000) })));
  });

  test('родитель меняет только seen', async () => {
    await seed((db) => setDoc(doc(db, 'events', 'evA'), { ...eventData(), createdAt: Timestamp.now() }));
    const db = parent(PARENT_A);
    await assertSucceeds(updateDoc(doc(db, 'events', 'evA'), { seen: true }));
    await assertFails(updateDoc(doc(db, 'events', 'evA'), { type: 'test' }));
  });
});

describe('сигналы ребёнка и заряд батареи', () => {
  const signal = (type, over = {}) => eventData({ type, label: '', confidence: 1, modelVersion: 'manual', ...over });

  test('«Всё хорошо» и «Нужна помощь» принимаются', async () => {
    await assertSucceeds(addEvent(child(CHILD_A), CHILD_A, 'sig1', signal('checkin')));
    await assertSucceeds(addEvent(child(CHILD_A), CHILD_A, 'sig2', signal('help')));
  });

  test('сигнал только с modelVersion manual и уверенностью 1', async () => {
    await assertFails(addEvent(child(CHILD_A), CHILD_A, 'sig3', signal('help', { modelVersion: 'yamnet:1' })));
    await assertFails(addEvent(child(CHILD_A), CHILD_A, 'sig4', signal('help', { confidence: 0.5 })));
    await assertFails(addEvent(child(CHILD_A), CHILD_A, 'sig5', signal('checkin', { isTest: true })));
  });

  test('распознавание не может выдать себя за нажатие', async () => {
    await assertFails(addEvent(child(CHILD_A), CHILD_A, 'sig6', eventData({ modelVersion: 'manual' })));
  });

  test('«Нужна помощь» с местоположением: все четыре поля и только у help', async () => {
    const loc = (over = {}) => ({ lat: 51.128, lng: 71.43, locAcc: 18.5, locAt: Timestamp.now(), ...over });
    await assertSucceeds(addEvent(child(CHILD_A), CHILD_A, 'loc1', signal('help', loc())));
    // Не для других типов.
    await assertFails(addEvent(child(CHILD_A), CHILD_A, 'loc2', signal('checkin', loc())));
    await assertFails(addEvent(child(CHILD_A), CHILD_A, 'loc3', eventData(loc())));
    // Неполное или неверное место.
    const { locAcc: _a, ...noAcc } = loc();
    await assertFails(addEvent(child(CHILD_A), CHILD_A, 'loc4', signal('help', noAcc)));
    await assertFails(addEvent(child(CHILD_A), CHILD_A, 'loc5', signal('help', loc({ lat: 91 }))));
    await assertFails(addEvent(child(CHILD_A), CHILD_A, 'loc6', signal('help', loc({ lng: '71.4' }))));
    await assertFails(addEvent(child(CHILD_A), CHILD_A, 'loc7', signal('help', loc({ locAcc: -1 }))));
    await assertFails(addEvent(child(CHILD_A), CHILD_A, 'loc8', signal('help', loc({ locAt: minutes(60 * 48) }))));
    await assertFails(addEvent(child(CHILD_A), CHILD_A, 'loc9', signal('help', loc({ address: 'дом' }))));
  });

  test('родитель видит место, но не может его изменить', async () => {
    await seed((db) => setDoc(doc(db, 'events', 'locR'), {
      ...eventData({ type: 'help', label: '', confidence: 1, modelVersion: 'manual' }),
      createdAt: Timestamp.now(), lat: 51.1, lng: 71.4, locAcc: 20, locAt: Timestamp.now(),
    }));
    const snap = await assertSucceeds(getDoc(doc(parent(PARENT_A), 'events', 'locR')));
    if (snap.data().lat !== 51.1) throw new Error('lat не прочитался');
    await assertFails(getDoc(doc(parent(PARENT_B), 'events', 'locR')));
    await assertFails(updateDoc(doc(parent(PARENT_A), 'events', 'locR'), { lat: 0 }));
  });

  test('сигнал за другого ребёнка отклоняется', async () => {
    await assertFails(addEvent(child(CHILD_B), CHILD_B, 'sig7', signal('help')));
  });

  test('заряд батареи: 0..100 целым, зарядка bool', async () => {
    const dev = doc(child(CHILD_A), 'devices', CHILD_A);
    await assertSucceeds(setDoc(dev, { battery: 57, charging: true, lastSeen: serverTimestamp() }, { merge: true }));
    await assertFails(setDoc(dev, { battery: 101 }, { merge: true }));
    await assertFails(setDoc(dev, { battery: -1 }, { merge: true }));
    await assertFails(setDoc(dev, { battery: 'full' }, { merge: true }));
    await assertFails(setDoc(dev, { charging: 'yes' }, { merge: true }));
    await assertFails(setDoc(doc(child(CHILD_B), 'devices', CHILD_A), { battery: 50 }, { merge: true }));
  });

  test('настройки мониторинга: время включения, чувствительность, категории', async () => {
    const dev = doc(child(CHILD_A), 'devices', CHILD_A);
    await assertSucceeds(setDoc(dev, { monitoringSince: Timestamp.now(), sensitivity: 'high', categories: ['scream', 'glass'] }, { merge: true }));
    await assertSucceeds(setDoc(dev, { monitoringSince: null, categories: [] }, { merge: true }));
    await assertFails(setDoc(dev, { sensitivity: 'max' }, { merge: true }));
    await assertFails(setDoc(dev, { categories: ['scream', 'speech'] }, { merge: true }));
    await assertFails(setDoc(dev, { categories: 'scream' }, { merge: true }));
    await assertFails(setDoc(dev, { monitoringSince: 'вчера' }, { merge: true }));
    await assertFails(setDoc(doc(parent(PARENT_A), 'devices', CHILD_A), { sensitivity: 'low' }, { merge: true }));
  });

  test('родитель читает заряд, чужой родитель нет', async () => {
    await seed((db) => setDoc(doc(db, 'devices', CHILD_A), { battery: 40 }, { merge: true }));
    await assertSucceeds(getDoc(doc(parent(PARENT_A), 'devices', CHILD_A)));
    await assertFails(getDoc(doc(parent(PARENT_B), 'devices', CHILD_A)));
  });
});

describe('лимит событий (30 за 10 минут)', () => {
  const db = () => child(CHILD_A);
  const setCounter = (fields) => seed((s) => setDoc(doc(s, 'devices', CHILD_A), fields, { merge: true }));

  test('событие без шага счётчика отклоняется', async () => {
    await assertFails(addEvent(db(), CHILD_A, 'e1', eventData(), { withCounter: false }));
  });

  test('шаг счётчика с id другого события не засчитывается', async () => {
    const d = db();
    const b = writeBatch(d);
    b.set(doc(d, 'events', 'e1'), eventData());
    b.set(doc(d, 'devices', CHILD_A), { evWindowStart: serverTimestamp(), evCount: 1, evLast: 'other' }, { merge: true });
    await assertFails(b.commit());
  });

  test('подряд несколько событий в одном окне проходят', async () => {
    for (let i = 1; i <= 5; i++) await assertSucceeds(addEvent(db(), CHILD_A, `e${i}`, eventData()));
  });

  test('31-е событие в окне отклоняется', async () => {
    await setCounter({ evWindowStart: Timestamp.now(), evCount: 29, evLast: 'old' });
    await assertSucceeds(addEvent(db(), CHILD_A, 'e30', eventData()));
    await assertFails(addEvent(db(), CHILD_A, 'e31', eventData()));
  });

  test('новое окно нельзя начать, пока старое не истекло', async () => {
    await setCounter({ evWindowStart: Timestamp.now(), evCount: 30, evLast: 'old' });
    await assertFails(addEvent(db(), CHILD_A, 'e1', eventData(), { forceReset: true }));
  });

  test('после 10 минут окно начинается заново', async () => {
    await setCounter({ evWindowStart: minutes(-11), evCount: 30, evLast: 'old' });
    await assertSucceeds(addEvent(db(), CHILD_A, 'e1', eventData(), { forceReset: true }));
  });

  test('ребёнок не может сбросить или подкрутить счётчик напрямую', async () => {
    await setCounter({ evWindowStart: Timestamp.now(), evCount: 30, evLast: 'old' });
    await assertFails(updateDoc(doc(db(), 'devices', CHILD_A), { evCount: 0 }));
    await assertFails(updateDoc(doc(db(), 'devices', CHILD_A), { evCount: 5, evLast: 'x' }));
    await assertFails(updateDoc(doc(db(), 'devices', CHILD_A), { evWindowStart: serverTimestamp(), evCount: 1, evLast: 'x' }));
  });

  test('обычная отметка присутствия не трогает счётчик и проходит', async () => {
    await setCounter({ evWindowStart: Timestamp.now(), evCount: 30, evLast: 'old' });
    await assertSucceeds(setDoc(doc(db(), 'devices', CHILD_A),
      { ready: true, inSession: false, monitoring: true, lastSeen: serverTimestamp() }, { merge: true }));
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

  test('acceptedAt ставит ребёнок при принятии, серверным временем', async () => {
    await assertSucceeds(updateDoc(doc(child(CHILD_A), 'sessions', 'sA'),
      { status: 'accepted', offer: { sdp: 'x' }, acceptedAt: serverTimestamp() }));
  });

  test('acceptedAt: не своё время, не без принятия, не родителем, не повторно', async () => {
    const ref = (db) => doc(db, 'sessions', 'sA');
    await assertFails(updateDoc(ref(child(CHILD_A)), { status: 'accepted', acceptedAt: Timestamp.fromMillis(0) }));
    await assertFails(updateDoc(ref(child(CHILD_A)), { status: 'declined', acceptedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref(parent(PARENT_A)), { acceptedAt: serverTimestamp() }));
    await seed((db) => setDoc(ref(db), { parentUid: PARENT_A, childUid: CHILD_A, status: 'accepted', acceptedAt: Timestamp.now() }));
    await assertFails(updateDoc(ref(child(CHILD_A)), { status: 'active', acceptedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(ref(child(CHILD_A)), { status: 'active' }));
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

// ---------- зарядка KidMove ----------
function workoutData(over = {}) {
  return {
    parentUid: PARENT_A, childUid: CHILD_A, exercise: 'squat', mode: 'right', score: 1500, hits: 15,
    stars: 2, seconds: 95, maxAmplitude: 62.5, unit: 'deg', record: true, createdAt: serverTimestamp(), ...over,
  };
}

/** Тренировка создаётся одним батчем с отметкой частоты в devices/{deviceUid} (как в приложении). */
function addWorkout(db, deviceUid, id, data, { withStep = true, stepId = id } = {}) {
  const b = writeBatch(db);
  b.set(doc(db, 'workouts', id), data);
  if (withStep) b.set(doc(db, 'devices', deviceUid), { wkLast: stepId, wkAt: serverTimestamp() }, { merge: true });
  return b.commit();
}

describe('зарядка KidMove', () => {
  test('корректная тренировка принимается, родитель её читает', async () => {
    await assertSucceeds(addWorkout(child(CHILD_A), CHILD_A, 'w1', workoutData()));
    await assertSucceeds(getDoc(doc(parent(PARENT_A), 'workouts', 'w1')));
    await assertSucceeds(getDocs(query(collection(parent(PARENT_A), 'workouts'), where('parentUid', '==', PARENT_A))));
  });

  test('баланс (секунды) и дробная амплитуда принимаются', async () => {
    await assertSucceeds(addWorkout(child(CHILD_A), CHILD_A, 'w1',
      workoutData({ exercise: 'balance', unit: 's', maxAmplitude: 14.2, mode: 'both', record: false, stars: 1 })));
  });

  test('без отметки частоты или с чужим id тренировка отклоняется', async () => {
    await assertFails(addWorkout(child(CHILD_A), CHILD_A, 'w1', workoutData(), { withStep: false }));
    await assertFails(addWorkout(child(CHILD_A), CHILD_A, 'w1', workoutData(), { stepId: 'other' }));
  });

  test('вторая тренировка сразу же отклоняется, через 20+ секунд проходит', async () => {
    await assertSucceeds(addWorkout(child(CHILD_A), CHILD_A, 'w1', workoutData()));
    await assertFails(addWorkout(child(CHILD_A), CHILD_A, 'w2', workoutData()));
    await seed((db) => updateDoc(doc(db, 'devices', CHILD_A), { wkAt: Timestamp.fromMillis(Date.now() - 25_000) }));
    await assertSucceeds(addWorkout(child(CHILD_A), CHILD_A, 'w2', workoutData()));
  });

  test('ребёнок не подкручивает отметку частоты напрямую', async () => {
    const db = child(CHILD_A);
    await assertFails(updateDoc(doc(db, 'devices', CHILD_A), { wkLast: 'x', wkAt: Timestamp.fromMillis(Date.now() - 60_000) }));
    await assertFails(updateDoc(doc(db, 'devices', CHILD_A), { wkAt: serverTimestamp() }));
  });

  test('чужой родитель, чужой ребёнок, непривязанный ребёнок и родитель не создают тренировку', async () => {
    await assertFails(addWorkout(child(CHILD_A), CHILD_A, 'w1', workoutData({ parentUid: PARENT_B })));
    await assertFails(addWorkout(child(CHILD_A), CHILD_A, 'w1', workoutData({ childUid: CHILD_B })));
    await assertFails(addWorkout(child(CHILD_NEW), CHILD_NEW, 'w1', workoutData({ childUid: CHILD_NEW })));
    await assertFails(addWorkout(parent(PARENT_A), CHILD_A, 'w1', workoutData()));
  });

  test('формат: упражнение, сторона, числа, лишние и пропущенные поля, серверное время', async () => {
    const bad = [
      { exercise: 'jump' }, { mode: 'up' }, { score: 12.5 }, { score: -1 }, { score: 100001 },
      { hits: 201 }, { stars: 0 }, { stars: 4 }, { seconds: 7201 }, { maxAmplitude: 400 },
      { maxAmplitude: 'много' }, { unit: 'с' }, { record: 'да' }, { video: 'x' },
      { createdAt: Timestamp.now() },
    ];
    for (const [i, over] of bad.entries()) {
      await assertFails(addWorkout(child(CHILD_A), CHILD_A, `bad${i}`, workoutData(over)));
    }
    const { score, ...noScore } = workoutData();
    await assertFails(addWorkout(child(CHILD_A), CHILD_A, 'w1', noScore));
  });

  test('чужой родитель не читает, изменять нельзя никому, удалять могут родитель и ребёнок', async () => {
    await seed((db) => setDoc(doc(db, 'workouts', 'wA'), { ...workoutData(), createdAt: Timestamp.now() }));
    await assertFails(getDoc(doc(parent(PARENT_B), 'workouts', 'wA')));
    await assertFails(getDocs(query(collection(parent(PARENT_B), 'workouts'), where('parentUid', '==', PARENT_A))));
    await assertFails(updateDoc(doc(parent(PARENT_A), 'workouts', 'wA'), { score: 1 }));
    await assertFails(updateDoc(doc(child(CHILD_A), 'workouts', 'wA'), { score: 99999 }));
    await assertFails(deleteDoc(doc(parent(PARENT_B), 'workouts', 'wA')));
    await assertSucceeds(deleteDoc(doc(parent(PARENT_A), 'workouts', 'wA')));
    await seed((db) => setDoc(doc(db, 'workouts', 'wA'), { ...workoutData(), createdAt: Timestamp.now() }));
    await assertSucceeds(deleteDoc(doc(child(CHILD_A), 'workouts', 'wA')));
  });

  test('события и присутствие не ломаются из-за новых полей устройства', async () => {
    await assertSucceeds(addWorkout(child(CHILD_A), CHILD_A, 'w1', workoutData()));
    await assertSucceeds(addEvent(child(CHILD_A), CHILD_A, 'e1', eventData()));
    await assertSucceeds(updateDoc(doc(child(CHILD_A), 'devices', CHILD_A), { lastSeen: serverTimestamp(), battery: 50 }));
  });
});
