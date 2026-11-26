import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/native.dart';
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
    if (mounted) {
      setState(() {
        _mic = m;
        _notif = n;
      });
    }
  }

  Future<void> _ask(Permission p) async {
    final s = await p.request();
    if (s.isPermanentlyDenied) await openAppSettings();
    await _refresh();
  }

  Widget _row(String title, String why, PermissionStatus? s, Permission p) {
    final ok = s?.isGranted ?? false;
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(ok ? Icons.check_circle : Icons.error_outline,
                  color: ok ? Colors.green : Colors.orange, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Text(title,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              ),
            ]),
            const SizedBox(height: 8),
            Text(why, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 16),
            if (!ok) BigButton(label: 'Разрешить', onPressed: () => _ask(p)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Разрешения')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _row('Микрофон', 'Нужен для мониторинга звуков (анализ на телефоне) и для сеанса прослушивания, который вы приняли.', _mic, Permission.microphone),
          _row('Уведомления', 'Обязательны: по постоянному уведомлению видно, что микрофон включён. Без этого разрешения режимы с микрофоном не запускаются.', _notif, Permission.notification),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Работа в фоне',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  const Text(
                      'Чтобы Android не выключал приложение, разрешите ему работать без ограничений батареи. На Xiaomi, Huawei, Samsung и др. ещё включите автозапуск в настройках телефона.',
                      style: TextStyle(fontSize: 16)),
                  const SizedBox(height: 16),
                  BigButton(
                      label: 'Настройки батареи',
                      outlined: true,
                      onPressed: Native.openBatterySettings),
                  const SizedBox(height: 12),
                  BigButton(
                      label: 'Настройки приложения',
                      outlined: true,
                      onPressed: openAppSettings),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
