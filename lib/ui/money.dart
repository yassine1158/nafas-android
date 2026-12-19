/// The money page (js/features/money.js): what is saved, the year ahead as a chart, a goal to buy,
/// the packs not bought and the life won back. It counts again every 5 s while on screen.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../core/core.dart';
import '../core/model.dart';
import 'icons.dart';
import 'live.dart';
import 'pickers.dart';
import 'scope.dart';
import 'sub_page.dart';
import 'theme.dart';
import 'toast.dart';
import 'widgets.dart';

const _white = Color(0xFFFFFFFF);

/// What the year ahead holds at this pace: the rest of the first year, or a whole year's worth after it
/// (money.js yearMoney).
double yearMoney(Profile p, Stats s) {
  final rate = p.perDay * p.packPrice / p.perPack, el = s.elapsedMs / kDay;
  return el < 365 ? s.money + rate * (365 - el) : rate * 365;
}

class MoneyPage extends StatelessWidget {
  const MoneyPage({super.key});

  @override
  Widget build(BuildContext context) => Live(
        period: const Duration(seconds: 5),
        builder: (context) {
          final store = NafasScope.of(context).store;
          final p = store.profile!;
          final s = computeStats(p, store.events, store.now());
          final year = context.t('home.year', {'money': context.money(yearMoney(p, s))});
          return NafasPage(
            id: 'money',
            hero: _Hero(saved: context.money(s.money), year: year),
            children: [
              for (final (i, w) in [
                _ChartPanel(profile: p, events: store.events, stats: s, year: year),
                _GoalPanel(profile: p, stats: s, at: store.now()),
                _PacksPanel(packs: s.cigsAvoided / p.perPack, perPack: p.perPack),
                _LifePanel(stats: s),
              ].indexed)
                Padding(padding: EdgeInsets.only(top: i == 0 ? 20 : 14), child: w),
            ],
          );
        },
      );
}

/// .lbl: a small bold heading in the muted colour.
Widget _label(BuildContext context, String words, {Color? color}) =>
    Text(words, style: text(context, 14, weight: FontWeight.w600, color: color ?? NafasColors.of(context).muted));

/// .pnum: a big number in teal.
TextStyle _big(BuildContext context) =>
    display(context, (MediaQuery.sizeOf(context).width * .1).clamp(36, 48), color: NafasColors.of(context).teal,
        tracking: -.035, height: 1, rtlHeight: null);

/// .note: a small muted line.
TextStyle _note(BuildContext context) => text(context, 14, color: NafasColors.of(context).muted);

/// The band (.hero.mnHero): what is saved so far, big, and the year ahead.
class _Hero extends StatelessWidget {
  const _Hero({required this.saved, required this.year});

  final String saved, year;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    return BandBackground(
      child: Padding(
        padding: gutters(context).copyWith(top: 12, bottom: 40),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
          _label(context, context.t('home.saved'), color: c.bMuted),
          FitText(
            saved,
            key: const Key('saved'),
            style: display(context, (MediaQuery.sizeOf(context).width * .13).clamp(46, 72),
                color: _white, tracking: -.035, height: 1, rtlHeight: null),
          ),
          Text(year, key: const Key('year'), style: text(context, 15, color: c.bMuted)),
        ]),
      ),
    );
  }
}

/// The money over the first year (or more): solid where it happened, dashed where it is heading.
class _ChartPanel extends StatelessWidget {
  const _ChartPanel({required this.profile, required this.events, required this.stats, required this.year});

  final Profile profile;
  final List<Event> events;
  final Stats stats;
  final String year;

  @override
  Widget build(BuildContext context) => Panel(children: [
        Padding(padding: const EdgeInsets.only(top: 6), child: _label(context, context.t('home.chart'))),
        // role="img", named by the year line (#moneyCap).
        Semantics(
          key: const Key('moneyChart'),
          container: true,
          image: true,
          label: year,
          child: SizedBox(
            height: 180,
            child: CustomPaint(
              painter: MoneyChartPainter(
                profile: profile,
                events: events,
                stats: stats,
                words: {for (final k in ['bd.d30', 'bd.d180', 'bd.d365', 'home.today']) k: context.t(k)},
                money: context.money,
                colors: NafasColors.of(context),
                textScaler: MediaQuery.textScalerOf(context),
              ),
            ),
          ),
        ),
      ]);
}

