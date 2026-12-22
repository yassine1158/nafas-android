/// The game layer (#game, js/features/games.js openGame … closeGame): "Save your lungs" (crush), played on a
/// stage between an intro and a game over cover, and the two quizzes, "What's in a cigarette" (chem) and
/// "True or false" (tf): ten questions, 15 s each, the answer explained after each, then the score with
/// the best one. Back or the × closes it at any time.
library;

import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/core.dart';
import '../core/quiz.dart';
import 'crush_painter.dart';
import 'crush_world.dart';
import 'icons.dart';
import 'layer.dart';
import 'live.dart';
import 'router.dart';
import 'scope.dart';
import 'theme.dart';
import 'today.dart' show isolate;
import 'widgets.dart';

// The quiz's colours (css/move.css .q* as css/theme.css has them).
const _gold = Color(0xFFFFD36B);
const _low = Color(0xFFFF9B85);
const _coral = Color(0xFFFF7A5F);
const _optBg = Color(0xFF12296E);
const _optLine = Color(0xFF2C4590);
const _optInk = Color(0xFFEEF3FF);
const _onMint = Color(0xFF06204A);

/// Opens [game] (one of core.dart's games) over everything (openGame). [random] shuffles the questions and
/// drives what falls (tests give a seeded one).
Future<void> openGame(BuildContext context, String game, {math.Random? random}) =>
    openLayer<void>(context, GameScreen(game: game, random: random));

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.game, this.random});

  final String game;
  final math.Random? random;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with SingleTickerProviderStateMixin {
  late final math.Random _random = widget.random ?? math.Random();
  late final FrontTicker _ticker;
  late Quiz _quiz;

  /// How much of the question's time is left, on every frame (the bar).
  final _time = ValueNotifier<double>(1);

  /// Under 5 s: the clock and the bar turn red.
  bool _hurry = false;

  bool get _crush => widget.game == 'crush';

  /// The world of "Save your lungs", and the cover over it: the intro, the game over, or none while playing.
  late final CrushWorld _world = CrushWorld(random: _random, onBuzz: _buzz);
  _Cover? _cover = _Cover.intro;

  @override
  void initState() {
    super.initState();
    _ticker = FrontTicker(this, _frame);
    if (!_crush) _start();
  }

  @override
  void dispose() {
    if (_crush) _world.stop();
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  /// A new game (crushStart), against the best score so far.
  void _play() {
    _world.start(best: NafasScope.read(context).store.bests['crush'] ?? 0);
    setState(() => _cover = null);
  }

  /// What the phone feels (games.js buzz); at the end the score is kept and the game over cover shows.
  void _buzz(CrushBuzz buzz) {
    switch (buzz) {
      case CrushBuzz.crush || CrushBuzz.crack:
        HapticFeedback.lightImpact();
      case CrushBuzz.level:
        HapticFeedback.mediumImpact();
      case CrushBuzz.hurt:
        HapticFeedback.heavyImpact();
      case CrushBuzz.over:
        HapticFeedback.heavyImpact();
        NafasScope.read(context).store.setBest('crush', _world.score);
        setState(() => _cover = _Cover.end);
    }
  }

  /// A new round (quizStart), against the best score so far.
  void _start() {
    _quiz = Quiz(widget.game, random: _random, best0: NafasScope.read(context).store.bests[widget.game] ?? 0);
    _hurry = false;
    _time.value = 1;
    _ticker.start();
  }

  /// One frame of the question's clock (quizTick); the time answers at 0.
  void _frame(double dt) {
    final q = _quiz;
    if (q.answer != null || q.finished) return _ticker.stop();
    q.tick(dt);
    if (q.answer != null) return _answered();
    _time.value = (q.left / quizSec).clamp(0, 1);
    if ((q.left < 5) != _hurry) setState(() => _hurry = q.left < 5);
  }

  void _choose(String v) {
    if (_quiz.answer != null) return;
    _quiz.choose(v);
    _answered();
  }

  /// The answer is in (quizAnswer): the clock stops and the question shows what was right.
  void _answered() {
    _ticker.stop();
    _quiz.isRight(_quiz.answer!) ? HapticFeedback.lightImpact() : HapticFeedback.mediumImpact();
    _time.value = 0;
    setState(() => _hurry = false);
  }

  /// The next question, or the end with the best score kept.
  void _next() {
    _quiz.next();
    if (_quiz.finished) {
      NafasScope.read(context).store.setBest(widget.game, _quiz.score);
    } else {
      _time.value = 1;
      _ticker.start();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final title = context.t('g.${widget.game}');
    final head = LayerHead(
      title: title,
      sub: context.t('g.${widget.game}.d'),
      titleKey: const Key('gmT'),
      subKey: const Key('gmS'),
      closeKey: const Key('gmClose'),
    );
    if (_crush) {
      return LayerFrame(label: title, head: head, room: LayerRoom.fillLast, children: [
        CrushStage(
          world: _world,
          cover: switch (_cover) {
            _Cover.intro => _crushIntro(context),
            _Cover.end => _crushEnd(context),
            null => null,
          },
        ),
      ]);
    }
    final finished = _quiz.finished;
    return LayerFrame(
      label: title,
      head: head,
      room: finished ? LayerRoom.aroundLast : LayerRoom.end,
      children: [if (finished) Center(child: _end(context)) else _question(context)],
    );
  }

  /// .gmCover before a game: what to do, the best so far, and Play.
  Widget _crushIntro(BuildContext context) {
    final best = NafasScope.of(context).store.bests['crush'];
    return _CoverColumn(
      children: [
        _CoverTitle(context.t('g.crush')),
        _CoverWords(context.t('g.crush.how'), key: const Key('gmHow')),
        if (best != null) _CoverBest(context.t('g.best', {'n': context.fmtInt(best)})),
      ],
      actions: (width) => ConstrainedBox(
        // .gmCover > .btn
        constraints: BoxConstraints(minWidth: width * .6),
        child: NButton(
          key: const Key('gmPlay'),
          label: context.t('g.play'),
          kind: ButtonKind.mint,
          big: true,
          minHeight: 54,
          autofocus: true,
          onPressed: _play,
        ),
      ),
    );
  }

  /// .gmCover at the game's end: the score, a record if it beats the best, how many were crushed, the level
  /// reached and the best, then again or close.
  Widget _crushEnd(BuildContext context) {
    final w = _world;
    final best = NafasScope.of(context).store.bests['crush'] ?? 0;
    final width = MediaQuery.sizeOf(context).width;
    return _CoverColumn(
      children: [
        _CoverLine(
          context.fmtInt(w.score),
          key: const Key('gmBig'),
          // proportional digits: .gmBig's `font: … !important` sets font-variant-numeric back to normal
          style: display(context, (width * .2).clamp(64, 104),
              weight: FontWeight.w700, color: layerMint, tracking: 0, height: 1, rtlHeight: 1),
        ),
        if (w.score > 0 && w.score > w.best0) _RecordPill(context.t('g.record')),
        _CoverTitle(context.t('g.over'), key: const Key('gmOver')),
        _CoverWords(context.t('g.crush.end', {'n': context.fmtInt(w.crushed)}), key: const Key('gmEndText')),
        _CoverBest(
            '${context.t('g.reached', {'n': context.fmtInt(w.level)})}\n'
            '${context.t('g.best', {'n': context.fmtInt(best)})}'),
      ],
      actions: (width) => SizedBox(
        // .gmCover .btns
        width: math.min(width, 380),
        child: Row(spacing: 10, children: [
          Expanded(
            child: NButton(
              key: const Key('gmAgain'),
              label: context.t('g.again'),
              kind: ButtonKind.mint,
              big: true,
              minHeight: 54,
              autofocus: true,
              onPressed: _play,
            ),
          ),
          Expanded(
            child: NButton(
              key: const Key('gmEndClose'),
              label: context.t('sos.close'),
              kind: ButtonKind.layer,
              big: true,
              minHeight: 54,
              onPressed: () => Navigator.maybePop(context),
            ),
          ),
        ]),
      ),
    );
  }

  /// .qz: where the round is, the question and its clock, the options, and once answered why.
  Widget _question(BuildContext context) {
    final q = _quiz;
    final chem = widget.game == 'chem';
    final id = q.deck[q.index];
    final done = q.answer != null;
    final width = MediaQuery.sizeOf(context).width;
    final ink = display(context, 15,
            color: layerFaint, tracking: 0, height: displayNormal(15), rtlHeight: displayNormalArabic(15))
        .copyWith(fontFeatures: tabular);
    final options = [
      for (final (k, v) in q.options.indexed)
        _Option(
          key: Key('opt-$v'),
          letter: chem ? (Directionality.of(context) == TextDirection.rtl ? 'أبجد' : 'ABCD')[k] : null,
          label: chem ? context.t('chem.$v.in') : context.t('g.$v'),
          mark: !done
              ? _Mark.none
              : q.isRight(v)
                  ? _Mark.right
                  : v == q.answer
                      ? _Mark.wrong
                      : _Mark.dim,
          onTap: done ? null : () => _choose(v),
        ),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
      // .qTop: one line spaced out, as the web's; with a big font what does not fit goes to the next line
      // whole, rather than squeezed until its words break.
      Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 4,
          children: [
            Text(isolate(context, '${context.fmtInt(q.index + 1)} / ${context.fmtInt(q.deck.length)}'),
                key: const Key('qNum'), style: ink),
            if (q.streak >= 2)
              Row(key: const Key('qStreakRow'), mainAxisSize: MainAxisSize.min, spacing: 5, children: [
                const Svg(Glyph.flame, size: 17, color: _gold),
                Flexible(
                  child: Text(context.t('g.streak', {'n': context.fmtInt(q.streak)}),
                      key: const Key('qStreak'), style: ink.copyWith(color: _gold)),
                ),
              ]),
            Text(context.t('g.score', {'n': context.fmtInt(q.score)}), key: const Key('qScore'), style: ink),
          ]),
      // .qDots
      ExcludeSemantics(
        child: Row(spacing: 5, children: [
          for (var k = 0; k < q.deck.length; k++)
            Expanded(
              child: Container(
                height: 5,
                decoration: BoxDecoration(
                  color: k < q.index
                      ? layerMint
                      : k == q.index
                          ? layerWhite
                          : const Color.fromRGBO(255, 255, 255, .12),
                  borderRadius: const BorderRadius.all(Radius.circular(5)),
                ),
              ),
            ),
        ]),
      ),
      _card(context, chem ? context.t('g.chem.q', {'chem': context.t('chem.$id')}) : context.t('tf.$id'), width),
      // .qOpts: the chem answers one under the other, true and false side by side.
      if (chem)
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: options)
      else
        EvenRow(gap: 10, children: options),
      if (done) ...[
        _feedback(context, q, chem, id),
        NButton(
          key: const Key('gmNext'),
          label: context.t('g.next'),
          kind: ButtonKind.mint,
          big: true,
          minHeight: 54,
          autofocus: true,
          onPressed: _next,
        ),
      ],
    ]);
  }

  /// .qCard: the game's icon, the question and its clock.
  Widget _card(BuildContext context, String question, double width) {
    final done = _quiz.answer != null;
    final tint = _hurry ? _low : layerFaint;
    return Container(
      key: const Key('qCard'),
      padding: const EdgeInsets.all(20 - 1),
      decoration: BoxDecoration(
        gradient: const CssLinearGradient(160, colors: [Color(0xFF1D47B8), Color(0xFF102F86)]),
        // The inset 1 px ring (the border's width is taken from the padding, as an inset shadow takes none).
        border: Border.all(color: const Color.fromRGBO(159, 228, 255, .16)),
        borderRadius: const BorderRadius.all(Radius.circular(24)),
        boxShadow: [cssShadow(0, 16, 34, -22, const Color.fromRGBO(0, 0, 0, .7))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 14, children: [
        ExcludeSemantics(
          child: Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Color.fromRGBO(159, 228, 255, .14),
              borderRadius: BorderRadius.all(Radius.circular(15)),
            ),
            child: Svg(Glyph.games[widget.game]!, size: 26, color: layerMint),
          ),
        ),
        Semantics(
          liveRegion: true,
          child: Text(question,
              key: const Key('qQ'),
              style: display(context, (width * .056).clamp(21, 26),
                  color: layerWhite, tracking: 0, height: 1.35, rtlHeight: 1.6)),
        ),
        // .qTime: the clock and the time left; once answered, empty and faint.
        ExcludeSemantics(
          child: Opacity(
            opacity: done ? .35 : 1,
            child: Row(key: const Key('qTime'), spacing: 8, children: [
              Svg(Glyph.clock, size: 18, color: tint),
              Expanded(
                child: ClipRRect(
                  borderRadius: const BorderRadius.all(Radius.circular(7)),
                  child: Container(
                    height: 7,
                    color: const Color.fromRGBO(255, 255, 255, .1),
                    child: ValueListenableBuilder(
                      valueListenable: _time,
                      builder: (context, left, _) => FractionallySizedBox(
                        key: const Key('qBar'),
                        alignment: AlignmentDirectional.centerStart,
                        widthFactor: left,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: _hurry ? _low : layerMint,
                            borderRadius: const BorderRadius.all(Radius.circular(7)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  /// .qFb: right, wrong or out of time, and why; for chem, where the facts come from.
  Widget _feedback(BuildContext context, Quiz q, bool chem, String id) {
    final ok = q.isRight(q.answer!);
    final line = chem
        ? capFirst(
            context.t('g.chem.a', {'chem': context.t('chem.$id'), 'thing': context.t('chem.$id.in')}),
            NafasScope.of(context).store.lang)
        : context.t('tf.$id.a');
    final ring = ok
        ? const BorderSide(color: Color.fromRGBO(159, 228, 255, .5), width: 1.5)
        : const BorderSide(color: Color.fromRGBO(255, 155, 133, .45), width: 1.5);
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('qFb'),
        padding: const EdgeInsets.symmetric(vertical: 14 - 1.5, horizontal: 16 - 1.5),
        decoration: BoxDecoration(
          color: _optBg,
          border: Border.fromBorderSide(ring),
          borderRadius: const BorderRadius.all(Radius.circular(18)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 4, children: [
          Text(context.t(ok ? 'g.right' : q.answer == '__time' ? 'g.time' : 'g.wrong'),
              key: const Key('qFbHead'),
              style: display(context, 18,
                  color: ok ? layerMint : _low,
                  tracking: 0,
                  height: displayNormal(18),
                  rtlHeight: displayNormalArabic(18))),
          Text(line, key: const Key('qFbLine'), style: text(context, 16, color: layerWords)),
          if (chem)
            Text('American Lung Association',
                key: const Key('qFbSrc'), style: text(context, 13, color: const Color(0xFF93A7DA))),
        ]),
      ),
    );
  }

  /// .qEnd: the score, a record when it beats the best, the closing words, the best, and again or close.
  Widget _end(BuildContext context) {
    final q = _quiz;
    final width = MediaQuery.sizeOf(context).width;
    final n = context.fmtInt(q.deck.length);
    final best = NafasScope.of(context).store.bests[widget.game] ?? 0;
    final words = text(context, 16, color: layerWords);
    return Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
      Semantics(
        liveRegion: true,
        child: Text(isolate(context, '${context.fmtInt(q.score)}/$n'),
            key: const Key('qS'),
            textAlign: TextAlign.center,
            style: display(context, (width * .16).clamp(56, 84),
                    weight: FontWeight.w700, color: layerMint, tracking: 0, height: 1, rtlHeight: 1)
                .copyWith(fontFeatures: tabular)),
      ),
      if (q.score > q.best0) _RecordPill(context.t('g.record')),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 24 * 16),
        child: Text(context.t('g.${widget.game}.end'), textAlign: TextAlign.center, style: words),
      ),
      // .gmBest, which .qEnd p colours like the words above it.
      Text(context.t('g.best', {'n': isolate(context, '${context.fmtInt(best)}/$n')}),
          key: const Key('gmBest'),
          textAlign: TextAlign.center,
          style: display(context, 15,
              color: layerWords, tracking: 0, height: displayNormal(15), rtlHeight: displayNormalArabic(15))),
      Row(spacing: 10, children: [
        Expanded(
          child: NButton(
            key: const Key('gmAgain'),
            label: context.t('g.again'),
            kind: ButtonKind.mint,
            big: true,
            minHeight: 54,
            autofocus: true,
            onPressed: () => setState(_start),
          ),
        ),
        Expanded(
          child: NButton(
            key: const Key('gmEndClose'),
            label: context.t('sos.close'),
            kind: ButtonKind.layer,
            big: true,
            minHeight: 54,
            onPressed: () => Navigator.maybePop(context),
          ),
        ),
      ]),
    ]);
  }
}

/// How an option shows once the question is answered (.qOpt.ok, .no, .dim).
enum _Mark { none, right, wrong, dim }

/// .qOpt: a chem answer with its letter, or true or false; once answered, the right one with a tick, the
/// wrong choice in coral and the rest faded.
class _Option extends StatelessWidget {
  const _Option({super.key, required this.letter, required this.label, required this.mark, required this.onTap});

  final String? letter;
  final String label;
  final _Mark mark;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final big = letter == null;
    const radius = BorderRadius.all(Radius.circular(18));
    final (bg, line) = switch (mark) {
      _Mark.right => (const Color.fromRGBO(159, 228, 255, .16), layerMint),
      _Mark.wrong => (const Color.fromRGBO(255, 122, 95, .14), _coral),
      _ => (_optBg, _optLine),
    };
    final words = display(context, big ? 20 : 17, color: _optInk, tracking: 0, height: 1.3, rtlHeight: 1.6);
    final name = Text(label, textAlign: big ? TextAlign.center : TextAlign.start, style: words);
    return Opacity(
      opacity: mark == _Mark.dim ? .5 : 1,
      child: Pressable(
        onTap: onTap,
        scale: .985,
        radius: radius,
        child: Container(
          constraints: BoxConstraints(minHeight: big ? 72 : 60),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
          decoration: BoxDecoration(color: bg, border: Border.all(color: line, width: 1.5), borderRadius: radius),
          child: Row(
              mainAxisAlignment: big ? MainAxisAlignment.center : MainAxisAlignment.start,
              spacing: 12,
              children: [
            if (letter case final l?)
              ExcludeSemantics(
                child: Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: switch (mark) {
                      _Mark.right => layerMint,
                      _Mark.wrong => _coral,
                      _ => const Color.fromRGBO(255, 255, 255, .08),
                    },
                    borderRadius: const BorderRadius.all(Radius.circular(10)),
                  ),
                  child: Text(l,
                      style: display(context, 15,
                          weight: FontWeight.w700,
                          color: switch (mark) {
                            _Mark.right => _onMint,
                            _Mark.wrong => const Color(0xFF2A0B05),
                            _ => layerFaint,
                          },
                          tracking: 0,
                          height: displayNormal(15),
                          rtlHeight: displayNormalArabic(15))),
                ),
              ),
            // True or False is one word: when it and its tick do not fit (a long word, a big font) it shrinks
            // to fit, whole, rather than break in two.
            if (big) Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: name)) else Expanded(child: name),
            if (mark == _Mark.right) const Svg(Glyph.check, size: 22, color: _optInk),
          ]),
        ),
      ),
    );
  }
}

/// Which cover is over the stage of "Save your lungs" (gm.cover).
enum _Cover { intro, end }

/// How wide [s] is on one line in [style], as the Text that shows it would be (its max-content width).
double _lineWidth(BuildContext context, String s, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: s, style: DefaultTextStyle.of(context).style.merge(style)),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// A part of a cover, which knows how wide it is when nothing wraps it.
abstract class _CoverPart extends StatelessWidget {
  const _CoverPart({super.key});

  double lineWidth(BuildContext context);
}

/// .gmCover h2
class _CoverTitle extends _CoverPart {
  const _CoverTitle(this.title, {super.key});

  final String title;

  TextStyle _style(BuildContext context) =>
      display(context, (MediaQuery.sizeOf(context).width * .065).clamp(24, 32), color: layerWhite);

  @override
  double lineWidth(BuildContext context) => _lineWidth(context, title, _style(context));

  @override
  Widget build(BuildContext context) => Semantics(header: true, child: BalancedText(title, style: _style(context)));
}

/// .gmCover p: at most 24em wide.
class _CoverWords extends _CoverPart {
  const _CoverWords(this.words, {super.key});

  final String words;

  TextStyle _style(BuildContext context) => text(context, 16, color: layerWords);

  @override
  double lineWidth(BuildContext context) => math.min(_lineWidth(context, words, _style(context)), 24 * 16);

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 24 * 16),
        child: Text(words, textAlign: TextAlign.center, style: _style(context)),
      );
}

