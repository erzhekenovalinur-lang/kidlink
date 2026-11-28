import 'package:flutter/material.dart';

import 'theme.dart';

void toast(BuildContext c, String m) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

String _pad2(int n) => n.toString().padLeft(2, '0');

String fmtDateTime(DateTime d) {
  final l = d.toLocal();
  return '${_pad2(l.day)}.${_pad2(l.month)}.${l.year} ${_pad2(l.hour)}:${_pad2(l.minute)}';
}

String fmtDuration(int seconds) {
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  final s = seconds % 60;
  return h > 0 ? '${_pad2(h)}:${_pad2(m)}:${_pad2(s)}' : '${_pad2(m)}:${_pad2(s)}';
}

String reasonText(String? r) {
  switch (r) {
    case 'parent_stopped':
      return 'Родитель завершил сеанс';
    case 'parent_left':
      return 'Родитель закрыл экран';
    case 'child_stopped':
      return 'Ребёнок завершил сеанс';
    case 'declined':
      return 'Ребёнок отклонил запрос';
    case 'timeout':
      return 'Ребёнок не ответил';
    case 'connection_lost':
    case 'connection_failed':
      return 'Соединение потеряно';
    case 'mic_lost':
    case 'mic_permission_lost':
      return 'Пропал доступ к микрофону';
    case 'remote':
      return 'Сеанс завершён';
    case 'error':
      return 'Ошибка';
    default:
      return '';
  }
}

const _months = ['января', 'февраля', 'марта', 'апреля', 'мая', 'июня', 'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'];

/// Месяц в родительном падеже: 1 -> «января».
String monthGen(int month) => _months[month - 1];

String fmtTime(DateTime d) {
  final l = d.toLocal();
  return '${_pad2(l.hour)}:${_pad2(l.minute)}';
}

/// «Сегодня», «Вчера» или «28 ноября».
String dayLabel(DateTime? d) {
  if (d == null) return 'Только что';
  final l = d.toLocal();
  final now = DateTime.now();
  final diff = DateTime(now.year, now.month, now.day).difference(DateTime(l.year, l.month, l.day)).inDays;
  if (diff == 0) return 'Сегодня';
  if (diff == 1) return 'Вчера';
  return '${l.day} ${_months[l.month - 1]}${l.year != now.year ? ' ${l.year}' : ''}';
}

/// Крупная шапка экрана: иконка в круге, заголовок, подзаголовок.
class PageHero extends StatelessWidget {
  const PageHero({super.key, required this.icon, required this.title, this.subtitle, this.tone = Tone.brand, this.center = true});
  final IconData icon;
  final String title;
  final String? subtitle;
  final Tone tone;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    final align = center ? CrossAxisAlignment.center : CrossAxisAlignment.start;
    final ta = center ? TextAlign.center : TextAlign.start;
    return Column(crossAxisAlignment: align, children: [
      ToneIcon(icon, tone: tone, size: 80),
      const SizedBox(height: 20),
      Text(title, textAlign: ta, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1.2)),
      if (subtitle != null) ...[
        const SizedBox(height: 8),
        Text(subtitle!, textAlign: ta, style: TextStyle(fontSize: 16, height: 1.45, color: p.muted)),
      ],
    ]);
  }
}

/// Подпись группы в ленте («СЕГОДНЯ»).
class GroupLabel extends StatelessWidget {
  const GroupLabel(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
        child: Text(text.toUpperCase(),
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: .8, color: context.kid.muted)),
      );
}

/// Сообщение об ошибке с иконкой.
class ErrorText extends StatelessWidget {
  const ErrorText(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.error_outline_rounded, color: p.danger, size: 20),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: TextStyle(color: p.danger, fontSize: 15, fontWeight: FontWeight.w600))),
      ]),
    );
  }
}

/// Пустое состояние списка.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.text, this.tone = Tone.ok, this.action});
  final IconData icon;
  final String title;
  final String? text;
  final Tone tone;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ToneIcon(icon, tone: tone, size: 72),
        const SizedBox(height: 18),
        Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        if (text != null) ...[
          const SizedBox(height: 8),
          Text(text!, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.45, color: p.muted)),
        ],
        if (action != null) ...[const SizedBox(height: 20), action!],
      ]),
    );
  }
}

/// Цветовой тон для статусов и иконок (как .tone-* на сайте).
enum Tone { brand, ok, danger, warn, accent, muted }

extension ToneColors on Tone {
  Color fg(KidPalette p) => switch (this) {
        Tone.brand => p.brand,
        Tone.ok => p.ok,
        Tone.danger => p.danger,
        Tone.warn => p.warn,
        Tone.accent => p.accent,
        Tone.muted => p.muted,
      };
  Color bg(KidPalette p) => switch (this) {
        Tone.brand => p.brandSoft,
        Tone.ok => p.okSoft,
        Tone.danger => p.dangerSoft,
        Tone.warn => p.warnSoft,
        Tone.accent => p.accentSoft,
        Tone.muted => p.surface2,
      };
}

/// Иконка в мягком цветном квадрате.
class ToneIcon extends StatelessWidget {
  const ToneIcon(this.icon, {super.key, this.tone = Tone.brand, this.size = 48});
  final IconData icon;
  final Tone tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: tone.bg(p), borderRadius: BorderRadius.circular(size * .32)),
      child: Icon(icon, color: tone.fg(p), size: size * .52),
    );
  }
}

/// Маленькая «таблетка» статуса с точкой; live = пульсирующая точка.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.text, this.tone = Tone.muted, this.live = false});
  final String text;
  final Tone tone;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    final c = tone.fg(p);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: tone.bg(p), borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        live ? PulseDot(color: c) : _Dot(color: c),
        const SizedBox(width: 8),
        Text(text, style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: 14)),
      ]),
    );
  }
}

