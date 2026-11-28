import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../core/event_tile.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import '../services/repo.dart';
import 'audio_monitor_screen.dart';
import 'device_connection_screen.dart';
import 'events_screen.dart';
import 'session_history_screen.dart';
import 'settings_screen.dart';

String _greeting() {
  final h = DateTime.now().hour;
  return h < 5 ? 'Доброй ночи' : h < 12 ? 'Доброе утро' : h < 18 ? 'Добрый день' : 'Добрый вечер';
}

class ParentDashboard extends StatefulWidget {
  const ParentDashboard({super.key});

  @override
  State<ParentDashboard> createState() => _ParentDashboardState();
}

class _ParentDashboardState extends State<ParentDashboard> {
  late final Stream<List<Link>> _links = Repo.parentLinks();
  late final Stream<List<EventRecord>> _events = Repo.parentEvents();

  void _push(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    return Scaffold(
      appBar: AppBar(
        title: const Text('KidLink'),
        actions: [
          StreamBuilder<int>(
            stream: Repo.unseenEventCount(),
            builder: (context, snap) {
              final n = snap.data ?? 0;
              return IconButton(
                tooltip: 'События',
                icon: Badge(
                  isLabelVisible: n > 0,
                  backgroundColor: p.accent,
                  label: Text(n >= 50 ? '50+' : '$n'),
                  child: const Icon(Icons.notifications_rounded),
                ),
                onPressed: () => _push(const EventsScreen()),
              );
            },
          ),
          IconButton(
            tooltip: 'История подключений',
            icon: const Icon(Icons.history_rounded),
            onPressed: () => _push(const SessionHistoryScreen()),
          ),
          IconButton(
            tooltip: 'Настройки',
            icon: const Icon(Icons.settings_rounded),
            onPressed: () => _push(const SettingsScreen()),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: StreamBuilder<List<Link>>(
        stream: _links,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Padding(padding: const EdgeInsets.all(24), child: ErrorText('Ошибка: ${snap.error}')));
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final links = snap.data!;
          final names = {for (final l in links) l.childUid: l.childName};
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              Text('${_greeting()}!', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('Здесь видно, включён ли мониторинг и что услышала нейросеть.',
                  style: TextStyle(fontSize: 15, color: p.muted)),
              const SizedBox(height: 18),
              if (links.isEmpty)
                Card(
                  child: EmptyState(
                    icon: Icons.phone_android_rounded,
                    tone: Tone.brand,
                    title: 'Привяжите телефон ребёнка',
                    text: 'Это займёт пару минут. Вы получите одноразовый код и введёте его '
                        'в приложении KidLink на телефоне ребёнка.',
                    action: FilledButton.icon(
                      onPressed: () => _push(const DeviceConnectionScreen()),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Добавить ребёнка'),
                    ),
                  ),
                ),
              for (final l in links) _ChildCard(link: l),
              if (links.isNotEmpty)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                  onPressed: () => _push(const DeviceConnectionScreen()),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Добавить ребёнка'),
                ),
              StreamBuilder<List<EventRecord>>(
                stream: _events,
                builder: (context, es) {
                  final list = es.data ?? const <EventRecord>[];
                  if (list.isEmpty) return const SizedBox.shrink();
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      const Expanded(child: GroupLabel('Последние события')),
                      TextButton(onPressed: () => _push(const EventsScreen()), child: const Text('Все')),
                    ]),
                    for (final e in list.take(3))
                      EventTile(e: e, childName: links.length > 1 ? names[e.childUid] : null),
                  ]);
                },
              ),
              const SizedBox(height: 16),
              const InfoNote(
                text: 'Ребёнок получит запрос и сам решит, принять его или отклонить. '
                    'Во время сеанса на его телефоне виден индикатор микрофона. '
                    'KidLink помогает, но не заменяет присмотр и может ошибаться.',
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ChildCard extends StatefulWidget {
  const _ChildCard({required this.link});
  final Link link;

  @override
  State<_ChildCard> createState() => _ChildCardState();
}

class _ChildCardState extends State<_ChildCard> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _dev = Repo.deviceStream(widget.link.childUid);

  Future<void> _unlink() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Отвязать устройство?'),
        content: Text('«${widget.link.childName}» больше не будет доступен для запросов. '
            'События этого телефона тоже будут удалены.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Отмена')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: context.kid.danger),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Отвязать'),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await Repo.unlink(widget.link.childUid);
      } catch (e) {
        if (mounted) toast(context, 'Ошибка: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    final name = widget.link.childName;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 8, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: p.accentSoft, borderRadius: BorderRadius.circular(17)),
                  child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: p.accent)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
                    Text('Телефон ребёнка', style: TextStyle(fontSize: 13, color: p.muted)),
                  ]),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Ещё',
                  onSelected: (_) => _unlink(),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'unlink', child: Text('Отвязать устройство')),
                  ],
                ),
              ]),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                  stream: _dev,
                  builder: (context, snap) {
                    final m = snap.data?.data();
                    final ts = m?['lastSeen'];
                    final seen = ts is Timestamp ? ts.toDate() : null;
                    // Телефон отмечается раз в минуту; запас на задержки сети.
                    final fresh = seen != null && DateTime.now().difference(seen).inSeconds < 150;
                    final isReady = m?['ready'] == true && fresh;
                    final inSession = m?['inSession'] == true && fresh;
                    final monitoring = m?['monitoring'] == true && fresh;
                    final (text, tone, live) = inSession
                        ? ('Сейчас идёт сеанс', Tone.warn, true)
                        : monitoring
                            ? ('Мониторинг звуков включён', Tone.ok, true)
                            : isReady
                                ? ('Телефон готов к сеансу', Tone.brand, false)
                                : ('Ничего не включено', Tone.muted, false);
                    final hint = seen != null
                        ? 'Был на связи ${fmtDateTime(seen)}'
                        : 'Нет данных об устройстве';
                    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      StatusPill(text: text, tone: tone, live: live),
                      const SizedBox(height: 8),
                      Text(hint, style: TextStyle(fontSize: 13, color: p.muted)),
                    ]);
                  },
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: BigButton(
                  label: 'Слушать',
                  icon: Icons.hearing_rounded,
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => AudioMonitorScreen(link: widget.link)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
