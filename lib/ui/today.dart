/// Today (js/features/today.js, css/today.css): the smoke-free dial, the next step for the body, the
/// numbers so far, the craving button, the word of the day and its promise, shortcuts to the other
/// pages, the reasons and "I smoked".
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/core.dart';
import '../core/model.dart';
import 'icons.dart';
import 'live.dart';
import 'photos.dart';
import 'reminders.dart';
import 'scope.dart';
import 'slip.dart';
import 'sos.dart';
import 'sub_page.dart';
import 'theme.dart';
import 'widgets.dart';

const _white = Color(0xFFFFFFFF);

/// The words of a reason: a preset's in the app's language, or the person's own.
String reasonText(BuildContext context, String r) => r.startsWith('@') ? context.t('reason.${r.substring(1)}') : r;

/// Today, counted again every second while it is on screen.
class TodayPage extends StatelessWidget {
  const TodayPage({super.key});

  @override
  Widget build(BuildContext context) => Live(builder: (context) {
        final scope = NafasScope.of(context);
        final store = scope.store;
        final p = store.profile!;
        final s = computeStats(p, store.events, store.now());
        final next = nextMilestone(s.elapsedMs);
        // A photo taken or deleted shows at once (the face panel comes and goes).
        return ListenableBuilder(listenable: scope.photos, builder: (context, _) => NafasPage(
          id: 'home',
          hero: _Hero(stats: s, next: next, quitAt: p.quitAt),
          children: [
            CoralButton(
              key: const Key('sos'),
              title: context.t('home.sos'),
              subtitle: context.t('home.sosSub'),
              icon: const Svg(Glyph.sos, size: 26, color: _white),
              onPressed: () => openSos(context),
            ),
            for (final w in [
              _Motiv(stats: s),
              _Tiles(stats: s, profile: p, events: store.events, now: store.now()),
              if (p.reasons.isNotEmpty) _Reasons(reasons: p.reasons),
              if (photoDue(scope.photos, store.now())) const PhotoReminder(),
              LinkButton(key: const Key('slip'), label: context.t('home.slip'), onPressed: () => openSlip(context)),
            ])
              Padding(padding: const EdgeInsets.only(top: 14), child: w),
          ],
        ));
      });
}

/// The band: the dial, the next step, the beads, three numbers and since when.
class _Hero extends StatelessWidget {
  const _Hero({required this.stats, required this.next, required this.quitAt});