/// Заряд телефона ребёнка: 15% и меньше - красный, 30% и меньше - жёлтый.
class BatteryPill extends StatelessWidget {
  const BatteryPill({super.key, required this.level, this.charging = false});
  final int level;
  final bool charging;

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    final tone = charging ? Tone.ok : level <= 15 ? Tone.danger : level <= 30 ? Tone.warn : Tone.muted;
    final icon = charging
        ? Icons.battery_charging_full_rounded
        : level <= 15
            ? Icons.battery_alert_rounded
            : level <= 50
                ? Icons.battery_3_bar_rounded
                : Icons.battery_full_rounded;
    return Semantics(
      label: 'Заряд телефона $level процентов${charging ? ', заряжается' : ''}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: tone.bg(p), borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: tone.fg(p)),
          const SizedBox(width: 4),
          Text('$level%${charging ? ' · заряжается' : ''}',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: tone.fg(p))),
        ]),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});
  final Color color;
  @override
  Widget build(BuildContext context) =>
      Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
}

/// Пульсирующая точка «идёт запись/анализ». Уважает «уменьшение движения».
class PulseDot extends StatefulWidget {
  const PulseDot({super.key, required this.color, this.size = 10});
  final Color color;
  final double size;
  @override
  State<PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<PulseDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return SizedBox(
      width: s,
      height: s,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) => CustomPaint(painter: _PulsePainter(widget.color, _c.value)),
      ),
    );
  }
}

class _PulsePainter extends CustomPainter {
  _PulsePainter(this.color, this.t);
  final Color color;
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    canvas.drawCircle(c, r + r * 1.6 * t, Paint()..color = color.withValues(alpha: .45 * (1 - t)));
    canvas.drawCircle(c, r, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PulsePainter o) => o.t != t || o.color != color;
}

/// Карточка-раздел с заголовком и иконкой.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.title, this.icon, this.tone = Tone.brand, this.subtitle, required this.children, this.trailing});
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Tone tone;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              if (icon != null) ...[ToneIcon(icon!, tone: tone, size: 44), const SizedBox(width: 14)],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, height: 1.2)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: TextStyle(fontSize: 14, color: p.muted)),
                  ],
                ]),
              ),
              ?trailing,
            ]),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Мягкая подсказка с иконкой (как .card.tint на сайте).
class InfoNote extends StatelessWidget {
  const InfoNote({super.key, required this.text, this.icon = Icons.shield_outlined, this.tone = Tone.brand});
  final String text;
  final IconData icon;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: tone.bg(p), borderRadius: BorderRadius.circular(18)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: tone.fg(p), size: 22),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: TextStyle(fontSize: 14, height: 1.4, color: p.fg))),
      ]),
    );
  }
}

class BigButton extends StatelessWidget {
  const BigButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.danger = false,
    this.outlined = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool danger;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 24), const SizedBox(width: 10)],
        Flexible(child: Text(label, textAlign: TextAlign.center)),
      ],
    );
    return SizedBox(
      width: double.infinity,
      height: 62,
      child: outlined
          ? OutlinedButton(
              style: danger
                  ? OutlinedButton.styleFrom(foregroundColor: p.danger, side: BorderSide(color: p.danger, width: 2))
                  : null,
              onPressed: onPressed,
              child: child)
          : FilledButton(
              style: danger ? FilledButton.styleFrom(backgroundColor: p.danger, foregroundColor: Colors.white) : null,
              onPressed: onPressed,
              child: child,
            ),
    );
  }
}

/// Крупный статус режима. color оставлен для совместимости: тон выбирается по нему.
class StatusBanner extends StatelessWidget {
  const StatusBanner({
    super.key,
    required this.icon,
    required this.title,
    required this.color,
    this.subtitle,
    this.live = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color color;
  final bool live;

  Tone _tone() {
    if (color == Colors.red) return Tone.danger;
    if (color == Colors.green) return Tone.ok;
    if (color == Colors.orange) return Tone.warn;
    return Tone.muted;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    final tone = _tone();
    final fg = tone.fg(p);
    return Semantics(
      liveRegion: true,
      label: subtitle == null ? title : '$title. $subtitle',
      child: ExcludeSemantics(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: tone.bg(p),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: tone == Tone.muted ? p.line : fg.withValues(alpha: .55), width: 2),
          ),
          child: Row(
            children: [
              Stack(clipBehavior: Clip.none, children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(18)),
                  child: Icon(icon, size: 30, color: fg),
                ),
                if (live) Positioned(right: -3, top: -3, child: PulseDot(color: fg, size: 12)),
              ]),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: tone == Tone.muted ? p.fg : fg)),
                    if (subtitle != null) ...[
                      const SizedBox(height: 4),
                      Text(subtitle!, style: TextStyle(fontSize: 15, height: 1.35, color: p.fg)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Горизонтальная полоска уверенности модели.
class ScoreBar extends StatelessWidget {
  const ScoreBar({super.key, required this.label, required this.score, this.tone = Tone.brand});
  final String label;
  final double score;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    final pct = (score * 100).clamp(0, 100).round();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        SizedBox(width: 128, child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14))),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: score.clamp(0, 1),
              minHeight: 8,
              color: tone.fg(p),
              backgroundColor: p.surface2,
            ),
          ),
        ),
        SizedBox(width: 48, child: Text('$pct%', textAlign: TextAlign.right, style: TextStyle(fontSize: 13, color: p.muted))),
      ]),
    );
  }
}
