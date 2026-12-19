/// Health (js/features/health.js, css/health.css): the lungs filling with the first year's milestones, how
/// many are reached and when the next one comes, a card to the withdrawal symptoms and the timeline of every
/// milestone; and the symptoms page (#symptoms).
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/core.dart';
import 'icons.dart';
import 'intro_art.dart' show lungAirway, lungLobes, svgPath;
import 'live.dart';
import 'scope.dart';
import 'sub_page.dart';
import 'theme.dart';
import 'widgets.dart';

/// Health, counted again every 15 s while it is on screen (the web app drew it again every 15th tick).
class HealthPage extends StatelessWidget {
  const HealthPage({super.key});

  @override
  Widget build(BuildContext context) => Live(
        period: const Duration(seconds: 15),
        builder: (context) {
          final store = NafasScope.of(context).store;
          final s = computeStats(store.profile!, store.events, store.now());
          // Before the start, every time also counts the wait for it.
          final wait = s.started ? 0 : s.msToStart;
          final next = nextMilestone(s.elapsedMs);
          final r = recovery(s.elapsedMs);
          return NafasPage(
            id: 'health',
            hero: BandHero(
              title: context.t('health.title'),
              sub: context.t('health.sub'),
              children: [
                Center(child: _Lungs(fraction: r.fraction)),
                _Recovery(
                  recovery: r,
                  next: next == null
                      ? context.t('home.allDone')
                      : context.t('home.next', {'time': context.fmtDur(next.remainingMs + wait)}),
                ),
              ],
            ),
            children: [
              Padding(
                // .body: 20 px under the band.
                padding: const EdgeInsets.only(top: 20),
                child: LinkCard(
                  key: const Key('symLink'),
                  icon: Glyph.pulse,
                  title: context.t('sym.title'),
                  subtitle: context.t('sym.sub'),
                  onTap: () => NafasScope.read(context).nav.go('symptoms'),
                ),
              ),
              Padding(padding: const EdgeInsets.only(top: 14), child: _Timeline(stats: s, next: next, wait: wait)),
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Text(context.t('health.note'),
                    key: const Key('healthNote'), style: text(context, 14, color: NafasColors.of(context).muted)),
              ),
            ],
          );
        },
      );
}

/// .lungBox: min(74vw, 330 px) wide, the picture's 200 x 190.
class _Lungs extends StatelessWidget {
  const _Lungs({required this.fraction});

  final double fraction;

  @override
  Widget build(BuildContext context) {
    final w = math.min(MediaQuery.sizeOf(context).width * .74, 330.0);
    return ExcludeSemantics(
      child: CustomPaint(key: const Key('lungs'), size: Size(w, w * 190 / 200), painter: LungsPainter(fraction: fraction)),
    );
  }
}

/// The lungs (#lungs): the two lobes, the fresh air in them as high as the first year's share, the small
/// bronchi and the windpipe.
class LungsPainter extends CustomPainter {
  const LungsPainter({required this.fraction});

  /// The share of the first year's milestones reached, 0 to 1.
  final double fraction;

  /// How high the air stands for [fraction], in the picture's units: from the lobes' bottom (178) at 0 to
  /// their top (44) at 1, to a tenth as the web app wrote it.
  static double level(double fraction) => ((178 - 134 * fraction) * 10).round() / 10;

  static final _bronchi = svgPath('M70 86C62 98 56 110 52 126M70 86C74 102 76 114 74 130M130 86C138 98 144 110 148 '
      '126M130 86C126 102 124 114 126 130M52 126 44 140M74 130 70 148M148 126 156 140M126 130 130 148');

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 200);
    canvas.drawPath(lungLobes, Paint()..color = const Color.fromRGBO(255, 255, 255, .07));
    canvas.drawPath(
        lungLobes,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color.fromRGBO(255, 255, 255, .28));
    // #lungFill: M0 y Q50 y-5 100 y T200 y V190 H0 Z, a wave across, inside the lobes only.
    final y = level(fraction);
    final air = Path()
      ..moveTo(0, y)
      ..quadraticBezierTo(50, y - 5, 100, y)
      ..quadraticBezierTo(150, y + 5, 200, y)
      ..lineTo(200, 190)
      ..lineTo(0, 190)
      ..close();
    // gLung runs up the air's own box: from its bottom (190) to the crest of the wave (y - 2.5).
    final box = Rect.fromLTRB(0, y - 2.5, 200, 190);
    canvas.save();
    canvas.clipPath(lungLobes);
    canvas.drawPath(
        air,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [Color(0xFF3AA0FF), Color(0xFFC4F1FF)],
          ).createShader(box));
    canvas.restore();
    Paint line(Color color, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawPath(_bronchi, line(const Color.fromRGBO(4, 40, 36, .45), 3));
    canvas.drawPath(lungAirway, line(const Color(0xFFEAFAF6), 7));
  }

  @override
  bool shouldRepaint(LungsPainter old) => old.fraction != fraction;
}

