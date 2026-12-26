/// Progress, Badges, Triggers and Journal (js/features/progress.js, css/progress.css): the days smoke-free
/// over a 12-week calendar and the last 14 days as a chart; the badges and how far each has got; what sets
/// off cravings and at what time; and every event, newest first, each with its delete button.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' hide Badge;

import '../core/core.dart';
import '../core/model.dart';
import 'icons.dart';
import 'medal.dart';
import 'scope.dart';
import 'sub_page.dart';
import 'theme.dart';
import 'toast.dart';
import 'today.dart' show isolate;
import 'widgets.dart';

const _white = Color(0xFFFFFFFF);

/// A day with a slip, on the calendar and its legend.
const _slip = Color(0xFFFF7A5F);

/// A panel's heading (h2): 19 px, balanced.
Widget _heading(BuildContext context, String text, String id) => Semantics(
      header: true,
      child: BalancedText(text,
          key: Key(id), textAlign: TextAlign.start, style: display(context, 19, color: NafasColors.of(context).ink)),
    );

/// Your progress (#progress): the days smoke-free over 12 weeks of days, then the last 14 days.
class ProgressPage extends StatelessWidget {
  const ProgressPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = NafasScope.of(context).store;
    final p = store.profile!, now = store.now();
    final s = computeStats(p, store.events, now);
    return NafasPage(
      id: 'progress',
      hero: _ProgressHero(days: s.d, words: daysLabelKey(s), weeks: calendar(p, store.events, now)),
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 20),
          child: _ChartPanel(series: dailySeries(store.events, now)),
        ),
      ],
    );
  }
}

/// The band (.hero .pgGrid): the days, the legend and the calendar.
class _ProgressHero extends StatelessWidget {
  const _ProgressHero({required this.days, required this.words, required this.weeks});

  final int days;

  /// The key of the words after the day word (daysLabelKey).
  final String words;
  final List<List<CalDay>> weeks;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    return BandBackground(
      key: const Key('pgHero'),
      child: Padding(
        padding: gutters(context).copyWith(top: 10, bottom: 58),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 18, children: [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
            _Days(days: days, words: words),
            _Legend(key: const Key('pgLegend'), color: c.bMuted, items: [
              ('clean', c.mint, context.t('prog.legendClean')),
              ('slip', _slip, context.t('prog.legendSlip')),
              ('before', const Color.fromRGBO(255, 255, 255, .14), context.t('prog.legendBefore')),
            ]),
          ]),
          _Calendar(weeks: weeks),
        ]),
      ),
    );
  }
}

/// .pgBig: the number of days, big, and "days smoke-free" (or "on your way" after a slip, [words]) on its
/// baseline, or under it when the line is too short for both (flex-wrap, 10 px apart).
class _Days extends StatelessWidget {
  const _Days({required this.days, required this.words});

  final int days;
  final String words;

  @override
  Widget build(BuildContext context) {
    final big = display(context, (MediaQuery.sizeOf(context).width * .13).clamp(48, 72),
        tracking: -.04, height: 1, rtlHeight: null, color: NafasColors.of(context).mint);
    final small = display(context, 18,
        weight: FontWeight.w500,
        tracking: 0,
        height: displayNormal(18),
        rtlHeight: displayNormalArabic(18),
        color: _white);
    final number = context.fmtInt(days), unit = '${context.dayWord(days)} ${context.t(words)}';
    return LayoutBuilder(builder: (context, box) {
      final n = Text(number, key: const Key('pgDays'), style: big);
      final u = Text(unit, key: const Key('pgUnit'), style: small);
      if (textWidth(context, number, big) + 10 + textWidth(context, unit, small) <= box.maxWidth) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          spacing: 10,
          children: [n, Flexible(child: u)],
        );
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [n, u]);
    });
  }
}

/// .legend: a 12 px swatch and its name for each colour, 16 px apart, wrapping 16 px under itself.
class _Legend extends StatelessWidget {
  const _Legend({super.key, required this.color, required this.items});

  /// The names' colour.
  final Color color;

