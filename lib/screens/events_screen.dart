import 'package:flutter/material.dart';

import '../core/event_tile.dart';
import '../core/event_types.dart';
import '../core/theme.dart';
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
  late final Stream<List<Link>> _links = Repo.parentLinks();
  bool _hideTests = false;
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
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
                icon: const Icon(Icons.done_all_rounded),
                onPressed: unseen.isEmpty ? null : () => Repo.markSeen(unseen),
              );
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: StreamBuilder<List<Link>>(
        stream: _links,
        builder: (context, ls) {
          final links = ls.data ?? const <Link>[];
          final names = {for (final l in links) l.childUid: l.childName};
          return StreamBuilder<List<EventRecord>>(
            stream: _s,
            builder: (context, snap) {
              if (snap.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(24),
                  child: ErrorText('Ошибка: ${snap.error}\n\nЕсли в тексте есть «index», создайте составной '
                      'индекс Firestore (firebase deploy --only firestore:indexes).'),
                );
              }
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final all = snap.data!;
              final present = {for (final e in all) if (!e.isTest) e.type};
              final list = all
                  .where((e) => !(_hideTests && e.isTest) && (_filter == 'all' || e.type == _filter))
                  .toList();

              final children = <Widget>[];
              String? day;
              for (final e in list) {
                final d = dayLabel(e.createdAt);
                if (d != day) {
                  children.add(GroupLabel(d));
                  day = d;
                }
                children.add(EventTile(e: e, childName: links.length > 1 ? names[e.childUid] : null));
              }

              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                children: [
                  Text('Что услышала нейросеть и какие сигналы отправил ребёнок. Звука здесь нет: только тип и время.',
                      style: TextStyle(fontSize: 14, color: p.muted)),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      _chip('Все', 'all', null),
                      for (final t in eventKinds.values.where((k) => present.contains(k.id)))
                        _chip(t.title, t.id, t.icon),
                    ]),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _hideTests,
                    onChanged: (v) => setState(() => _hideTests = v),
                    title: const Text('Скрыть тестовые события', style: TextStyle(fontSize: 15)),
                  ),
                  if (list.isEmpty)
                    const EmptyState(
                      icon: Icons.verified_user_rounded,
                      title: 'Событий нет',
                      text: 'Событий пока нет. Это не гарантия безопасности: мониторинг '
                          'может быть выключен, а модель может ошибиться.',
                    )
                  else
                    ...children,
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _chip(String label, String id, IconData? icon) {
    final p = context.kid;
    final sel = _filter == id;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        selected: sel,
        showCheckmark: false,
        avatar: icon == null ? null : Icon(icon, size: 18, color: sel ? p.bg : p.fg),
        label: Text(label),
        labelStyle: TextStyle(fontWeight: FontWeight.w700, color: sel ? p.bg : p.fg),
        selectedColor: p.fg,
        backgroundColor: p.surface,
        side: BorderSide(color: sel ? p.fg : p.line),
        shape: const StadiumBorder(),
        onSelected: (_) => setState(() => _filter = id),
      ),
    );
  }
}
