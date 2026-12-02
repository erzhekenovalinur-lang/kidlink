import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/errors.dart';
import '../core/pairing_code.dart';
import 'location.dart';

DateTime? _dt(dynamic v) => v is Timestamp ? v.toDate() : null;

class Link {
  Link({required this.childUid, required this.parentUid, required this.childName});
  final String childUid;
  final String parentUid;
  final String childName;

  factory Link.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return Link(
      childUid: d.id,
      parentUid: (m['parentUid'] ?? '') as String,
      childName: (m['childName'] ?? 'Ребёнок') as String,
    );
  }
}

class SessionRecord {
  SessionRecord({
    required this.id,
    required this.childName,
    required this.status,
    this.createdAt,
    this.endedAt,
    this.endReason,
    this.acceptedAt,
  });
  final String id;
  final String childName;
  final String status;
  final DateTime? createdAt;
  /// Когда ребёнок принял запрос. Нет поля - сеанс не состоялся (отклонён, отменён, без ответа).
  final DateTime? acceptedAt;
  final DateTime? endedAt;
  final String? endReason;

  factory SessionRecord.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return SessionRecord(
      id: d.id,
      childName: (m['childName'] ?? 'Ребёнок') as String,
      status: (m['status'] ?? '') as String,
      createdAt: _dt(m['createdAt']),
      endedAt: _dt(m['endedAt']),
      endReason: m['endReason'] as String?,
      acceptedAt: _dt(m['acceptedAt']),
    );
  }
}

class EventRecord {
  EventRecord({
    required this.id,
    required this.childUid,
    required this.type,
    required this.label,
    required this.confidence,
    required this.isTest,
    required this.seen,
    this.createdAt,
    this.lat,
    this.lng,
    this.locAcc,
    this.locAt,
  });
  final String id;
  final String childUid;
  final String type;
  final String label;
  final double confidence;
  final bool isTest;
  final bool seen;
  final DateTime? createdAt;

  /// Где был телефон ребёнка (только у «Нужна помощь», если место удалось определить).
  final double? lat;
  final double? lng;
  final double? locAcc;
  final DateTime? locAt;
  bool get hasLocation => lat != null && lng != null;

  factory EventRecord.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return EventRecord(
      id: d.id,
      childUid: (m['childUid'] ?? '') as String,
      type: (m['type'] ?? '') as String,
      label: (m['label'] ?? '') as String,
      confidence: ((m['confidence'] ?? 0) as num).toDouble(),
      isTest: m['isTest'] == true,
      seen: m['seen'] == true,
      createdAt: _dt(m['createdAt']),
      lat: (m['lat'] as num?)?.toDouble(),
      lng: (m['lng'] as num?)?.toDouble(),
      locAcc: (m['locAcc'] as num?)?.toDouble(),
      locAt: _dt(m['locAt']),
    );
  }
}

/// Итог одной тренировки KidMove («Зарядка»). Только цифры: видео с камеры не хранится и не отправляется.
class WorkoutRecord {
  WorkoutRecord({
    required this.id,
    required this.childUid,
    required this.exercise,
    required this.mode,
    required this.score,
    required this.hits,
    required this.stars,
    required this.seconds,
    required this.maxAmplitude,
    required this.unit,
    required this.record,
    this.createdAt,
  });
  final String id;
  final String childUid;
  final String exercise;
  final String mode;
  final int score;
  final int hits;
  final int stars;
  final int seconds;
  /// Лучшая амплитуда в градусах (unit 'deg') или лучшее удержание в секундах (unit 's').
  final double maxAmplitude;
  final String unit;
  final bool record;
  final DateTime? createdAt;

  factory WorkoutRecord.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    int i(String k) => ((m[k] ?? 0) as num).toInt();
    return WorkoutRecord(
      id: d.id,
      childUid: (m['childUid'] ?? '') as String,
      exercise: (m['exercise'] ?? '') as String,
      mode: (m['mode'] ?? '') as String,
      score: i('score'),
      hits: i('hits'),
      stars: i('stars'),
      seconds: i('seconds'),
      maxAmplitude: ((m['maxAmplitude'] ?? 0) as num).toDouble(),
      unit: (m['unit'] ?? 'deg') as String,
      record: m['record'] == true,
      createdAt: _dt(m['createdAt']),
    );
  }
}