/// .gmCover .gmBest: the best score (and at the end, first the level reached), in mint.
class _CoverBest extends _CoverPart {
  const _CoverBest(this.words);

  final String words;

  TextStyle _style(BuildContext context) => display(context, 15,
      color: layerMint, tracking: 0, height: displayNormal(15), rtlHeight: displayNormalArabic(15));

  @override
  double lineWidth(BuildContext context) => _lineWidth(context, words, _style(context));

  @override
  Widget build(BuildContext context) =>
      Text(words, key: const Key('gmBest'), textAlign: TextAlign.center, style: _style(context));
}

/// A line of its own style: the big score (.gmBig).
class _CoverLine extends _CoverPart {
  const _CoverLine(this.words, {super.key, required this.style});

  final String words;
  final TextStyle style;

  @override
  double lineWidth(BuildContext context) => _lineWidth(context, words, style);

  @override
  Widget build(BuildContext context) => Text(words, textAlign: TextAlign.center, style: style);
}

/// .gmRec: "New record!" on gold.
class _RecordPill extends _CoverPart {
  const _RecordPill(this.words);

  final String words;

  TextStyle _style(BuildContext context) => display(context, 15,
      weight: FontWeight.w700,
      color: const Color(0xFF3A2A00),
      tracking: 0,
      height: displayNormal(15),
      rtlHeight: displayNormalArabic(15));

