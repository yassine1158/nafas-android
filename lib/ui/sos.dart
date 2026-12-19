/// The craving screen (#sos, js/features/sos.js): three minutes of breathing with the circle, your
/// reasons and three tips. "I held on" saves the craving beaten and asks what set it off (#trigDlg);
/// "I smoked" opens the slip window. Back or the × closes it and saves nothing.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/core.dart';
import '../core/model.dart';
import '../data/app_store.dart';
import 'celebrate.dart';
import 'icons.dart';
import 'pickers.dart';
import 'router.dart';
import 'scope.dart';
import 'slip.dart';
import 'theme.dart';
import 'toast.dart';
import 'today.dart' show reasonText;
import 'widgets.dart';

/// In, hold, out: their words and seconds (sos.js PHASES), 14 s a breath.
const _phases = [('sos.in', 4), ('sos.hold', 4), ('sos.out', 6)];

/// The countdown, in seconds (SOS_LEN).
const _length = 180;

// The layer's colours (css/overlays.css with css/theme.css).
const _bg = Color(0xFF0B1D55);
const _ink = Color(0xFFEEF3FF);
const _soft = Color(0xFFC3D1F5);
const _line = Color(0xFF2C4590);
const _deep = Color(0xFF06204A);
const _white = Color(0xFFFFFFFF);

/// Three of the twelve tips, in random order (sos.js: the twelve shuffled, the first three).
List<int> pickTips(math.Random random) => ([for (var i = 1; i <= 12; i++) i]..shuffle(random)).sublist(0, 3);

/// Opens the craving screen over everything, with [tips] (three of the twelve at random by default), and
/// goes on from how it is left.
Future<void> openSos(BuildContext context, {List<int>? tips}) async {
  final end = await openLayer<_End>(
      context, SosScreen(key: const Key('sosScreen'), tips: tips ?? pickTips(math.Random())));
  if (!context.mounted || end == null) return;
  final craving = end.craving;
  if (craving == null) return openSlip(context);
  await askTrigger(context, craving);
  // What the craving earned is celebrated once the window is closed (#trigDlg close: checkUnlocks).
  if (context.mounted) Celebrations.checkSoon(context);
}

/// How the craving screen was left: the craving beaten (and saved), or "I smoked".
class _End {
  const _End.held(Event e) : craving = e;
  const _End.smoked() : craving = null;

  final Event? craving;
}

/// The window after a craving beaten (#trigDlg): well done, and what set it off? A pick is noted on
/// [craving], with thanks; Skip or Back leaves it without.
Future<void> askTrigger(BuildContext context, Event craving) =>
    showNDialog<void>(context, (context) => _TriggerWindow(craving: craving));

class _TriggerWindow extends StatelessWidget {
  const _TriggerWindow({required this.craving});

  final Event craving;

  void _pick(BuildContext context, String id) {
    NafasScope.read(context).store.setTrigger(craving.id, id);
    showToast(context, context.t('trig.saved'));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    return NDialog(
      key: const Key('trigDlg'),
      title: context.t('sos.win'),
      titleKey: const Key('trigT'),
      center: true,
      icon: Container(
        key: const Key('winI'),
        width: 56,
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: c.soft, shape: BoxShape.circle),
        child: Svg(Glyph.win, size: 30, color: c.teal),
      ),
      children: [
        Text(context.t('trig.q'),
            key: const Key('trigQ'), textAlign: TextAlign.center, style: text(context, 16, color: c.muted)),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final id in triggers)
            NChip(
              key: Key('trig-$id'),
              label: context.t('trig.$id'),
              icon: Glyph.triggers[id],
              onTap: () => _pick(context, id),
            ),
        ]),
        LinkButton(
            key: const Key('trigSkip'), label: context.t('trig.skip'), onPressed: () => Navigator.pop(context)),
      ],
    );
  }
}

/// The craving screen itself, with [tips] (numbers of tip.1 to tip.12).
class SosScreen extends StatefulWidget {
  const SosScreen({super.key, required this.tips});

  final List<int> tips;

  @override
  State<SosScreen> createState() => _SosScreenState();
}

class _SosScreenState extends State<SosScreen> with SingleTickerProviderStateMixin {
  late final AppStore _store;
  late final int _start;
  late final Timer _timer;
  String _word = _phases.first.$1;
  int _left = _length;

  /// The ball's breath (@keyframes br), unless the phone asks for less motion.
  AnimationController? _ball;

  @override
  void initState() {
    super.initState();
    _store = NafasScope.read(context).store;
    _start = _store.now();
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (still) {
      _ball?.dispose();
      _ball = null;
    } else {
      _ball ??= AnimationController(vsync: this, duration: const Duration(seconds: 14))..repeat();
    }
  }

  @override
  void dispose() {
    _timer.cancel();
    _ball?.dispose();
    super.dispose();
  }

