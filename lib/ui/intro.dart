/// The intro (index.html #intro, js/features/onboarding.js, css/onboarding.css): six slides on the
/// blue band, swiped or stepped with Next, the life calculator on the fourth, Skip to go straight to
/// onboarding, and the language button. Back goes to the slide before; on the first it leaves.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show kPrimaryButton, kTouchSlop;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/core.dart';
import '../i18n/i18n.dart';
import 'icons.dart';
import 'intro_art.dart';
import 'pickers.dart';
import 'scope.dart';
import 'sub_page.dart';
import 'theme.dart';
import 'widgets.dart';

class Intro extends StatefulWidget {
  const Intro({super.key, required this.slide, required this.calcN, required this.onCalcStep, required this.onDone});

  /// The slide to open on.
  final int slide;

  /// The calculator's cigarettes a day (1 to 80), and what adds −1 or +1 to it.
  final int calcN;
  final ValueChanged<int> onCalcStep;

  /// Skip, or "I'm ready" on the last slide.
  final VoidCallback onDone;

  static const count = 6, last = count - 1;

  @override
  State<Intro> createState() => _IntroState();
}

class _IntroState extends State<Intro> {
  late final _pages = PageController(initialPage: widget.slide);
  late int _i = widget.slide;
  final _focus = FocusNode(debugLabel: 'intro');

  @override
  void dispose() {
    _pages.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _go(int i) {
    final to = i.clamp(0, Intro.last);
    if (to == _i) return;
    setState(() => _i = to);
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(to);
    } else {
      _pages.animateToPage(to, duration: const Duration(milliseconds: 380), curve: Curves.easeInOut);
    }
  }

