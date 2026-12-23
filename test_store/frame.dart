// What the store pictures are made of, drawn at the pictures' own sizes (one point a pixel): a screenshot is a
// caption above a phone that shows one of the app's pages, on the band's blue, with the mark's open breath ring
// behind it, filling a little more from one picture to the next; the feature graphic is the mark, the name and
// the tagline; the icon is the launcher icon. The mark comes from the launcher icon's own vector
// (android/app/src/main/res), so the store and the phone show one icon.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/ui/theme.dart';

const _res = 'android/app/src/main/res';
final _band = NafasColors.light.band, _mint = NafasColors.light.mint;
const _white = Color(0xFFFFFFFF);

/// The phone around the screen: the band's blue, much darker.
const _bezel = Color(0xFF0A1A4C);

/// The launcher icon's mark as SVG, showing [viewBox] of its 108 x 108 canvas (the launcher shows the middle
/// 72), on the launcher's blue when [background].
String launcherSvg({String viewBox = '18 18 72 72', bool background = false}) {
  final xml = File('$_res/drawable/ic_launcher_foreground.xml').readAsStringSync();
  final blue = RegExp(r'<color name="nafas_blue">(#[0-9A-Fa-f]{6})</color>')
      .firstMatch(File('$_res/values/colors.xml').readAsStringSync())!
      .group(1)!;
  final paths = RegExp(r'<path\b[^>]*/>').allMatches(xml).map((m) {
    String attr(String name) => RegExp('android:$name="([^"]*)"').firstMatch(m.group(0)!)?.group(1) ?? '';
    final fill = attr('fillColor'), alpha = attr('fillAlpha'), stroke = attr('strokeColor');
    final clear = fill.isEmpty || (fill.length == 9 && fill.substring(1, 3) == '00'); // #00rrggbb
    return '<path d="${attr('pathData')}" fill="${clear ? 'none' : fill}"'
        '${alpha.isEmpty ? '' : ' fill-opacity="$alpha"'}'
        '${stroke.isEmpty ? '' : ' stroke="$stroke" stroke-width="${attr('strokeWidth')}" '
            'stroke-linecap="${attr('strokeLineCap').isEmpty ? 'butt' : attr('strokeLineCap')}"'}/>';
  }).join();
  if (paths.isEmpty) throw StateError('no paths in ic_launcher_foreground.xml');
  return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="$viewBox">'
      '${background ? '<rect x="0" y="0" width="108" height="108" fill="$blue"/>' : ''}$paths</svg>';
}

/// The mark's open ring, big and faint: [part] of a turn from the top, clockwise (anticlockwise in right-to-left
/// languages).
class _Ring extends CustomPainter {
  const _Ring(this.centre, this.radius, this.width, this.part, this.rtl);

  final Offset centre;
  final double radius, width, part;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawArc(
        Rect.fromCircle(center: centre, radius: radius),
        -math.pi / 2,
        2 * math.pi * part * (rtl ? -1 : 1),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..color = _mint.withAlpha(0x2E));
  }

  @override
  bool shouldRepaint(_Ring old) => false;
}

double _width(String text, TextStyle style, TextDirection dir) {
  final p = TextPainter(text: TextSpan(text: text, style: style), textDirection: dir, maxLines: 1)..layout();
  final w = p.width;
  p.dispose();
  return w;
}

/// [text] on one line when it fits in [width], else split at the space that makes its two lines closest in
/// length; null when no split fits.
String? _balanced(String text, TextStyle style, TextDirection dir, double width) {
  if (_width(text, style, dir) <= width) return text;
  String? best;
  var gap = double.infinity;
  for (var i = text.indexOf(' '); i > 0; i = text.indexOf(' ', i + 1)) {
    final a = _width(text.substring(0, i), style, dir), b = _width(text.substring(i + 1), style, dir);
    if (a <= width && b <= width && (a - b).abs() < gap) {
      gap = (a - b).abs();
      best = '${text.substring(0, i)}\n${text.substring(i + 1)}';
    }
  }
  return best;
}