  /// Each colour's id (for its keys), swatch and name.
  final List<(String, Color, String)> items;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 16, runSpacing: 16, children: [
        for (final (id, swatch, name) in items)
          Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
            DecoratedBox(
              key: Key('sw-$id'),
              decoration: BoxDecoration(color: swatch, borderRadius: const BorderRadius.all(Radius.circular(3))),
              child: const SizedBox.square(dimension: 12),
            ),
            Flexible(child: Text(name, key: Key('lg-$id'), style: text(context, 14, color: color))),
          ]),
      ]);
}

/// .cal: 12 weeks from Monday, a column each, left to right in every language; a month's name over the
/// week it starts in, Monday, Wednesday and Friday at the start of their rows. Screen readers hear its
/// name (role="img").
class _Calendar extends StatelessWidget {
  const _Calendar({required this.weeks});

  final List<List<CalDay>> weeks;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final scope = NafasScope.of(context);
    final lang = scope.store.lang;
    final label = text(context, 13, color: c.bMuted, height: 1);
    CalDay? firstOf(int w) => w < weeks.length ? weeks[w].where((d) => d.date.day == 1).firstOrNull : null;
    // The first column names its own month too, unless the second starts one (the two would run together).
    final months = <String?>[
      for (var i = 0; i < weeks.length; i++)
        switch (firstOf(i) ?? (i == 0 && firstOf(1) == null ? weeks[0][0] : null)) {
          final d? => scope.formats.month(d.date.millisecondsSinceEpoch, lang),
          null => null,
        },
    ];
    final days = [
      for (var r = 0; r < 7; r++)
        r.isEven && r < 6 ? scope.formats.weekday(weeks[0][r].date.millisecondsSinceEpoch, lang) : null,
    ];
    // The first column is as wide as the longest day's name, and 4 px more (padding-inline-end).
    final first = days.fold(0.0, (w, s) => s == null ? w : math.max(w, textWidth(context, s, label))) + 4;
    const gap = SizedBox(width: 4);
    return Align(
      alignment: AlignmentDirectional.topStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Semantics(
          key: const Key('cal'),
          container: true,
          image: true,
          label: context.t('prog.calendar'),
          child: ExcludeSemantics(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: LayoutBuilder(builder: (context, box) {
                final cw = math.max(0.0, (box.maxWidth - first - 48) / 12);
                return SizedBox(
                  width: box.maxWidth,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
                    Row(children: [
                      SizedBox(width: first),
                      for (var i = 0; i < weeks.length; i++) ...[
                        gap,
                        SizedBox(
                          width: cw,
                          child: months[i] == null
                              ? null
                              : Text(months[i]!,
                                  key: Key('mo-$i'), softWrap: false, overflow: TextOverflow.visible, style: label),
                        ),
                      ],
                    ]),
                    for (var r = 0; r < 7; r++)
                      Row(children: [
                        SizedBox(
                          width: first,
                          child: days[r] == null
                              ? null
                              : Padding(
                                  padding: const EdgeInsets.only(right: 4),
                                  child: Text(days[r]!,
                                      key: Key('wd-$r'),
                                      softWrap: false,
                                      overflow: TextOverflow.visible,
                                      style: label),
                                ),
                        ),
                        for (final w in weeks) ...[gap, _Day(day: w[r], size: cw)],
                      ]),
                  ]),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

/// A day on the calendar (.cell): mint when smoke-free, red with a slip, faint before quitting, a faint
/// line round it when still to come; today has a white ring 2 px wide, 1 px out.
class _Day extends StatelessWidget {
  const _Day({required this.day, required this.size});

  final CalDay day;
  final double size;

  @override
  Widget build(BuildContext context) {
    const round = BorderRadius.all(Radius.circular(5));
    final cell = DecoratedBox(
      key: Key('cell-${day.key}'),
      decoration: switch (day.state) {
        'future' => BoxDecoration(border: Border.all(color: const Color.fromRGBO(255, 255, 255, .1)), borderRadius: round),
        'clean' => BoxDecoration(color: NafasColors.of(context).mint, borderRadius: round),
        'slip' => const BoxDecoration(color: _slip, borderRadius: round),
        _ => const BoxDecoration(color: Color.fromRGBO(255, 255, 255, .07), borderRadius: round),
      },
      child: SizedBox.square(dimension: size),
    );
    return SizedBox.square(
      key: Key('day-${day.key}'),
      dimension: size,
      child: !day.today
          ? cell
          : Stack(clipBehavior: Clip.none, children: [
              cell,
              const Positioned(
                left: -1,
                top: -1,
                right: -1,
                bottom: -1,
                child: DecoratedBox(
                  key: Key('todayRing'),
                  decoration: BoxDecoration(
                    border: Border.fromBorderSide(
                        BorderSide(color: _white, width: 2, strokeAlign: BorderSide.strokeAlignOutside)),
                    borderRadius: BorderRadius.all(Radius.circular(6)),
                  ),
                ),
              ),
            ]),
    );
  }
}

/// The last 14 days (C.dailySeries): cravings beaten above the line, slips under it, each with its number,
/// and the day of the month under each; today's in bold. Left to right in every language.
class _ChartPanel extends StatelessWidget {
  const _ChartPanel({required this.series});

  final List<DayRow> series;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final maxR = series.fold(0, (m, d) => math.max(m, d.resisted));
    final maxS = series.fold(0, (m, d) => math.max(m, d.slips));
    // 150 px for the most cravings and the most slips in a day together.
    final unit = 150 / math.max(1, maxR + maxS);
    final upH = math.max(maxR > 0 ? 30 : 20, (maxR * unit).round()) + 20.0;
    final dnH = maxS > 0 ? (maxS * unit).round() + 4.0 : 4.0;
    return Panel(key: const Key('chartPanel'), children: [
      _heading(context, context.t('prog.chart'), 'chartTitle'),
      _Legend(color: c.muted, items: [
        ('resisted', c.teal, context.t('prog.chartResisted')),
        ('slips', c.coral, context.t('prog.chartSlips')),
      ]),
      Directionality(
        textDirection: TextDirection.ltr,
        child: Row(key: const Key('chart'), spacing: 3, children: [
          for (final d in series)
            Expanded(
                child: _ChartDay(day: d, unit: unit, upH: upH, dnH: dnH, today: identical(d, series.last))),
        ]),
      ),
    ]);
  }
}

/// A day of the chart (.col): its cravings beaten (.up), its slips (.dn) and the day of the month (.dl).
class _ChartDay extends StatelessWidget {
  const _ChartDay({required this.day, required this.unit, required this.upH, required this.dnH, required this.today});

  final DayRow day;
  final double unit, upH, dnH;
  final bool today;

  /// The line height of a bar's number (13 px x 1.3), which a bar under the line gives way to.
  static const _numberH = 16.9;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final k = day.key;
    final number = text(context, 13, weight: FontWeight.w600, height: 1.3, color: c.ink);
    return LayoutBuilder(key: Key('col-$k'), builder: (context, box) {
      // 70 % of the column and at most 22 px wide.
      final barW = math.min(22.0, box.maxWidth * .7);
      Widget bar(String key, double h, BorderRadius round, Color color) => DecoratedBox(
            key: Key(key),
            decoration: BoxDecoration(color: color, borderRadius: round),
            child: SizedBox(width: barW, height: h),
          );
      // A bar under the line shrinks to leave its number room, as a flex item whose content is empty would.
      final dn = math.max(0.0, math.min((day.slips * unit).roundToDouble(), dnH - 1 - _numberH));
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          key: Key('up-$k'),
          height: upH,
          child: day.resisted == 0
              ? null
              : Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Text('${day.resisted}', key: Key('upN-$k'), style: number),
                  bar('upBar-$k', (day.resisted * unit).roundToDouble(),
                      const BorderRadius.vertical(top: Radius.circular(5), bottom: Radius.circular(2)), c.teal),
                ]),
        ),
        DecoratedBox(
          key: Key('dn-$k'),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: c.line))),
          child: SizedBox(
            height: dnH,
            child: day.slips == 0
                ? null
                : Stack(clipBehavior: Clip.none, children: [
                    Positioned(
                      top: 1,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: bar('dnBar-$k', dn,
                            const BorderRadius.vertical(top: Radius.circular(2), bottom: Radius.circular(5)), c.coral),
                      ),
                    ),
                    Positioned(
                      top: 1 + dn,
                      left: 0,
                      right: 0,
                      child: Center(child: Text('${day.slips}', key: Key('dnN-$k'), style: number)),
                    ),
                  ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            '${day.date.day}',
            key: Key('dl-$k'),
            textAlign: TextAlign.center,
            softWrap: false,
            overflow: TextOverflow.visible,
            style: text(context, 13,
                    weight: today ? FontWeight.w700 : FontWeight.w400, color: today ? c.ink : c.muted)
                .copyWith(fontFeatures: tabular),
          ),
        ),
      ]);
    });
  }
}

