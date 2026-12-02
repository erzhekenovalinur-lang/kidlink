import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/ui.dart';
import '../services/location.dart';
import '../services/presence.dart';
import '../services/repo.dart';

/// Кнопки ребёнка «Всё хорошо» и «Нужна помощь». Это не распознавание звука, а сигнал,
/// который ребёнок отправляет сам: родитель видит его в событиях с пометкой
/// «ребёнок нажал кнопку сам». Микрофон здесь не используется.
/// К «Нужна помощь» добавляется место телефона, если ребёнок разрешил геолокацию.
class ChildSignalsCard extends StatefulWidget {
  const ChildSignalsCard({super.key});

  @override
  State<ChildSignalsCard> createState() => _ChildSignalsCardState();
}

class _ChildSignalsCardState extends State<ChildSignalsCard> {
  static const _cooldown = Duration(seconds: 15);

  String? _sending; // тип сигнала, который сейчас отправляется
  final Map<String, DateTime> _sentAt = {};
  String? _error;
  Timer? _tick;
  bool? _locOk; // есть ли разрешение на геолокацию (null - ещё не проверили)
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _checkLoc();
  }

  Future<void> _checkLoc() async {
    final ok = await HelpLocator.granted();
    if (mounted) setState(() => _locOk = ok);
  }

  Future<void> _askLoc() async {
    await HelpLocator.request();
    await _checkLoc();
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  bool _cooling(String type) {
    final t = _sentAt[type];
    return t != null && DateTime.now().difference(t) < _cooldown;
  }

  Future<void> _send(String type) async {
    if (_sending != null || _cooling(type)) return;
    // Место начинаем искать сразу, пока ребёнок читает вопрос: так сигнал почти не ждёт.
    Future<HelpLocation?>? locFuture;
    if (type == 'help') {
      await _checkLoc();
      if (!mounted) return;
      if (_locOk == true) locFuture = HelpLocator.forHelp();
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          icon: Center(child: ToneIcon(Icons.sos_rounded, tone: Tone.danger, size: 56)),
          title: const Text('Отправить родителю «Нужна помощь»?', textAlign: TextAlign.center),
          content: Text(
            locFuture != null
                ? 'Родитель увидит сигнал и где ты сейчас. '
                    'Если опасно прямо сейчас, звоните 112.'
                : 'Родитель увидит сигнал в приложении и на сайте. '
                    'Если опасно прямо сейчас, звоните 112.',
            textAlign: TextAlign.center,
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Отмена')),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: context.kid.danger),
              onPressed: () => Navigator.pop(c, true),
              icon: const Icon(Icons.send_rounded),
              label: const Text('Да, отправить'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() {
      _sending = type;
      _error = null;
    });
    try {
      HelpLocation? loc;
      if (locFuture != null) {
        setState(() => _locating = true);
        loc = await locFuture; // не дольше нескольких секунд, ошибок не бросает
        if (mounted) setState(() => _locating = false);
      }
      final withLoc = await Repo.sendSignal(type, loc: loc).timeout(const Duration(seconds: 10));
      _sentAt[type] = DateTime.now();
      // Свежая отметка «на связи» и заряд батареи вместе с сигналом.
      Presence.instance.update();
      _tick?.cancel();
      _tick = Timer(_cooldown, () {
        if (mounted) setState(() {});
      });
      if (mounted) {
        toast(
          context,
          type != 'help'
              ? 'Родитель увидит: «Всё хорошо»'
              : withLoc
                  ? 'Сигнал «Нужна помощь» и твоё место отправлены родителю'
                  : 'Сигнал «Нужна помощь» отправлен родителю (без места)',
        );
      }
    } on TimeoutException {
      _error = 'Нет связи: сигнал не отправлен. Он уйдёт, когда появится интернет.';
    } catch (e) {
      _error = 'Сигнал не отправлен: $e';
    }
    if (mounted) {
      setState(() {
        _sending = null;
        _locating = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    final last = _sentAt.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return SectionCard(
      title: 'Связь с родителем',
      subtitle: 'Одна кнопка, и родитель увидит',
      icon: Icons.favorite_rounded,
      tone: Tone.ok,
      children: [
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: _SignalButton(
                icon: Icons.favorite_rounded,
                label: 'Всё хорошо',
                tone: Tone.ok,
                busy: _sending == 'checkin',
                done: _cooling('checkin'),
                onTap: () => _send('checkin'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _SignalButton(
                icon: Icons.sos_rounded,
                label: 'Нужна помощь',
                busyLabel: _locating ? 'ищу место…' : null,
                tone: Tone.danger,
                busy: _sending == 'help',
                done: _cooling('help'),
                onTap: () => _send('help'),
              ),
            ),
          ]),
        ),
        if (last.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(children: [
              Icon(Icons.check_circle_rounded, size: 18, color: p.ok),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '«${last.first.key == 'help' ? 'Нужна помощь' : 'Всё хорошо'}» отправлено в ${fmtTime(last.first.value)}',
                  style: TextStyle(fontSize: 14, color: p.muted, fontWeight: FontWeight.w600),
                ),
              ),
            ]),
          ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          ErrorText(_error!),
        ],
        if (_locOk == false) ...[
          const SizedBox(height: 12),
          Row(children: [
            Icon(Icons.location_off_rounded, size: 20, color: p.muted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'С «Нужна помощь» можно отправлять родителю твоё место. Для этого разреши геолокацию.',
                style: TextStyle(fontSize: 14, color: p.muted, height: 1.35),
              ),
            ),
            TextButton(onPressed: _askLoc, child: const Text('Разрешить')),
          ]),
        ],
        const SizedBox(height: 12),
        Text(
          'Микрофон для этого не нужен. Место отправляется только с «Нужна помощь», '
          'слежки нет. KidLink не экстренная служба: если опасно, звоните 112.',
          style: TextStyle(fontSize: 13, color: p.muted, height: 1.4),
        ),
      ],
    );
  }
}

class _SignalButton extends StatelessWidget {
  const _SignalButton({
    required this.icon,
    required this.label,
    required this.tone,
    required this.busy,
    required this.done,
    required this.onTap,
    this.busyLabel,
  });
  final IconData icon;
  final String label;
  final String? busyLabel;
  final Tone tone;
  final bool busy;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    final fg = tone.fg(p);
    return Semantics(
      button: true,
      label: done ? '$label, отправлено' : label,
      excludeSemantics: true,
      child: Material(
        color: tone.bg(p),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: fg.withValues(alpha: .35), width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: busy ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 18),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              SizedBox(
                width: 52,
                height: 52,
                child: busy
                    ? Padding(padding: const EdgeInsets.all(12), child: CircularProgressIndicator(color: fg, strokeWidth: 3))
                    : Icon(done ? Icons.check_circle_rounded : icon, size: 48, color: fg),
              ),
              const SizedBox(height: 10),
              Text(label,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: fg, height: 1.15)),
              if (busy && busyLabel != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(busyLabel!, style: TextStyle(fontSize: 13, color: fg, fontWeight: FontWeight.w600)),
                )
              else if (done)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('отправлено', style: TextStyle(fontSize: 13, color: fg, fontWeight: FontWeight.w600)),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
