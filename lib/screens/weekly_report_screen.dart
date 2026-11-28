import 'package:flutter/material.dart';

import '../core/event_types.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import '../services/repo.dart';

/// Отчёт «Как прошла неделя». Строится только из уже хранимых данных (события живут 30 дней,
/// сеансы: время и результат). Ничего нового не собирается.
class WeeklyReportScreen extends StatefulWidget {
  const WeeklyReportScreen({super.key});

  @override
  State<WeeklyReportScreen> createState() => _WeeklyReportScreenState();
}

class _WeeklyData {
  _WeeklyData(this.events, this.sessions);
  final List<EventRecord> events;
  final List<SessionRecord> sessions;
}

class _WeeklyReportScreenState extends State<WeeklyReportScreen> {
  static const _days = 7;
  late Future<_WeeklyData> _load = _fetch();

  Future<_WeeklyData> _fetch() async {
    final events = await Repo.parentEventsSince(_days);
    final from = DateTime.now().subtract(const Duration(days: _days));
    final sessions = (await Repo.parentSessions().first)
        .where((s) => s.createdAt != null && s.createdAt!.isAfter(from))
        .toList();
    return _WeeklyData(events, sessions);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Как прошла неделя')),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(() => _load = _fetch());
          await _load;
        },
        child: FutureBuilder<_WeeklyData>(
          future: _load,
          builder: (context, snap) {
            if (snap.hasError) {
              return ListView(padding: const EdgeInsets.all(24), children: [ErrorText('Ошибка: ${snap.error}')]);
            }
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            return _Report(data: snap.data!);
          },
        ),
      ),
    );
  }
}

class _Report extends StatelessWidget {
  const _Report({required this.data});
  final _WeeklyData data;

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = [for (var i = 6; i >= 0; i--) today.subtract(Duration(days: i))];

    final real = data.events.where((e) => !e.isTest && e.createdAt != null).toList();
    final sounds = real.where((e) => !isSignal(e.type)).toList();
    final checkins = real.where((e) => e.type == 'checkin').length;
    final helps = real.where((e) => e.type == 'help').length;
    final listened = data.sessions.where((s) => s.acceptedAt != null).length;

    final perDay = [
      for (final d in days)
        sounds.where((e) {
          final c = e.createdAt!;
          return c.year == d.year && c.month == d.month && c.day == d.day;
        }).length,
    ];
    final byType = <String, int>{};
    for (final e in sounds) {
      byType[e.type] = (byType[e.type] ?? 0) + 1;
    }
    final types = byType.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    final period = '${days.first.day} ${monthGen(days.first.month)} – ${days.last.day} ${monthGen(days.last.month)}';

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [
        Text(period, style: TextStyle(fontSize: 15, color: p.muted, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Text(_headline(sounds.length, helps),
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, height: 1.25)),
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.55,
          children: [
            _Stat(icon: Icons.graphic_eq_rounded, tone: Tone.brand, value: sounds.length, label: 'опасных звуков'),
            _Stat(icon: Icons.favorite_rounded, tone: Tone.ok, value: checkins, label: '«Всё хорошо»'),
            _Stat(icon: Icons.sos_rounded, tone: helps > 0 ? Tone.danger : Tone.muted, value: helps, label: '«Нужна помощь»'),
            _Stat(icon: Icons.hearing_rounded, tone: Tone.accent, value: listened, label: 'сеансов «Слушать»'),
          ],
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Опасные звуки по дням',
          icon: Icons.bar_chart_rounded,
          children: [
            _DayBars(days: days, counts: perDay),
            if (sounds.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(_timeOfDay(sounds), style: TextStyle(fontSize: 14, color: p.muted, height: 1.4)),
            ],
          ],
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Что слышала нейросеть',
          icon: Icons.insights_rounded,
          children: [
            if (types.isEmpty)
              Text('За неделю опасных звуков не было.', style: TextStyle(fontSize: 15, color: p.muted))
            else
              for (final t in types) _TypeRow(kind: kindOf(t.key), count: t.value, max: types.first.value),
          ],
        ),
        const SizedBox(height: 16),
        const InfoNote(
          text: 'Отчёт собран из событий, которые и так хранятся 30 дней. Пока мониторинг выключен, '
              'события не появляются, поэтому «ноль» не значит, что всё было спокойно. '
              'Тестовые события не учитываются.',
        ),
      ],
    );
  }

  static String _headline(int sounds, int helps) {
    if (helps > 0) return 'Ребёнок просил помощи: ${_times(helps)}. Обсудите, что случилось.';
    if (sounds == 0) return 'За неделю нейросеть не услышала опасных звуков.';
    if (sounds <= 3) return 'Спокойная неделя: всего ${_times(sounds, word: 'событие')}.';
    return 'За неделю ${_times(sounds, word: 'событие')}. Посмотрите, в какие дни их было больше.';
  }

  /// «1 раз / 2 раза / 5 раз» или «1 событие / 2 события / 5 событий».
  static String _times(int n, {String word = 'раз'}) {
    final m10 = n % 10, m100 = n % 100;
    final one = m10 == 1 && m100 != 11;
    final few = m10 >= 2 && m10 <= 4 && (m100 < 12 || m100 > 14);
    if (word == 'событие') return '$n ${one ? 'событие' : few ? 'события' : 'событий'}';
    return '$n ${few ? 'раза' : 'раз'}';
  }

  static String _timeOfDay(List<EventRecord> list) {
    const names = ['ночью (0–6)', 'утром (6–12)', 'днём (12–18)', 'вечером (18–24)'];
    final c = List.filled(4, 0);
    for (final e in list) {
      c[e.createdAt!.hour ~/ 6]++;
    }
    var best = 0;
    for (var i = 1; i < 4; i++) {
      if (c[i] > c[best]) best = i;
    }
    return 'Чаще всего ${names[best]}: ${_times(c[best], word: 'событие')}.';
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.tone, required this.value, required this.label});
  final IconData icon;
  final Tone tone;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Icon(icon, size: 22, color: tone.fg(p)),
        Text('$value', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, height: 1)),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: p.muted)),
      ]),
    );
  }
}