/// Badges (#badges): how many are earned, and each badge's medal and name (renderBadges).
class BadgesPage extends StatelessWidget {
  const BadgesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = NafasScope.of(context).store;
    final c = NafasColors.of(context);
    final list = badges(computeStats(store.profile!, store.events, store.now()));
    return NafasPage(id: 'badges', children: [
      Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Panel(key: const Key('badgesPanel'), children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(context.t('prog.earned', {'n': list.where((b) => b.earned).length, 'total': list.length}),
                key: const Key('earned'), style: text(context, 16, color: c.muted)),
          ),
          _BadgeGrid(key: const Key('badgeGrid'), badges: list),
        ]),
      ),
    ]);
  }
}

/// .badges: as many columns of at least 84 px as fit, 8 px apart; rows 16 px apart, each as tall as its
/// tallest badge.
class _BadgeGrid extends StatelessWidget {
  const _BadgeGrid({super.key, required this.badges});

  final List<BadgeState> badges;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final n = math.max(1, ((box.maxWidth + 8) / 92).floor());
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
          for (var i = 0; i < badges.length; i += n)
            EvenRow(gap: 8, children: [
              for (var j = i; j < i + n; j++) j < badges.length ? _BadgeTile(badge: badges[j]) : const SizedBox.shrink(),
            ]),
        ]);
      });
}

