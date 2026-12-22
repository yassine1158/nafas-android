/// A page of the app as the web app laid it out: a tab's page starts with the blue header and its
/// band; a sub-page has the blue bar with the arrow and its name; the community's own pages have its bar.
/// All keep clear of the system bars, the phone's cut-outs and the bottom bar.
library;

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'community/com_bar.dart';
import 'icons.dart';
import 'router.dart';
import 'scope.dart';
import 'theme.dart';
import 'widgets.dart';

/// The system bars over the blue band and over dark layers: light icons on see-through bars.
const bandBars = SystemUiOverlayStyle(
  statusBarColor: Color(0x00000000),
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemStatusBarContrastEnforced: false,
  systemNavigationBarColor: Color(0x00000000),
  systemNavigationBarDividerColor: Color(0x00000000),
  systemNavigationBarIconBrightness: Brightness.light,
  systemNavigationBarContrastEnforced: false,
);

/// The system bars over a page: dark icons on the light page, light ones at night.
SystemUiOverlayStyle pageBars(bool dark) => bandBars.copyWith(
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    );

/// The page's side margins (the web app's .wrap): 5% of the width and at least 16 px, clear of the
/// phone's cut-outs, and the content at most 1120 px wide; the community's column (.ig) is at most [max]
/// = 620 px wide, its margins included.
EdgeInsets gutters(BuildContext context, {double? max}) {
  final w = MediaQuery.sizeOf(context).width;
  final pad = MediaQuery.paddingOf(context);
  final g = math.max(16.0, w * .05);
  final centre = math.max(0.0, max == null ? (w - 1120) / 2 : (w - max) / 2);
  return EdgeInsets.only(left: centre + math.max(g, pad.left), right: centre + math.max(g, pad.right));
}

/// A page: [hero] under the header (a tab's page), then [children] inside the side margins.
/// It remembers how far it was scrolled when you leave it (see NavModel).
class NafasPage extends StatefulWidget {
  const NafasPage({
    super.key,
    required this.id,
    this.hero,
    this.children = const [],
    this.body,
    this.title,
    this.titleExtra,
    this.maxWidth,
  });

  final String id;
  final Widget? hero;
  final List<Widget> children;

  /// In place of the scrolling [children]: what lays itself out under the bar (a chat, whose box to write in
  /// stays at the bottom).
  final Widget? body;

  /// A sub-page's title in place of its name: a person's name.
  final String? title;

  /// What a sub-page's bar shows after the title: a chat's picture (#subX).
  final Widget? titleExtra;

  /// The content's widest, its margins included (the community's column: 620), else 1120 without them.
  final double? maxWidth;

  @override
  State<NafasPage> createState() => _NafasPageState();
}

class _NafasPageState extends State<NafasPage> {
  NavModel? _nav;
  late final ScrollController _scroll;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_nav != null) return;
    final nav = _nav = NafasScope.read(context).nav;
    _scroll = ScrollController(initialScrollOffset: nav.offsetOf(widget.id));
    nav.attach(widget.id, _scroll);
  }

  @override
  void dispose() {
    _nav!.detach(widget.id, _scroll);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final info = pages[widget.id];
    final sub = info?.parent != null, comBar = info?.bar ?? false;
    // Room under the content: the bottom bar's (Scaffold.extendBody gives its height) and 47 more,
    // as the web app's 110 px + the safe area; with the keyboard open there is no bar, then 16.
    final bar = MediaQuery.paddingOf(context).bottom;
    final g = gutters(context, max: widget.maxWidth);
    final list = ListView(
      controller: _scroll,
      // Under the community's bar, which the page scrolls under.
      padding: EdgeInsets.only(
        top: comBar ? MediaQuery.paddingOf(context).top + comBarHeight : 0,
        bottom: bar > 0 ? bar + 47 : 16,
      ),
      children: [
        if (!sub && !comBar) const _Header(),
        ?widget.hero,
        // A keyed child keeps its state when the list changes around it (a post being replied to as new
        // ones come in on top).
        for (final c in widget.children)
          c is Bleed ? c : Padding(key: c.key is LocalKey ? ValueKey<Key>(c.key!) : null, padding: g, child: c),
      ],
    );
    final content = widget.body ?? list;
    return KeyedSubtree(
      key: ValueKey('page-${widget.id}'),
      child: sub
          ? Column(children: [
              _SubBar(title: widget.title ?? context.t(info!.title), extra: widget.titleExtra),
              Expanded(child: content),
            ])
          : comBar
              ? Stack(children: [
                  content,
                  PositionedDirectional(top: 0, start: 0, end: 0, child: ComBar(page: widget.id)),
                ])
              : content,
    );
  }
}