  @override
  double lineWidth(BuildContext context) => _lineWidth(context, words, _style(context)) + 28;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 32),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: const BoxDecoration(color: _gold, borderRadius: BorderRadius.all(Radius.circular(999))),
        child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(words, key: const Key('gmRec'), style: _style(context)),
        ]),
      );
}

/// .gmCover's grid: [children] one under the other 12 apart, centred on the stage, in a column as wide as
/// the widest of them (at most the room inside the 24 px padding); [actions] are given that width. When the
/// stage is too short for them, they scroll.
class _CoverColumn extends StatelessWidget {
  const _CoverColumn({required this.children, required this.actions});

  final List<_CoverPart> children;
  final Widget Function(double width) actions;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final room = math.max(0.0, box.maxWidth - 48);
        final width = math.min(room, children.fold(0.0, (w, c) => math.max(w, c.lineWidth(context))));
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: box.maxWidth, minHeight: box.maxHeight),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: SizedBox(
                  width: width,
                  child: Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [...children, actions(width)]),
                ),
              ),
            ),
          ),
        );
      });
}

/// .gmStage: the canvas of "Save your lungs", with its HUD over it while the game runs and [cover] on top
/// when given. It gives [world] its size, steps it while it runs (never while the app is away), and turns a
/// finger's touch into a tap at the same place on the stage, in its own coordinates, in every language.
class CrushStage extends StatefulWidget {
  const CrushStage({super.key, required this.world, this.cover});