/// .badge: the medal and the badge's name under it, grey until earned. In a row made taller by a longer
/// name, the room left goes half under the medal and half under the name (a grid's auto rows stretch).
class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.badge});

  final BadgeState badge;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final name = Text(context.t('bd.${badge.id}'),
        key: Key('badgeL-${badge.id}'),
        textAlign: TextAlign.center,
        style: text(context, 13, height: 1.25, color: badge.earned ? c.ink : c.muted));
    return LayoutBuilder(
      key: Key('badge-${badge.id}'),
      builder: (context, box) => Column(
        mainAxisSize: box.hasBoundedHeight ? MainAxisSize.max : MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: CustomPaint(key: Key('medal-${badge.id}'), size: const Size.square(64), painter: MedalPainter(badge, c)),
          ),
          const SizedBox(height: 8),
          if (box.hasBoundedHeight) Expanded(child: Center(child: name)) else name,
        ],
      ),
    );
  }
}

/// What sets off your cravings (#triggers): cravings beaten and slips by trigger, most first, the plan for
/// the first, and at what time of day they come (renderTriggers).
class TriggersPage extends StatelessWidget {
  const TriggersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = NafasScope.of(context).store;
    final c = NafasColors.of(context);
    final quitAt = store.profile!.quitAt;
    final stats = triggerStats(store.events, quitAt);
    final hours = hourStats(store.events, quitAt);
    final total = hours.fold(0, (a, n) => a + n);
    return NafasPage(id: 'triggers', children: [
      Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Panel(key: const Key('trigPanel'), children: [
          if (stats.isEmpty)
            Text(context.t('prog.trigEmpty'), key: const Key('trigEmpty'), style: text(context, 16, color: c.muted)),
          // Empty, the list still keeps its place in the panel.
          _TriggerBars(key: const Key('tbars'), stats: stats),
          if (stats.isNotEmpty) _Plan(trigger: stats.first.id),
        ]),
      ),
      if (total > 0) Padding(padding: const EdgeInsets.only(top: 14), child: _HourPanel(hours: hours, total: total)),
    ]);
  }
}

/// .tbars: a row per trigger, its icon and name, a bar of cravings beaten then slips (the most at full
/// length), and how many in all.
class _TriggerBars extends StatelessWidget {
  const _TriggerBars({super.key, required this.stats});

