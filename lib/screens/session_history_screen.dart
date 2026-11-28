import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/ui.dart';
import '../services/repo.dart';

/// Экран «История подключений». Хранятся только время и статус, звука нет.
class SessionHistoryScreen extends StatefulWidget {
  const SessionHistoryScreen({super.key});

  @override
  State<SessionHistoryScreen> createState() => _SessionHistoryScreenState();
}

class _SessionHistoryScreenState extends State<SessionHistoryScreen> {
  late final Stream<List<SessionRecord>> _s = Repo.parentSessions();

  String _outcome(SessionRecord r) {
    switch (r.status) {
      case 'declined':
        return 'Отклонён';
      case 'ended':
        if (r.endReason == 'timeout') return 'Без ответа';
        // Ребёнок не принял запрос, а родитель его отменил.
        if (r.acceptedAt == null) return 'Запрос отменён до ответа';
        final t = reasonText(r.endReason);
        return t.isEmpty ? 'Завершён' : t;
      case 'requested':
        return 'Без ответа';
      default:
        return 'Не завершён корректно';
    }
  }

  (IconData, Tone) _look(SessionRecord r) {
    if (r.status == 'declined') return (Icons.block_rounded, Tone.warn);
    if (r.status == 'requested' || r.endReason == 'timeout') return (Icons.hourglass_disabled_rounded, Tone.muted);
    if (r.status == 'ended') {
      if (r.endReason == 'error' || (r.endReason ?? '').startsWith('connection') || (r.endReason ?? '').startsWith('mic')) {
        return (Icons.sync_problem_rounded, Tone.danger);
      }
      if (r.acceptedAt == null) return (Icons.phone_disabled_rounded, Tone.muted);
      return (Icons.hearing_rounded, Tone.ok);
    }
    return (Icons.help_outline_rounded, Tone.muted);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    return Scaffold(
      appBar: AppBar(title: const Text('История подключений')),
      body: StreamBuilder<List<SessionRecord>>(
        stream: _s,
        builder: (context, snap) {
          if (snap.hasError) return Padding(padding: const EdgeInsets.all(24), child: ErrorText('Ошибка: ${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final list = snap.data!;
          if (list.isEmpty) {
            return const EmptyState(
              icon: Icons.history_rounded,
              tone: Tone.muted,
              title: 'Пока пусто',
              text: 'Здесь появятся запросы на живой звук: когда, кому и чем закончились. Звук не хранится.',
            );
          }
          final children = <Widget>[];
          String? day;
          for (final r in list) {
            final d = dayLabel(r.createdAt);
            if (d != day) {
              children.add(GroupLabel(d));
              day = d;
            }
            // Длительность считаем от принятия: ожидание ответа сеансом не было.
            final dur = (r.acceptedAt != null && r.endedAt != null)
                ? fmtDuration(r.endedAt!.difference(r.acceptedAt!).inSeconds)
                : null;
            final (icon, tone) = _look(r);
            children.add(Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(children: [
                    ToneIcon(icon, tone: tone, size: 46),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(r.childName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                        Text(_outcome(r), style: TextStyle(fontSize: 14, color: p.muted)),
                      ]),
                    ),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(r.createdAt != null ? fmtTime(r.createdAt!) : '…', style: TextStyle(fontSize: 14, color: p.muted)),
                      if (dur != null) Text(dur, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    ]),
                  ]),
                ),
              ),
            ));
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            children: [
              Text('Хранятся только время и результат запроса. Звук не записывается.',
                  style: TextStyle(fontSize: 14, color: p.muted)),
              ...children,
            ],
          );
        },
      ),
    );
  }
}
