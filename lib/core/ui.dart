import 'package:flutter/material.dart';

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
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 26), const SizedBox(width: 10)],
        Flexible(child: Text(label, textAlign: TextAlign.center)),
      ],
    );
    return SizedBox(
      width: double.infinity,
      height: 64,
      child: outlined
          ? OutlinedButton(onPressed: onPressed, child: child)
          : FilledButton(
              style: danger
                  ? FilledButton.styleFrom(
                      backgroundColor: Colors.red.shade700,
                      foregroundColor: Colors.white,
                    )
                  : null,
              onPressed: onPressed,
              child: child,
            ),
    );
  }
}

class StatusBanner extends StatelessWidget {
  const StatusBanner({
    super.key,
    required this.icon,
    required this.title,
    required this.color,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: subtitle == null ? title : '$title. $subtitle',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: color.withAlpha(32),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: color, width: 2),
        ),
        child: Row(
          children: [
            Icon(icon, size: 48, color: color),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 22, fontWeight: FontWeight.w700)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(subtitle!, style: const TextStyle(fontSize: 16)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