  final List<TriggerStat> stats;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final most = stats.fold(1, (m, x) => math.max(m, x.total));
    final em = MediaQuery.textScalerOf(context).scale(16);
    final name = text(context, 15, weight: FontWeight.w500, color: c.ink);
    // Digits, drawn in the display font in every language: its normal line height, 19 px.
    final count = display(context, 15, tracking: 0, height: displayNormal(15), rtlHeight: null, color: c.ink)
        .copyWith(fontFeatures: tabular);
    return LayoutBuilder(builder: (context, box) {
      // grid-template-columns: minmax(0, 9em) minmax(0, 1fr) 2.2em, 10 px apart.
      final countW = 2.2 * em;
      final nameW = math.min(9 * em, math.max(0.0, box.maxWidth - countW - 20));
      final barW = math.max(0.0, box.maxWidth - nameW - countW - 20);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
        for (final x in stats)
          Row(key: Key('tb-${x.id}'), spacing: 10, children: [
            SizedBox(
              width: nameW,
              child: Row(spacing: 6, children: [
                Svg(Glyph.triggers[x.id]!, key: Key('tbI-${x.id}'), size: 18, color: c.ink),
                Flexible(
                  child: Text(context.t('trig.${x.id}'),
                      key: Key('tbN-${x.id}'),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: name),
                ),
              ]),
            ),
            DecoratedBox(
              key: Key('tbB-${x.id}'),
              decoration: BoxDecoration(color: c.soft, borderRadius: const BorderRadius.all(Radius.circular(7))),
              child: ClipRRect(
                borderRadius: const BorderRadius.all(Radius.circular(7)),
                child: SizedBox(
                  width: barW,
                  height: 14,
                  child: Row(children: [
                    DecoratedBox(
                      key: Key('tbC-${x.id}'),
                      decoration: BoxDecoration(color: c.teal),
                      child: SizedBox(width: barW * x.cravings / most, height: 14),
                    ),
                    DecoratedBox(
                      key: Key('tbS-${x.id}'),
                      decoration: BoxDecoration(color: c.coral),
                      child: SizedBox(width: barW * x.slips / most, height: 14),
                    ),
                  ]),
                ),
              ),
            ),
            SizedBox(
              width: countW,
              child: Text('${x.total}', key: Key('tbT-${x.id}'), textAlign: TextAlign.end, style: count),
            ),
          ]),
      ]);
    });
  }
}

/// .plan: what to try against the trigger that comes up most.
class _Plan extends StatelessWidget {
  const _Plan({required this.trigger});

  final String trigger;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    return DecoratedBox(
      key: const Key('planBox'),
      decoration: BoxDecoration(color: c.soft, borderRadius: const BorderRadius.all(Radius.circular(16))),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 4, children: [
          Text('${context.t('prog.plan')} · ${context.t('trig.$trigger')}',
              key: const Key('planL'), style: text(context, 14, weight: FontWeight.w600, color: c.muted)),
          Text(context.t('plan.$trigger'),
              key: const Key('planT'),
              style: display(context, 16, weight: FontWeight.w500, tracking: 0, height: 1.45, color: c.ink)),
        ]),
      ),
    );
  }
}

/// When cravings hit (#hourPanel): the cravings and slips of each hour of the day as 24 bars, left to right
/// in every language; from 3 events the busiest hour stands out and is named.
class _HourPanel extends StatelessWidget {
  const _HourPanel({required this.hours, required this.total});

