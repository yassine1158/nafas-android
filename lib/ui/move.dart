/// The Move tab (section[data-view=move], js/features/move.js renderMove): the photo of a run under the
/// band with the count of workouts done, the four short routines and the way to the games; and the Games
/// page (section[data-view=games]) with a card for each game.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/core.dart';
import '../core/rig.dart';
import 'game.dart';
import 'game_art.dart';
import 'icons.dart';
import 'rig_painter.dart';
import 'scope.dart';
import 'sub_page.dart';
import 'theme.dart';
import 'widgets.dart';
import 'workout.dart';

/// The pose on each routine's card (R_POSE).
const _poses = {
  'craving': ('jacks', .33),
  'lungs': ('opener', 1.6),
  'anywhere': ('side', 2.0),
  'morning': ('squat', 1.2),
};

/// The text style of running text ([text] in theme.dart; a card's own [CoverCard.text] hides it there).
TextStyle _bodyText(BuildContext context, double size, {Color? color, double height = 1.55}) =>
    text(context, size, color: color, height: height);

/// The figures drawn in those poses, worked out once.
final _figures = {for (final MapEntry(:key, value: (ex, at)) in _poses.entries) key: rigShapes(ex, at)};

class MovePage extends StatelessWidget {
  const MovePage({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = NafasScope.of(context);
    final c = NafasColors.of(context);
    return NafasPage(id: 'move', hero: _RunHero(workouts: scope.store.workouts), children: [
      // .body: 20 px under the hero, its parts 14 apart; .secH 8 more.
      Padding(
        padding: const EdgeInsets.only(top: 28),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 4, children: [
          Semantics(
            header: true,
            child: BalancedText(context.t('move.sport'),
                textAlign: TextAlign.start, style: display(context, 19, color: c.ink)),
          ),
          Text(context.t('move.sportSub'), style: text(context, 16, color: c.muted)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 14),
        child: CardGrid(key: const Key('routines'), wide: 2, children: [
          for (final id in routines.keys)
            CoverCard(
              key: Key('routine-$id'),
              icon: Glyph.routines[id]!,
              chip: fmtMinutes(context, routineSec(id)),
              art: _CardFigure(_figures[id]!),
              title: context.t('r.$id'),
              text: context.t('r.$id.d'),
              go: context.t('w.start'),
              onTap: () => openWorkout(context, id),
            ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Text(context.t('w.safety'), style: text(context, 14, color: c.muted)),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 14),
        child: LinkCard(
          key: const Key('gamesLink'),
          icon: Glyph.gamepad,
          title: context.t('move.games'),
          subtitle: context.t('move.gamesSub'),
          big: true,
          onTap: () => scope.nav.go('games'),
        ),
      ),
    ]);
  }
}

/// The Games page (#gameCards): what the games are for, then a card for each game, with its best score
/// when there is one; a card opens its game.
class GamesPage extends StatelessWidget {
  const GamesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = NafasScope.of(context);
    final c = NafasColors.of(context);
    final best = scope.store.bests;
    return NafasPage(id: 'games', children: [
      // .body (padding-top: 20px), its parts 14 apart.
      Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Text(context.t('move.gamesSub'), style: text(context, 16, color: c.muted)),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 14),
        child: CardGrid(key: const Key('gameCards'), wide: 3, children: [
          for (final g in games)
            CoverCard(
              key: Key('game-$g'),
              icon: Glyph.games[g]!,
              chip: switch (best[g]) { final n? => context.t('g.best', {'n': context.fmtInt(n)}), _ => null },
              art: gameArt(g),
              title: context.t('g.$g'),
              text: context.t('g.$g.d'),
              go: context.t('g.play'),
              game: true,
              onTap: () => openGame(context, g),
            ),
        ]),
      ),
    ]);
  }
}

/// .hero.heroPh.phRun: the band over a photo of a run, the words on the band's darker top and the
/// picture showing below them. From 860 px wide the photo takes the end side and the band the start.
class _RunHero extends StatelessWidget {
  const _RunHero({required this.workouts});

