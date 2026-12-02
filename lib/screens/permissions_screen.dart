import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/native.dart';
import '../core/theme.dart';
import '../core/ui.dart';

/// Экран «Разрешения».
class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({super.key});

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen>
    with WidgetsBindingObserver {
  PermissionStatus? _mic;
  PermissionStatus? _notif;
  PermissionStatus? _loc;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final m = await Permission.microphone.status;
    final n = await Permission.notification.status;
    final l = await Permission.locationWhenInUse.status;
    if (mounted) {
      setState(() {
        _mic = m;
        _notif = n;
        _loc = l;
      });
    }
  }

  Future<void> _ask(Permission p) async {
    final s = await p.request();
    if (s.isPermanentlyDenied) await openAppSettings();
    await _refresh();
  }

  Widget _row(String title, IconData icon, String why, PermissionStatus? s, Permission perm,
      {bool optional = false}) {
    final p = context.kid;
    final ok = s?.isGranted ?? false;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: SectionCard(
        title: title,
        icon: icon,
        tone: ok ? Tone.ok : optional ? Tone.brand : Tone.warn,
        trailing: StatusPill(
          text: ok ? 'Разрешено' : optional ? 'По желанию' : 'Нужно',
          tone: ok ? Tone.ok : optional ? Tone.muted : Tone.warn,
        ),
        children: [
          Text(why, style: TextStyle(fontSize: 15, height: 1.45, color: p.muted)),
          if (!ok) ...[
            const SizedBox(height: 16),
            BigButton(label: 'Разрешить', icon: Icons.check_rounded, onPressed: () => _ask(perm)),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    final allOk = (_mic?.isGranted ?? false) && (_notif?.isGranted ?? false);
    return Scaffold(
      appBar: AppBar(title: const Text('Разрешения')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          InfoNote(
            icon: allOk ? Icons.verified_user_rounded : Icons.info_outline_rounded,
            tone: allOk ? Tone.ok : Tone.brand,
            text: allOk
                ? 'Всё готово: можно включать мониторинг. Микрофон работает только пока режим включён.'
                : 'KidLink просит только то, без чего не может работать честно и видимо.',
          ),
          const SizedBox(height: 14),
          _row('Микрофон', Icons.mic_rounded,
              'Нужен для мониторинга звуков (анализ на телефоне) и для сеанса прослушивания, который вы приняли.',
              _mic, Permission.microphone),
          _row('Уведомления', Icons.notifications_rounded,
              'Обязательны: по постоянному уведомлению видно, что микрофон включён. Без этого разрешения режимы с микрофоном не запускаются.',
              _notif, Permission.notification),
          _row('Местоположение', Icons.location_on_rounded,
              'По желанию. Место телефона отправляется родителю только вместе с кнопкой «Нужна помощь», '
              'один раз в момент нажатия. Постоянной слежки нет. Без разрешения сигнал уйдёт без места.',
              _loc, Permission.locationWhenInUse, optional: true),
          SectionCard(
            title: 'Работа в фоне',
            icon: Icons.battery_charging_full_rounded,
            tone: Tone.brand,
            children: [
              Text(
                  'Чтобы Android не выключал приложение, разрешите ему работать без ограничений батареи. На Xiaomi, Huawei, Samsung и др. ещё включите автозапуск в настройках телефона.',
                  style: TextStyle(fontSize: 15, height: 1.45, color: p.muted)),
              const SizedBox(height: 16),
              BigButton(label: 'Настройки батареи', icon: Icons.battery_std_rounded, outlined: true, onPressed: Native.openBatterySettings),
              const SizedBox(height: 12),
              BigButton(label: 'Настройки приложения', icon: Icons.tune_rounded, outlined: true, onPressed: openAppSettings),
            ],
          ),
        ],
      ),
    );
  }
}