/// A day line under the chart: its x, its words' key and which end of the words is at x.
class ChartMark {
  const ChartMark(this.x, this.key, this.anchor);
  final double x;
  final String key;

  /// 'start', 'middle' or 'end' (SVG's text-anchor, left to right).
  final String anchor;
}

/// Where drawMoney's lines go in a [w] x [h] box (money.js drawMoney).
class MoneyChart {
  const MoneyChart({
    required this.past,
    required this.now,
    required this.end,
    required this.base,
    required this.marks,
    required this.summit,
    required this.endValue,
  });

  /// The money saved so far, day by day: the solid line.
  final List<Offset> past;

  /// Today's dot, where the dashed line to [end] starts.
  final Offset now;

  /// The end of the time shown (a year, or more after a year).
  final Offset end;

  /// The baseline's y (no money).
  final double base;
  final double endValue;
  final List<ChartMark> marks;

  /// Whether there is room to write [endValue] above [end].
  final bool summit;

  static const left = 4.0, right = 6.0, top = 30.0, bottom = 30.0;
}

MoneyChart moneyChart(Profile p, List<Event> events, Stats s, double w, double h) {
  final per = p.packPrice / p.perPack, rate = p.perDay * per;
  final el = s.elapsedMs / kDay, hz = math.max(365, (el * 1.15).ceil()).toDouble();
  final slips = [
    for (final e in events)
      if (e.type == 'slip' && e.at >= p.quitAt) ((e.at - p.quitAt) / kDay, (e.count ?? 0) == 0 ? 1 : e.count!),
  ];
  double val(double d) {
    var c = 0;
    for (final (sd, n) in slips) {
      if (sd <= d) c += n;
    }
    return math.max(0, (d * p.perDay - c) * per);
  }

  final nowV = s.money, endV = nowV + rate * math.max(0, hz - el);
  var yMax = math.max(endV, nowV) * 1.08;
  if (yMax == 0 || yMax.isNaN) yMax = 1;
  const l = MoneyChart.left, t = MoneyChart.top;
  final iw = w - l - MoneyChart.right, ih = h - t - MoneyChart.bottom, base = t + ih;
  double x(double d) => l + d / hz * iw;
  double y(double v) => t + (1 - v / yMax) * ih;
  final n = math.max(2, math.min(80, (el * 2).ceil()));
  return MoneyChart(
    past: [for (var i = 0; i <= n; i++) Offset(x(el * i / n), y(val(el * i / n)))],
    now: Offset(x(el), y(nowV)),
    end: Offset(x(hz), y(endV)),
    base: base,
    endValue: endV,
    marks: [
      for (final (d, k) in [(30.0, 'bd.d30'), (182.0, 'bd.d180'), (365.0, 'bd.d365')])
        if (d <= hz) ChartMark(x(d), k, x(d) < 40 ? 'start' : x(d) > w - 40 ? 'end' : 'middle'),
    ],
    summit: x(el) < w - 170,
  );
}

/// Draws [moneyChart] for its box, as the web app's SVG: the baseline and month lines, the year ahead
/// dashed over a faint fill, the money so far over a fading fill, today's dot and its words.
class MoneyChartPainter extends CustomPainter {
  MoneyChartPainter({
    required this.profile,
    required this.events,
    required this.stats,
    required this.words,
    required this.money,
    required this.colors,
    required this.textScaler,
  });

  final Profile profile;
  final List<Event> events;
  final Stats stats;