/// [text] in at most two balanced lines, at the biggest size (84 px down to 52) at which every caption of [set]
/// fits so in [width]: the pictures of a language share one size.
class _Caption extends StatelessWidget {
  const _Caption(this.text, {required this.set, required this.width});

  final String text;
  final List<String> set;
  final double width;

  @override
  Widget build(BuildContext context) {
    final dir = Directionality.of(context);
    for (var size = 84.0; size >= 52; size -= 4) {
      final style = display(context, size, color: _white, height: 1.14, rtlHeight: 1.5);
      if (set.every((c) => _balanced(c, style, dir, width) != null)) {
        return Text(_balanced(text, style, dir, width) ?? text, style: style, textAlign: TextAlign.center);
      }
    }
    return Text(text, style: display(context, 48, color: _white, height: 1.14, rtlHeight: 1.5),
        textAlign: TextAlign.center, maxLines: 3);
  }
}

/// Android's status bar at 2 pixels a point: the time the tests' clock says, wifi, signal, battery; white
/// when [light], else near black, as the page asks.
class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.light});

  final bool light;

  @override
  Widget build(BuildContext context) {
    final color = light ? _white : const Color(0xFF1B1B1F);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 52),
      child: Row(children: [
        Text('15:30',
            style: TextStyle(
                fontFamily: textFamily, fontSize: 28, fontWeight: FontWeight.w600, color: color, height: 1)),
        const Spacer(),
        CustomPaint(size: const Size(30, 24), painter: _Glyph('wifi', color)),
        const SizedBox(width: 12),
        CustomPaint(size: const Size(24, 24), painter: _Glyph('signal', color)),
        const SizedBox(width: 14),
        CustomPaint(size: const Size(46, 24), painter: _Glyph('battery', color)),
      ]),
    );
  }
}

/// A status bar icon: wifi, signal or battery.
class _Glyph extends CustomPainter {
  const _Glyph(this.kind, this.color);

  final String kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()..color = color;
    switch (kind) {
      case 'wifi':
        canvas.drawArc(Rect.fromCircle(center: Offset(s.width / 2, s.height), radius: s.height), -math.pi * 3 / 4,
            math.pi / 2, true, p);
      case 'signal':
        canvas.drawPath(
            Path()
              ..moveTo(0, s.height)
              ..lineTo(s.width, s.height)
              ..lineTo(s.width, 0)
              ..close(),
            p);
      default:
        final body = Rect.fromLTWH(1, 3, s.width - 6, s.height - 6);
        canvas.drawRRect(
            RRect.fromRectAndRadius(body, const Radius.circular(5)),
            Paint()
              ..color = color
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.5);
        canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(5, 7, (body.width - 8) * .8, body.height - 8), const Radius.circular(2)),
            p);
        canvas.drawRect(Rect.fromLTWH(s.width - 4, s.height / 2 - 4, 3, 8), p);
    }
  }

  @override
  bool shouldRepaint(_Glyph old) => old.kind != kind || old.color != color;
}

/// A phone showing [screen] (a page at 2 pixels a point, with room for the status bar at the top and the
/// gesture bar at the bottom), [width] pixels wide.
class _Phone extends StatelessWidget {
  const _Phone(
      {required this.screen,
      required this.lightIcons,
      required this.width,
      required this.statusBar,
      required this.gestureBar});

  final ui.Image screen;
  final bool lightIcons;
  final double width, statusBar, gestureBar;

