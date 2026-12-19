/// The celebrations (js/features/celebrate.js): a milestone or badge reached since it was last seen is
/// celebrated over the pages, with confetti; so is the start, at the end of the onboarding.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Badge;

import '../core/core.dart';
import 'intro_art.dart' show airGlow, arcStroke, svgPath;
import 'medal.dart';
import 'router.dart';
import 'scope.dart';
import 'theme.dart';
import 'widgets.dart';

/// Watches for what is reached (js/app/boot.js): 900 ms after the pages open, then every 5 s while the
/// app is in front, and when asked ([checkSoon]). Nothing is celebrated while something is open over the
/// pages (the craving screen, a window, a celebration): it comes at a later check.
class Celebrations extends StatefulWidget {
  const Celebrations({super.key, required this.child});

  final Widget child;

  /// Looks again 400 ms from now (after the trigger window closes).
  static void checkSoon(BuildContext context) => context.findAncestorStateOfType<_CelebrationsState>()?._soon();

  @override
  State<Celebrations> createState() => _CelebrationsState();
}

class _CelebrationsState extends State<Celebrations> with WidgetsBindingObserver {
  late final Timer _first;
  late final Timer _every;
  Timer? _later;
  bool _front = true;

  @override
  void initState() {
    super.initState();
    final s = WidgetsBinding.instance.lifecycleState;
    _front = s == null || s == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    _first = Timer(const Duration(milliseconds: 900), _check);
    _every = Timer.periodic(const Duration(seconds: 5), (_) => _check());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _front = state == AppLifecycleState.resumed;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _first.cancel();
    _every.cancel();
    _later?.cancel();
    super.dispose();
  }

  void _soon() {
    _later?.cancel();
    _later = Timer(const Duration(milliseconds: 400), _check);
  }

  /// Celebrates the newest of what is reached and not seen yet, saying how many more there are; then all
  /// that is reached counts as seen (checkUnlocks).
  void _check() {
    if (!mounted || !_front || ModalRoute.isCurrentOf(context) == false) return;
    final store = NafasScope.read(context).store;
    final p = store.profile;
    if (p == null) return;
    final ids = unlocked(computeStats(p, store.events, store.now()));
    final fresh = [for (final id in ids) if (!p.seen.contains(id)) id];
    if (fresh.isEmpty) return;
    final id = fresh.last;
    final more = fresh.length > 1 ? context.t('home.more', {'n': fresh.length - 1}) : '';
    final badge = badgeDefs.where((b) => b.id == id).firstOrNull;
    if (badge != null) {
      openParty(context,
          title: context.t('party.title'), big: context.t('bd.$id'), more: more, art: PartyArt.medal(badge));
    } else {
      openParty(context,
          title: context.t('party.title'),
          big: context.t('ms.$id'),
          sub: context.t('ms.$id.t'),
          more: more,
          art: const PartyArt.ring());
    }
    store.setProfile(p.copyWith(seen: ids));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Opens a celebration over everything: [title], then [big] (a milestone or badge), [sub] and [more]
/// when there are, under [art]; a buzz, and confetti unless the phone asks for less motion.
Future<void> openParty(BuildContext context,
    {required String title, String big = '', String sub = '', String more = '', required PartyArt art}) {
  HapticFeedback.mediumImpact();
  return openLayer<void>(context, _Party(title: title, big: big, sub: sub, more: more, art: art), opaque: false);
}

enum PartyArtKind { ring, sun, medal }

/// The picture of a celebration: the ring with a tick for a milestone (RING), the sun for the start
/// (SUN), or the badge's medal.
class PartyArt {
  const PartyArt.ring()
      : kind = PartyArtKind.ring,
        badge = null;
  const PartyArt.sun()
      : kind = PartyArtKind.sun,
        badge = null;
  const PartyArt.medal(Badge b)
      : kind = PartyArtKind.medal,
        badge = b;

  final PartyArtKind kind;
  final Badge? badge;
}

/// [art], 132 px square.
class PartyPicture extends StatelessWidget {
  const PartyPicture(this.art, {super.key});

  final PartyArt art;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(size: const Size.square(132), painter: _ArtPainter(art, NafasColors.of(context))),
      );
}

final _tick = svgPath('M50 67l11 11 22-25');

class _ArtPainter extends CustomPainter {
  _ArtPainter(this.art, this.colors);

