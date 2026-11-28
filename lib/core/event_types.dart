import 'package:flutter/material.dart';

import 'ui.dart';

/// Типы событий: распознанные звуки, сигналы ребёнка и тест. Идентификаторы совпадают с firestore.rules
/// и с категориями в EventDetector.kt. Иконка и тон как на сайте (web/src/lib/eventTypes.ts).
class EventKind {
  const EventKind(this.id, this.title, this.icon, this.tone);
  final String id;
  final String title;
  final IconData icon;
  final Tone tone;
}

const Map<String, EventKind> eventKinds = {
  'scream': EventKind('scream', 'Крик', Icons.campaign_rounded, Tone.danger),
  'crying': EventKind('crying', 'Плач', Icons.sentiment_very_dissatisfied_rounded, Tone.accent),
  'glass': EventKind('glass', 'Звук разбитого стекла', Icons.broken_image_rounded, Tone.danger),
  'alarm': EventKind('alarm', 'Сирена или сигнализация', Icons.notifications_active_rounded, Tone.warn),
  'gunshot': EventKind('gunshot', 'Громкий хлопок или выстрел', Icons.warning_amber_rounded, Tone.danger),
  'impact': EventKind('impact', 'Сильный удар или грохот', Icons.report_problem_rounded, Tone.warn),
  'checkin': EventKind('checkin', 'Всё хорошо', Icons.favorite_rounded, Tone.ok),
  'help': EventKind('help', 'Нужна помощь', Icons.sos_rounded, Tone.danger),
  'test': EventKind('test', 'ТЕСТ (не результат распознавания)', Icons.science_rounded, Tone.muted),
};

/// Сигналы, которые ребёнок отправляет сам кнопкой (не распознавание звука).
const Set<String> signalTypes = {'checkin', 'help'};
bool isSignal(String type) => signalTypes.contains(type);

/// Типы, которые распознаёт нейросеть.
const List<String> soundTypes = ['scream', 'crying', 'glass', 'alarm', 'gunshot', 'impact'];

EventKind kindOf(String type) =>
    eventKinds[type] ?? const EventKind('unknown', 'Неизвестный тип', Icons.help_outline_rounded, Tone.muted);
