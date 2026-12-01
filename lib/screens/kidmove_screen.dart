import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../core/errors.dart';
import '../core/kidmove.dart';
import '../core/native.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import '../services/repo.dart';

/// Экран «Зарядка»: игра KidMove (assets/kidmove/index.html) во встроенном браузере.
/// Камера включается только пока открыт этот экран; позу распознаёт модель MediaPipe
/// прямо на телефоне, видео никуда не отправляется. Родителю уходит только итог тренировки.
class KidMoveScreen extends StatefulWidget {
  const KidMoveScreen({super.key});

  @override
  State<KidMoveScreen> createState() => _KidMoveScreenState();
}

enum _Cam { checking, denied, ready }

class _KidMoveScreenState extends State<KidMoveScreen> {
  WebViewController? _web;
  _Cam _cam = _Cam.checking;
  bool _permanentlyDenied = false;
  int _sent = 0;

  @override
  void initState() {
    super.initState();
    Native.keepScreenOn(true);
    _askCamera();
  }

  @override
  void dispose() {
    // Камера выключается вместе со встроенным браузером; на всякий случай просим и страницу.
    _web?.runJavaScript('window.KidMove && KidMove.stopCamera()').catchError((_) {});
    Native.keepScreenOn(false);
    super.dispose();
  }

  Future<void> _askCamera() async {
    setState(() => _cam = _Cam.checking);
    final st = await Permission.camera.request();
    if (!mounted) return;
    if (!st.isGranted) {
      setState(() {
        _cam = _Cam.denied;
        _permanentlyDenied = st.isPermanentlyDenied || st.isRestricted;
      });
      return;
    }
    _web ??= _createWebView();
    setState(() => _cam = _Cam.ready);
  }

  WebViewController _createWebView() {
    final c = WebViewController(
      onPermissionRequest: (req) {
        // Странице нужна только камера (микрофон KidMove не просит и не получит).
        final onlyCamera = req.types.isNotEmpty && req.types.every((t) => t == WebViewPermissionResourceType.camera);
        onlyCamera ? req.grant() : req.deny();
      },
    )
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0F172A))
      ..setNavigationDelegate(NavigationDelegate(
        // Страница игры не должна уводить на другие сайты (библиотеки грузятся как ресурсы, это не навигация).
        onNavigationRequest: (r) =>
            r.url.startsWith('file://') || r.url == 'about:blank' ? NavigationDecision.navigate : NavigationDecision.prevent,
      ))
      ..addJavaScriptChannel('KidMoveHost', onMessageReceived: (m) => _onMessage(m.message));
    final p = c.platform;
    if (p is AndroidWebViewController) {
      // Отладка страницы через chrome://inspect - только в отладочной сборке.
      if (kDebugMode) AndroidWebViewController.enableDebugging(true);
      // Видео с камеры должно запускаться само, без касания (ребёнок стоит в 2 м от телефона).
      p.setMediaPlaybackRequiresUserGesture(false);
    }
    c.loadFlutterAsset('assets/kidmove/index.html');
    return c;
  }

  Future<void> _onMessage(String raw) async {
    Map<String, dynamic> msg;
    try {
      msg = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    if (msg['type'] != 'finish') return;
    final d = (msg['detail'] as Map?)?.cast<String, dynamic>() ?? const {};
    // Правила пускают не больше одной тренировки в 20 секунд: не отправляем заведомо лишнее.
    final last = _lastSaved;
    if (last != null && DateTime.now().difference(last) < const Duration(seconds: 22)) {
      if (mounted) toast(context, 'Молодец! Эта тренировка была очень быстрой, родителю она не отправлена.');
      return;
    }
    try {
      await Repo.saveWorkout(d);
      _lastSaved = DateTime.now();
      _sent++;
      if (mounted) {
        final ex = moveExercise('${d['exercise']}');
        toast(context, '${ex.emoji} Результат отправлен родителю: ${d['score']} очков');
      }
    } on FirebaseException catch (e) {
      if (!mounted) return;
      toast(
        context,
        e.code == 'permission-denied'
            ? 'Результат не отправлен родителю: сервер не принял его. Попробуйте ещё раз через минуту.'
            : 'Результат не отправлен родителю. ${errText(e)}',
      );
    } catch (e) {
      if (mounted) toast(context, 'Результат не отправлен родителю. ${errText(e)}');
    }
  }

  DateTime? _lastSaved;

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        title: const Text('Зарядка'),
        actions: [
          if (_sent > 0)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(child: StatusPill(text: 'Отправлено: $_sent', tone: Tone.ok)),
            ),
        ],
      ),
      body: switch (_cam) {
        _Cam.checking => const Center(child: CircularProgressIndicator()),
        _Cam.ready => Column(children: [
            Container(
              width: double.infinity,
              color: p.surface2,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(children: [
                Icon(Icons.videocam_rounded, size: 18, color: p.brand),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Камера работает, пока открыт этот экран. Видео не записывается и никуда не отправляется.',
                      style: TextStyle(fontSize: 12.5, color: p.fg)),
                ),
              ]),
            ),
            Expanded(child: WebViewWidget(controller: _web!)),
          ]),
        _Cam.denied => ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Card(
                child: EmptyState(
                  icon: Icons.videocam_off_rounded,
                  tone: Tone.warn,
                  title: 'Нужна камера',
                  text: 'Игра видит движения через камеру. Видео обрабатывается только на этом телефоне '
                      'и никуда не отправляется.',
                  action: _permanentlyDenied
                      ? FilledButton.icon(
                          onPressed: openAppSettings,
                          icon: const Icon(Icons.settings_rounded),
                          label: const Text('Открыть настройки'),
                        )
                      : FilledButton.icon(
                          onPressed: _askCamera,
                          icon: const Icon(Icons.videocam_rounded),
                          label: const Text('Разрешить камеру'),
                        ),
                ),
              ),
              if (_permanentlyDenied)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Column(children: [
                    Text('В настройках: Разрешения → Камера → Разрешить. Потом вернитесь сюда.',
                        textAlign: TextAlign.center, style: TextStyle(color: p.muted)),
                    TextButton(onPressed: _askCamera, child: const Text('Я разрешил(а), проверить')),
                  ]),
                ),
            ],
          ),
      },
    );
  }
}