  /// The word of the breath and the seconds left, from the time gone by (sosTick).
  void _tick() {
    final sec = (_store.now() - _start) / 1000;
    var at = sec % 14;
    var word = _phases.first.$1;
    for (final (k, len) in _phases) {
      if (at < len) {
        word = k;
        break;
      }
      at -= len;
    }
    final left = math.max(0, _length - sec.floor());
    if (word != _word || left != _left) {
      setState(() {
        _word = word;
        _left = left;
      });
    }
  }

  void _held() => Navigator.pop(context, _End.held(_store.record('craving')));

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final width = media.size.width;
    final g = math.max(16.0, width * .05);
    final title = context.t('sos.title');
    final reasons = _store.profile?.reasons ?? const <String>[];
    final left = _left > 0
        ? context.t('sos.left', {'time': '${_left ~/ 60}:${(_left % 60).toString().padLeft(2, '0')}'})
        : context.t('sos.finished');
    const chipColors = (background: Color(0xFF14307A), line: _line, words: _ink);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 18,
      children: [
        // .sosTop: the title and the line under it, the × at the end.
        Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
              Semantics(
                header: true,
                child: BalancedText(title,
                    key: const Key('sosT'),
                    textAlign: TextAlign.start,
                    style: display(context, (width * .08).clamp(32, 44), weight: FontWeight.w700, color: _white)),
              ),
              Text(context.t('sos.sub'), key: const Key('sosSub'), style: text(context, 16, color: _soft)),
            ]),
          ),
          _CloseButton(key: const Key('sosClose'), label: context.t('sos.close'), onTap: () => Navigator.pop(context)),
        ]),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Center(
            child: _Breath(size: math.min(width * .66, 290), word: context.t(_word), left: _left, ball: _ball),
          ),
        ),
        Semantics(
          liveRegion: true,
          child: Text(left,
              key: const Key('sosLeft'),
              textAlign: TextAlign.center,
              style: display(context, 18,
                      color: _soft, tracking: 0, height: displayNormal(18), rtlHeight: displayNormalArabic(18))
                  .copyWith(fontFeatures: tabular)),
        ),
        if (reasons.isNotEmpty)
          _Box(
            key: const Key('sosReasonsBox'),
            title: context.t('sos.reasons'),
            child: Wrap(key: const Key('sosReasons'), spacing: 8, runSpacing: 8, children: [
              for (final (i, r) in reasons.indexed)
                NChip(key: Key('reason-$i'), label: reasonText(context, r), colors: chipColors),
            ]),
          ),
        _Box(
          key: const Key('sosTipsBox'),
          title: context.t('sos.tipsTitle'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
            for (final n in widget.tips) _Tip(n),
          ]),
        ),
        // .sosAct: held at the bottom of the screen until its own place scrolls into view.
        StickyBottom(
          child: DecoratedBox(
            key: const Key('sosAct'),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x000B1D55), _bg],
                stops: [0, .3],
              ),
            ),
            child: Padding(
              padding: EdgeInsets.only(top: 10, bottom: 4 + media.padding.bottom),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
                _SosButton(
                    key: const Key('sosDone'), label: context.t('sos.done'), main: true, onTap: _held),
                _SosButton(
                  key: const Key('sosSmoked'),
                  label: context.t('sos.smoked'),
                  onTap: () => Navigator.pop(context, const _End.smoked()),
                ),
              ]),
            ),
          ),
        ),
      ],
    );
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: title,
      child: Material(
        color: _bg,
        child: SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                // .sosIn: under the status bar; the actions' own padding clears the navigation bar.
                padding: EdgeInsets.fromLTRB(
                    math.max(g, media.padding.left), 16 + media.padding.top, math.max(g, media.padding.right), 24),
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// .close: a 44 px ring with an ×.
class _CloseButton extends StatelessWidget {
  const _CloseButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        radius: const BorderRadius.all(Radius.circular(22)),
        child: Semantics(
          label: label,
          child: Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: _line)),
            child: const Svg(Glyph.close, size: 18, color: _ink),
          ),
        ),
      );
}

/// .breath: the ball that grows and shrinks with the breath, inside the ring of time left, with the
/// word to follow; two faint rings around it.
class _Breath extends StatelessWidget {
  const _Breath({required this.size, required this.word, required this.left, required this.ball});

  final double size;
  final String word;
  final int left;
  final Animation<double>? ball;

  /// The ball's size at [t] (0 to 1) of a breath: grows in 4 s, stays 4 s, shrinks in 6 s (@keyframes br).
  static double scaleAt(double t) {
    const grown = .286, shrink = .571;
    if (t < grown) return .62 + .38 * Curves.easeInOut.transform(t / grown);
    if (t < shrink) return 1;
    return 1 - .38 * Curves.easeInOut.transform((t - shrink) / (1 - shrink));
  }