  /// The month marks' words and 'home.today', by key.
  final Map<String, String> words;
  final String Function(double) money;
  final NafasColors colors;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final m = moneyChart(profile, events, stats, w, size.height);
    final c = colors;
    final base = m.base;
    canvas.drawLine(Offset(MoneyChart.left, base), Offset(w - MoneyChart.right, base),
        Paint()..color = c.line..strokeWidth = 1.5);
    final grid = Paint()..color = c.line;
    for (final mark in m.marks) {
      _dashes(canvas, Offset(mark.x, MoneyChart.top - 6), Offset(mark.x, base), grid, 3, 4);
      _text(canvas, words[mark.key]!, Offset(mark.x, base + 21), mark.anchor, highlight: false);
    }
    // The year ahead: a faint fill under a dashed line.
    final ahead = Path()
      ..moveTo(m.now.dx, m.now.dy)
      ..lineTo(m.end.dx, m.end.dy)
      ..lineTo(m.end.dx, base)
      ..lineTo(m.now.dx, base)
      ..close();
    canvas.drawPath(ahead, Paint()..color = c.teal.withValues(alpha: .07));
    _dashes(
        canvas,
        m.now,
        m.end,
        Paint()
          ..color = c.teal2
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round,
        7,
        7);
    // So far: a fill fading down from the line's highest point, then the line.
    final line = Path()..addPolygon(m.past, false);
    final top = m.past.map((o) => o.dy).reduce(math.min);
    if (top < base) {
      final area = Path.from(line)
        ..lineTo(m.now.dx, base)
        ..lineTo(m.past.first.dx, base)
        ..close();
      canvas.drawPath(
          area,
          Paint()
            ..shader = ui.Gradient.linear(Offset(0, top), Offset(0, base),
                [c.teal.withValues(alpha: .38), c.teal.withValues(alpha: 0)]));
    }
    canvas.drawPath(
        line,
        Paint()
          ..color = c.teal
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round);
    if (m.summit) _text(canvas, money(m.endValue), m.end.translate(0, -12), 'end', highlight: true);
    canvas.drawCircle(m.now, 7, Paint()..color = c.teal);
    canvas.drawCircle(
        m.now,
        7,
        Paint()
          ..color = c.card
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
    final left = m.now.dx < w / 2;
    _text(canvas, words['home.today']!, m.now.translate(left ? 12 : -12, -18), left ? 'start' : 'end',
        highlight: true);
  }

  /// A straight dashed line, [on] drawn and [off] skipped, from [a].
  void _dashes(Canvas canvas, Offset a, Offset b, Paint paint, double on, double off) {
    final d = b - a, length = d.distance;
    if (length == 0) return;
    final step = d / length;
    for (var s = 0.0; s < length; s += on + off) {
      canvas.drawLine(a + step * s, a + step * math.min(length, s + on), paint);
    }
  }

  /// Words with their baseline at [at].dy (SVG text): 13 px muted, or [highlight]ed 600 14 px teal, over a
  /// 4 px halo of the card's colour (paint-order: stroke).
  void _text(Canvas canvas, String s, Offset at, String anchor, {required bool highlight}) {
    final c = colors;
    final style = highlight
        ? TextStyle(
            fontFamily: displayFamily,
            fontFamilyFallback: displayFallback,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: c.teal)
        : TextStyle(fontFamily: textFamily, fontFamilyFallback: textFallback, fontSize: 13, color: c.muted);
    TextPainter lay(TextStyle st) =>
        TextPainter(text: TextSpan(text: s, style: st), textDirection: TextDirection.ltr, textScaler: textScaler)
          ..layout();
    final halo = lay(style.copyWith(
        color: null,
        foreground: Paint()
          ..color = c.card
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4));
    final fill = lay(style);
    final x = at.dx - switch (anchor) { 'start' => 0.0, 'middle' => fill.width / 2, _ => fill.width };
    final o = Offset(x, at.dy - fill.computeDistanceToActualBaseline(TextBaseline.alphabetic));
    halo.paint(canvas, o);
    fill.paint(canvas, o);
    halo.dispose();
    fill.dispose();
  }

  @override
  bool shouldRepaint(MoneyChartPainter old) => true;
}

/// The goal: what to buy, how far along, and when at this pace; or the question and a button to set one.
class _GoalPanel extends StatelessWidget {
  const _GoalPanel({required this.profile, required this.stats, required this.at});