  final List<int> hours;
  final int total;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final scope = NafasScope.of(context);
    final top = hours.reduce(math.max), peak = hours.indexOf(top);
    String at(int h) =>
        isolate(context, scope.formats.hourMinute(DateTime(2026, 1, 1, h).millisecondsSinceEpoch, scope.store.lang));
    final small = text(context, 12, color: c.muted);
    return Panel(key: const Key('hourPanel'), children: [
      _heading(context, context.t('prog.hours'), 'hoursTitle'),
      Semantics(
        container: true,
        image: true,
        label: context.t('prog.hours'),
        child: ExcludeSemantics(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: DecoratedBox(
              key: const Key('hrs'),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
              child: SizedBox(
                height: 96,
                child: Padding(
                  // The line under the bars is inside the 96 px.
                  padding: const EdgeInsets.only(bottom: 1),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, spacing: 2, children: [
                    for (var h = 0; h < 24; h++)
                      Expanded(
                        child: DecoratedBox(
                          key: Key('hr-$h'),
                          decoration: BoxDecoration(
                            color: h == peak && total >= 3 ? c.teal2 : c.teal.withValues(alpha: .55),
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                          ),
                          child: SizedBox(height: math.max(2.0, hours[h] / top * 95)),
                        ),
                      ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
      ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Row(key: const Key('hrsL'), children: [
              for (final (i, h) in const [0, 6, 12, 18].indexed)
                Expanded(
                  child: Text(at(h), key: Key('hrL-$i'), softWrap: false, overflow: TextOverflow.visible, style: small),
                ),
            ]),
          ),
        ),
      ),
      // Under 3 events the line stays, empty.
      if (total >= 3)
        Text(context.t('prog.peak', {'h': at(peak)}), key: const Key('peak'), style: text(context, 14, color: c.muted))
      else
        const SizedBox.shrink(),
    ]);
  }
}

/// The journal (#journal): every event but the daily promises, the 80 newest first, each with a delete
/// button; Undo puts a deleted one back (renderJournal).
class JournalPage extends StatelessWidget {
  const JournalPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = NafasScope.of(context).store;
    final c = NafasColors.of(context);
    final all = [...store.events.where((e) => e.type != 'pledge')];
    // Newest first; those at the same time keep their order (a stable sort, as the web app's).
    final order = [for (var i = 0; i < all.length; i++) i]
      ..sort((a, b) => all[a].at != all[b].at ? all[b].at.compareTo(all[a].at) : a - b);
    final shown = [for (final i in order.take(80)) all[i]];
    return NafasPage(id: 'journal', children: [
      Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Panel(key: const Key('journalPanel'), children: [
          if (shown.isEmpty)
            Text(context.t('prog.empty'), key: const Key('journalEmpty'), style: text(context, 16, color: c.muted)),
          Column(key: const Key('journalList'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < shown.length; i++) _JournalRow(event: shown[i], last: i == shown.length - 1),
          ]),
        ]),
      ),
    ]);
  }
}

/// An event in the journal: a dot of its kind, what it was and when, and the delete button.
class _JournalRow extends StatelessWidget {
  const _JournalRow({required this.event, required this.last});

  final Event event;

  /// The last row has no line under it.
  final bool last;

  /// Takes the event out at once, everywhere; the toast's Undo puts it back in time order.
  static void _delete(BuildContext context, Event e) {
    final scope = NafasScope.read(context);
    final store = scope.store;
    String t(String key) => scope.i18n.t(store.lang, key);
    unawaited(store.removeEvent(e.id));
    showToast(context, t('toast.deleted'), action: (label: t('toast.undo'), onTap: () => unawaited(store.putBack(e))));
  }

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final e = event;
    final what = switch (e.type) {
      'slip' => context.t('ev.slip', {'n': (e.count ?? 0) == 0 ? 1 : e.count}),
      'move' => context.t('ev.move', {'name': context.t('r.${e.kind}')}),
      _ => context.t('ev.${e.type}'),
    };
    final trigger = e.trigger ?? '';
    final dot = switch (e.type) {
      'slip' => c.coral,
      'restart' => c.muted,
      'move' => const Color(0xFF6A5ACD),
      _ => c.teal,
    };
    return DecoratedBox(
      key: Key('ev-${e.id}'),
      decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: c.line))),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          // 6 px above and under, and the line's 1 px.
          padding: EdgeInsets.only(top: 6, bottom: last ? 6 : 7),
          child: Row(spacing: 12, children: [
            DecoratedBox(
              key: Key('k-${e.id}'),
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
              child: const SizedBox.square(dimension: 10),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(trigger.isEmpty ? what : '$what · ${context.t('trig.$trigger')}',
                    key: Key('evT-${e.id}'), style: text(context, 16, color: c.ink)),
                Text(context.fmtDateTime(e.at), key: Key('evD-${e.id}'), style: text(context, 14, color: c.muted)),
              ]),
            ),
            Pressable(
              key: Key('del-${e.id}'),
              onTap: () => _delete(context, e),
              radius: const BorderRadius.all(Radius.circular(12)),
              child: Semantics(
                label: context.t('prog.delete'),
                child: SizedBox.square(dimension: 44, child: Center(child: Svg(Glyph.bin, size: 20, color: c.muted))),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