  final int workouts;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 860;
    final band = c.band;
    final heading = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Semantics(
        header: true,
        child: BalancedText(context.t('move.title'),
            textAlign: TextAlign.start,
            style: display(context, (width * .06).clamp(30, 42),
                weight: FontWeight.w700, color: const Color(0xFFFFFFFF))),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(context.t('move.sub'), style: text(context, 16, color: const Color(0xFFDFE8FF))),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text(context.t('move.count', {'n': context.fmtInt(workouts)}),
            key: const Key('mvCount'),
            style: display(context, 17,
                color: c.mint, tracking: 0, height: displayNormal(17), rtlHeight: displayNormalArabic(17))),
      ),
    ]);
    return AnnotatedRegion(
      value: bandBars,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
        child: Stack(children: [
          Positioned.fill(child: ColoredBox(color: band)),
          PositionedDirectional(
            top: 0,
            bottom: 0,
            start: wide ? width * .36 : 0,
            end: 0,
            child: Image.asset(
              'assets/img/run.jpg',
              fit: BoxFit.cover,
              // background-position: 34% 62% (70% when wide)
              alignment: Alignment(-.32, wide ? .4 : .24),
              excludeFromSemantics: true,
              gaplessPlayback: true,
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: wide
                    ? LinearGradient(
                        begin: AlignmentDirectional.centerStart,
                        end: AlignmentDirectional.centerEnd,
                        colors: [band, band.withValues(alpha: .6), band.withValues(alpha: 0)],
                        stops: const [.36, .52, .8],
                      )
                    : LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          band.withValues(alpha: .95),
                          band.withValues(alpha: .8),
                          band.withValues(alpha: .12),
                          band.withValues(alpha: .32),
                        ],
                        stops: const [0, .34, .72, 1],
                      ),
              ),
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: wide ? 300 : 0),
            child: Padding(
              padding: gutters(context).copyWith(top: 10, bottom: wide ? 72 : (width * .3).clamp(150, 210)),
              child: heading,
            ),
          ),
        ]),
      ),
    );
  }
}

/// A routine's figure on its card (.cvV svg.fig): 94 % of the picture's height, 4 px off its bottom, in
/// the middle.
class _CardFigure extends StatelessWidget {
  const _CardFigure(this.shapes);

  final List<RigShape> shapes;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final h = box.maxHeight * .94;
          return Stack(children: [
            Positioned(
              bottom: 4,
              left: (box.maxWidth - h * .8) / 2,
              width: h * .8,
              height: h,
              child: CustomPaint(painter: RigPainter(shapes)),
            ),
          ]);
        },
      );
}

/// .cards: cards at least 260 px wide, as many to a row as fit, 12 apart; the cards of a row as tall
/// as each other (grid-template-columns: repeat(auto-fill, minmax(260px, 1fr))). From 860 px wide there
/// are [wide] to a row instead (desktop.css: 2 routines, 3 games).
class CardGrid extends StatelessWidget {
  const CardGrid({super.key, required this.children, required this.wide});

  final List<Widget> children;
  final int wide;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        const gap = 12.0;
        final n = MediaQuery.sizeOf(context).width >= 860
            ? wide
            : math.max(1, ((box.maxWidth + gap) / (260 + gap)).floor());
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: gap, children: [
          for (var i = 0; i < children.length; i += n)
            n == 1
                ? children[i]
                : EvenRow(gap: gap, children: [
                    for (var k = i; k < i + n; k++) k < children.length ? children[k] : const SizedBox(),
                  ]),
        ]);
      });
}

/// A card with a picture on top (.card.cv): the 168 px picture with its icon in a dark square at the
/// start, a [chip] at the end and the [art]; then the [title], the [text] and the [go] pill at the
/// bottom end. The whole card is the button. A [game]'s picture is wine red and its icon pink.
class CoverCard extends StatelessWidget {
  const CoverCard({
    super.key,
    required this.icon,
    this.chip,
    required this.art,
    required this.title,
    required this.text,
    required this.go,
    required this.onTap,
    this.game = false,
  });