  final Stats stats;
  final NextMilestone? next;
  final int quitAt;

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final nm = next;
    return KeyedSubtree(
      key: const Key('hero'),
      child: BandBackground(
        // The craving button sits on the band's last 40 px (58 below the content).
        overhang: 40,
        child: Padding(
          padding: gutters(context).copyWith(top: 8, bottom: 18),
          child: Column(spacing: 16, children: [
            _Dial(stats: s, progress: s.started ? (nm?.progress ?? 1) : 0),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
                _Next(started: s.started, next: nm),
                _Beads(stats: s, next: nm),
                Padding(padding: const EdgeInsets.only(top: 2), child: _Numbers(stats: s)),
                Text(
                  context.t('home.since', {'date': context.fmtDateTime(quitAt)}),
                  key: const Key('since'),
                  textAlign: TextAlign.center,
                  style: text(context, 14, color: NafasColors.of(context).bMuted),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The dial (.dial): min(72vw, 310 px) round, its ring as far round as the next step, and in its
/// middle the days, hours, minutes and seconds, or the time until the start.
class _Dial extends StatelessWidget {
  const _Dial({required this.stats, required this.progress});

  final Stats stats;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final size = math.min(MediaQuery.sizeOf(context).width * .72, 310.0);
    final inset = size * .16;
    return SizedBox.square(
      key: const Key('dial'),
      dimension: size,
      child: Stack(children: [
        Positioned.fill(child: RepaintBoundary(child: _Arc(progress: progress))),
        Positioned.fill(
          left: inset,
          top: inset,
          right: inset,
          bottom: inset,
          child: Center(
            child: AutoWidth(child: stats.started ? _Counter(stats: stats) : _Countdown(stats: stats)),
          ),
        ),
      ]),
    );
  }
}

/// The ring's arc: it moves to a new place over 1.2 s (#arc's transition), or at once with less
/// motion or when the move is too small to see (each second's).
class _Arc extends StatefulWidget {
  const _Arc({required this.progress});

  final double progress;

  @override
  State<_Arc> createState() => _ArcState();
}

class _ArcState extends State<_Arc> with SingleTickerProviderStateMixin {
  late final _move = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));
  late double _from = widget.progress;

  /// Where the arc is drawn now.
  double get _shown =>
      _from + (widget.progress - _from) * const Cubic(.3, .7, .2, 1).transform(_move.isAnimating ? _move.value : 1);

  @override
  void didUpdateWidget(_Arc old) {
    super.didUpdateWidget(old);
    if (old.progress == widget.progress) return;
    final at = _move.isAnimating
        ? _from + (old.progress - _from) * const Cubic(.3, .7, .2, 1).transform(_move.value)
        : old.progress;
    if (MediaQuery.disableAnimationsOf(context) || (widget.progress - at).abs() < .01) {
      _move.stop();
      _from = widget.progress;
    } else {
      _from = at;
      _move.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _move,
        builder: (context, _) => CustomPaint(
          painter: DialPainter(
            progress: _shown,
            tip: widget.progress >= DialPainter.tipFrom && widget.progress < .995,
            band: NafasColors.of(context).band,
          ),
        ),
      );
}

/// The dial's drawing, in the web app's 300 x 300 box: a soft glow, 60 ticks, the track, the arc from
/// the top round to [progress] with its glow, and the [tip] at its end.
class DialPainter extends CustomPainter {
  DialPainter({required this.progress, required this.tip, this.band = const Color(0xFF1846D1)});

  /// The tip shows from this far round: a shorter arc with it looks like an on/off switch.
  static const tipFrom = .05;

  final double progress;
  final bool tip;
  final Color band;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 300);
    const c = Offset(150, 150);
    // The air: #gAir, cx 50% cy 45% r 55% of the circle's box.
    canvas.drawCircle(
      c,
      122,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -.1),
          radius: .55,
          colors: [Color(0x429FE4FF), Color(0x009FE4FF)],
        ).createShader(Rect.fromCircle(center: c, radius: 122)),
    );
    // 60 ticks, every fifth longer and brighter.
    for (var i = 0; i < 60; i++) {
      final a = i / 60 * 2 * math.pi - math.pi / 2;
      final long = i % 5 == 0;
      final r1 = long ? 108.0 : 112.0;
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(
        c + d * r1,
        c + d * 117,
        Paint()
          ..color = _white.withValues(alpha: long ? .3 : .14)
          ..strokeWidth = long ? 2 : 1.2
          ..strokeCap = StrokeCap.round,
      );
    }
    final ring = Rect.fromCircle(center: c, radius: 136);
    canvas.drawCircle(
        c,
        136,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 14
          ..color = _white.withValues(alpha: .09));
    if (progress > 0) {
      final sweep = 2 * math.pi * math.min(progress, 854.5 / (2 * math.pi * 136));
      final arc = Path()..addArc(ring, -math.pi / 2, sweep);
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round;
      // filter: drop-shadow(0 0 10px rgba(159,228,255,.5))
      canvas.drawPath(
          arc,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 14
            ..strokeCap = StrokeCap.round
            ..color = const Color(0x809FE4FF)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
      // #gArc runs from the box's top left to its bottom right before the -90° turn: from the bottom
      // left (white) to the top right (sky) on screen.
      canvas.drawPath(
          arc,
          stroke
            ..shader = const LinearGradient(
              begin: Alignment.bottomLeft,
              end: Alignment.topRight,
              colors: [_white, Color(0xFF7FD4FF)],
            ).createShader(ring));
    }
    if (tip) {
      final a = progress * 2 * math.pi - math.pi / 2;
      final o = c + Offset(math.cos(a), math.sin(a)) * 136;
      canvas.drawCircle(o, 7, Paint()..color = _white);
      canvas.drawCircle(
          o,
          7,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = const Color(0xFF7FD0FF));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(DialPainter old) => old.progress != progress || old.tip != tip || old.band != band;
}

/// The days, "days smoke-free", and the hours, minutes and seconds (#ringOn).
class _Counter extends StatelessWidget {
  const _Counter({required this.stats});

  final Stats stats;

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final c = NafasColors.of(context);
    final w = MediaQuery.sizeOf(context).width;
    String two(int n) => n.toString().padLeft(2, '0');
    // Each number is a block as wide as its column (its words or itself, the wider), its digits centred.
    Widget unit(String k, String v, String label) =>
        IntrinsicWidth(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(v,
              key: Key(k),
              textAlign: TextAlign.center,
              style: display(context, 21, color: _white, tracking: 0, height: 1.1, rtlHeight: null)
                  .copyWith(fontFeatures: tabular)),
          // The words sit on the body's 16 px line (their line box keeps its strut).
          Text(label,
              style: text(context, 13, color: c.bMuted),
              textAlign: TextAlign.center,
              strutStyle: const StrutStyle(
                  fontFamily: textFamily,
                  fontSize: 16,
                  height: 1.55,
                  leadingDistribution: TextLeadingDistribution.even)),
        ]));
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(
        context.fmtInt(s.d),
        key: const Key('ringDays'),
        textAlign: TextAlign.center,
        style: display(context, (w * .19).clamp(60, 108), color: _white, tracking: -.05, height: .92, rtlHeight: null)
            .copyWith(fontFeatures: tabular),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          '${context.dayWord(s.d)} ${context.t(daysLabelKey(s))}',
          key: const Key('ringUnit'),
          textAlign: TextAlign.center,
          style: display(context, 17, weight: FontWeight.w500, color: c.mint, tracking: 0, height: displayNormal(17)),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 16, children: [
          unit('hh', '${s.h}', context.t('unit.h')),
          unit('mm', two(s.m), context.t('unit.m')),
          unit('ss', two(s.s), context.t('unit.s')),
        ]),
      ),
    ]);
  }
}