  final Profile profile;
  final Stats stats;
  final int at;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final g = profile.goal;
    final name = display(context, 21, color: c.ink, height: 1.25);
    if (g == null) {
      return Panel(children: [
        _label(context, context.t('goal.title')),
        Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
          Text(context.t('goal.empty'), style: name),
          NButton(key: const Key('goalSet'), label: context.t('goal.set'), onPressed: () => openGoal(context)),
        ]),
      ]);
    }
    final st = goalStatus(g, stats, profile, at);
    final eta = st.reached
        ? context.t('goal.done')
        : st.etaAt != null
            ? context.t('goal.eta', {'date': context.fmtDate(st.etaAt!.floor())})
            : '';
    final instant = MediaQuery.disableAnimationsOf(context);
    return Panel(children: [
      _label(context, context.t('goal.title')),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
        Text(g.name, key: const Key('gName'), style: name),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          spacing: 10,
          children: [
            Text(context.pct(st.fraction),
                key: const Key('gPct'),
                style: display(context, 17, color: c.teal, tracking: 0, height: displayNormal(17), rtlHeight: null)
                    .copyWith(fontFeatures: tabular)),
            Flexible(
              child: Text('${context.money(math.min(stats.money, g.price))} / ${context.money(g.price)}',
                  key: const Key('gAmt'),
                  textAlign: TextAlign.end,
                  style: text(context, 16, color: c.muted).copyWith(fontFeatures: tabular)),
            ),
          ],
        ),
        Container(
          key: const Key('gBar'),
          height: 12,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: c.soft, borderRadius: const BorderRadius.all(Radius.circular(12))),
          alignment: AlignmentDirectional.centerStart,
          // width moves over .8 s (transition: width .8s), from the last value shown.
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: st.fraction),
            duration: instant ? Duration.zero : const Duration(milliseconds: 800),
            curve: Curves.ease,
            builder: (context, f, _) => FractionallySizedBox(
              widthFactor: f,
              heightFactor: 1,
              child: DecoratedBox(
                key: const Key('gFill'),
                decoration:
                    BoxDecoration(color: c.teal, borderRadius: const BorderRadius.all(Radius.circular(12))),
              ),
            ),
          ),
        ),
        // An empty paragraph has no height (the gaps stay).
        if (eta.isEmpty)
          const SizedBox.shrink(key: Key('gEta'))
        else
          Text(eta,
              key: const Key('gEta'),
              style: st.reached
                  ? text(context, 16, weight: FontWeight.w600, color: c.teal)
                  : text(context, 16, color: c.muted)),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: NButton(
            key: const Key('goalEdit'),
            label: context.t('goal.edit'),
            kind: ButtonKind.ghost,
            onPressed: () => openGoal(context),
          ),
        ),
      ]),
    ]);
  }
}

/// The packs not bought: how many, and one block for each, the last one filled as far as it goes.
class _PacksPanel extends StatelessWidget {
  const _PacksPanel({required this.packs, required this.perPack});

  final double packs, perPack;

  /// At most this many things in the row of packs.
  static const cap = 48;

  @override
  Widget build(BuildContext context) {
    final full = packs.isFinite ? math.max(0, packs.floor()) : 0;
    final part = packs.isFinite ? math.max(0.0, packs - full) : 0.0;
    return Panel(children: [
      _label(context, context.t('home.packs')),
      Text(context.fmt1(packs), key: const Key('packN'), style: _big(context)),
      Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        if (full + 1 <= cap) ...[
          for (var i = 0; i < full; i++) const _Pack(1),
          _Pack(part),
        ] else ...[
          for (var i = 0; i < cap - 1; i++) const _Pack(1),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4),
            child: Text(context.t('home.more', {'n': context.fmtInt(full - cap + 1)}),
                style: display(context, 14,
                    color: NafasColors.of(context).teal, tracking: 0, height: displayNormal(14))),
          ),
        ],
      ]),
      // n is the number as typed (the web app put it in as it was).
      Text(context.t('home.packHint', {'n': '${jsonNum(perPack)}'}), key: const Key('packHint'), style: _note(context)),
    ]);
  }
}

/// One pack (.pk): a block with a lid line, teal from the bottom up to [fill] (0 to 1).
class _Pack extends StatelessWidget {
  const _Pack(this.fill);