  final CrushWorld world;
  final Widget? cover;

  @override
  State<CrushStage> createState() => _CrushStageState();
}

class _CrushStageState extends State<CrushStage> with SingleTickerProviderStateMixin {
  late final FrontTicker _ticker;

  /// Ticks on every change, to repaint the canvas without building the stage again.
  final _frames = ValueNotifier<int>(0);

  /// What the HUD shows: score, level, hearts.
  late (int, int, int) _hud;

  @override
  void initState() {
    super.initState();
    _ticker = FrontTicker(this, _frame);
    _hud = _read();
    _sync();
  }

  @override
  void didUpdateWidget(CrushStage old) {
    super.didUpdateWidget(old);
    _hud = _read();
    _sync();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frames.dispose();
    super.dispose();
  }

  (int, int, int) _read() => (widget.world.score, widget.world.level, widget.world.hearts);

  /// The clock runs while the world does.
  void _sync() => widget.world.running ? _ticker.start() : _ticker.stop();

  void _frame(double dt) {
    if (!widget.world.running) return _ticker.stop();
    widget.world.step(dt);
    _changed();
  }

  void _tap(PointerDownEvent e) {
    if (!widget.world.running) return;
    widget.world.tap(e.localPosition);
    _changed();
  }

  void _changed() {
    _frames.value++;
    final hud = _read();
    if (hud != _hud && mounted) setState(() => _hud = hud);
  }