/// Before the quit time: how long until it starts (#countdown).
class _Countdown extends StatelessWidget {
  const _Countdown({required this.stats});

  final Stats stats;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final w = MediaQuery.sizeOf(context).width;
    return Column(key: const Key('countdown'), mainAxisSize: MainAxisSize.min, children: [
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 15 * 13),
        child: Text(context.t('home.starts'),
            textAlign: TextAlign.center, style: text(context, 15, color: c.bMuted, height: rtl ? 1.6 : 1.55)),
      ),
      const SizedBox(height: 6),
      // .cdV is .fit, but the dial's centre is always as wide as it (its auto width), so it never shrinks.
      Text(
        context.fmtDur(stats.msToStart),
        key: const Key('cdV'),
        textAlign: TextAlign.center,
        softWrap: false,
        style: display(context, (w * .09).clamp(30, 44), color: _white, tracking: 0),
      ),
    ]);
  }
}

/// What the body does next, and in how long (#next).
class _Next extends StatelessWidget {
  const _Next({required this.started, required this.next});

  final bool started;
  final NextMilestone? next;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final nm = next;
    final title = !started
        ? null
        : nm != null
            ? context.t('home.next', {'time': context.fmtDur(nm.remainingMs)})
            : context.t('home.allDone');
    final line = !started
        ? context.t('ms.m20.t')
        : nm != null
            ? context.t('ms.${nm.def.id}.t')
            : null;
    return Column(key: const Key('next'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (title != null)
        Text(title,
            textAlign: TextAlign.center,
            style: display(context, 18, color: c.mint, tracking: 0, height: 1.3)),
      if (line != null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(line,
              textAlign: TextAlign.center, style: text(context, 16, color: c.bInk.withValues(alpha: .9))),
        ),
    ]);
  }
}