/// Столбики по дням: один ряд, один цвет (бренд). Подпись числа только у максимума,
/// остальное по нажатию (Tooltip). Сегодня выделено подписью.
class _DayBars extends StatelessWidget {
  const _DayBars({required this.days, required this.counts});
  final List<DateTime> days;
  final List<int> counts;

  static const _wd = ['пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'вс'];

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    final max = counts.fold<int>(0, (a, b) => b > a ? b : a);
    const h = 120.0;
    return Semantics(
      label: 'Опасные звуки по дням: ${[
        for (var i = 0; i < days.length; i++) '${_wd[days[i].weekday - 1]} ${counts[i]}'
      ].join(', ')}',
      excludeSemantics: true,
      child: Column(children: [
        SizedBox(
          height: h + 30,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < days.length; i++)
              Expanded(
                child: Tooltip(
                  triggerMode: TooltipTriggerMode.tap,
                  message: '${days[i].day} ${monthGen(days[i].month)}: ${counts[i]}',
                  child: Container(
                    color: Colors.transparent, // область нажатия шире столбика
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      if (max > 0 && counts[i] == max)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text('${counts[i]}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                        ),
                      Container(
                        height: counts[i] == 0 ? 3 : (counts[i] / max * h).clamp(6, h),
                        decoration: BoxDecoration(
                          color: counts[i] == 0 ? p.line : p.brand,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
        Container(height: 1, color: p.line),
        const SizedBox(height: 6),
        Row(children: [
          for (var i = 0; i < days.length; i++)
            Expanded(
              child: Text(
                i == days.length - 1 ? 'сег.' : _wd[days[i].weekday - 1],
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: i == days.length - 1 ? p.fg : p.muted,
                  fontWeight: i == days.length - 1 ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ),
        ]),
      ]),
    );
  }
}

class _TypeRow extends StatelessWidget {
  const _TypeRow({required this.kind, required this.count, required this.max});
  final EventKind kind;
  final int count;
  final int max;

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(children: [
        ToneIcon(kind.icon, tone: kind.tone, size: 40),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(kind.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
              Text('$count', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: max == 0 ? 0 : count / max,
                minHeight: 6,
                color: p.brand,
                backgroundColor: p.surface2,
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}