  void _next() => _i == Intro.last ? widget.onDone() : _go(_i + 1);

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return AnnotatedRegion(
      value: bandBars,
      child: PopScope(
        canPop: _i == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _go(_i - 1);
        },
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.arrowRight): () => _go(_i + (rtl ? -1 : 1)),
            const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _go(_i + (rtl ? 1 : -1)),
          },
          child: Focus(
            focusNode: _focus,
            autofocus: true,
            child: DecoratedBox(
              key: const Key('intro'),
              // radial-gradient(90% 60% at 50% 20%, #2f62ea 0, var(--band) 65%) var(--band)
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -.6),
                  radius: .5,
                  colors: [const Color(0xFF2F62EA), c.band],
                  stops: const [0, .65],
                  transform: const CssEllipse(Alignment(0, -.6), .9, .6),
                ),
              ),
              // Material gives the words their text style.
              child: Material(
                type: MaterialType.transparency,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: AnimatedOpacity(
                        key: const Key('inBg'),
                        opacity: _i == 0 ? 1 : 0,
                        // A fade, kept when less motion is asked for, as in the web app.
                        duration: const Duration(milliseconds: 500),
                        child: const _Photo(),
                      ),
                    ),
                    Column(
                      children: [
                        const _Top(),
                        Expanded(
                          child: PageView(
                            controller: _pages,
                            onPageChanged: (i) => setState(() => _i = i),
                            children: [for (var i = 0; i < Intro.count; i++) _slide(context, i)],
                          ),
                        ),
                        _foot(context),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _slide(BuildContext context, int i) {
    final size = MediaQuery.sizeOf(context);
    final vw = size.width / 100, vh = size.height / 100;
    final art = [62 * vw, 290.0, 36 * vh].reduce(math.min);
    final scope = NafasScope.of(context);
    final lang = scope.store.lang;
    final c = NafasColors.of(context);
    const white = Color(0xFFFFFFFF);
    final n = (15 * vw).clamp(52.0, 88.0);
    final slN = display(
      context,
      n,
      weight: FontWeight.w700,
      color: c.mint,
      tracking: -.04,
      height: 1,
    ).copyWith(height: 1, fontFeatures: const [FontFeature.tabularFigures()]);
    final tSize = (4.8 * vw).clamp(19.0, 25.0);
    final slT = display(context, tSize, weight: FontWeight.w500, color: white, tracking: 0, height: 1.4);
    Widget title(String key) => BalancedText(context.t(key), style: slT, maxWidth: 21 * tSize);
    Widget number(String key) => Text(context.t(key), textAlign: TextAlign.center, style: slN);
    Widget source(String s) => Text(
      s,
      textAlign: TextAlign.center,
      style: text(context, 13, color: c.bMuted, height: 1.55),
    );
    return switch (i) {
      0 => _Slide(
        index: 0,
        photo: true,
        children: [
          BalancedText(
            context.t('intro.s0.t'),
            maxWidth: 11 * (11 * vw).clamp(40.0, 64.0),
            style: display(
              context,
              (11 * vw).clamp(40.0, 64.0),
              weight: FontWeight.w700,
              color: white,
              tracking: -.035,
            ),
          ),
          BalancedText(
            context.t('intro.s0.sub'),
            maxWidth: 21 * tSize,
            // text-shadow: 0 1px 12px rgba(0,0,0,.35)
            style: slT.copyWith(
              shadows: const [Shadow(color: Color(0x59000000), offset: Offset(0, 1), blurRadius: 9.53)],
            ),
          ),
        ],
      ),
      1 => _Slide(
        index: 1,
        children: [
          IntroPicture(IntroArt.heart, width: art),
          number('intro.s1.n'),
          title('intro.s1.t'),
          source('WHO · NHS'),
        ],
      ),
      2 => _Slide(
        index: 2,
        children: [
          IntroPicture(IntroArt.ring, width: art),
          number('intro.s2.n'),
          title('intro.s2.t'),
          source('WHO'),
        ],
      ),
      3 => _Calculator(
        index: 3,
        n: widget.calcN,
        onStep: widget.onCalcStep,
        dayWord: (d) => scope.i18n.dayWord(lang, d),
      ),
      4 => _Slide(
        index: 4,
        children: [
          IntroPicture(IntroArt.breathe, width: art),
          number('intro.s3.n'),
          title('intro.s3.t'),
        ],
      ),
      _ => _Slide(
        index: 5,
        children: [
          IntroPicture(IntroArt.lungs, width: art),
          number('intro.s4.n'),
          title('intro.s4.t'),
        ],
      ),
    };
  }

  Widget _foot(BuildContext context) {
    final g = gutters(context);
    final last = _i == Intro.last;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: EdgeInsets.fromLTRB(g.left, 6, g.right, 18 + MediaQuery.paddingOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 16,
            children: [
              StepDots(count: Intro.count, on: (k) => k == _i, width: 150),
              Row(
                spacing: 10,
                children: [
                  if (!last)
                    NButton(
                      key: const Key('inSkip'),
                      label: context.t('intro.skip'),
                      kind: ButtonKind.onBand,
                      big: true,
                      onPressed: widget.onDone,
                    ),
                  Expanded(
                    child: NButton(
                      key: const Key('inNext'),
                      label: context.t(last ? 'intro.start' : 'intro.next'),
                      kind: ButtonKind.mint,
                      big: true,
                      onPressed: _next,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The logo and the language button (.inTop).
class _Top extends StatelessWidget {
  const _Top();

  @override
  Widget build(BuildContext context) {
    final g = gutters(context);
    final c = NafasColors.of(context);
    final lang = NafasScope.of(context).store.lang;
    final label = I18n.langs.firstWhere((l) => l.code == lang, orElse: () => I18n.langs[2]).label;
    const radius = BorderRadius.all(Radius.circular(999));
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Padding(
          padding: EdgeInsets.fromLTRB(g.left, 14 + MediaQuery.paddingOf(context).top, g.right, 0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            spacing: 12,
            children: [
              const Flexible(child: Brand()),
              Pressable(
                key: const Key('introLang'),
                onTap: () => showLangPicker(context),
                radius: radius,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: const Color(0x0FFFFFFF),
                    border: Border.all(color: const Color(0x3DFFFFFF)),
                    borderRadius: radius,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 8,
                    children: [
                      Svg(Glyph.globe, size: 18, color: c.mint),
                      Text(
                        label,
                        textDirection: I18n.dir(lang),
                        style: text(context, 16, weight: FontWeight.w600, color: const Color(0xFFFFFFFF), height: 1.2),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The photo of someone breathing by the sea behind the first slide, darkened at the top and
/// melting into the band at the bottom (#intro .inBg).
class _Photo extends StatelessWidget {
  const _Photo();

  @override
  Widget build(BuildContext context) {
    final band = NafasColors.of(context).band;
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/img/breathe.jpg',
          fit: BoxFit.cover,
          alignment: const Alignment(0, -.24),
          excludeFromSemantics: true,
          gaplessPlayback: true,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color.fromRGBO(10, 32, 100, .55),
                const Color.fromRGBO(10, 32, 100, 0),
                band.withValues(alpha: 0),
                band.withValues(alpha: .8),
                band,
              ],
              stops: const [0, .2, .4, .64, .9],
            ),
          ),
        ),
      ],
    );
  }
}

/// One slide (.slide): its pieces in a centred column (at the bottom on the photo), scrolling if the
/// screen is too short for them.
class _Slide extends StatelessWidget {
  const _Slide({required this.index, required this.children, this.photo = false, this.gap = 12});

  final int index;
  final List<Widget> children;
  final bool photo;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final g = gutters(context);
    final pad = EdgeInsets.fromLTRB(g.left, 8, g.right, photo ? 6 : 8);
    return Semantics(
      container: true,
      label: '${index + 1} / ${Intro.count}',
      child: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          padding: pad,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: math.max(0, box.maxHeight - pad.vertical)),
            child: Column(
              mainAxisAlignment: photo ? MainAxisAlignment.end : MainAxisAlignment.center,
              spacing: gap,
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}

/// The life calculator (.calcS): cigarettes a day, and the days of life they take in a year.
class _Calculator extends StatelessWidget {
  const _Calculator({required this.index, required this.n, required this.onStep, required this.dayWord});

  final int index;
  final int n;
  final ValueChanged<int> onStep;
  final String Function(int days) dayWord;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final vw = size.width / 100;
    const white = Color(0xFFFFFFFF);
    const tabular = [FontFeature.tabularFigures()];
    final days = lifeLostDays(n.toDouble()).round();
    final big = (15 * vw).clamp(52.0, 84.0);
    final q = (5.4 * vw).clamp(21.0, 28.0);
    final output = display(context, 40, color: white, height: 1).copyWith(height: 1, fontFeatures: tabular);
    // min-width: 2.2ch, the width of two zeros and a bit.
    final zero = (TextPainter(
      text: TextSpan(text: '0', style: output),
      textDirection: TextDirection.ltr,
    )..layout()).width;
    return _Slide(
      index: index,
      gap: 8,
      children: [
        if (size.height > 700) const IntroPicture(IntroArt.hourglass, width: 64),
        BalancedText(
          context.t('intro.calc.title'),
          maxWidth: 16 * q,
          style: display(context, q, color: white, tracking: 0, height: 1.25),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 18,
              children: [
                _StepButton(key: const Key('calcMinus'), label: '−', onStep: () => onStep(-1)),
                ConstrainedBox(
                  constraints: BoxConstraints(minWidth: 2.2 * zero),
                  child: Semantics(
                    liveRegion: true,
                    child: Text('$n', key: const Key('calcN'), textAlign: TextAlign.center, style: output),
                  ),
                ),
                _StepButton(key: const Key('calcPlus'), label: '+', onStep: () => onStep(1)),
              ],
            ),
          ),
        ),
        Text(
          context.t('f.perDay'),
          textAlign: TextAlign.center,
          style: text(context, 15, color: c.bMuted, height: 1.55),
        ),
        Padding(
          padding: EdgeInsets.only(top: size.height > 700 ? 8 : 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            spacing: 10,
            children: [
              Text(
                '$days',
                key: const Key('calcD'),
                style: display(
                  context,
                  big,
                  weight: FontWeight.w700,
                  color: c.mint,
                  tracking: -.04,
                  height: 1,
                ).copyWith(height: 1, fontFeatures: tabular),
              ),
              Text(
                dayWord(days),
                key: const Key('calcDU'),
                style: display(context, 22, color: c.mint, tracking: 0).copyWith(height: 1.26),
              ),
            ],
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 20 * 17),
          child: Text(
            context.t('intro.calc.res'),
            textAlign: TextAlign.center,
            style: display(context, 17, weight: FontWeight.w500, color: white, tracking: 0, height: 1.35),
          ),
        ),
        BalancedText(
          context.t('intro.calc.t'),
          maxWidth: 26 * 15,
          style: text(context, 15, color: c.bMuted, height: 1.5),
        ),
        Text(
          'UCL · Journal of Addiction · 2024',
          textAlign: TextAlign.center,
          style: text(context, 13, color: c.bMuted, height: 1.55),
        ),
      ],
    );
  }
}

/// The calculator's − and +: one step on a press, then every 70 ms after 380 ms while held; a
/// screen reader or a keyboard steps once.
class _StepButton extends StatefulWidget {
  const _StepButton({super.key, required this.label, required this.onStep});

  final String label;
  final VoidCallback onStep;

  @override
  State<_StepButton> createState() => _StepButtonState();
}

class _StepButtonState extends State<_StepButton> {
  Timer? _wait, _repeat;
  Offset? _from;

  void _down(PointerDownEvent e) {
    if (e.buttons & kPrimaryButton == 0) return;
    _stop();
    widget.onStep();
    setState(() => _from = e.position);
    _wait = Timer(
      const Duration(milliseconds: 380),
      () => _repeat = Timer.periodic(const Duration(milliseconds: 70), (_) => widget.onStep()),
    );
  }

  void _stop() {
    _wait?.cancel();
    _repeat?.cancel();
    _wait = _repeat = null;
    if (_from != null && mounted) setState(() => _from = null);
  }

  @override
  void dispose() {
    _wait?.cancel();
    _repeat?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      label: widget.label,
      onTap: widget.onStep,
      child: FocusableActionDetector(
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => widget.onStep())},
        child: Listener(
          onPointerDown: _down,
          onPointerUp: (_) => _stop(),
          onPointerCancel: (_) => _stop(),
          // A finger that slides away (or starts a swipe) lets go.
          onPointerMove: (e) {
            final from = _from;
            if (from != null && (e.position - from).distance > kTouchSlop) _stop();
          },
          child: AnimatedScale(
            scale: _from != null ? .96 : 1,
            duration: still ? Duration.zero : const Duration(milliseconds: 160),
            child: Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0x12FFFFFF),
                border: Border.all(color: const Color(0x47FFFFFF)),
              ),
              child: ExcludeSemantics(
                child: Text(
                  widget.label,
                  style: display(
                    context,
                    26,
                    color: const Color(0xFFFFFFFF),
                    tracking: 0,
                    height: 1,
                  ).copyWith(height: 1),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