/// The eleven steps as beads on a line, those reached in mint and the next one ringed (#beads), with
/// the first and the last named under them.
class _Beads extends StatelessWidget {
  const _Beads({required this.stats, required this.next});

  final Stats stats;
  final NextMilestone? next;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final label = text(context, 13, color: c.bMuted);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: 22,
        child: LayoutBuilder(
          builder: (context, box) => Stack(children: [
            Positioned(
              left: box.maxWidth * .04,
              right: box.maxWidth * .04,
              top: 10,
              height: 2,
              child: const ColoredBox(color: Color(0x24FFFFFF)),
            ),
            Row(children: [
              for (final m in milestones(stats.elapsedMs))
                Expanded(
                  child: Center(
                    child: _Bead(
                      id: m.id,
                      done: m.done,
                      now: stats.started && next?.def.id == m.id,
                      colors: c,
                    ),
                  ),
                ),
            ]),
          ]),
        ),
      ),
      const SizedBox(height: 2),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(context.t('ms.m20'), style: label),
        Text(context.t('ms.y15'), style: label),
      ]),
    ]);
  }
}

class _Bead extends StatelessWidget {
  const _Bead({required this.id, required this.done, required this.now, required this.colors});

  final String id;
  final bool done, now;
  final NafasColors colors;

  @override
  Widget build(BuildContext context) {
    final c = colors;
    final d = now ? 18.0 : 12.0;
    return Semantics(
      container: true,
      label: context.t('ms.$id'),
      child: Container(
        key: Key('bead-$id'),
        width: d,
        height: d,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: now
              ? c.band
              : done
                  ? c.mint
                  : const Color(0x38FFFFFF),
          // box-shadow: inset 0 0 0 3px mint, 0 0 14px rgba(159,228,255,.7)
          border: now ? Border.all(color: c.mint, width: 3) : null,
          boxShadow: now ? [cssShadow(0, 0, 14, 0, const Color(0xB39FE4FF))] : null,
        ),
      ),
    );
  }
}

/// Cigarettes not smoked, cravings beaten and the smoke-free streak (.hstats), three columns under a
/// line, each after a line but the first.
class _Numbers extends StatelessWidget {
  const _Numbers({required this.stats});

  final Stats stats;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final w = MediaQuery.sizeOf(context).width;
    const line = BorderSide(color: Color(0x1FFFFFFF));
    Widget col(int i, String k, String icon, String value, String label) => Container(
            decoration: BoxDecoration(border: i == 0 ? null : const BorderDirectional(start: line)),
            padding: EdgeInsetsDirectional.only(start: i == 0 ? 0 : 10, end: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Svg(icon, size: 20, color: c.mint),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: FitText(value,
                    key: Key(k),
                    style: display(context, (w * .054).clamp(19, 26),
                            color: _white, tracking: 0, height: 1.1, rtlHeight: null)
                        .copyWith(fontFeatures: tabular)),
              ),
              const SizedBox(height: 2),
              Text(label, style: text(context, 13, color: c.bMuted, height: 1.3)),
            ]),
          );
    return Container(
      decoration: const BoxDecoration(border: Border(top: line)),
      padding: const EdgeInsets.only(top: 14),
      child: EvenRow(children: [
        col(0, 'avoided', Glyph.avoided, context.fmtInt(stats.cigsAvoided), context.t('home.avoided')),
        col(1, 'resisted', Glyph.resisted, context.fmtInt(stats.resisted), context.t('home.resisted')),
        col(2, 'streak', Glyph.streak, context.fmtSpan(stats.cleanMs), context.t('home.streak')),
      ]),
    );
  }
}

