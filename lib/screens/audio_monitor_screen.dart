import 'dart:async';

import 'package:flutter/material.dart';

import '../core/config.dart';
import '../core/errors.dart';
import '../core/ui.dart';
import '../services/repo.dart';
import '../services/webrtc_session.dart';

/// Экран «Audio Monitoring» (сторона родителя).
class AudioMonitorScreen extends StatefulWidget {
  const AudioMonitorScreen({super.key, required this.link});
  final Link link;

  @override
  State<AudioMonitorScreen> createState() => _AudioMonitorScreenState();
}

class _AudioMonitorScreenState extends State<AudioMonitorScreen> {
  String? _sessionId;
  ParentAudioSession? _audio;
  StreamSubscription<dynamic>? _sub;
  Timer? _timeout;
  Timer? _clock;
  String _status = 'starting'; // starting, requested, accepted, active, declined, ended, error
  String? _reason;
  String? _error;
  bool _speaker = true;
  bool _finished = false;
  int _seconds = 0;

  @override
  void initState() {
    super.initState();
    _begin();
  }

  Future<void> _begin() async {
    try {
      final id = await Repo.requestSession(widget.link);
      _sessionId = id;
      final audio = ParentAudioSession(id);
      _audio = audio;
      audio.onFatal = (reason) async {
        await Repo.endSession(id, reason);
        _finish('ended', reason);
      };
      audio.connection.addListener(() {
        if (!mounted) return;
        if (audio.connection.value == 'connected' && _clock == null) {
          _clock = Timer.periodic(const Duration(seconds: 1), (_) {
            if (mounted) setState(() => _seconds++);
          });
        }
        setState(() {});
      });
      await audio.start();

      _sub = Repo.sessionStream(id).listen((snap) {
        final d = snap.data();
        if (d == null) return;
        final st = (d['status'] ?? '') as String;
        if (st == 'ended' || st == 'declined') {
          _finish(st, d['endReason'] as String?);
        } else if (mounted && !_finished) {
          setState(() => _status = st);
        }
      });

      _timeout = Timer(requestTimeout, () async {
        if (_status == 'requested') {
          await Repo.endSession(id, 'timeout');
          _finish('ended', 'timeout');
        }
      });
      if (mounted) setState(() => _status = 'requested');
    } catch (e) {
      if (mounted) {
        setState(() {
          _status = 'error';
          _error = errText(e);
          _finished = true;
        });
      }
    }
  }

  void _finish(String status, String? reason) {
    if (_finished) return;
    _finished = true;
    _timeout?.cancel();
    _clock?.cancel();
    _audio?.dispose();
    final id = _sessionId;
    if (id != null) Repo.purgeSignaling(id);
    if (mounted) {
      setState(() {
        _status = status;
        _reason = reason;
      });
    }
  }

  Future<void> _stop() async {
    final id = _sessionId;
    if (id != null) await Repo.endSession(id, 'parent_stopped');
    _finish('ended', 'parent_stopped');
  }

  @override
  void dispose() {
    if (!_finished && _sessionId != null) {
      Repo.endSession(_sessionId!, 'parent_left');
    }
    _timeout?.cancel();
    _clock?.cancel();
    _sub?.cancel();
    _audio?.dispose();
    super.dispose();
  }

  ({IconData icon, String title, String? sub, Color color}) _banner() {
    final conn = _audio?.connection.value;
    switch (_status) {
      case 'requested':
        return (icon: Icons.hourglass_top, title: 'Ждём ответ ребёнка…', sub: 'Запрос отправлен. Ребёнок решает, принять ли его.', color: Colors.blueGrey);
      case 'accepted':
      case 'active':
        if (conn == 'connected') {
          return (icon: Icons.hearing, title: 'Идёт прослушивание', sub: 'Ребёнок видит, что микрофон включён.', color: Colors.green);
        }
        if (conn == 'reconnecting') {
          return (icon: Icons.sync_problem, title: 'Связь нестабильна…', sub: 'Пробуем восстановить соединение.', color: Colors.orange);
        }
        return (icon: Icons.sync, title: 'Устанавливаем соединение…', sub: null, color: Colors.blueGrey);
      case 'declined':
        return (icon: Icons.block, title: 'Ребёнок отклонил запрос', sub: null, color: Colors.orange);
      case 'ended':
        final r = reasonText(_reason);
        return (icon: Icons.stop_circle, title: 'Сеанс завершён', sub: r.isEmpty ? null : r, color: Colors.blueGrey);
      case 'error':
        return (icon: Icons.error, title: 'Не удалось начать', sub: _error, color: Colors.red);
      default:
        return (icon: Icons.sync, title: 'Подготовка…', sub: null, color: Colors.blueGrey);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = _banner();
    final connected = _audio?.connection.value == 'connected';
    return Scaffold(
      appBar: AppBar(title: Text(widget.link.childName)),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          StatusBanner(icon: b.icon, title: b.title, subtitle: b.sub, color: b.color),
          const SizedBox(height: 24),
          if (connected && !_finished) ...[
            Center(
              child: Text(fmtDuration(_seconds),
                  style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w300)),
            ),
            SwitchListTile(
              value: _speaker,
              title: const Text('Громкая связь', style: TextStyle(fontSize: 18)),
              onChanged: (v) {
                setState(() => _speaker = v);
                _audio?.setSpeaker(v);
              },
            ),
            const SizedBox(height: 16),
          ],
          if (!_finished)
            BigButton(
              label: _status == 'requested' ? 'Отменить запрос' : 'Остановить прослушивание',
              icon: Icons.stop,
              danger: true,
              onPressed: _stop,
            )
          else
            BigButton(label: 'Назад', onPressed: () => Navigator.pop(context)),
          const SizedBox(height: 24),
          const Text(
            'Звук не записывается и не сохраняется. Сеанс можно остановить в любой момент.',
            style: TextStyle(fontSize: 14),
          ),
        ],
      ),
    );
  }
}