  final PartyArt art;
  final NafasColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    const c = Offset(66, 66);
    switch (art.kind) {
      case PartyArtKind.ring:
        canvas.scale(size.width / 132);
        canvas.drawCircle(c, 58, airGlow(Rect.fromCircle(center: c, radius: 58)));
        canvas.drawCircle(c, 56, arcStroke(Rect.fromCircle(center: c, radius: 56), 9));
        canvas.drawCircle(c, 34, Paint()..color = colors.mint.withValues(alpha: .16));
        canvas.drawPath(
            _tick,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 7
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round
              ..color = const Color(0xFFFFFFFF));
      case PartyArtKind.sun:
        canvas.scale(size.width / 132);
        canvas.drawCircle(c, 62, airGlow(Rect.fromCircle(center: c, radius: 62)));
        canvas.drawCircle(
            c,
            58,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5
              ..color = const Color.fromRGBO(159, 228, 255, .24));
        // gBreath: radial at (38%, 32%), radius 70%.
        canvas.drawCircle(
            c,
            46,
            Paint()
              ..shader = const RadialGradient(
                center: Alignment(-.24, -.36),
                radius: .7,
                colors: [Color(0xFFF2FBFF), Color(0xFF8FD9FF), Color(0xFF2F6FE0)],
                stops: [0, .52, 1],
              ).createShader(Rect.fromCircle(center: c, radius: 46)));
      case PartyArtKind.medal:
        canvas.scale(size.width / 64);
        paintEarnedMedal(canvas, art.badge!, colors);
    }
  }

  @override
  bool shouldRepaint(_ArtPainter old) => old.art != art || old.colors != colors;
}

/// One piece of confetti: where it starts across the screen (0 to 1), its colour, how long it falls and
/// how long it waits first.
class ConfettiPiece {
  const ConfettiPiece({required this.left, required this.color, required this.fall, required this.delay});

  final double left;
  final Color color;
  final Duration fall;
  final Duration delay;
}

/// Paints [pieces] falling as [progress] goes from 0 to 1 over [length] (@keyframes fall: from 24 px
/// above the screen down 112 % of its height, turning 760°).
class ConfettiPainter extends CustomPainter {
  ConfettiPainter({required this.pieces, required this.progress, required this.length}) : super(repaint: progress);

  final List<ConfettiPiece> pieces;
  final Animation<double> progress;
  final Duration length;

  @override
  void paint(Canvas canvas, Size size) {
    final now = progress.value * length.inMicroseconds;
    final paint = Paint();
    for (final p in pieces) {
      final f = ((now - p.delay.inMicroseconds) / p.fall.inMicroseconds).clamp(0.0, 1.0);
      final x = p.left * size.width, y = -24 + f * 1.12 * size.height;
      canvas
        ..save()
        ..translate(x + 4.5, y + 7.5)
        ..rotate(f * 760 * math.pi / 180);
      canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(-4.5, -7.5, 9, 15), const Radius.circular(2)),
          paint..color = p.color);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(ConfettiPainter old) => old.pieces != pieces || old.length != length;
}

class _Party extends StatefulWidget {
  const _Party({required this.title, required this.big, required this.sub, required this.more, required this.art});

  final String title, big, sub, more;
  final PartyArt art;

  @override
  State<_Party> createState() => _PartyState();
}

class _PartyState extends State<_Party> with TickerProviderStateMixin {
  /// The card's pop (@keyframes pop) and the confetti's fall; none with less motion.
  AnimationController? _pop, _fall;
  List<ConfettiPiece>? _pieces;
  Duration _length = Duration.zero;