/// The word of the day and the daily promise (.motiv).
class _Motiv extends StatelessWidget {
  const _Motiv({required this.stats});

  final Stats stats;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final day = stats.started ? stats.d : 0;
    return DecoratedBox(
      key: const Key('motiv'),
      decoration: BoxDecoration(
        color: c.soft,
        border: Border.all(color: c.teal2.withValues(alpha: .22)),
        borderRadius: const BorderRadius.all(Radius.circular(22)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(19),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 14, children: [
            Svg(Glyph.sun, size: 34, color: c.teal2),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 4, children: [
                Text(context.t('home.motiv'), style: text(context, 14, weight: FontWeight.w600, color: c.muted)),
                Text(context.t('motiv.${day % 20 + 1}'),
                    style: display(context, (w * .046).clamp(18, 22),
                        weight: FontWeight.w500, color: c.ink, tracking: -.01, height: 1.4)),
              ]),
            ),
          ]),
          const SizedBox(height: 14),
          // Built again with the clock, so that a new day brings the button back while the app stays open.
          _Pledge(day: DateUtils.dateOnly(DateTime.fromMillisecondsSinceEpoch(NafasScope.of(context).store.now()))),
        ]),
      ),
    );
  }
}

/// The daily promise (.pledgeRow): hold the button 1.2 s, once a day; then a check. The promises in a
/// row show beside it.
class _Pledge extends StatefulWidget {
  const _Pledge({required this.day});

  /// The day shown (local midnight).
  final DateTime day;

  @override
  State<_Pledge> createState() => _PledgeState();
}

/// The promise comes into view when a shortcut or a reminder asks for it (NavModel.reveal).
class _PledgeState extends State<_Pledge> {
  late final ValueNotifier<String?> _reveal = NafasScope.read(context).nav.reveal;

  @override
  void initState() {
    super.initState();
    _reveal.addListener(_check);
    _check();
  }

  @override
  void dispose() {
    _reveal.removeListener(_check);
    super.dispose();
  }

  void _check() {
    if (_reveal.value != 'pledge') return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _reveal.value != 'pledge') return;
      _reveal.value = null;
      final still = MediaQuery.disableAnimationsOf(context);
      unawaited(Scrollable.ensureVisible(context,
          alignment: .3, duration: still ? Duration.zero : const Duration(milliseconds: 300), curve: Curves.easeInOut));
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = NafasScope.of(context).store;
    final c = NafasColors.of(context);
    final ps = pledgeStreak(store.events, store.now());
    final row = ps.streak > (ps.today ? 1 : 0);
    return Wrap(spacing: 14, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
      if (!ps.today)
        Holdable(
          key: const Key('pledge'),
          duration: const Duration(milliseconds: 1200),
          onDone: () {
            HapticFeedback.heavyImpact();
            store.record('pledge');
            askRemindersSoon(context);
          },
          builder: (context, f, down, ring, child) => AnimatedScale(
            scale: down ? .96 : 1,
            duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 160),
            curve: Curves.ease,
            child: _PledgePill(f: f, ring: ring, child: child!),
          ),
          child: Text(context.t('pledge.btn'),
              textAlign: TextAlign.center,
              style: display(context, 16, color: c.teal, tracking: 0, height: 1.2)),
        )
      else
        // .motiv p and .motiv svg are more specific than .pledgeOk: the motivation's words, a teal2 check.
        Row(key: const Key('pledgeOk'), mainAxisSize: MainAxisSize.min, spacing: 8, children: [
          Svg(Glyph.done(c.soft), size: 22, color: c.teal2),
          Flexible(
            child: Text(context.t('pledge.done'),
                style: display(context, (MediaQuery.sizeOf(context).width * .046).clamp(18, 22),
                    weight: FontWeight.w500, color: c.teal, tracking: -.01, height: 1.4)),
          ),
        ]),
      if (row)
        Text(context.t('pledge.streak', {'n': context.fmtInt(ps.streak)}),
            key: const Key('pledgeS'), style: text(context, 14, color: c.muted)),
    ]);
  }
}

