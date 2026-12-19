/// The web app's icons, drawn from the same SVG it had inline (index.html).
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The SVG sources. Each draws in `currentColor`, which [Svg] sets.
abstract final class Glyph {
  static const _line = 'fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"';

  // The bottom bar's tabs.
  static const home = '<svg viewBox="0 0 24 24" $_line><circle cx="12" cy="12" r="8.5" stroke-dasharray="40 14" '
      'transform="rotate(-90 12 12)"/><circle cx="12" cy="12" r="3"/></svg>';
  static const health = '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><path d="M12 4v6M12 10c-1.5 1.2-3 '
      '2-4 2M12 10c1.5 1.2 3 2 4 2"/><path d="M10 7c-3-1-6 3-6 8 0 3 1.5 5 4 5 2 0 3-1.5 3-4M14 7c3-1 6 3 6 8 0 3-1.5 '
      '5-4 5-2 0-3-1.5-3-4"/></svg>';
  static const community = '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><path d="M4 5.5h11a2 2 0 0 1 2 '
      '2V13a2 2 0 0 1-2 2H9l-4 3.5V15H4a2 2 0 0 1-2-2V7.5a2 2 0 0 1 2-2z"/><path d="M17 9h3a2 2 0 0 1 2 2v5a2 2 0 0 '
      '1-2 2h-1v3l-3.5-3H12"/></svg>';
  static const move = '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><circle cx="14" cy="4.5" r="2"/>'
      '<path d="M6 10.5l3.5-2.5 4 1.5 2 3.5 3 .5M9.5 8l-1.5 6 4 2.5-1 4.5M8 14l-3.5 5"/></svg>';
  static const me = '<svg viewBox="0 0 24 24" $_line><circle cx="12" cy="8" r="3.6"/><path d="M5 20c.8-3.6 3.6-5.5 '
      '7-5.5s6.2 1.9 7 5.5"/></svg>';

  /// The logo: a ring with a gap, around a soft dot.
  static const brand = '<svg viewBox="0 0 32 32"><circle cx="16" cy="16" r="13" fill="none" stroke="currentColor" '
      'stroke-width="3" stroke-dasharray="62 20" stroke-linecap="round" transform="rotate(-90 16 16)"/>'
      '<circle cx="16" cy="16" r="6" fill="currentColor" opacity=".45"/></svg>';

  /// The sub-page bar's arrow; it points the other way in right-to-left languages.
  static const back = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" '
      'stroke-linecap="round" stroke-linejoin="round"><path d="M15 5l-7 7 7 7"/></svg>';

  /// The intro's language button (index.html #introLang).
  static const globe = '<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.8"><circle cx="10" '
      'cy="10" r="8"/><path d="M2 10h16M10 2c2.4 2.2 3.4 5 3.4 8s-1 5.8-3.4 8c-2.4-2.2-3.4-5-3.4-8s1-5.8 '
      '3.4-8z"/></svg>';

  /// The arrow of a button that opens a list (the currency button).
  static const chevronDown = '<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="2" '
      'stroke-linecap="round" stroke-linejoin="round"><path d="M6 8l4 4 4-4"/></svg>';

  /// The heart in the promise circle.
  static const heart = '<svg viewBox="0 0 40 40" fill="none" stroke="currentColor" stroke-width="3" '
      'stroke-linecap="round" stroke-linejoin="round"><path d="M20 34C9 26 4 20 4 13.5 4 9 7.5 6 11.6 6c3.6 0 6.4 2 '
      '8.4 5 2-3 4.8-5 8.4-5C32.5 6 36 9 36 13.5 36 20 31 26 20 34z"/></svg>';

  static const tabs = {'home': home, 'health': health, 'community': community, 'move': move, 'me': me};
}

/// One of the [Glyph]s, [size] wide and high, in [color]. Hidden from screen readers: the control
/// around it carries the words.
class Svg extends StatelessWidget {
  const Svg(this.source, {super.key, required this.size, required this.color, this.mirror = false});

  final String source;
  final double size;
  final Color color;

  /// Flipped left to right in right-to-left languages.
  final bool mirror;

  @override
  Widget build(BuildContext context) => SvgPicture.string(
        source,
        width: size,
        height: size,
        matchTextDirection: mirror,
        excludeFromSemantics: true,
        theme: SvgTheme(currentColor: color),
      );
}