  static const _colours = [
    Color(0xFF9FE4FF), Color(0xFFFFFFFF), Color(0xFF5B8CFF), Color(0xFFFFD84D), Color(0xFFFF7262), //
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_pop != null || MediaQuery.disableAnimationsOf(context)) return;
    _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 550))..forward();
    final r = math.Random();
    final pieces = [
      for (var i = 0; i < 64; i++)
        ConfettiPiece(
          left: r.nextDouble(),
          color: _colours[i % _colours.length],
          fall: Duration(milliseconds: 2400 + (r.nextDouble() * 2200).round()),
          delay: Duration(milliseconds: (r.nextDouble() * 700).round()),
        ),
    ];
    _length = pieces.map((p) => p.delay + p.fall).reduce((a, b) => a > b ? a : b);
    _pieces = pieces;
    _fall = AnimationController(vsync: this, duration: _length)..forward();
  }

  @override
  void dispose() {
    _pop?.dispose();
    _fall?.dispose();
    super.dispose();
  }

  /// The room under the picture: an inline SVG sits on the text's baseline, in a line of 16 px Figtree
  /// 1.55 high, whose half-leading Chromium rounds down above (7.8 px at 16 px).
  double _underPicture(BuildContext context) {
    final f = MediaQuery.textScalerOf(context).scale(16);
    final ascent = (f * .95).roundToDouble(), descent = (f * .25).roundToDouble();
    return f * 1.55 - ascent - ((f * 1.55 - ascent - descent) / 2).floorToDouble();
  }

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final g = math.max(16.0, size.width * .05);
    final w = size.width;
    final muted = text(context, 16, color: c.bMuted);
    final card = DecoratedBox(
      key: const Key('partyIn'),
      decoration: BoxDecoration(
        color: c.band,
        borderRadius: const BorderRadius.all(Radius.circular(28)),
        boxShadow: const [BoxShadow(offset: Offset(0, 30), blurRadius: 80, color: Color.fromRGBO(3, 10, 40, .5))],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 28, 22, 22),
        child: LayoutBuilder(
          builder: (context, box) => Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
            SizedBox(
              key: const Key('partyArt'),
              width: 132,
              height: 132 + _underPicture(context),
              child: Align(alignment: Alignment.topCenter, child: PartyPicture(widget.art)),
            ),
            Semantics(
              header: true,
              child: BalancedText(widget.title,
                  key: const Key('partyT'),
                  shrinkWrap: true,
                  style: display(context, (w * .08).clamp(30, 40),
                      weight: FontWeight.w700, color: const Color(0xFFFFFFFF))),
            ),
            if (widget.big.isNotEmpty)
              FitText(widget.big,
                  key: const Key('partyBig'),
                  textAlign: TextAlign.center,
                  style: display(context, (w * .1).clamp(36, 52),
                      weight: FontWeight.w700, color: c.mint, tracking: -.03)),
            if (widget.sub.isNotEmpty)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 16 * 24),
                child: Text(widget.sub, key: const Key('partyS'), textAlign: TextAlign.center, style: muted),
              ),
            if (widget.more.isNotEmpty)
              Text(widget.more, key: const Key('partyMore'), textAlign: TextAlign.center, style: muted),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: box.maxWidth * .62),
                child: NButton(
                  key: const Key('partyGo'),
                  label: context.t('party.go'),
                  kind: ButtonKind.mint,
                  big: true,
                  minHeight: 54,
                  autofocus: true,
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
    final pop = _pop;
    final shown = pop == null
        ? card
        : AnimatedBuilder(
            animation: pop,
            // cubic-bezier(.2, 1.5, .4, 1): it grows past its size and settles.
            builder: (context, child) {
              final v = const Cubic(.2, 1.5, .4, 1).transform(pop.value);
              return Opacity(
                  opacity: v.clamp(0.0, 1.0), child: Transform.scale(scale: .82 + .18 * v, child: child));
            },
            child: card,
          );
    final pieces = _pieces;
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: widget.title,
      child: Material(
        key: const Key('party'),
        color: const Color.fromRGBO(5, 14, 46, .8),
        child: Stack(fit: StackFit.expand, children: [
          if (pieces != null)
            IgnorePointer(
              child: CustomPaint(
                key: const Key('confetti'),
                painter: ConfettiPainter(pieces: pieces, progress: _fall!, length: _length),
              ),
            ),
          // The card sits in the lower of two rows that share the free room (the empty confetti box is
          // the first row of #party's grid): three quarters down.
          LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              padding: EdgeInsets.all(g),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: math.max(0, box.maxHeight - 2 * g)),
                child: Align(
                  alignment: const Alignment(0, .5),
                  child: SizedBox(width: math.min(420, box.maxWidth - 2 * g), child: shown),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