  /// A [Glyph] source.
  final String icon;
  final String? chip;

  /// What the picture shows, over its whole box.
  final Widget art;
  final String title;
  final String text;
  final String go;
  final VoidCallback onTap;
  final bool game;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    const radius = BorderRadius.all(Radius.circular(20));
    const dark = Color.fromRGBO(6, 20, 64, .55);
    final picture = SizedBox(
      height: 168,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: game
              // radial-gradient(80% 90% at 50% 20%, #5b2e3a 0, #35202a 60%, #251820 100%)
              ? const RadialGradient(
                  center: Alignment(0, -.6),
                  radius: .5,
                  colors: [Color(0xFF5B2E3A), Color(0xFF35202A), Color(0xFF251820)],
                  stops: [0, .6, 1],
                  transform: CssEllipse(Alignment(0, -.6), .8, .9),
                )
              // radial-gradient(80% 90% at 50% 18%, #2f66ee 0, #1a44b8 58%, #12339a 100%)
              : const RadialGradient(
                  center: Alignment(0, -.64),
                  radius: .5,
                  colors: [Color(0xFF2F66EE), Color(0xFF1A44B8), Color(0xFF12339A)],
                  stops: [0, .58, 1],
                  transform: CssEllipse(Alignment(0, -.64), .8, .9),
                ),
        ),
        child: Stack(children: [
          Positioned.fill(child: ExcludeSemantics(child: art)),
          // ::after: the floor, a little darker under a faint line.
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 168 * .22,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color.fromRGBO(0, 0, 0, .18)],
                ),
                border: Border(top: BorderSide(color: Color.fromRGBO(159, 228, 255, .14))),
              ),
            ),
          ),
          PositionedDirectional(
            top: 12,
            start: 12,
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: game ? c.coral.withValues(alpha: .14) : dark,
                borderRadius: const BorderRadius.all(Radius.circular(14)),
              ),
              child: Svg(icon, size: 24, color: game ? const Color(0xFFFFB4A3) : c.mint),
            ),
          ),
          if (chip != null)
            PositionedDirectional(
              top: 14,
              end: 12,
              child: Container(
                key: const Key('cvChip'),
                constraints: const BoxConstraints(minHeight: 30),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: dark,
                  border: Border.all(color: c.line),
                  borderRadius: const BorderRadius.all(Radius.circular(999)),
                ),
                child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(chip!,
                      style: display(context, 14,
                          weight: FontWeight.w600,
                          color: const Color(0xFFE9FAF5),
                          tracking: 0,
                          height: displayNormal(14),
                          rtlHeight: displayNormalArabic(14))),
                ]),
              ),
            ),
        ]),
      ),
    );
    final pill = Container(
      constraints: const BoxConstraints(minHeight: 38),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(color: c.teal, borderRadius: const BorderRadius.all(Radius.circular(999))),
      child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(go,
            style: display(context, 15,
                color: c.onTeal, tracking: 0, height: displayNormal(15), rtlHeight: displayNormalArabic(15))),
      ]),
    );
    return Pressable(
      onTap: onTap,
      scale: .985,
      radius: radius,
      child: DecoratedBox(
        decoration: BoxDecoration(
            color: c.card, border: Border.all(color: c.line), borderRadius: radius, boxShadow: cardShadow),
        child: Padding(
          padding: const EdgeInsets.all(1),
          child: ClipRRect(
            borderRadius: const BorderRadius.all(Radius.circular(19)),
            // .cvB below the picture: the pill keeps to the bottom when the card is stretched (margin-top: auto).
            child: FillColumn(minHeight: 0, children: [
              picture,
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 4, children: [
                  BalancedText(title,
                      textAlign: TextAlign.start, style: display(context, 18, color: c.ink, height: 1.25)),
                  Text(text, style: _bodyText(context, 15, color: c.muted, height: 1.4)),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4 + 8, 16, 16),
                child: Align(alignment: AlignmentDirectional.centerEnd, child: pill),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