/// The promise button (.pledge): a pill with a teal line, filling from the start side as it is held.
class _PledgePill extends StatelessWidget {
  const _PledgePill({required this.f, required this.ring, required this.child});

  final double f;
  final bool ring;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    const round = BorderRadius.all(Radius.circular(999));
    final pill = DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(borderRadius: round, border: Border.all(color: c.teal2, width: 1.5)),
      child: ClipRRect(
        borderRadius: round,
        child: ColoredBox(
          color: c.bg,
          child: Stack(children: [
            Positioned.fill(
              child: FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: f,
                child: ColoredBox(color: c.teal2.withValues(alpha: .28)),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 23.5, vertical: 9.5),
                child: Center(widthFactor: 1, heightFactor: 1, child: child),
              ),
            ),
          ]),
        ),
      ),
    );
    if (!ring) return pill;
    // The keyboard's focus ring, 2 px out (Pressable's).
    return Stack(clipBehavior: Clip.none, children: [
      pill,
      Positioned.fill(
        left: -2,
        top: -2,
        right: -2,
        bottom: -2,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: c.teal2, width: 3, strokeAlign: BorderSide.strokeAlignOutside),
              borderRadius: round,
            ),
          ),
        ),
      ),
    ]);
  }
}

/// Shortcuts to the money, health, progress and badges pages: the money saved and what a day saves, the
/// first-year milestones reached, the last seven days, and how long until the next badge time brings (or
/// how many are earned once none is left).
class _Tiles extends StatelessWidget {
  const _Tiles({required this.stats, required this.profile, required this.events, required this.now});

  final Stats stats;
  final Profile profile;
  final List<Event> events;
  final int now;

  @override
  Widget build(BuildContext context) {
    final s = stats, p = profile;
    final next = nextBadgeAt(p, s);
    final bs = badges(s);
    final earned = bs.where((b) => b.earned).length;
    final style = _valueStyle(context);
    Widget value(String v, String k) => FitText(v, key: Key(k), overflow: TextOverflow.ellipsis, style: style);
    Widget pair(Widget a, Widget b) => EvenRow(gap: 12, children: [a, b]);
    return Column(key: const Key('tiles'), spacing: 12, children: [
      pair(
        _Tile(
          page: 'money',
          icon: Glyph.money,
          label: context.t('home.saved'),
          value: value(context.money(s.money), 'tMoney'),
          sub: context.t('home.perDay', {'money': isolate(context, context.money(p.perDay * p.packPrice / p.perPack))}),
          subKey: 'tPerDay',
        ),
        _Tile(
          page: 'health',
          icon: Glyph.health,
          label: context.t('health.recovery'),
          value: value(context.pct(recovery(s.elapsedMs).fraction), 'tRec'),
        ),
      ),
      pair(
        _Tile(
          page: 'progress',
          icon: Glyph.progress,
          label: context.t('prog.calendar'),
          value: _Week(days: lastDays(p, events, now), height: (style.fontSize ?? 20) * (style.height ?? 1.15)),
        ),
        _Tile(
          page: 'badges',
          icon: Glyph.badge,
          label: context.t(next == null ? 'prog.badges' : 'home.nextBadge'),
          value: value(
              next == null
                  ? isolate(context, '${context.fmtInt(earned)} / ${context.fmtInt(bs.length)}')
                  : context.fmtDur(next.at - now),
              'tBadges'),
        ),
      ),
    ]);
  }
}

/// A tile's number: clamp(20px, 5.6vw, 26px) in teal.
TextStyle _valueStyle(BuildContext context) => display(context, (MediaQuery.sizeOf(context).width * .056).clamp(20, 26),
    color: NafasColors.of(context).teal, tracking: 0, height: 1.15, rtlHeight: null);

