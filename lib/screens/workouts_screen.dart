import 'package:flutter/material.dart';

import '../core/kidmove.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import '../services/repo.dart';

/// Родитель: итоги зарядки KidMove на телефоне ребёнка. Только цифры, видео не хранится.
class WorkoutsScreen extends StatefulWidget {
  const WorkoutsScreen({super.key, this.names = const {}});

  /// childUid -> имя (если детей несколько, имя показывается у каждой тренировки).
  final Map<String, String> names;

  @override
  State<WorkoutsScreen> createState() => _WorkoutsScreenState();
}

class _WorkoutsScreenState extends State<WorkoutsScreen> {
  late final Stream<List<WorkoutRecord>> _s = Repo.parentWorkouts();

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    return Scaffold(
      appBar: AppBar(title: const Text('Зарядка')),
      body: StreamBuilder<List<WorkoutRecord>>(
        stream: _s,
        builder: (context, snap) {
          if (snap.hasError) return Padding(padding: const EdgeInsets.all(24), child: ErrorText('Ошибка: ${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final list = snap.data!;
          if (list.isEmpty) {
            return const EmptyState(
              icon: Icons.directions_run_rounded,
              tone: Tone.accent,
              title: 'Тренировок пока не было',
              text: 'На телефоне ребёнка откройте «Зарядка» и пройдите любое упражнение. '
                  'Здесь появятся очки, повторы и время. Видео с камеры не сохраняется.',
            );
          }
          final weekAgo = DateTime.now().subtract(const Duration(days: 7));
          final week = list.where((w) => w.createdAt == null || w.createdAt!.isAfter(weekAgo)).toList();
          final weekMin = (week.fold<int>(0, (a, w) => a + w.seconds) / 60).round();
          final many = widget.names.length > 1;

          final children = <Widget>[
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: _Stat(value: '${week.length}', label: 'тренировок за 7 дней')),
                const SizedBox(width: 10),
                Expanded(child: _Stat(value: '$weekMin', label: 'минут движения за 7 дней')),
                const SizedBox(width: 10),
                Expanded(child: _Stat(value: '${week.where((w) => w.record).length}', label: 'новых рекордов')),
              ]),
            ),
          ];
          String? day;
          for (final w in list) {
            final d = dayLabel(w.createdAt);
            if (d != day) {
              children.add(GroupLabel(d));
              day = d;
            }
            children.add(_WorkoutTile(w: w, childName: many ? widget.names[w.childUid] : null));
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              Text('Итоги игры-зарядки KidMove на телефоне ребёнка. Видео с камеры не записывается и не отправляется.',
                  style: TextStyle(fontSize: 14, color: p.muted)),
              const SizedBox(height: 14),
              ...children,
              const SizedBox(height: 16),
              const InfoNote(
                icon: Icons.health_and_safety_outlined,
                text: 'Зарядка не заменяет занятия со специалистом. Углы измеряются камерой приблизительно. '
                    'Если ребёнку больно, остановите упражнение.',
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        Text(label, style: TextStyle(fontSize: 12, color: p.muted)),
      ]),
    );
  }
}

class _WorkoutTile extends StatelessWidget {
  const _WorkoutTile({required this.w, this.childName});
  final WorkoutRecord w;
  final String? childName;

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    final ex = moveExercise(w.exercise);
    final side = sidedExercises.contains(w.exercise) ? moveModes[w.mode] : null;
    final best = w.unit == 's' ? 'удержание ${w.maxAmplitude.toStringAsFixed(1)} с' : 'амплитуда ${w.maxAmplitude.round()}°';
    final stars = '★' * w.stars.clamp(0, 3) + '☆' * (3 - w.stars.clamp(0, 3));
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Container(
              width: 50,
              height: 50,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: p.accentSoft, borderRadius: BorderRadius.circular(16)),
              child: Text(ex.emoji, style: const TextStyle(fontSize: 26)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text([?childName, ex.title].join(' · '),
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                Text(
                  [
                    '${w.hits} ${ex.countLabel}',
                    fmtDuration(w.seconds),
                    best,
                    if (side != null) 'сторона: $side',
                  ].join(' · '),
                  style: TextStyle(fontSize: 13.5, color: p.muted),
                ),
                const SizedBox(height: 4),
                Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(stars, semanticsLabel: 'звёзд: ${w.stars} из 3', style: TextStyle(fontSize: 16, color: p.warn)),
                  if (w.record) const StatusPill(text: 'Новый рекорд', tone: Tone.ok),
                ]),
              ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('${w.score}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              Text('очков', style: TextStyle(fontSize: 12, color: p.muted)),
              if (w.createdAt != null) Text(fmtTime(w.createdAt!), style: TextStyle(fontSize: 12, color: p.muted)),
            ]),
          ]),
        ),
      ),
    );
  }
}
