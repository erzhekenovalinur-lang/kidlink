import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../core/ui.dart';
import '../services/repo.dart';
import 'audio_monitor_screen.dart';
import 'device_connection_screen.dart';
import 'events_screen.dart';
import 'session_history_screen.dart';
import 'settings_screen.dart';

class ParentDashboard extends StatefulWidget {
  const ParentDashboard({super.key});

  @override
  State<ParentDashboard> createState() => _ParentDashboardState();
}

class _ParentDashboardState extends State<ParentDashboard> {
  late final Stream<List<Link>> _links = Repo.parentLinks();

  void _push(Widget w) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Родитель'),
        actions: [
          StreamBuilder<int>(
            stream: Repo.unseenEventCount(),
            builder: (context, snap) {
              final n = snap.data ?? 0;
              return IconButton(
                tooltip: 'События',
                icon: Badge(
                  isLabelVisible: n > 0,
                  label: Text(n >= 50 ? '50+' : '$n'),
                  child: const Icon(Icons.notifications),
                ),
                onPressed: () => _push(const EventsScreen()),
              );
            },
          ),
          IconButton(
            tooltip: 'История подключений',
            icon: const Icon(Icons.history),
            onPressed: () => _push(const SessionHistoryScreen()),
          ),
          IconButton(
            tooltip: 'Настройки',
            icon: const Icon(Icons.settings),
            onPressed: () => _push(const SettingsScreen()),
          ),
        ],
      ),
      body: StreamBuilder<List<Link>>(
        stream: _links,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Ошибка: ${snap.error}'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final links = snap.data!;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (links.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'Пока нет подключённых детей. Нажмите «Добавить ребёнка» и введите код на телефоне ребёнка.',
                    style: TextStyle(fontSize: 18),
                  ),
                ),
              for (final l in links) _ChildCard(link: l),
              const SizedBox(height: 12),
              BigButton(
                label: 'Добавить ребёнка',
                icon: Icons.add,
                onPressed: () => _push(const DeviceConnectionScreen()),
              ),
              const SizedBox(height: 20),
              const Text(
                'Ребёнок получит запрос и сам решит, принять его или отклонить. '
                'Во время сеанса на его телефоне виден индикатор микрофона.',
                style: TextStyle(fontSize: 15),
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
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _dev =
      Repo.deviceStream(widget.link.childUid);

  Future<void> _unlink() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Отвязать устройство?'),
        content: Text('«${widget.link.childName}» больше не будет доступен для запросов. '
            'События этого телефона тоже будут удалены.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Отвязать')),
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
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.child_care, size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(widget.link.childName,
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                ),
                PopupMenuButton<String>(
                  onSelected: (_) => _unlink(),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'unlink', child: Text('Отвязать устройство')),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: _dev,
              builder: (context, snap) {
                final m = snap.data?.data();
                final ts = m?['lastSeen'];
                final seen = ts is Timestamp ? ts.toDate() : null;
                // Телефон отмечается раз в минуту; запас на задержки сети.
                final fresh = seen != null &&
                    DateTime.now().difference(seen).inSeconds < 150;
                final isReady = m?['ready'] == true && fresh;
                final inSession = m?['inSession'] == true && fresh;
                final monitoring = m?['monitoring'] == true && fresh;
                final text = inSession
                    ? 'Сейчас идёт сеанс'
                    : monitoring
                        ? 'Мониторинг звуков включён'
                        : isReady
                            ? 'Телефон готов к сеансу'
                            : seen != null
                                ? 'Ничего не включено (был на связи ${fmtDateTime(seen)})'
                                : 'Нет данных об устройстве';
                return Row(
                  children: [
                    Icon(Icons.circle,
                        size: 14, color: isReady || inSession || monitoring ? Colors.green : Colors.grey),
                    const SizedBox(width: 8),
                    Expanded(child: Text(text, style: const TextStyle(fontSize: 16))),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            BigButton(
              label: 'Слушать',
              icon: Icons.hearing,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => AudioMonitorScreen(link: widget.link)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
