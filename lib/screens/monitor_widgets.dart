import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/event_types.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import '../services/sound_monitor.dart';

/// «Сейчас 01:12:05» и живой индикатор громкости, пока работает мониторинг.
/// Уровень - одно число (дБ), считается в сервисе из текущего кусочка звука и никуда не уходит.
class LiveLevelMeter extends StatefulWidget {
  const LiveLevelMeter({super.key, required this.level, required this.startedAt, this.top});
  final ValueListenable<double?> level;
  final DateTime? startedAt;
  final TopClass? top;

  @override
  State<LiveLevelMeter> createState() => _LiveLevelMeterState();
}

class _LiveLevelMeterState extends State<LiveLevelMeter> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  static String _elapsed(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
    return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    final since = widget.startedAt;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.timer_outlined, size: 20, color: p.brand),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              since == null ? 'Работает' : 'Работает ${_elapsed(DateTime.now().difference(since))}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()]),
            ),
          ),
          if (since != null)
            Text('с ${fmtTime(since)}', style: TextStyle(fontSize: 14, color: p.muted)),
        ]),
        const SizedBox(height: 14),
        ValueListenableBuilder<double?>(
          valueListenable: widget.level,
          builder: (context, db, _) => _Meter(db: db),
        ),
        if (widget.top != null) ...[
          const SizedBox(height: 10),
          Text(
            'Нейросеть сейчас слышит: ${widget.top!.label} (${(widget.top!.score * 100).round()}%)',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, color: p.muted),
          ),
        ],
      ]),
    );
  }
}

class _Meter extends StatelessWidget {
  const _Meter({required this.db});
  final double? db;

  static const _segments = 20;

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    // Шкала от -60 дБ (тишина) до 0 дБ (предел микрофона). Микрофоны разные,
    // поэтому это относительная громкость, а не децибелы в комнате.
    final v = db == null ? 0.0 : ((db! + 60) / 60).clamp(0.0, 1.0);
    final lit = (v * _segments).round();
    final (word, tone) = db == null
        ? ('ждём звук…', Tone.muted)
        : v < 0.25
            ? ('тихо', Tone.muted)
            : v < 0.6
                ? ('обычно', Tone.ok)
                : v < 0.85
                    ? ('громко', Tone.warn)
                    : ('очень громко', Tone.danger);
    return Semantics(
      label: 'Громкость вокруг: $word',
      excludeSemantics: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('Громкость вокруг', style: TextStyle(fontSize: 13, color: p.muted, fontWeight: FontWeight.w600)),
          const Spacer(),
          Text(word, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: tone.fg(p))),
        ]),
        const SizedBox(height: 8),
        SizedBox(
          height: 22,
          child: Row(children: [
            for (var i = 0; i < _segments; i++)
              Expanded(
                child: AnimatedContainer(
                  duration: MediaQuery.of(context).disableAnimations ? Duration.zero : const Duration(milliseconds: 180),
                  margin: const EdgeInsets.symmetric(horizontal: 1.5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    color: i < lit
                        ? (i >= _segments * 0.85
                            ? p.danger
                            : i >= _segments * 0.6
                                ? p.warn
                                : p.brand)
                        : p.line,
                  ),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}

/// «Что отслеживать»: чувствительность и категории. Меняются только на телефоне ребёнка,
/// работающий мониторинг подхватывает их сразу.
class MonitorSettingsCard extends StatelessWidget {
  const MonitorSettingsCard({super.key});

  static const _sens = {
    'low': ('Низкая', 'Только уверенные срабатывания. Меньше ложных тревог, но можно что-то пропустить.'),
    'normal': ('Обычная', 'Баланс между пропусками и ложными тревогами. Подходит большинству.'),
    'high': ('Высокая', 'Ловит и тихие звуки. Ложных тревог больше: телевизор, игры, шум улицы.'),
  };

  @override
  Widget build(BuildContext context) {
    final m = MonitorController.instance;
    return ListenableBuilder(
      listenable: m,
      builder: (context, _) {
        final p = context.kid;
        final all = MonitorController.allCategories;
        return SectionCard(
          title: 'Что отслеживать',
          subtitle: m.running ? 'Меняется сразу, без перезапуска' : 'Настройки этого телефона',
          icon: Icons.tune_rounded,
          tone: Tone.brand,
          children: [
            Text('Чувствительность', style: TextStyle(fontSize: 14, color: p.muted, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  for (final e in _sens.entries) ButtonSegment(value: e.key, label: Text(e.value.$1)),
                ],
                selected: {m.sensitivity},
                onSelectionChanged: (s) => m.setConfig(sensitivity: s.first),
                style: ButtonStyle(
                  minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
                  textStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(_sens[m.sensitivity]!.$2, style: TextStyle(fontSize: 14, color: p.muted, height: 1.4)),
            const Divider(height: 28),
            Text('Звуки', style: TextStyle(fontSize: 14, color: p.muted, fontWeight: FontWeight.w700)),
            for (final id in all)
              _CategorySwitch(
                kind: kindOf(id),
                value: m.enabled.contains(id),
                // Хотя бы одна категория остаётся включённой: иначе мониторинг слушал бы впустую.
                locked: m.enabled.length == 1 && m.enabled.contains(id),
                onChanged: (v) => m.setConfig(enabled: v ? ({...m.enabled, id}) : ({...m.enabled}..remove(id))),
              ),
            const SizedBox(height: 6),
            Text(
              'Родитель видит эти настройки, но поменять их может только этот телефон.',
              style: TextStyle(fontSize: 13, color: p.muted, height: 1.4),
            ),
          ],
        );
      },
    );
  }
}

class _CategorySwitch extends StatelessWidget {
  const _CategorySwitch({required this.kind, required this.value, required this.locked, required this.onChanged});
  final EventKind kind;
  final bool value;
  final bool locked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      secondary: ToneIcon(kind.icon, tone: value ? kind.tone : Tone.muted, size: 40),
      title: Text(kind.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      subtitle: locked ? Text('Нужна хотя бы одна категория', style: TextStyle(fontSize: 12, color: p.muted)) : null,
      value: value,
      onChanged: locked ? null : onChanged,
    );
  }
}