/// The seven days ending today, as on the Progress calendar: smoke-free, with a slip or before quitting,
/// oldest first and today ringed, on the line of a tile's number. Screen readers hear how many of the days
/// since quitting were smoke-free.
class _Week extends StatelessWidget {
  const _Week({required this.days, required this.height});

  final List<CalDay> days;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final since = days.where((d) => d.state != 'before');
    final clean = since.where((d) => d.state == 'clean').length;
    return Semantics(
      label: context.t('prog.earned', {'n': context.fmtInt(clean), 'total': context.fmtInt(since.length)}),
      child: SizedBox(
        key: const Key('tWeek'),
        height: height,
        child: LayoutBuilder(builder: (context, box) {
          const gap = 5.0;
          final size = math.min(14.0, (box.maxWidth - gap * (days.length - 1)) / days.length);
          final round = BorderRadius.circular(size * .36);
          return Row(spacing: gap, children: [
            for (final d in days)
              Container(
                key: Key('wk-${d.key}-${d.state}'),
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: switch (d.state) { 'clean' => c.teal, 'slip' => c.coral, _ => c.line },
                  borderRadius: round,
                ),
                foregroundDecoration: d.today
                    ? BoxDecoration(
                        border: Border.all(color: c.ink, width: 2, strokeAlign: BorderSide.strokeAlignOutside),
                        borderRadius: round)
                    : null,
              ),
          ]);
        }),
      ),
    );
  }
}

/// In right-to-left text, keeps a Latin [s] such as "3 / 15" in one left-to-right piece (base.js iso).
String isolate(BuildContext context, String s) =>
    Directionality.of(context) == TextDirection.rtl && !RegExp('[\u0600-\u06FF]').hasMatch(s)
        ? '\u2066${s.replaceAll(RegExp('[\u200e\u200f]'), '')}\u2069'
        : s;

/// A shortcut (.tile): an icon, a label, a value and maybe a short line under it; a tap opens [page].
class _Tile extends StatelessWidget {
  const _Tile(
      {required this.page, required this.icon, required this.label, required this.value, this.sub, this.subKey});

  final String page, icon, label;

  /// The number, or the days of the week, on the line under the label.
  final Widget value;

  /// A short line under the number, if any, and its key.
  final String? sub, subKey;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    const radius = BorderRadius.all(Radius.circular(22));
    return Pressable(
      key: Key('tile-$page'),
      scale: .985,
      radius: radius,
      onTap: () => NafasScope.read(context).nav.go(page),
      child: DecoratedBox(
        decoration: BoxDecoration(
            color: c.card, border: Border.all(color: c.line), borderRadius: radius, boxShadow: cardShadow),
        child: Padding(
          padding: const EdgeInsets.all(17),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: c.soft, borderRadius: const BorderRadius.all(Radius.circular(12))),
              child: Svg(icon, size: 22, color: c.teal),
            ),
            const SizedBox(height: 10),
            Text(label, style: text(context, 14, weight: FontWeight.w600, color: c.muted)),
            const SizedBox(height: 2),
            SizedBox(width: double.infinity, child: value),
            if (sub case final sub?)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(sub, key: subKey == null ? null : Key(subKey!), style: text(context, 14, color: c.muted)),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Why you're doing this (.panel.reasons): the reasons as chips.
class _Reasons extends StatelessWidget {
  const _Reasons({required this.reasons});

  final List<String> reasons;

  @override
  Widget build(BuildContext context) => Panel(key: const Key('reasons'), children: [
        Semantics(
          header: true,
          child: BalancedText(context.t('home.reasons'),
              textAlign: TextAlign.start, style: display(context, 19, color: NafasColors.of(context).ink)),
        ),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final r in reasons) NChip(label: reasonText(context, r)),
        ]),
      ]);
}
