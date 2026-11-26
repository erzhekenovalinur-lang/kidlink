import 'package:flutter/material.dart';

/// Типы событий распознавания. Идентификаторы совпадают с firestore.rules
/// и с категориями в EventDetector.kt.
class EventKind {
  const EventKind(this.id, this.title, this.icon, this.color);
  final String id;
  final String title;
  final IconData icon;
  final Color color;
}

const Map<String, EventKind> eventKinds = {
  'scream': EventKind('scream', 'Крик', Icons.campaign, Color(0xFFC62828)),
  'crying': EventKind('crying', 'Плач', Icons.sentiment_very_dissatisfied, Color(0xFFEF6C00)),
  'glass': EventKind('glass', 'Звук разбитого стекла', Icons.broken_image, Color(0xFFC62828)),
  'alarm': EventKind('alarm', 'Сирена или сигнализация', Icons.notifications_active, Color(0xFFC62828)),
  'gunshot': EventKind('gunshot', 'Громкий хлопок или выстрел', Icons.warning_amber, Color(0xFFB71C1C)),
  'impact': EventKind('impact', 'Сильный удар или грохот', Icons.report_problem, Color(0xFFEF6C00)),
  'test': EventKind('test', 'ТЕСТ (не результат распознавания)', Icons.science, Color(0xFF546E7A)),
};

EventKind kindOf(String type) =>
    eventKinds[type] ??
    const EventKind('unknown', 'Неизвестный тип', Icons.help_outline, Color(0xFF546E7A));