  @override
  Widget build(BuildContext context) {
    final world = widget.world;
    final least = math.max(420.0, MediaQuery.sizeOf(context).height * .62);
    const radius = BorderRadius.all(Radius.circular(26));
    return LayoutBuilder(builder: (context, box) {
      // flex: 1 and min-height: max(420px, 62vh)
      final size = Size(box.maxWidth, box.constrainHeight(math.max(box.minHeight, least)));
      world.resize(size);
      return SizedBox.fromSize(
        size: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: const RadialGradient(
              center: Alignment.bottomCenter,
              colors: [Color(0xFF1F4FC9), Color(0xFF143892), Color(0xFF0C2468)],
              stops: [0, .52, 1],
              transform: CssEllipse(Alignment.bottomCenter, 1.2, .7),
            ),
            // the inset 1 px ring, under the canvas
            border: Border.all(color: const Color.fromRGBO(159, 228, 255, .16)),
            borderRadius: radius,
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: Stack(children: [
              Positioned.fill(
                child: Semantics(
                  image: true,
                  label: context.t('g.crush.d'),
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: _tap,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: CrushPainter(
                          world,
                          shake: !MediaQuery.disableAnimationsOf(context),
                          comboText: (n) => context.t('g.combo', {'n': context.fmtInt(n)}),
                          levelText: (n) => context.t('g.level', {'n': context.fmtInt(n)}),
                          textDirection: Directionality.of(context),
                          repaint: _frames,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (world.running && widget.cover == null)
                Positioned(top: 12, left: 12, right: 12, child: _hudRow(context)),
              if (widget.cover case final cover?)
                Positioned.fill(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
                    child: ColoredBox(color: const Color.fromRGBO(6, 18, 58, .74), child: cover),
                  ),
                ),
            ]),
          ),
        ),
      );
    });
  }