  @override
  Widget build(BuildContext context) {
    final wordSize = (MediaQuery.sizeOf(context).width * .06).clamp(20.0, 26.0);
    final disc = DecoratedBox(
      key: const Key('ball'),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        // radial-gradient(circle at 38% 32%, ...): out to the farthest corner, .92 of the side.
        gradient: RadialGradient(
          center: Alignment(-.24, -.36),
          radius: .9202,
          colors: [Color(0xFFF2FBFF), Color(0xFF8FD9FF), Color(0xFF2F6FE0)],
          stops: [0, .52, 1],
        ),
      ),
    );
    final ball = this.ball;
    return SizedBox.square(
      key: const Key('breath'),
      dimension: size,
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
        const Positioned.fill(child: CustomPaint(painter: _HaloPainter())),
        Positioned.fill(child: CustomPaint(key: const Key('cdRing'), painter: SosRingPainter(shown: left / _length))),
        Positioned.fill(
          child: Padding(
            padding: EdgeInsets.all(size * .07),
            child: ball == null
                ? Transform.scale(scale: .85, child: disc)
                : AnimatedBuilder(
                    animation: ball,
                    builder: (context, child) => Transform.scale(scale: scaleAt(ball.value), child: child),
                    child: disc,
                  ),
          ),
        ),
        Padding(
          key: const Key('breathWord'),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(word,
              textAlign: TextAlign.center,
              style: display(context, wordSize,
                  color: _deep,
                  tracking: 0,
                  height: displayNormal(wordSize),
                  rtlHeight: displayNormalArabic(wordSize))),
        ),
      ]),
    );
  }
}

/// The two faint rings around the breath (::before 7 % out, ::after 15 % out).
class _HaloPainter extends CustomPainter {
  const _HaloPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    for (final (out, alpha) in [(.07, .16), (.15, .08)]) {
      canvas.drawCircle(
          c,
          size.width * (.5 + out) - .5,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = Color.fromRGBO(159, 228, 255, alpha));
    }
  }

  @override
  bool shouldRepaint(_HaloPainter old) => false;
}

/// The ring of time left (#cdRing): a faint track, and over it the part still to go, from the top
/// clockwise.
class SosRingPainter extends CustomPainter {
  const SosRingPainter({required this.shown});

  /// How much of the ring is drawn: 1 with 3 minutes left, 0 at the end.
  final double shown;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    const c = Offset(50, 50);
    Paint line(Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawCircle(c, 48, line(const Color.fromRGBO(159, 228, 255, .24)));
    if (shown > 0) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: 48), -math.pi / 2, 2 * math.pi * shown, false,
          line(const Color(0xFF9FE4FF)));
    } else {
      // The web's dash has length 0 by now, and its round cap still shows as a dot at the top.
      canvas.drawCircle(const Offset(50, 2), .8, Paint()..color = const Color(0xFF9FE4FF));
    }
  }

  @override
  bool shouldRepaint(SosRingPainter old) => old.shown != shown;
}

/// .sosBox: a faint card with a title (h2).
class _Box extends StatelessWidget {
  const _Box({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: const Color.fromRGBO(255, 255, 255, .03),
          border: Border.all(color: const Color(0xFF24407F)),
          borderRadius: const BorderRadius.all(Radius.circular(18)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(17), // 16 inside the 1 px line
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
            Semantics(
              header: true,
              child: BalancedText(title, textAlign: TextAlign.start, style: display(context, 17, color: _white)),
            ),
            child,
          ]),
        ),
      );
}

/// A tip of the list, after Chromium's disc: 5 px, 17 px before the words, level with the first line.
class _Tip extends StatelessWidget {
  const _Tip(this.n);

  final int n;

  @override
  Widget build(BuildContext context) {
    final k = MediaQuery.textScalerOf(context).scale(16) / 16;
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 20),
      child: Stack(clipBehavior: Clip.none, fit: StackFit.passthrough, children: [
        Text(context.t('tip.$n'), key: Key('tip-$n'), style: text(context, 16, color: _ink)),
        PositionedDirectional(
          start: -17 * k,
          top: 9 * k,
          child: SizedBox.square(
            key: Key('tipDot-$n'),
            dimension: 5 * k,
            child: const DecoratedBox(decoration: BoxDecoration(color: _ink, shape: BoxShape.circle)),
          ),
        ),
      ]),
    );
  }
}

/// .sosAct's buttons: the [main] one mint and 56 high (.ok), the other outlined (.no).
class _SosButton extends StatelessWidget {
  const _SosButton({super.key, required this.label, required this.onTap, this.main = false});

  final String label;
  final VoidCallback onTap;
  final bool main;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(16));
    final style = main
        ? display(context, 18, color: _deep, tracking: 0, height: displayNormal(18), rtlHeight: displayNormalArabic(18))
        : text(context, 16, weight: FontWeight.w600, color: _ink);
    return Pressable(
      onTap: onTap,
      radius: radius,
      // The craving screen opens on it, as the web app's focus() did.
      autofocus: main,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: main ? const Color(0xFF9FE4FF) : _bg,
          border: main ? null : Border.all(color: _line),
          borderRadius: radius,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: main ? 56 : 48),
          child: Padding(
            // A button's own padding (1 px 6 px), inside its line.
            padding: EdgeInsets.symmetric(horizontal: main ? 6 : 7, vertical: main ? 1 : 2),
            child: Center(widthFactor: 1, child: Text(label, textAlign: TextAlign.center, style: style)),
          ),
        ),
      ),
    );
  }
}
