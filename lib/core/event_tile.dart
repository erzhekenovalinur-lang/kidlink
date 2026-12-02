import 'package:flutter/material.dart';

import '../services/repo.dart';
import 'event_types.dart';
import 'help_location.dart';
import 'theme.dart';
import 'ui.dart';

/// Строка ленты событий (как EventItem на сайте). childName — когда детей несколько.
class EventTile extends StatelessWidget {
  const EventTile({super.key, required this.e, this.childName});
  final EventRecord e;
  final String? childName;

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    final k = kindOf(e.type);
    final pct = (e.confidence * 100).round();
    final unseen = !e.seen;
    final signal = isSignal(e.type);
    final help = e.type == 'help';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: help && unseen ? p.danger : unseen ? p.accent.withValues(alpha: .5) : p.line,
            width: unseen ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: unseen ? () => Repo.markSeen([e.id]) : null,
          child: Container(
            decoration: unseen
                ? BoxDecoration(border: Border(left: BorderSide(color: help ? p.danger : p.accent, width: 4)))
                : null,
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Row(children: [
              ToneIcon(k.icon, tone: k.tone, size: 46),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    if (e.isTest) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(6)),
                        child: Text('ТЕСТ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: p.muted)),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(e.isTest ? 'Тестовое событие' : k.title,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                    ),
                  ]),
                  const SizedBox(height: 3),
                  Text(
                    [
                      ?childName,
                      e.isTest
                          ? 'проверка доставки, не распознавание'
                          : signal
                              ? 'ребёнок нажал кнопку сам'
                              : 'уверенность $pct%',
                    ].join(' · '),
                    style: TextStyle(fontSize: 13, color: p.muted),
                  ),
                  if (help) HelpLocationInfo(e: e),
                  if (!e.isTest && !signal && e.label.isNotEmpty)
                    Text('Класс модели: ${e.label}', style: TextStyle(fontSize: 12, color: p.muted)),
                  if (!e.isTest && !signal) ...[
                    const SizedBox(height: 6),
                    SizedBox(
                      width: 110,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: e.confidence.clamp(0, 1),
                          minHeight: 5,
                          color: k.tone.fg(p),
                          backgroundColor: p.surface2,
                        ),
                      ),
                    ),
                  ],
                ]),
              ),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(e.createdAt != null ? fmtTime(e.createdAt!) : '…', style: TextStyle(fontSize: 14, color: p.muted)),
                if (unseen) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: p.accentSoft, borderRadius: BorderRadius.circular(999)),
                    child: Text('новое', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: p.accent)),
                  ),
                ],
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}