/// .rec: the share in big figures, how many milestones that is, its bar and the next step.
class _Recovery extends StatelessWidget {
  const _Recovery({required this.recovery, required this.next});

  final Recovery recovery;
  final String next;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final r = recovery;
    final big = (MediaQuery.sizeOf(context).width * .13).clamp(48.0, 72.0);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
      Text(context.pct(r.fraction),
          key: const Key('recN'),
          style: display(context, big, tracking: -.04, height: 1, rtlHeight: null, color: c.mint)),
      Text('${context.t('health.recovery')} · ${context.t('prog.earned', {'n': r.done, 'total': r.total})}',
          key: const Key('recL'), style: text(context, 16, color: c.bInk)),
      ClipRRect(
        key: const Key('recBar'),
        borderRadius: const BorderRadius.all(Radius.circular(10)),
        child: Container(
          height: 10,
          color: const Color.fromRGBO(255, 255, 255, .12),
          alignment: AlignmentDirectional.centerStart,
          child: FractionallySizedBox(
            key: const Key('recFill'),
            widthFactor: r.fraction,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(color: c.mint, borderRadius: const BorderRadius.all(Radius.circular(10))),
            ),
          ),
        ),
      ),
      Text(next, key: const Key('recNext'), style: text(context, 14, color: c.bMuted)),
    ]);
  }
}

/// The milestones (ol.tl): each with its node on a line that joins them, and its card.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.stats, required this.next, required this.wait});

  final Stats stats;
  final NextMilestone? next;
  final int wait;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    return Stack(key: const Key('msList'), children: [
      // .tl::before: 2 px wide, 21 px from the start, from the middle of the first node to the last's.
      PositionedDirectional(
        start: 21,
        top: 22,
        bottom: 22,
        width: 2,
        child: ColoredBox(key: const Key('tlLine'), color: c.line),
      ),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final m in milestones(stats.elapsedMs))
          _Step(
            milestone: m,
            next: next?.def.id == m.id ? next : null,
            status: m.done
                ? context.t('health.done')
                : context.t('health.in', {'time': context.fmtDur(m.def.min * kMin - stats.elapsedMs + wait)}),
          ),
      ]),
    ]);
  }
}

/// A milestone (li): its node and its card.
class _Step extends StatelessWidget {
  const _Step({required this.milestone, required this.next, required this.status});

  final MilestoneState milestone;

  /// Set when this milestone is the next one.
  final NextMilestone? next;

  /// "Reached" or how long until it.
  final String status;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final m = milestone;
    final id = m.id;
    final now = next != null;
    return Padding(
      key: Key('ms-$id'),
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 14, children: [
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: SizedBox.square(key: Key('node-$id'), dimension: 44, child: _node(context, c)),
        ),
        Expanded(
          child: DecoratedBox(
            key: Key('card-$id'),
            // The next one's card has a 1 px teal2 border and a 1 px teal2 ring inside it.
            decoration: BoxDecoration(
              color: c.card,
              border: Border.all(color: now ? c.teal2 : c.line, width: now ? 2 : 1),
              borderRadius: const BorderRadius.all(Radius.circular(18)),
            ),
            child: Padding(
              // 14 px 16 px inside the 1 px border.
              padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 15),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 4, children: [
                _Heading(id: id, title: context.t('ms.$id'), status: status, done: m.done),
                Text(context.t('ms.$id.t'), key: Key('text-$id'), style: text(context, 16, color: c.ink)),
                if (!m.done)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: ClipRRect(
                      key: Key('bar-$id'),
                      borderRadius: const BorderRadius.all(Radius.circular(6)),
                      child: Container(
                        height: 6,
                        color: c.soft,
                        alignment: AlignmentDirectional.centerStart,
                        child: FractionallySizedBox(
                          key: Key('barFill-$id'),
                          widthFactor: m.progress,
                          heightFactor: 1,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                                color: c.teal, borderRadius: const BorderRadius.all(Radius.circular(6))),
                          ),
                        ),
                      ),
                    ),
                  ),
                Text(context.t('health.src', {'src': m.def.src}),
                    key: Key('src-$id'), style: text(context, 13, color: c.muted)),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  /// .node: a teal disc with a tick once reached; the next one's ring and share; an empty circle after.
  Widget _node(BuildContext context, NafasColors c) {
    final id = milestone.id;
    final nm = next;
    if (milestone.done) {
      return Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(color: c.teal, shape: BoxShape.circle))),
        // The tick is drawn 44 px wide from inside the node's 2 px border (.node svg: inset: 0), so it
        // sits 2 px down and 2 px towards the end, as on the web.
        PositionedDirectional(
          start: 2,
          top: 2,
          width: 44,
          height: 44,
          child: Svg(Glyph.check, key: Key('tick-$id'), size: 44, color: c.onTeal),
        ),
      ]);
    }
    if (nm != null) {
      return Stack(alignment: Alignment.center, children: [
        CustomPaint(
          key: const Key('ring'),
          size: const Size.square(44),
          painter: MilestoneRingPainter(shown: math.max(.02, nm.progress), fill: c.bg, track: c.soft, arc: c.teal2),
        ),
        // font: 700 12px: line-height normal.
        Text('${(nm.progress * 100).floor()}%',
            key: const Key('nodePct'),
            style: display(context, 12,
                weight: FontWeight.w700,
                tracking: 0,
                height: displayNormal(12),
                rtlHeight: displayNormal(12),
                color: c.teal)),
      ]);
    }
    return DecoratedBox(
      decoration: BoxDecoration(color: c.bg, shape: BoxShape.circle, border: Border.all(color: c.line, width: 2)),
    );
  }
}