class Repo {
  static FirebaseFirestore get _db => FirebaseFirestore.instance;
  static String get uid => FirebaseAuth.instance.currentUser!.uid;

  // ---------- привязка ----------

  static Stream<List<Link>> parentLinks() => _db
      .collection('links')
      .where('parentUid', isEqualTo: uid)
      .snapshots()
      .map((s) => s.docs.map(Link.fromDoc).toList());

  static Stream<Link?> childLink() => _db
      .collection('links')
      .doc(uid)
      .snapshots()
      .map((d) => d.exists ? Link.fromDoc(d) : null)
      .asBroadcastStream();

  /// Разовое чтение связи (нужно ребёнку, чтобы знать, кому слать события).
  static Future<Link?> getChildLink() async {
    final d = await _db.collection('links').doc(uid).get();
    return d.exists ? Link.fromDoc(d) : null;
  }

  /// Родитель создаёт одноразовый код (живёт 15 минут).
  static Future<String> createPairing(String childName) async {
    final code = generatePairingCode();
    await _db.collection('pairings').doc(code).set({
      'parentUid': uid,
      'childName': childName,
      'childUid': null,
      'expiresAt':
          Timestamp.fromDate(DateTime.now().add(const Duration(minutes: 15))),
      'createdAt': FieldValue.serverTimestamp(),
    });
    return code;
  }

  static Stream<DocumentSnapshot<Map<String, dynamic>>> pairingStream(
          String code) =>
      _db.collection('pairings').doc(code).snapshots();