  @override
  Widget build(BuildContext context) {
    final w = screen.width.toDouble(), h = screen.height.toDouble();
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: _bezel,
        borderRadius: BorderRadius.all(Radius.circular(78)),
        boxShadow: [BoxShadow(color: Color(0x5C050D2A), blurRadius: 90, offset: Offset(0, 40))],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ClipRRect(
          borderRadius: const BorderRadius.all(Radius.circular(62)),
          child: SizedBox(
            width: width,
            height: width * h / w,
            child: FittedBox(
              child: SizedBox(
                width: w,
                height: h,
                child: Stack(children: [
                  Positioned.fill(child: RawImage(image: screen, filterQuality: FilterQuality.high)),
                  Positioned(top: 0, left: 0, right: 0, height: statusBar, child: _StatusBar(light: lightIcons)),
                  Positioned(
                    bottom: (gestureBar - 10) / 2,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        width: 216,
                        height: 10,
                        decoration: const BoxDecoration(
                            color: Color(0x59000000), borderRadius: BorderRadius.all(Radius.circular(5))),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A store screenshot, 1080 x 1920: [caption] (one of the language's [captions]) at the top, the phone showing
/// [screen] below it, with light status bar icons if [lightIcons]; [part] is how far the ring behind has
/// filled. [statusBar] and [gestureBar] are the screen's insets, in its pixels.
class StoreShot extends StatelessWidget {
  const StoreShot(
      {super.key,
      required this.caption,
      required this.captions,
      required this.screen,
      required this.lightIcons,
      required this.part,
      required this.statusBar,
      required this.gestureBar});

  final String caption;
  final List<String> captions;
  final ui.Image screen;
  final bool lightIcons;
  final double part, statusBar, gestureBar;

  @override
  Widget build(BuildContext context) {
    const top = 452.0, bottom = 56.0, bezel = 16.0;
    final width = (1920 - top - bottom - 2 * bezel) * screen.width / screen.height;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return SizedBox(
      width: 1080,
      height: 1920,
      child: ColoredBox(
        color: _band,
        child: Stack(children: [
          Positioned.fill(child: CustomPaint(painter: _Ring(const Offset(540, 1240), 590, 60, part, rtl))),
          Positioned(
            left: 80,
            right: 80,
            top: 56,
            height: top - 56 - 40,
            child: Center(child: _Caption(caption, set: captions, width: 920)),
          ),
          Positioned(
            top: top,
            left: 0,
            right: 0,
            child: Center(
                child: _Phone(
                    screen: screen,
                    lightIcons: lightIcons,
                    width: width,
                    statusBar: statusBar,
                    gestureBar: gestureBar)),
          ),
        ]),
      ),
    );
  }
}

/// The feature graphic, 1024 x 500: the mark inside its faint ring, the name and [tagline].
class FeatureGraphic extends StatelessWidget {
  const FeatureGraphic({super.key, required this.tagline});

  final String tagline;

  @override
  Widget build(BuildContext context) {
    final dir = Directionality.of(context);
    final rtl = dir == TextDirection.rtl;
    const mark = 236.0, start = 104.0, gap = 92.0, end = 72.0;
    final centre = Offset(rtl ? 1024 - start - mark / 2 : start + mark / 2, 250);
    final style = display(context, 44, color: _mint, height: 1.2, rtlHeight: 1.6, tracking: -.01);
    return SizedBox(
      width: 1024,
      height: 500,
      child: ColoredBox(
        color: _band,
        child: Stack(children: [
          Positioned.fill(child: CustomPaint(painter: _Ring(centre, 186, 34, .8, rtl))),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: start, end: end),
              child: Row(children: [
                SvgPicture.string(launcherSvg(), width: mark, height: mark),
                const SizedBox(width: gap),
                Expanded(
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Nafas',
                        style:
                            display(context, 116, weight: FontWeight.w700, color: _white, tracking: -.03, height: 1)),
                    const SizedBox(height: 22),
                    Text(_balanced(tagline, style, dir, 1024 - start - mark - gap - end) ?? tagline,
                        style: style, maxLines: 2),
                  ]),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// The store icon, 512 x 512: the launcher icon as the launcher shows it, edge to edge (Play rounds the
/// corners).
class StoreIcon extends StatelessWidget {
  const StoreIcon({super.key});

  @override
  Widget build(BuildContext context) =>
      SvgPicture.string(launcherSvg(background: true), width: 512, height: 512);
}