  /// .gmHud: score, level and hearts, left to right in every language, not in the way of the fingers.
  Widget _hudRow(BuildContext context) {
    final (score, level, hearts) = _hud;
    final coral = NafasColors.of(context).coral;
    Widget pill(Widget child, {double side = 14, double least = 0, bool shrink = false}) => ClipRRect(
          borderRadius: const BorderRadius.all(Radius.circular(999)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
            child: Container(
              constraints: BoxConstraints(minHeight: 40, minWidth: least),
              // the 1 px ring is inside the padding, as an inset shadow is
              padding: EdgeInsets.symmetric(horizontal: side - 1),
              decoration: BoxDecoration(
                color: const Color.fromRGBO(6, 20, 64, .55),
                border: Border.all(color: const Color.fromRGBO(159, 228, 255, .18)),
                borderRadius: const BorderRadius.all(Radius.circular(999)),
              ),
              child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 4,
                  children: [if (shrink) Flexible(child: child) else child]),
            ),
          ),
        );
    return IgnorePointer(
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, spacing: 8, children: [
          pill(
            Text(context.fmtInt(score),
                key: const Key('hSc'),
                // 800 in css/move.css; Sora's heaviest weight is 700, as in the web app's font.
                style: display(context, 24,
                        weight: FontWeight.w700, color: layerWhite, tracking: 0, height: displayNormal(24))
                    .copyWith(fontFeatures: tabular)),
            least: 56,
          ),
          // With a big font the level gives way and its words shrink to fit.
          Flexible(
            child: pill(
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(context.t('g.level', {'n': context.fmtInt(level)}),
                    key: const Key('hLv'),
                    style: display(context, 15, color: layerMint, tracking: 0, height: displayNormal(15))),
              ),
              shrink: true,
            ),
          ),
          pill(
            Row(key: const Key('hts'), mainAxisSize: MainAxisSize.min, spacing: 4, children: [
              for (var k = 0; k < 3; k++)
                // .hts: the coral of a dark page, as the layer is one (color-scheme: dark)
                Svg(Glyph.solidHeart, size: 22, color: k < hearts ? coral : const Color.fromRGBO(255, 255, 255, .2)),
            ]),
            side: 10,
          ),
        ]),
      ),
    );
  }
}