/// A child of [NafasPage] as wide as the page, which keeps to the margins itself: a post, whose picture
/// runs to the phone's edges (css/community.css .pM under 600 px).
class Bleed extends StatelessWidget {
  const Bleed({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// The logo (.brand): the ring and the name.
class Brand extends StatelessWidget {
  const Brand({super.key});

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Svg(Glyph.brand, size: 30, color: NafasColors.of(context).mint),
      const SizedBox(width: 10),
      Text('Nafas',
          style: TextStyle(
            fontFamily: displayFamily,
            fontFamilyFallback: displayFallback,
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: rtl ? 0 : -.03 * 22,
            // font: 700 22px: line-height normal, not the body's 1.55 (the header is 74 high).
            height: displayNormal(22),
            leadingDistribution: TextLeadingDistribution.even,
            color: const Color(0xFFFFFFFF),
          )),
    ]);
  }
}

/// The blue header of a tab's page, with the logo that goes to Today. It scrolls with the page.
class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    return AnnotatedRegion(
      value: bandBars,
      child: ColoredBox(
        color: c.band,
        child: Padding(
          padding: gutters(context).copyWith(top: 12 + MediaQuery.paddingOf(context).top, bottom: 4),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Pressable(
              key: const Key('brand'),
              onTap: () => NafasScope.read(context).nav.go('home'),
              child: const Brand(),
            ),
          ),
        ),
      ),
    );
  }
}

/// A sub-page's bar: the arrow back to where you came from, the page's name and maybe [extra]. It stays on
/// top.
class _SubBar extends StatelessWidget {
  const _SubBar({required this.title, this.extra});

  final String title;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    const white = Color(0xFFFFFFFF);
    final top = MediaQuery.paddingOf(context).top;
    final g = gutters(context);
    // The arrow's circle reaches 10 px into the start margin, so the arrow lines up with the page.
    final pad = Directionality.of(context) == TextDirection.rtl
        ? EdgeInsets.only(left: g.left, right: g.right - 10)
        : EdgeInsets.only(left: g.left - 10, right: g.right);
    return AnnotatedRegion(
      value: bandBars,
      child: ColoredBox(
        color: NafasColors.of(context).band,
        child: Padding(
          padding: pad.copyWith(top: top),
          // At least 58 px high in all, the system bar's height included (box-sizing: border-box).
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: math.max(0, 58 - top)),
            child: Row(children: [
              Pressable(
                key: const Key('back'),
                onTap: () => NafasScope.read(context).nav.back(),
                radius: BorderRadius.circular(22),
                child: Semantics(
                  label: context.t('nav.back'),
                  child: const SizedBox.square(
                    dimension: 44,
                    child: Center(child: Svg(Glyph.back, size: 24, color: white, mirror: true)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    key: const Key('subT'),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: display(context, 19, color: white, height: 1.2),
                  ),
                ),
              ),
              if (extra case final extra?) ...[
                const SizedBox(width: 8),
                KeyedSubtree(key: const Key('subX'), child: extra),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// The blue band at the top of a tab's page (.hero), under the header: a title and a line under it, and
/// then [children] [gap] apart (a page's own grid, such as Health's .hhGrid).
class BandHero extends StatelessWidget {
  const BandHero({super.key, required this.title, this.sub, this.children = const [], this.gap = 18});

  final String title;
  final String? sub;
  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final heading = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Semantics(
        header: true,
        // h1: text-wrap: balance.
        child: BalancedText(title,
            textAlign: TextAlign.start,
            style: display(context, (MediaQuery.sizeOf(context).width * .06).clamp(30, 42),
                weight: FontWeight.w700, color: const Color(0xFFFFFFFF))),
      ),
      if (sub != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(sub!, style: text(context, 16, color: c.bMuted)),
        ),
    ]);
    return BandBackground(
      child: Padding(
        padding: gutters(context).copyWith(top: 10, bottom: 58),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, spacing: gap, children: [heading, ...children]),
      ),
    );
  }
}

/// The band behind [child] (.hero): the band colour with a sky glow low on the end side, round at the
/// bottom. [overhang] draws it that much lower than [child], under what follows (Today's craving
/// button sits 40 px up on it: .sosWrap's margin-top: -40px).
class BandBackground extends StatelessWidget {
  const BandBackground({super.key, this.overhang = 0, required this.child});

  final double overhang;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnnotatedRegion(
        value: bandBars,
        child: CustomPaint(painter: _BandPainter(NafasColors.of(context).band, overhang), child: child),
      );
}

class _BandPainter extends CustomPainter {
  _BandPainter(this.band, this.overhang);

  final Color band;
  final double overhang;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & Size(size.width, size.height + overhang);
    final shape = const BorderRadius.vertical(bottom: Radius.circular(36)).toRRect(box);
    canvas.drawRRect(shape, Paint()..color = band);
    // radial-gradient(70% 60% at 92% 75%, rgba(159,228,255,.18), transparent 70%)
    const glow = RadialGradient(
      center: Alignment(.84, .5),
      radius: .5,
      colors: [Color(0x2E9FE4FF), Color(0x009FE4FF)],
      stops: [0, .7],
      transform: CssEllipse(Alignment(.84, .5), .7, .6),
    );
    canvas.drawRRect(shape, Paint()..shader = glow.createShader(box));
  }

  @override
  bool shouldRepaint(_BandPainter old) => old.band != band || old.overhang != overhang;
}