  /// Ребёнок вводит код. Занятие кода и создание связи идут одним батчем,
  /// правила Firestore проверяют их вместе.
  static Future<void> claimPairing(String rawCode) async {
    final code = rawCode.trim().toUpperCase();
    if (code.length != 8) throw AppError('Код состоит из 8 символов');
    final ref = _db.collection('pairings').doc(code);
    final snap = await ref.get();
    if (!snap.exists) throw AppError('Код не найден');
    final d = snap.data()!;
    if (d['childUid'] != null) throw AppError('Код уже использован');
    final exp = _dt(d['expiresAt']);
    if (exp == null || DateTime.now().isAfter(exp)) {
      throw AppError('Срок действия кода истёк');
    }
    final batch = _db.batch();
    batch.update(ref, {'childUid': uid});
    batch.set(_db.collection('links').doc(uid), {
      'parentUid': d['parentUid'],
      'childName': d['childName'],
      'pairingCode': code,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  /// Отвязка: события и зарядки этого ребёнка, затем devices (правило смотрит на связь),
  /// затем сама связь. Так же делает сайт (web/src/lib/repo.ts).
  static Future<void> unlink(String childUid) async {
    final events = await _db
        .collection('events')
        .where('parentUid', isEqualTo: uid)
        .where('childUid', isEqualTo: childUid)
        .get();
    await _deleteDocs(events.docs.map((d) => d.reference).toList());
    final workouts = await _db
        .collection('workouts')
        .where('parentUid', isEqualTo: uid)
        .where('childUid', isEqualTo: childUid)
        .get();
    await _deleteDocs(workouts.docs.map((d) => d.reference).toList());
    try {
      await _db.collection('devices').doc(childUid).delete();
    } on FirebaseException catch (_) {}
    await _db.collection('links').doc(childUid).delete();
  }

  static Stream<DocumentSnapshot<Map<String, dynamic>>> deviceStream(
          String childUid) =>
      _db.collection('devices').doc(childUid).snapshots();

  // ---------- сеансы ----------

  /// Запрос сеанса. Обновление links/{child}.lastRequestAt и создание сеанса идут одним
  /// батчем: правила Firestore проверяют, что с прошлого запроса прошло 30 секунд.
  static Future<String> requestSession(Link link) async {
    final ref = _db.collection('sessions').doc();
    final batch = _db.batch();
    batch.update(_db.collection('links').doc(link.childUid), {
      'lastRequestAt': FieldValue.serverTimestamp(),
    });
    batch.set(ref, {
      'parentUid': uid,
      'childUid': link.childUid,
      'childName': link.childName,
      'status': 'requested',
      'createdAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    return ref.id;
  }

  static Stream<DocumentSnapshot<Map<String, dynamic>>> sessionStream(
          String id) =>
      _db.collection('sessions').doc(id).snapshots();

  /// Завершение сеанса. Если он уже завершён, правила не дадут писать,
  /// и это нормально. После завершения технические данные соединения удаляются.
  static Future<void> endSession(String id, String reason) async {
    try {
      await _db.collection('sessions').doc(id).update({
        'status': 'ended',
        'endedAt': FieldValue.serverTimestamp(),
        'endReason': reason,
      });
    } on FirebaseException catch (_) {}
    await purgeSignaling(id);
  }

  /// Удаляет SDP (offer/answer) и ICE-кандидаты: в них сетевые адреса устройств,
  /// после сеанса они не нужны. Безопасно вызывать несколько раз и с обеих сторон.
  static Future<void> purgeSignaling(String id) async {
    final ref = _db.collection('sessions').doc(id);
    try {
      for (final sub in ['childCandidates', 'parentCandidates']) {
        final snap = await ref.collection(sub).get();
        await _deleteDocs(snap.docs.map((d) => d.reference).toList());
      }
      await ref.update({
        'offer': FieldValue.delete(),
        'answer': FieldValue.delete(),
      });
    } on FirebaseException catch (_) {}
  }

  static Future<void> declineSession(String id) async {
    try {
      await _db.collection('sessions').doc(id).update({
        'status': 'declined',
        'endedAt': FieldValue.serverTimestamp(),
        'endReason': 'declined',
      });
    } on FirebaseException catch (_) {}
  }

  /// История: только метаданные, аудио нигде не хранится.
  static Stream<List<SessionRecord>> parentSessions() => _db
      .collection('sessions')
      .where('parentUid', isEqualTo: uid)
      .snapshots()
      .map((s) {
        final list = s.docs.map(SessionRecord.fromDoc).toList();
        list.sort((a, b) => (b.createdAt ?? DateTime.now())
            .compareTo(a.createdAt ?? DateTime.now()));
        return list;
      });

  // ---------- события распознавания ----------

  // Лимит событий (firestore.rules, evCounterOk): не больше 30 за 10 минут с устройства.
  // Счётчик лежит в devices/{uid}; каждое событие идёт одним батчем с его шагом.
  // Окно ведём по своим часам с запасом в минуту: новое окно правила разрешают
  // только когда старому больше 10 минут по часам сервера.
  static const int eventLimit = 30;
  static const Duration _eventWindow = Duration(minutes: 11);
  static Future<void>? _quotaLoad;
  static DateTime? _quotaWindowStart;
  static int _quotaCount = 0;

  static Future<void> _loadQuota() async {
    try {
      final m = (await _db.collection('devices').doc(uid).get()).data();
      final ws = m?['evWindowStart'];
      // Время окна с сервера переводим на свои часы приблизительно: если окна нет
      // или оно старое, начнём новое.
      _quotaWindowStart = ws is Timestamp ? ws.toDate() : null;
      _quotaCount = (m?['evCount'] as num?)?.toInt() ?? 0;
    } catch (_) {
      _quotaWindowStart = null;
      _quotaCount = 0;
    }
  }

  /// После отказа сервера или удаления данных: перечитать счётчик при следующем событии.
  static void resetEventQuota() => _quotaLoad = null;

  /// Событие распознавания: только тип, уверенность и время, без звука.
  /// Тестовое событие (isTest) всегда помечается типом 'test' (проверяют правила).
  static Future<void> createEvent({
    required String parentUid,
    required String type,
    required String label,
    required double confidence,
    required String modelVersion,
    bool isTest = false,
    Map<String, dynamic>? extra,
  }) async {
    await (_quotaLoad ??= _loadQuota());
    // Дальше без await до batch.commit: два события подряд не должны оба начать новое окно.
    final now = DateTime.now();
    final ws = _quotaWindowStart;
    final newWindow = ws == null || now.isAfter(ws.add(_eventWindow));
    if (!newWindow && _quotaCount >= eventLimit) {
      throw AppError('Лимит: не больше $eventLimit событий за 10 минут. '
          'Событие не отправлено.');
    }
    final ref = _db.collection('events').doc();
    final Map<String, dynamic> step;
    if (newWindow) {
      _quotaWindowStart = now;
      _quotaCount = 1;
      step = {'evWindowStart': FieldValue.serverTimestamp(), 'evCount': 1, 'evLast': ref.id};
    } else {
      _quotaCount++;
      step = {'evCount': FieldValue.increment(1), 'evLast': ref.id};
    }
    final batch = _db.batch();
    batch.set(ref, {
      'parentUid': parentUid,
      'childUid': uid,
      'type': type,
      'label': label,
      'confidence': confidence,
      'createdAt': FieldValue.serverTimestamp(),
      'modelVersion': modelVersion,
      'isTest': isTest,
      'seen': false,
      'expireAt': Timestamp.fromDate(now.add(const Duration(days: 30))),
      ...?extra,
    });
    batch.set(_db.collection('devices').doc(uid), step, SetOptions(merge: true));
    try {
      await batch.commit();
    } on FirebaseException {
      resetEventQuota();
      rethrow;
    }
  }

  /// Сигнал, который ребёнок отправил сам кнопкой: 'checkin' («Всё хорошо») или 'help'
  /// («Нужна помощь»). Это не распознавание: modelVersion 'manual', уверенность 1
  /// (так требуют правила Firestore). Идёт через тот же лимит событий.
  /// [loc] — где телефон, только для 'help'. Возвращает true, если место ушло вместе с сигналом.
  static Future<bool> sendSignal(String type, {HelpLocation? loc}) async {
    assert(type == 'checkin' || type == 'help');
    assert(loc == null || type == 'help');
    final link = await getChildLink();
    if (link == null) throw AppError('Телефон не привязан к родителю');
    Future<void> send(Map<String, dynamic>? extra) => createEvent(
          parentUid: link.parentUid,
          type: type,
          label: '',
          confidence: 1,
          modelVersion: 'manual',
          extra: extra,
        );
    if (loc == null) {
      await send(null);
      return false;
    }
    try {
      await send({
        'lat': loc.lat,
        'lng': loc.lng,
        'locAcc': loc.accuracy.clamp(0, 100000).toDouble(),
        'locAt': Timestamp.fromDate(loc.at),
      });
      return true;
    } on FirebaseException catch (e) {
      // Сервер не принял место (например, правила ещё старые или часы телефона сбиты):
      // сигнал о помощи важнее, отправляем его без места.
      if (e.code != 'permission-denied') rethrow;
      await send(null);
      return false;
    }
  }

  /// События за последние [days] дней (для отчёта «Как прошла неделя»).
  static Future<List<EventRecord>> parentEventsSince(int days) async {
    final from = DateTime.now().subtract(Duration(days: days));
    final s = await _db
        .collection('events')
        .where('parentUid', isEqualTo: uid)
        .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(from))
        .orderBy('createdAt', descending: true)
        .limit(1000)
        .get();
    return s.docs.map(EventRecord.fromDoc).toList();
  }

  static Stream<List<EventRecord>> parentEvents() => _db
      .collection('events')
      .where('parentUid', isEqualTo: uid)
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map((s) => s.docs.map(EventRecord.fromDoc).toList());

  /// Число непросмотренных событий (для значка).
  static Stream<int> unseenEventCount() => _db
      .collection('events')
      .where('parentUid', isEqualTo: uid)
      .where('seen', isEqualTo: false)
      .limit(50)
      .snapshots()
      .map((s) => s.docs.length);

  static Future<void> markSeen(Iterable<String> ids) async {
    final list = ids.toList();
    for (var i = 0; i < list.length; i += 400) {
      final batch = _db.batch();
      for (final id in list.skip(i).take(400)) {
        batch.update(_db.collection('events').doc(id), {'seen': true});
      }
      await batch.commit();
    }
  }

  // ---------- зарядка KidMove ----------

  static const workoutExercises = ['raise', 'up', 'curl', 'squat', 'knee', 'bend', 'balance'];

  /// Сохраняет итог тренировки KidMove для родителя. Только числа из события «finish» игры.
  /// Идёт одним батчем с отметкой devices/{uid}.wkLast/wkAt: правила пускают
  /// не больше одной тренировки в 20 секунд (защита от засорения).
  static Future<void> saveWorkout(Map<String, dynamic> d) async {
    final link = await getChildLink();
    if (link == null) throw AppError('Телефон не привязан к родителю');
    final exercise = d['exercise'];
    if (exercise is! String || !workoutExercises.contains(exercise)) {
      throw AppError('Неизвестное упражнение');
    }
    final mode = d['mode'] is String && ['right', 'left', 'both'].contains(d['mode']) ? d['mode'] as String : 'right';
    int n(String k, int max) => ((d[k] is num) ? (d[k] as num).round() : 0).clamp(0, max);
    final amp = (d['maxAmplitude'] is num) ? (d['maxAmplitude'] as num).toDouble().clamp(0.0, 360.0) : 0.0;
    final ref = _db.collection('workouts').doc();
    final batch = _db.batch();
    batch.set(ref, {
      'parentUid': link.parentUid,
      'childUid': uid,
      'exercise': exercise,
      'mode': mode,
      'score': n('score', 100000),
      'hits': n('hits', 200),
      'stars': n('stars', 3).clamp(1, 3),
      'seconds': n('seconds', 7200),
      'maxAmplitude': (amp * 10).round() / 10,
      'unit': d['unit'] == 's' ? 's' : 'deg',
      'record': d['record'] == true,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(_db.collection('devices').doc(uid), {
      'wkLast': ref.id,
      'wkAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await batch.commit();
  }

  /// Последние тренировки детей этого родителя. Нужен составной индекс (firestore.indexes.json).
  static Stream<List<WorkoutRecord>> parentWorkouts() => _db
      .collection('workouts')
      .where('parentUid', isEqualTo: uid)
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map((s) => s.docs.map(WorkoutRecord.fromDoc).toList());

  // ---------- удаление данных ----------

  static Future<void> _deleteDocs(List<DocumentReference> refs) async {
    for (var i = 0; i < refs.length; i += 400) {
      final batch = _db.batch();
      for (final r in refs.skip(i).take(400)) {
        batch.delete(r);
      }
      await batch.commit();
    }
  }

  /// Удаляет данные текущего пользователя (до удаления самого аккаунта).
  static Future<void> deleteMyData() async {
    final user = FirebaseAuth.instance.currentUser!;
    final myUid = user.uid;
    if (user.isAnonymous) {
      final ev = await _db.collection('events').where('childUid', isEqualTo: myUid).get();
      await _deleteDocs(ev.docs.map((d) => d.reference).toList());
      final wk = await _db.collection('workouts').where('childUid', isEqualTo: myUid).get();
      await _deleteDocs(wk.docs.map((d) => d.reference).toList());
      await _deleteDocs([
        _db.collection('devices').doc(myUid),
        _db.collection('links').doc(myUid),
      ]);
      resetEventQuota();
      return;
    }
    final sessions =
        await _db.collection('sessions').where('parentUid', isEqualTo: myUid).get();
    for (final s in sessions.docs) {
      for (final sub in ['childCandidates', 'parentCandidates']) {
        final c = await s.reference.collection(sub).get();
        await _deleteDocs(c.docs.map((d) => d.reference).toList());
      }
    }
    await _deleteDocs(sessions.docs.map((d) => d.reference).toList());

    final events = await _db.collection('events').where('parentUid', isEqualTo: myUid).get();
    await _deleteDocs(events.docs.map((d) => d.reference).toList());

    final workouts = await _db.collection('workouts').where('parentUid', isEqualTo: myUid).get();
    await _deleteDocs(workouts.docs.map((d) => d.reference).toList());

    final pairings =
        await _db.collection('pairings').where('parentUid', isEqualTo: myUid).get();
    await _deleteDocs(pairings.docs.map((d) => d.reference).toList());

    // Сначала devices (правило смотрит на связь), потом сами связи.
    final links = await _db.collection('links').where('parentUid', isEqualTo: myUid).get();
    await _deleteDocs(links.docs.map((d) => _db.collection('devices').doc(d.id)).toList());
    await _deleteDocs(links.docs.map((d) => d.reference).toList());
  }
}
