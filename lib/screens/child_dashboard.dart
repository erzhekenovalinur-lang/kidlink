import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/ui.dart';
import '../services/child_controller.dart';
import '../services/repo.dart';
import '../services/sound_monitor.dart';
import 'child_pair_screen.dart';
import 'child_signals.dart';
import 'kidmove_screen.dart';
import 'monitor_widgets.dart';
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
    m.loadConfig();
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

  void _push(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));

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
                icon: const Icon(Icons.settings_rounded),
                onPressed: () => _push(const SettingsScreen()),
              ),
              const SizedBox(width: 4),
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
        builder: (context, online, _) => Align(
          alignment: Alignment.centerLeft,
          child: StatusPill(
            text: online ? 'Интернет: есть' : 'Интернет: нет связи',
            tone: online ? Tone.ok : Tone.danger,
          ),
        ),
      );

  Widget _error(BuildContext context, String text, {double size = 15}) {
    final p = context.kid;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.error_outline_rounded, color: p.danger, size: 20),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: TextStyle(color: p.danger, fontSize: size, fontWeight: FontWeight.w600))),
      ]),
    );
  }

  // ---------- мониторинг звуков ----------

  Widget _monitorSection(BuildContext context) {
    final p = context.kid;
    return SectionCard(
      title: 'Мониторинг звуков',
      subtitle: 'Нейросеть на этом телефоне',
      icon: Icons.graphic_eq_rounded,
      tone: m.running ? Tone.danger : Tone.brand,
      children: [
        Text(
          'Телефон слушает окружающие звуки и сам определяет опасные '
          '(крик, плач, разбитое стекло, сирена). Анализ идёт на этом телефоне. '
          'Запись не ведётся, звук никуда не отправляется. Родителю уходит только '
          'название события и время.',
          style: TextStyle(fontSize: 15, height: 1.45, color: p.muted),
        ),
        const SizedBox(height: 16),
        if (m.running)
          const StatusBanner(
            icon: Icons.mic_rounded,
            title: 'Микрофон ВКЛЮЧЁН',
            subtitle: 'Звуки анализируются на телефоне. Выключить можно в любой момент.',
            color: Colors.red,
            live: true,
          )
        else
          const StatusBanner(
            icon: Icons.mic_off_rounded,
            title: 'Мониторинг выключен',
            subtitle: 'Микрофон не используется.',
            color: Colors.blueGrey,
          ),
        if (m.running) ...[
          const SizedBox(height: 14),
          LiveLevelMeter(level: m.level, startedAt: m.startedAt, top: m.top.isEmpty ? null : m.top.first),
        ],
        const SizedBox(height: 16),
        if (m.running)
          BigButton(label: 'Выключить мониторинг', icon: Icons.stop_rounded, danger: true, onPressed: m.stop)
        else
          BigButton(label: 'Включить мониторинг', icon: Icons.mic_rounded, onPressed: _enableMonitor),
        if (m.error != null) _error(context, m.error!),
        if (m.sendError != null) _error(context, m.sendError!, size: 14),
        if (m.running) ...[
          const SizedBox(height: 14),
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: _MiniStat(
                icon: Icons.notifications_active_rounded,
                value: m.lastEventLabel ?? '—',
                label: m.lastEventTime == null ? 'Событий пока не было.' : 'последнее, ${fmtDateTime(m.lastEventTime!)}',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MiniStat(icon: Icons.send_rounded, value: '${m.sentCount}', label: 'отправлено родителю'),
            ),
          ])),
        ],
        const SizedBox(height: 14),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52), side: BorderSide(color: p.line, width: 2)),
          onPressed: m.sendTestEvent,
          icon: const Icon(Icons.science_rounded),
          label: const Text('Отправить ТЕСТОВОЕ событие', style: TextStyle(fontSize: 16)),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'Тестовое событие проверяет только доставку до родителя. '
            'У родителя оно подписано «ТЕСТ» и не является распознаванием.',
            style: TextStyle(fontSize: 13, color: p.muted),
          ),
        ),
        const SizedBox(height: 6),
        const Divider(height: 24),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 4),
          leading: Icon(Icons.insights_rounded, color: p.brand),
          title: const Text('Что слышит модель (для проверки)', style: TextStyle(fontWeight: FontWeight.w700)),
          children: [
            if (!m.running)
              Align(
                alignment: Alignment.centerLeft,
                child: Text('Включите мониторинг, чтобы увидеть.', style: TextStyle(fontSize: 14, color: p.muted)),
              )
            else if (m.top.isEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Text('Ждём первые результаты…', style: TextStyle(fontSize: 14, color: p.muted)),
              )
            else
              for (final t in m.top) ScoreBar(label: t.label, score: t.score),
            if (m.modelInfo != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Модель: ${m.modelInfo}', style: TextStyle(fontSize: 12, color: p.muted)),
                ),
              ),
            if (m.unmatched.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Не найдены в списке классов (не отслеживаются): ${m.unmatched.join(', ')}',
                    style: TextStyle(fontSize: 12, color: p.muted),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _enableMonitor() async {
    await m.start();
    if (m.error != null && (m.error!.contains('разрешение') || m.error!.contains('Разрешени')) && mounted) {
      _push(const PermissionsScreen());
    }
  }

  // ---------- живое прослушивание ----------

  Widget _liveSection(BuildContext context) {
    final p = context.kid;
    final StatusBanner mic;
    if (c.busy) {
      mic = const StatusBanner(
        icon: Icons.mic_rounded,
        title: 'Микрофон ВКЛЮЧЁН',
        subtitle: 'Родитель слушает. Можно завершить в любой момент.',
        color: Colors.red,
        live: true,
      );
    } else if (c.ready) {
      mic = const StatusBanner(
        icon: Icons.mic_off_rounded,
        title: 'Микрофон выключен',
        subtitle: 'Готов принять запрос от родителя.',
        color: Colors.green,
      );
    } else {
      mic = const StatusBanner(
        icon: Icons.mic_off_rounded,
        title: 'Выключено',
        subtitle: 'Родитель не сможет отправить запрос.',
        color: Colors.blueGrey,
      );
    }

    return SectionCard(
      title: 'Живое прослушивание по запросу',
      subtitle: 'Только если вы примете запрос',
      icon: Icons.hearing_rounded,
      tone: c.busy ? Tone.danger : Tone.accent,
      children: [
        Text(
          'Родитель может попросить послушать звук. Микрофон включится '
          'только после того, как вы нажмёте «Принять».',
          style: TextStyle(fontSize: 15, height: 1.45, color: p.muted),
        ),
        const SizedBox(height: 16),
        mic,
        const SizedBox(height: 16),
        if (c.pendingSessionId != null) ...[
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: p.accentSoft,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: p.accent, width: 2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  const ToneIcon(Icons.phone_in_talk_rounded, tone: Tone.accent, size: 48),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Text('Родитель просит подключиться к звуку',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.2)),
                  ),
                ]),
                const SizedBox(height: 10),
                const Text('Если принять, микрофон включится, пока сеанс идёт.', style: TextStyle(fontSize: 15)),
                const SizedBox(height: 16),
                BigButton(label: 'Принять', icon: Icons.check_rounded, onPressed: c.accept),
                const SizedBox(height: 12),
                BigButton(label: 'Отклонить', icon: Icons.close_rounded, outlined: true, onPressed: c.decline),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (c.busy)
          BigButton(
            label: 'Завершить сеанс',
            icon: Icons.stop_rounded,
            danger: true,
            onPressed: () => c.endSession('child_stopped'),
          )
        else if (!c.ready)
          BigButton(label: 'Включить готовность', icon: Icons.power_settings_new_rounded, onPressed: _enableLive)
        else
          BigButton(label: 'Выключить готовность', outlined: true, onPressed: c.stopReady),
        if (c.error != null) _error(context, c.error!),
      ],
    );
  }

  Future<void> _enableLive() async {
    await c.startReady();
    if (c.error != null && c.error!.contains('разрешение') && mounted) {
      _push(const PermissionsScreen());
    }
  }

  Widget _body(BuildContext context) {
    final p = context.kid;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        _onlineRow(),
        const SizedBox(height: 14),
        const ChildSignalsCard(),
        const SizedBox(height: 16),
        Card(
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            leading: const ToneIcon(Icons.directions_run_rounded, tone: Tone.accent, size: 48),
            title: const Text('Зарядка', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            subtitle: Text('Игра с камерой: упражнения, звёзды и рекорды. Итог увидит родитель.',
                style: TextStyle(color: p.muted)),
            trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
            onTap: () => _push(const KidMoveScreen()),
          ),
        ),
        const SizedBox(height: 16),
        _monitorSection(context),
        const SizedBox(height: 16),
        const MonitorSettingsCard(),
        const SizedBox(height: 16),
        _liveSection(context),
        const SizedBox(height: 16),
        Card(
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: const ToneIcon(Icons.verified_user_rounded, tone: Tone.ok, size: 44),
            title: const Text('Разрешения', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            subtitle: Text('Микрофон, уведомления, работа в фоне', style: TextStyle(color: p.muted)),
            trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
            onTap: () => _push(const PermissionsScreen()),
          ),
        ),
        const SizedBox(height: 16),
        const InfoNote(
          text: 'Пока включён любой режим, в шторке висит уведомление. '
              'KidLink помогает заметить опасный звук, но не заменяет присмотр за ребёнком '
              'и может ошибаться.',
        ),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.icon, required this.value, required this.label});
  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 20, color: p.brand),
        const SizedBox(height: 8),
        Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        Text(label, maxLines: 2, style: TextStyle(fontSize: 12, color: p.muted)),
      ]),
    );
  }
}