  final double fill;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    return SizedBox(
      width: 18,
      height: 26,
      child: DecoratedBox(
        key: const Key('pack'),
        decoration: BoxDecoration(
          color: c.soft,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4), bottom: Radius.circular(3)),
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4), bottom: Radius.circular(3)),
          child: Stack(children: [
            // height: n% (whole percents)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 26 * (fill * 100).round() / 100,
              child: ColoredBox(color: c.teal),
            ),
            Positioned(left: 0, right: 0, top: 6, height: 1.5, child: ColoredBox(color: c.card)),
          ]),
        ),
      ),
    );
  }
}

/// The life won back: about 20 minutes for each cigarette not smoked.
class _LifePanel extends StatelessWidget {
  const _LifePanel({required this.stats});

  final Stats stats;

  @override
  Widget build(BuildContext context) {
    final life = lifeMin(stats);
    return Panel(children: [
      Row(spacing: 8, children: [
        Svg(Glyph.life, size: 22, color: NafasColors.of(context).coral),
        Expanded(child: _label(context, context.t('home.life'))),
      ]),
      Text(life < 1 ? context.t('dur.m', {'n': '0'}) : context.fmtDur(life * kMin),
          key: const Key('lifeV'), style: _big(context)),
      Text(context.t('home.lifeNote'), style: _note(context)),
    ]);
  }
}

/// The goal window: a name and a price, checked; saves, or removes the goal there is.
Future<void> openGoal(BuildContext context) => showNDialog<void>(context, (context) => const _GoalDialog());

class _GoalDialog extends StatefulWidget {
  const _GoalDialog();

  @override
  State<_GoalDialog> createState() => _GoalDialogState();
}

class _GoalDialogState extends State<_GoalDialog> {
  late final Goal? _goal = NafasScope.read(context).store.profile!.goal;
  late final _name = TextEditingController(text: _goal?.name ?? '');
  late final _price = TextEditingController(text: _goal == null ? '' : '${jsonNum(_goal.price)}');
  final _nameFocus = FocusNode(debugLabel: 'goalName'), _priceFocus = FocusNode(debugLabel: 'goalPrice');
  bool _bad = false;

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _nameFocus.dispose();
    _priceFocus.dispose();
    super.dispose();
  }

  void _save() {
    final name = cutUnits(_name.text.trim(), 60), price = parseNum(_price.text);
    if (name.isEmpty || !(price > 0 && price <= 1e9)) {
      setState(() => _bad = true);
      (name.isEmpty ? _nameFocus : _priceFocus).requestFocus();
      return;
    }
    final store = NafasScope.read(context).store;
    showToast(context, context.t('toast.saved'));
    Navigator.pop(context);
    store.setProfile(store.profile!.copyWith(goal: () => Goal(name: name, price: price)));
  }

  void _remove() {
    final store = NafasScope.read(context).store;
    Navigator.pop(context);
    store.setProfile(store.profile!.copyWith(goal: () => null));
  }

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final currency = NafasScope.of(context).store.profile!.currency;
    return NDialog(
      title: context.t('goal.title'),
      children: [
        NField(
          label: context.t('goal.name'),
          focus: _nameFocus,
          child: TextField(
            key: const Key('goalName'),
            controller: _name,
            focusNode: _nameFocus,
            autocorrect: false,
            textInputAction: TextInputAction.next,
            inputFormatters: const [Utf16Limit(60)],
            decoration: nInput(context),
            style: nInputText(context),
          ),
        ),
        NField(
          label: '${context.t('goal.price')} ($currency)',
          focus: _priceFocus,
          child: TextField(
            key: const Key('goalPrice'),
            controller: _price,
            focusNode: _priceFocus,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
            decoration: nInput(context),
            style: nInputText(context),
          ),
        ),
        // .err, only when it says something (.err:empty is not shown).
        if (_bad)
          Semantics(liveRegion: true, child: Text(context.t('err.goal'), style: text(context, 14, color: c.coral))),
        NButton(key: const Key('goalSave'), label: context.t('pf.save'), onPressed: _save),
        if (_goal != null)
          NButton(
            key: const Key('goalRemove'),
            label: context.t('goal.remove'),
            kind: ButtonKind.danger,
            onPressed: _remove,
          ),
        LinkButton(
            key: const Key('goalCancel'), label: context.t('pf.cancel'), onPressed: () => Navigator.pop(context)),
      ],
    );
  }
}
