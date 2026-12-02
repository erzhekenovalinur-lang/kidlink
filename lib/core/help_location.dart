import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/repo.dart';
import 'theme.dart';
import 'ui.dart';

/// Ссылка на точку в Google Картах (откроется приложение карт или браузер).
Uri mapUri(double lat, double lng) => Uri.parse(
    'https://www.google.com/maps/search/?api=1&query=${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)}');

Future<void> openMap(BuildContext context, double lat, double lng) async {
  var ok = false;
  try {
    ok = await launchUrl(mapUri(lat, lng), mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok && context.mounted) {
    toast(context, 'Не удалось открыть карты. Координаты: ${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}');
  }
}

/// «точность ~20 м · определено в 14:32» (или с датой, если не сегодня).
String locationCaption(EventRecord e) {
  final parts = <String>[];
  final acc = e.locAcc;
  if (acc != null && acc > 0) {
    parts.add(acc >= 1000 ? 'точность ~${(acc / 1000).toStringAsFixed(1)} км' : 'точность ~${acc.round()} м');
  }
  final at = e.locAt;
  if (at != null) {
    final now = DateTime.now();
    final sameDay = at.year == now.year && at.month == now.month && at.day == now.day;
    parts.add('определено ${sameDay ? 'в ${fmtTime(at)}' : fmtDateTime(at)}');
  }
  return parts.join(' · ');
}

/// Блок «Где ребёнок» для сигнала «Нужна помощь». Пустой, если места нет.
class HelpLocationInfo extends StatelessWidget {
  const HelpLocationInfo({super.key, required this.e, this.big = false});
  final EventRecord e;

  /// Крупная кнопка (в красной плашке на главной) или компактная (в ленте событий).
  final bool big;

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    if (!e.hasLocation) {
      if (!big) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(children: [
          Icon(Icons.location_off_rounded, size: 18, color: p.muted),
          const SizedBox(width: 6),
          Expanded(
            child: Text('Место не пришло: геолокация на телефоне ребёнка выключена или не разрешена.',
                style: TextStyle(fontSize: 13, color: p.muted)),
          ),
        ]),
      );
    }
    final caption = locationCaption(e);
    void open() => openMap(context, e.lat!, e.lng!);
    if (big) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 10),
        Row(children: [
          Icon(Icons.location_on_rounded, size: 20, color: p.danger),
          const SizedBox(width: 6),
          Expanded(
            child: Text('Где был телефон${caption.isEmpty ? '' : ': $caption'}',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          ),
        ]),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: p.danger,
            side: BorderSide(color: p.danger, width: 1.5),
            minimumSize: const Size.fromHeight(50),
          ),
          onPressed: open,
          icon: const Icon(Icons.map_rounded),
          label: const Text('Открыть на карте'),
        ),
      ]);
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Semantics(
        button: true,
        label: 'Открыть место на карте${caption.isEmpty ? '' : ', $caption'}',
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: open,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.location_on_rounded, size: 16, color: p.danger),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  'На карте${caption.isEmpty ? '' : ' · $caption'}',
                  style: TextStyle(
                      fontSize: 13, color: p.danger, fontWeight: FontWeight.w700, decoration: TextDecoration.underline),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
