import 'package:flutter/material.dart';

import '../core/event_types.dart';
import '../core/ui.dart';
import '../services/repo.dart';

/// События, которые телефон ребёнка распознал на устройстве.
class EventsScreen extends StatefulWidget {
  const EventsScreen({super.key});

  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  late final Stream<List<EventRecord>> _s = Repo.parentEvents();
  bool _hideTests = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('События'),
        actions: [
          StreamBuilder<List<EventRecord>>(
            stream: _s,
            builder: (context, snap) {
              final unseen = (snap.data ?? []).where((e) => !e.seen).map((e) => e.id).toList();
              return IconButton(
                tooltip: 'Отметить всё просмотренным',
                icon: const Icon(Icons.done_all),
                onPressed: unseen.isEmpty ? null : () => Repo.markSeen(unseen),
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<List<EventRecord>>(
        stream: _s,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Ошибка: ${snap.error}\n\nЕсли в тексте есть «index», создайте составной '
                  'индекс Firestore (firebase deploy --only firestore:indexes).',
                ),
              ),
            );
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final all = snap.data!;
          final list = _hideTests ? all.where((e) => !e.isTest).toList() : all;
          return Column(
            children: [
              SwitchListTile(
                value: _hideTests,
                onChanged: (v) => setState(() => _hideTests = v),
                title: const Text('Скрыть тестовые события'),
              ),
              Expanded(
                child: list.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'Событий пока нет. Это не гарантия безопасности: мониторинг '
                            'может быть выключен, а модель может ошибиться.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 16),
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: list.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, i) => _tile(list[i]),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _tile(EventRecord e) {
    final k = kindOf(e.type);
    return ListTile(
      leading: Icon(k.icon, color: k.color, size: 32),
      title: Text(
        k.title,
        style: TextStyle(fontSize: 18, fontWeight: e.seen ? FontWeight.w400 : FontWeight.w700),
      ),
      subtitle: Text(
        '${e.createdAt != null ? fmtDateTime(e.createdAt!) : '…'}'
        '${e.isTest ? '' : ' · уверенность ${(e.confidence * 100).toStringAsFixed(0)}%'}'
        '${e.label.isNotEmpty && !e.isTest ? '\nКласс модели: ${e.label}' : ''}',
      ),
      isThreeLine: e.label.isNotEmpty && !e.isTest,
      trailing: e.seen ? null : const Icon(Icons.circle, size: 12, color: Colors.blue),
      onTap: e.seen ? null : () => Repo.markSeen([e.id]),
    );
  }
}
