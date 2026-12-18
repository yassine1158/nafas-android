/// A page of the app as the web app laid it out: a tab's page starts with the blue header and its
/// band; a sub-page has the blue bar with the arrow and its name. Both keep clear of the system bars,
/// the phone's cut-outs and the bottom bar.
library;

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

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
/// phone's cut-outs, and the content at most 1120 px wide.
EdgeInsets gutters(BuildContext context) {
  final w = MediaQuery.sizeOf(context).width;
  final pad = MediaQuery.paddingOf(context);
  final g = math.max(16.0, w * .05);
  final centre = math.max(0.0, (w - 1120) / 2);
  return EdgeInsets.only(left: centre + math.max(g, pad.left), right: centre + math.max(g, pad.right));
}

/// A page: [hero] under the header (a tab's page), then [children] inside the side margins.
/// It remembers how far it was scrolled when you leave it (see NavModel).
class NafasPage extends StatefulWidget {
  const NafasPage({super.key, required this.id, this.hero, required this.children});

  final String id;
  final Widget? hero;
  final List<Widget> children;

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
    final sub = info?.parent != null;
    // Room under the content: the bottom bar's (Scaffold.extendBody gives its height) and 47 more,
    // as the web app's 110 px + the safe area; with the keyboard open there is no bar, then 16.
    final bar = MediaQuery.paddingOf(context).bottom;
    final g = gutters(context);
    final list = ListView(
      controller: _scroll,
      padding: EdgeInsets.only(bottom: bar > 0 ? bar + 47 : 16),
      children: [
        if (!sub) const _Header(),
        ?widget.hero,
        for (final c in widget.children) Padding(padding: g, child: c),
      ],
    );
    return KeyedSubtree(
      key: ValueKey('page-${widget.id}'),
      child: sub ? Column(children: [_SubBar(title: context.t(info!.title)), Expanded(child: list)]) : list,
    );
  }
}

/// The blue header of a tab's page, with the logo that goes to Today. It scrolls with the page.
class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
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
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Svg(Glyph.brand, size: 30, color: c.mint),
                const SizedBox(width: 10),
                Text('Nafas',
                    style: TextStyle(
                      fontFamily: displayFamily,
                      fontFamilyFallback: displayFallback,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: rtl ? 0 : -.03 * 22,
                      color: const Color(0xFFFFFFFF),
                    )),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A sub-page's bar: the arrow back to where you came from, and the page's name. It stays on top.
class _SubBar extends StatelessWidget {
  const _SubBar({required this.title});

  final String title;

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
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: display(context, 19, color: white, height: 1.2),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The blue band at the top of a tab's page (.hero), under the header: a title and a line under it.
class BandHero extends StatelessWidget {
  const BandHero({super.key, required this.title, this.sub});

  final String title;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    const radius = BorderRadius.vertical(bottom: Radius.circular(36));
    return AnnotatedRegion(
      value: bandBars,
      child: DecoratedBox(
        decoration: BoxDecoration(color: c.band, borderRadius: radius),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            borderRadius: radius,
            // radial-gradient(70% 60% at 92% 75%, rgba(159,228,255,.18), transparent 70%)
            gradient: RadialGradient(
              center: Alignment(.84, .5),
              radius: .5,
              colors: [Color(0x2E9FE4FF), Color(0x009FE4FF)],
              stops: [0, .7],
              transform: _Ellipse(Alignment(.84, .5), .7, .6),
            ),
          ),
          child: Padding(
            padding: gutters(context).copyWith(top: 10, bottom: 58),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Semantics(
                header: true,
                child: Text(title,
                    style: display(context, (MediaQuery.sizeOf(context).width * .06).clamp(30, 42),
                        weight: FontWeight.w700, color: const Color(0xFFFFFFFF))),
              ),
              if (sub != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(sub!, style: text(context, 16, color: c.bMuted)),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Stretches a [RadialGradient] of radius .5 around [center] into CSS's ellipse, [rx] of the box's
/// width by [ry] of its height.
class _Ellipse extends GradientTransform {
  const _Ellipse(this.center, this.rx, this.ry);

  final Alignment center;
  final double rx;
  final double ry;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final r = .5 * bounds.shortestSide;
    final c = center.withinRect(bounds);
    return Matrix4.identity()
      ..translateByDouble(c.dx, c.dy, 0, 1)
      ..scaleByDouble(rx * bounds.width / r, ry * bounds.height / r, 1, 1)
      ..translateByDouble(-c.dx, -c.dy, 0, 1);
  }
}
