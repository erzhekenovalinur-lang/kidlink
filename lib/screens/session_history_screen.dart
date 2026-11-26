import 'package:flutter/material.dart';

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
        final t = reasonText(r.endReason);
        return t.isEmpty ? 'Завершён' : t;
      case 'requested':
        return 'Без ответа';
      default:
        return 'Не завершён корректно';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('История подключений')),
      body: StreamBuilder<List<SessionRecord>>(
        stream: _s,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('Ошибка: ${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final list = snap.data!;
          if (list.isEmpty) {
            return const Center(child: Text('Пока пусто', style: TextStyle(fontSize: 18)));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            separatorBuilder: (_, __) => const Divider(),
            itemBuilder: (context, i) {
              final r = list[i];
              final dur = (r.createdAt != null && r.endedAt != null)
                  ? fmtDuration(r.endedAt!.difference(r.createdAt!).inSeconds)
                  : null;
              return ListTile(
                title: Text(r.childName, style: const TextStyle(fontSize: 18)),
                subtitle: Text(
                    '${r.createdAt != null ? fmtDateTime(r.createdAt!) : '…'} · ${_outcome(r)}'),
                trailing: dur == null ? null : Text(dur),
              );
            },
          );
        },
      ),
    );
  }
}
