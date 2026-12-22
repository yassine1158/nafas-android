/// The game layer (#game, js/features/games.js openGame … closeGame) with the two quizzes, "What's in a
/// cigarette" (chem) and "True or false" (tf): ten questions, 15 s each, the answer explained after each,
/// then the score with the best one. Back or the × closes it at any time.
library;

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/core.dart';
import '../core/quiz.dart';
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

/// Opens [game] (one of core.dart's games) over everything (openGame). [random] shuffles the questions
/// (tests give a seeded one). "Save your lungs" is not here yet.
Future<void> openGame(BuildContext context, String game, {math.Random? random}) {
  if (game == 'crush') throw UnimplementedError('Save your lungs');
  return openLayer<void>(context, GameScreen(game: game, random: random));
}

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

  @override
  void initState() {
    super.initState();
    _ticker = FrontTicker(this, _frame);
    _start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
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
    final finished = _quiz.finished;
    return LayerFrame(
      label: title,
      head: LayerHead(
        title: title,
        sub: context.t('g.${widget.game}.d'),
        titleKey: const Key('gmT'),
        subKey: const Key('gmS'),
        closeKey: const Key('gmClose'),
      ),
      room: finished ? LayerRoom.aroundLast : LayerRoom.end,
      children: [if (finished) Center(child: _end(context)) else _question(context)],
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
      // .qTop
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, spacing: 10, children: [
        Text(isolate(context, '${context.fmtInt(q.index + 1)} / ${context.fmtInt(q.deck.length)}'),
            key: const Key('qNum'), style: ink),
        if (q.streak >= 2)
          Row(key: const Key('qStreakRow'), mainAxisSize: MainAxisSize.min, spacing: 5, children: [
            const Svg(Glyph.flame, size: 17, color: _gold),
            Text(context.t('g.streak', {'n': context.fmtInt(q.streak)}),
                key: const Key('qStreak'), style: ink.copyWith(color: _gold)),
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
      if (q.score > q.best0)
        Container(
          constraints: const BoxConstraints(minHeight: 32),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: const BoxDecoration(color: _gold, borderRadius: BorderRadius.all(Radius.circular(999))),
          child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(context.t('g.record'),
                key: const Key('gmRec'),
                style: display(context, 15,
                    weight: FontWeight.w700,
                    color: const Color(0xFF3A2A00),
                    tracking: 0,
                    height: displayNormal(15),
                    rtlHeight: displayNormalArabic(15))),
          ]),
        ),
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
            if (big) name else Expanded(child: name),
            if (mark == _Mark.right) const Svg(Glyph.check, size: 22, color: _optInk),
          ]),
        ),
      ),
    );
  }
}