/// .tlh: the milestone's name and its status on one line, their baselines lined up; the status goes under
/// the name when both don't fit (flex-wrap: wrap, gap: 10px).
class _Heading extends StatelessWidget {
  const _Heading({required this.id, required this.title, required this.status, required this.done});

  final String id;
  final String title;
  final String status;
  final bool done;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final c = NafasColors.of(context);
        final name = display(context, 18, color: c.ink);
        final st = text(context, 14, weight: done ? FontWeight.w600 : FontWeight.w400, color: done ? c.teal : c.muted);
        final state = Text(status, key: Key('st-$id'), style: st, softWrap: false);
        if (textWidth(context, title, name) + 10 + textWidth(context, status, st) <= box.maxWidth) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [Semantics(header: true, child: Text(title, key: Key('title-$id'), style: name)), state],
          );
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
          Semantics(
              header: true,
              child: BalancedText(title, key: Key('title-$id'), textAlign: TextAlign.start, style: name)),
          state,
        ]);
      });
}

/// The next milestone's ring: its circle on the page colour, and over it the part of the way already done,
/// from the top, at least 2 % of it.
class MilestoneRingPainter extends CustomPainter {
  const MilestoneRingPainter({required this.shown, required this.fill, required this.track, required this.arc});

  final double shown;
  final Color fill, track, arc;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 44);
    const c = Offset(22, 22);
    canvas.drawCircle(c, 19, Paint()..color = fill);
    Paint line(Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = color;
    canvas.drawCircle(c, 19, line(track));
    canvas.drawArc(Rect.fromCircle(center: c, radius: 19), -math.pi / 2, 2 * math.pi * shown, false,
        line(arc)..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(MilestoneRingPainter old) =>
      old.shown != shown || old.fill != fill || old.track != track || old.arc != arc;
}

/// What you may feel (#symptoms): the usual withdrawal symptoms and what helps with each.
class SymptomsPage extends StatelessWidget {
  const SymptomsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    return NafasPage(id: 'symptoms', children: [
      Padding(
        // .body's 20 px and the panel's own 6 px (.symP).
        padding: const EdgeInsets.only(top: 26),
        child: Panel(key: const Key('symPanel'), children: [
          Text(context.t('sym.sub'), key: const Key('symSub'), style: text(context, 16, color: c.muted)),
          const _SymptomGrid(),
          Text('${context.t('sym.note')} · NHS', key: const Key('symNote'), style: text(context, 14, color: c.muted)),
        ]),
      ),
    ]);
  }
}

/// .syms: grid-template-columns: repeat(auto-fill, minmax(250px, 1fr)), 10 px apart; the cards of a row
/// as tall as each other.
class _SymptomGrid extends StatelessWidget {
  const _SymptomGrid();

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final n = math.max(1, ((box.maxWidth + 10) / 260).floor());
        final cards = [for (final id in Glyph.symptoms.keys) _Symptom(id: id)];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
          for (var i = 0; i < cards.length; i += n)
            if (n == 1)
              cards[i]
            else
              EvenRow(gap: 10, children: [
                for (var j = i; j < i + n; j++) j < cards.length ? cards[j] : const SizedBox.shrink(),
              ]),
        ]);
      });
}

/// .sym: a symptom's icon, its name and what helps.
class _Symptom extends StatelessWidget {
  const _Symptom({required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    return DecoratedBox(
      key: Key('sym-$id'),
      decoration: BoxDecoration(
        color: c.bg,
        border: Border.all(color: c.line),
        borderRadius: const BorderRadius.all(Radius.circular(16)),
      ),
      child: Padding(
        // 12 px 14 px inside the 1 px border.
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
          Container(
            key: Key('symI-$id'),
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.soft, shape: BoxShape.circle),
            child: Svg(Glyph.symptoms[id]!, size: 22, color: c.teal),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Semantics(
                header: true,
                child: BalancedText(context.t('sym.$id'),
                    key: Key('symH-$id'), textAlign: TextAlign.start, style: display(context, 17, color: c.ink)),
              ),
              const SizedBox(height: 4),
              Text(context.t('sym.$id.t'),
                  key: Key('symP-$id'), style: text(context, 15, height: 1.45, color: c.muted)),
            ]),
          ),
        ]),
      ),
    );
  }
}
