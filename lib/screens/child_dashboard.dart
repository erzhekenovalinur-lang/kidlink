import 'dart:async';

import 'package:flutter/material.dart';

import '../core/ui.dart';
import '../services/child_controller.dart';
import '../services/repo.dart';
import '../services/sound_monitor.dart';
import 'child_pair_screen.dart';
import 'permissions_screen.dart';
import 'settings_screen.dart';

class ChildDashboard extends StatefulWidget {
  const ChildDashboard({super.key});

  @override
  State<ChildDashboard> createState() => _ChildDashboardState();
}

class _ChildDashboardState extends State<ChildDashboard> {
  final c = ChildController.instance;
  final m = MonitorController.instance;
  late final Stream<Link?> _link = Repo.childLink();
  StreamSubscription<Link?>? _linkSub;

  @override
  void initState() {
    super.initState();
    m.syncState();
    // Родитель отвязал устройство: выключаем оба режима.
    _linkSub = _link.listen((l) {
      if (l == null) {
        if (c.ready) c.stopReady();
        if (m.running) m.stop();
      }
    });
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    super.dispose();
  }

  void _push(Widget w) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Link?>(
      stream: _link,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snap.data == null) return const ChildPairScreen();
        return Scaffold(
          appBar: AppBar(
            title: const Text('Телефон ребёнка'),
            actions: [
              IconButton(
                tooltip: 'Настройки',
                icon: const Icon(Icons.settings),
                onPressed: () => _push(const SettingsScreen()),
              ),
            ],
          ),
          body: ListenableBuilder(
            listenable: Listenable.merge([c, m]),
            builder: (context, _) => _body(context),
          ),
        );
      },
    );
  }

  Widget _onlineRow() => ValueListenableBuilder<bool>(
        valueListenable: c.online,
        builder: (context, online, _) => Row(
          children: [
            Icon(online ? Icons.wifi : Icons.wifi_off,
                color: online ? Colors.green : Colors.red),
            const SizedBox(width: 8),
            Text(online ? 'Интернет: есть' : 'Интернет: нет связи',
                style: const TextStyle(fontSize: 16)),
          ],
        ),
      );

  // ---------- мониторинг звуков ----------

  Widget _monitorSection(BuildContext context) {
    final err = Theme.of(context).colorScheme.error;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Мониторинг звуков',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            const Text(
              'Телефон слушает окружающие звуки и сам определяет опасные '
              '(крик, плач, разбитое стекло, сирена). Анализ идёт на этом телефоне. '
              'Запись не ведётся, звук никуда не отправляется. Родителю уходит только '
              'название события и время.',
              style: TextStyle(fontSize: 15),
            ),
            const SizedBox(height: 16),
            if (m.running)
              const StatusBanner(
                icon: Icons.mic,
                title: 'Микрофон ВКЛЮЧЁН',
                subtitle: 'Звуки анализируются на телефоне. Выключить можно в любой момент.',
                color: Colors.red,
              )
            else
              const StatusBanner(
                icon: Icons.mic_off,
                title: 'Мониторинг выключен',
                subtitle: 'Микрофон не используется.',
                color: Colors.blueGrey,
              ),
            const SizedBox(height: 16),
            if (m.running)
              BigButton(
                label: 'Выключить мониторинг',
                icon: Icons.stop,
                danger: true,
                onPressed: m.stop,
              )
            else
              BigButton(
                label: 'Включить мониторинг',
                icon: Icons.mic,
                onPressed: _enableMonitor,
              ),
            if (m.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(m.error!, style: TextStyle(color: err, fontSize: 16)),
              ),
            if (m.sendError != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(m.sendError!, style: TextStyle(color: err, fontSize: 14)),
              ),
            if (m.running) ...[
              const SizedBox(height: 12),
              Text(
                m.lastEventLabel == null
                    ? 'Событий пока не было.'
                    : 'Последнее событие: ${m.lastEventLabel} (${fmtDateTime(m.lastEventTime!)}). '
                        'Отправлено родителю: ${m.sentCount}.',
                style: const TextStyle(fontSize: 14),
              ),
            ],
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: m.sendTestEvent,
              icon: const Icon(Icons.science),
              label: const Text('Отправить ТЕСТОВОЕ событие'),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Тестовое событие проверяет только доставку до родителя. '
                'У родителя оно подписано «ТЕСТ» и не является распознаванием.',
                style: TextStyle(fontSize: 12),
              ),
            ),
            const SizedBox(height: 8),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Что слышит модель (для проверки)'),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    m.running
                        ? (m.top.isEmpty
                            ? 'Ждём первые результаты…'
                            : m.top
                                .map((t) => '${t.label}: ${(t.score * 100).toStringAsFixed(0)}%')
                                .join('\n'))
                        : 'Включите мониторинг, чтобы увидеть.',
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
                if (m.modelInfo != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Модель: ${m.modelInfo}', style: const TextStyle(fontSize: 12)),
                    ),
                  ),
                if (m.unmatched.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Не найдены в списке классов (не отслеживаются): ${m.unmatched.join(', ')}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _enableMonitor() async {
    await m.start();
    if (m.error != null &&
        (m.error!.contains('разрешение') || m.error!.contains('Разрешени')) &&
        mounted) {
      _push(const PermissionsScreen());
    }
  }

  // ---------- живое прослушивание ----------

  Widget _liveSection(BuildContext context) {
    final StatusBanner mic;
    if (c.busy) {
      mic = const StatusBanner(
        icon: Icons.mic,
        title: 'Микрофон ВКЛЮЧЁН',
        subtitle: 'Родитель слушает. Можно завершить в любой момент.',
        color: Colors.red,
      );
    } else if (c.ready) {
      mic = const StatusBanner(
        icon: Icons.mic_off,
        title: 'Микрофон выключен',
        subtitle: 'Готов принять запрос от родителя.',
        color: Colors.green,
      );
    } else {
      mic = const StatusBanner(
        icon: Icons.mic_off,
        title: 'Выключено',
        subtitle: 'Родитель не сможет отправить запрос.',
        color: Colors.blueGrey,
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Живое прослушивание по запросу',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            const Text(
              'Родитель может попросить послушать звук. Микрофон включится '
              'только после того, как вы нажмёте «Принять».',
              style: TextStyle(fontSize: 15),
            ),
            const SizedBox(height: 16),
            mic,
            const SizedBox(height: 16),
            if (c.pendingSessionId != null) ...[
              Card(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Родитель просит подключиться к звуку',
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      const Text('Если принять, микрофон включится, пока сеанс идёт.'),
                      const SizedBox(height: 16),
                      BigButton(label: 'Принять', icon: Icons.check, onPressed: c.accept),
                      const SizedBox(height: 12),
                      BigButton(
                          label: 'Отклонить',
                          icon: Icons.close,
                          outlined: true,
                          onPressed: c.decline),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (c.busy)
              BigButton(
                label: 'Завершить сеанс',
                icon: Icons.stop,
                danger: true,
                onPressed: () => c.endSession('child_stopped'),
              )
            else if (!c.ready)
              BigButton(
                  label: 'Включить готовность',
                  icon: Icons.power_settings_new,
                  onPressed: _enableLive)
            else
              BigButton(
                  label: 'Выключить готовность',
                  outlined: true,
                  onPressed: c.stopReady),
            if (c.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(c.error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 16)),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _enableLive() async {
    await c.startReady();
    if (c.error != null && c.error!.contains('разрешение') && mounted) {
      _push(const PermissionsScreen());
    }
  }

  Widget _body(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _onlineRow(),
        const SizedBox(height: 16),
        _monitorSection(context),
        const SizedBox(height: 20),
        _liveSection(context),
        const SizedBox(height: 20),
        BigButton(
          label: 'Разрешения',
          icon: Icons.security,
          outlined: true,
          onPressed: () => _push(const PermissionsScreen()),
        ),
        const SizedBox(height: 16),
        const Text(
          'Пока включён любой режим, в шторке висит уведомление. '
          'KidLink помогает заметить опасный звук, но не заменяет присмотр за ребёнком '
          'и может ошибаться.',
          style: TextStyle(fontSize: 14),
        ),
      ],
    );
  }
}
