import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/core.dart' show cutUnits;
import 'theme.dart';

/// A CSS box-shadow in Flutter's terms: CSS blur is twice the Gaussian sigma, and Flutter's
/// blurRadius is (sigma - .5) / .57735.
BoxShadow cssShadow(double x, double y, double blur, double spread, Color color) => BoxShadow(
      color: color,
      offset: Offset(x, y),
      blurRadius: math.max(0, (blur / 2 - .5) / .57735),
      spreadRadius: spread,
    );

/// The soft depth of panels, cards and tiles (css/theme.css).
final List<BoxShadow> cardShadow = [
  cssShadow(0, 1, 2, 0, const Color.fromRGBO(16, 36, 94, .05)),
  cssShadow(0, 14, 34, -20, const Color.fromRGBO(16, 42, 120, .28)),
];

/// A CSS `linear-gradient(<angle>deg, ...)`: the angle stays the same whatever the box's shape, and the
/// first and last colours sit exactly on the corners (Flutter's begin/end would follow the diagonal).
class CssLinearGradient extends LinearGradient {
  const CssLinearGradient(this.degrees, {required super.colors, super.stops});

  /// 0 points up, 90 right, 135 to the bottom right.
  final double degrees;

  /// Where the gradient line starts and ends in [rect].
  @visibleForTesting
  (Offset, Offset) points(Rect rect) {
    final a = degrees * math.pi / 180;
    final d = Offset(math.sin(a), -math.cos(a));
    final half = (rect.width * d.dx.abs() + rect.height * d.dy.abs()) / 2;
    return (rect.center - d * half, rect.center + d * half);
  }

  @override
  Shader createShader(Rect rect, {TextDirection? textDirection}) {
    final (start, end) = points(rect);
    return ui.Gradient.linear(start, end, colors, stops, tileMode);
  }

  @override
  bool operator ==(Object other) =>
      other is CssLinearGradient && other.degrees == degrees && listEquals(other.colors, colors) && listEquals(other.stops, stops);

  @override
  int get hashCode => Object.hash(degrees, Object.hashAll(colors), stops == null ? null : Object.hashAll(stops!));
}

/// Stretches a [RadialGradient] of radius .5 around [center] into the ellipse of a CSS
/// `radial-gradient(<rx>% <ry>% at ...)`: [rx] of the box's width by [ry] of its height.
class CssEllipse extends GradientTransform {
  const CssEllipse(this.center, this.rx, this.ry);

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

/// A control that shrinks a little while pressed (css/motion.css): .96 for buttons, .985 for cards
/// and big buttons. It is a button for screen readers, works from a keyboard, and shows the web
/// app's focus ring (3 px teal2, 2 px out) when reached by keyboard.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.scale = .96,
    this.radius = BorderRadius.zero,
    this.toggled,
  });

  final Widget child;

  /// Null makes it disabled: no press, no shrink.
  final VoidCallback? onTap;
  final double scale;

  /// The control's corners, for the focus ring.
  final BorderRadius radius;

  /// For toggles (aria-pressed): whether it is on.
  final bool? toggled;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  bool _ring = false;

  void _press(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null;
    final c = NafasColors.of(context);
    return Semantics(
      container: true,
      button: true,
      enabled: on,
      toggled: widget.toggled,
      child: FocusableActionDetector(
        enabled: on,
        onShowFocusHighlight: (v) => setState(() => _ring = v),
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => widget.onTap?.call())},
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: on ? (_) => _press(true) : null,
          onTapUp: on ? (_) => _press(false) : null,
          onTapCancel: on ? () => _press(false) : null,
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _down ? widget.scale : 1,
            duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 160),
            curve: Curves.ease,
            child: Stack(clipBehavior: Clip.none, fit: StackFit.passthrough, children: [
              widget.child,
              if (_ring)
                Positioned.fill(
                  left: -2,
                  top: -2,
                  right: -2,
                  bottom: -2,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: c.teal2, width: 3, strokeAlign: BorderSide.strokeAlignOutside),
                        borderRadius: widget.radius + BorderRadius.circular(2),
                      ),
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

/// The web app's button kinds: .btn, .btn.ghost and .btn.danger; on the blue band (the intro, the
/// celebration, the craving layer) mint with dark words, or a white outline.
enum ButtonKind { primary, ghost, danger, mint, onBand }

/// The web app's .btn: at least 48 high, round corners, 600 weight. Put it in an Expanded for
/// .btn.wide.
class NButton extends StatelessWidget {
  const NButton({
    super.key,
    required this.label,
    this.onPressed,
    this.kind = ButtonKind.primary,
    this.icon,
    this.big = false,
  });

  final String label;

  /// Null makes it disabled.
  final VoidCallback? onPressed;
  final ButtonKind kind;

  /// Shown before the label, 8 apart.
  final Widget? icon;

  /// The band's big buttons: 56 high, 17 px words.
  final bool big;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final (Color? bg, Color fg, Color border) = switch (kind) {
      ButtonKind.primary => (c.teal, c.onTeal, c.teal),
      ButtonKind.ghost => (null, c.teal, c.line),
      ButtonKind.danger => (null, c.coral, c.coral.withValues(alpha: .45)),
      ButtonKind.mint => (c.mint, const Color(0xFF06204A), c.mint),
      ButtonKind.onBand => (null, const Color(0xFFFFFFFF), const Color(0x3DFFFFFF)),
    };
    final shadow = kind == ButtonKind.primary || kind == ButtonKind.mint;
    const radius = BorderRadius.all(Radius.circular(14));
    return Pressable(
      onTap: onPressed,
      radius: radius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: bg,
          border: Border.all(color: border),
          borderRadius: radius,
          boxShadow: shadow ? [cssShadow(0, 10, 22, -12, c.teal.withValues(alpha: .8))] : null,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: big ? 56 : 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 21),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 8,
              children: [
                if (icon != null) IconTheme(data: IconThemeData(color: fg, size: 20), child: icon!),
                Flexible(
                  child: Text(label,
                      textAlign: TextAlign.center,
                      style: text(context, big ? 17 : 16, weight: FontWeight.w600, color: fg)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The craving button (.sos): coral gradient, an icon in a light round spot, a title and a line
/// under it. Shrinks like a card when pressed.
class CoralButton extends StatelessWidget {
  const CoralButton({super.key, required this.title, this.subtitle, this.icon, this.onPressed});

  final String title;
  final String? subtitle;
  final Widget? icon;
  final VoidCallback? onPressed;

  static const _white = Color(0xFFFFFFFF);

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(24));
    return Pressable(
      onTap: onPressed,
      scale: .985,
      radius: radius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const CssLinearGradient(135, colors: [Color(0xFFF0503F), Color(0xFFD92F4A)]),
          borderRadius: radius,
          boxShadow: [cssShadow(0, 18, 36, -16, const Color.fromRGBO(220, 50, 60, .75))],
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 80),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 14,
              children: [
                if (icon != null)
                  Container(
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Color.fromRGBO(255, 255, 255, .18)),
                    child: IconTheme(data: const IconThemeData(color: _white, size: 26), child: icon!),
                  ),
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: display(context, 21, tracking: 0, height: 1.15, color: _white)),
                      if (subtitle != null)
                        Text(subtitle!,
                            style: text(context, 15, weight: FontWeight.w500, color: _white.withValues(alpha: .92))),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The web app's .panel: a card with a line and soft depth, 18 padding inside its 1 px border,
/// children 14 apart and as wide as the card.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.children, this.padding = const EdgeInsets.all(18), this.gap = 14});

  final List<Widget> children;
  final EdgeInsets padding;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.card,
        border: Border.all(color: c.line),
        borderRadius: const BorderRadius.all(Radius.circular(24)),
        boxShadow: cardShadow,
      ),
      child: Padding(
        // CSS counts the border inside the box: content starts after it.
        padding: padding + const EdgeInsets.all(1),
        child: Column(
            mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, spacing: gap, children: children),
      ),
    );
  }
}

/// The web app's .chip: a round pill on the page colour. A pressed one (aria-pressed) is teal.
/// With [onRemove] it ends in a × button, which [removeLabel] names for screen readers.
class NChip extends StatelessWidget {
  const NChip({super.key, required this.label, this.selected = false, this.onTap, this.onRemove, this.removeLabel});

  final String label;
  final bool selected;

  /// Null makes it a plain label (not a button).
  final VoidCallback? onTap;
  final VoidCallback? onRemove;
  final String? removeLabel;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final fg = selected ? c.onTeal : c.ink;
    const radius = BorderRadius.all(Radius.circular(999));
    final body = DecoratedBox(
      decoration: BoxDecoration(
        color: selected ? c.teal : c.bg,
        border: Border.all(color: selected ? c.teal : c.line),
        borderRadius: radius,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
          child: Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
            Flexible(child: Text(label, style: text(context, 15, weight: FontWeight.w500, height: 1.2, color: fg))),
            if (onRemove != null)
              Pressable(
                onTap: onRemove,
                radius: const BorderRadius.all(Radius.circular(14)),
                child: Semantics(
                  label: removeLabel,
                  child: ExcludeSemantics(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(start: 4),
                        child: Center(
                          widthFactor: 1,
                          heightFactor: 1,
                          child: Text('×', style: text(context, 20, height: 1, color: fg.withValues(alpha: .7))),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
    if (onTap == null) return body;
    return Pressable(onTap: onTap, radius: radius, toggled: selected, child: body);
  }
}

/// A number kept on one line (.fit): when it is wider than its box it gets a smaller font, down to
/// 60 % of its size, like the web app's fitText().
class FitText extends StatelessWidget {
  const FitText(this.data, {super.key, required this.style, this.textAlign});

  final String data;
  final TextStyle style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final full = DefaultTextStyle.of(context).style.merge(style);
        final size = full.fontSize ?? 14;
        var fit = size;
        if (box.hasBoundedWidth && box.maxWidth > 0) {
          final natural = (TextPainter(
            text: TextSpan(text: data, style: full),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
            maxLines: 1,
          )..layout())
              .width;
          if (natural > box.maxWidth + 1) fit = math.max(size * .6, size * box.maxWidth / natural - .25);
        }
        return Text(
          data,
          style: style.copyWith(fontSize: fit),
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.visible,
          textAlign: textAlign,
        );
      });
}

/// A title whose lines are about as long as each other (CSS text-wrap: balance): the narrowest
/// width that keeps the same number of lines. [maxWidth] is the CSS max-width.
// text-wrap: balance as Chromium does it (third_party/blink/renderer/core/layout/inline/
// score_line_breaker.cc and paragraph_line_breaker.cc), on the advances of the places a line may break.

/// LayoutUnit's epsilon: a line fits when it is no wider than its box and this.
const double _fitSlack = 1 / 64;

/// The lines of `text-wrap: balance`, as Chromium makes them. [breaks] are the places a line may
/// break, in order, each with the advance from the start of the text to the end of the text before it
/// ([end]; the spaces there hang) and to the start of the text after it ([next]); [total] is the
/// advance of the whole text, [width] the box's and [fontSize] the text's size. Returns the indexes in
/// [breaks] where lines break.
///
/// Up to six lines are balanced. With three places to break or more, the breaks are those that make
/// the sum of each line's squared room the least, with a heavy penalty on leaving one word alone on
/// the last line (ScoreLineBreaker::BalanceBreakPoints); otherwise, or if that makes a different
/// number of lines, the lines are wrapped in the narrowest box that keeps their number (bisected).
List<int> balanceLines(List<({double end, double next})> breaks, double total, double width, double fontSize) {
  final normal = _wrapLines(breaks, total, width);
  final n = normal.length + 1;
  if (n < 2 || n > 6) return normal;
  if (breaks.length >= 3) {
    final scored = _scoreLines(breaks, total, width, fontSize);
    if (scored.length == normal.length) return scored;
  }
  // ParagraphLineBreaker::AttemptParagraphBalancing, in LayoutUnits (1/64 px).
  var sum = 0.0, start = 0.0;
  for (final k in normal) {
    sum += breaks[k].end - start;
    start = breaks[k].next;
  }
  sum += total - start;
  var upper = (width * 64).floor();
  var lower = (sum / n * .8 * 64).round();
  while (lower + 64 < upper) {
    final middle = (upper + lower) ~/ 2;
    if (_wrapLines(breaks, total, middle / 64).length < n) {
      upper = middle;
    } else {
      lower = middle;
    }
  }
  return _wrapLines(breaks, total, upper / 64);
}

/// Plain wrapping in a box [width] wide: as many words on a line as fit; a word wider than the box
/// has a line to itself.
List<int> _wrapLines(List<({double end, double next})> breaks, double total, double width) {
  final out = <int>[];
  var start = 0.0;
  int? fits; // the last place to break before which the line fits
  for (var k = 0;;) {
    final end = k < breaks.length ? breaks[k].end : total;
    if (end - start <= width + _fitSlack) {
      if (k == breaks.length) return out;
      fits = k++;
    } else if (fits != null) {
      out.add(fits);
      start = breaks[fits].next;
      fits = null;
    } else {
      if (k == breaks.length) return out;
      out.add(k);
      start = breaks[k++].next;
    }
  }
}

/// ScoreLineBreaker's breaks for `balance`: each line scores its room squared, each break a line
/// penalty, the last place to break an orphans penalty; the least total wins.
List<int> _scoreLines(List<({double end, double next})> breaks, double total, double width, double fontSize) {
  final m = breaks.length + 2; // with a sentinel at each end
  double noBreak(int i) => i == 0 ? 0 : (i == m - 1 ? total : breaks[i - 1].next);
  double ifBreak(int i) => i == 0 ? 0 : (i == m - 1 ? total : breaks[i - 1].end);
  final linePenalty = width * fontSize * 4; // twice the hyphen penalty, itself width × font size × 2
  final score = <double>[0];
  final prev = <int>[0];
  var active = 0;
  for (var end = 1; end < m; end++) {
    var best = double.maxFinite;
    var bestPrev = 0;
    final startEdge = ifBreak(end) - (width + _fitSlack);
    var bestHope = 0.0;
    for (var start = active; start < end; start++) {
      if (score[start] + bestHope >= best) continue;
      final delta = noBreak(start) - startEdge;
      final widthScore = delta < 0 ? 1e12 : delta * delta;
      if (delta < 0) {
        active = start + 1;
      } else {
        bestHope = widthScore;
      }
      if (score[start] + widthScore <= best) {
        best = score[start] + widthScore;
        bestPrev = start;
      }
    }
    final orphans = end == m - 2 ? 10000.0 : 0.0;
    score.add(best + orphans + linePenalty);
    prev.add(bestPrev);
  }
  final at = <int>[];
  for (var i = prev[m - 1]; i > 0; i = prev[i]) {
    at.add(i - 1);
  }
  return at.reversed.toList();
}

class BalancedText extends StatelessWidget {
  const BalancedText(this.data, {super.key, required this.style, this.textAlign = TextAlign.center, this.maxWidth});

  final String data;
  final TextStyle style;
  final TextAlign textAlign;
  final double? maxWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final most = math.min(box.maxWidth, maxWidth ?? double.infinity);
        final shown = most.isFinite && !data.contains('\n') ? _balanced(context, most) : null;
        // The box keeps its full width (CSS block); the lines sit where textAlign puts them.
        final AlignmentGeometry at = switch (textAlign) {
          TextAlign.center => Alignment.topCenter,
          TextAlign.left => Alignment.topLeft,
          TextAlign.right => Alignment.topRight,
          TextAlign.end => AlignmentDirectional.topEnd,
          TextAlign.start || TextAlign.justify => AlignmentDirectional.topStart,
        };
        return Align(
          alignment: at,
          heightFactor: 1,
          child: SizedBox(
            width: most.isFinite ? most : null,
            child: Text(shown ?? data,
                semanticsLabel: shown == null ? null : data, style: style, textAlign: textAlign),
          ),
        );
      });

  /// [data] with a line break where balancing breaks a line, or null where plain wrapping does the same.
  String? _balanced(BuildContext context, double width) {
    final scaler = MediaQuery.textScalerOf(context);
    final full = DefaultTextStyle.of(context).style.merge(style);
    final painter = TextPainter(
      text: TextSpan(text: data, style: full),
      textDirection: Directionality.of(context),
      textScaler: scaler,
      textAlign: textAlign,
    )..layout();
    try {
      if (painter.width <= width) return null;
      // The advance from the start of the text to [n], on one line, whichever way its parts run.
      double advance(int n) => painter
          .getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: n))
          .fold(0.0, (w, b) => w + b.right - b.left);
      final spaces = [for (var i = 0; i < data.length; i++) if (data.codeUnitAt(i) == 0x20) i];
      final breaks = [for (final i in spaces) (end: advance(i), next: advance(i + 1))];
      final total = advance(data.length);
      final at = balanceLines(breaks, total, width, scaler.scale(full.fontSize ?? 14));
      if (listEquals(at, _wrapLines(breaks, total, width))) return null;
      final out = StringBuffer();
      var from = 0;
      for (final k in at) {
        out
          ..write(data.substring(from, spaces[k]))
          ..write('\n');
        from = spaces[k] + 1;
      }
      out.write(data.substring(from));
      // Each line must fit as laid out, or it would wrap once more: then the text stays as wrapped.
      painter
        ..text = TextSpan(text: out.toString(), style: full)
        ..layout(maxWidth: width);
      return painter.computeLineMetrics().length == at.length + 1 ? out.toString() : null;
    } finally {
      painter.dispose();
    }
  }
}

/// The web app's .link: a quiet underlined button, such as Cancel under a dialog's list.
class LinkButton extends StatelessWidget {
  const LinkButton({super.key, required this.label, this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final muted = NafasColors.of(context).muted;
    return Center(
      child: Pressable(
        onTap: onPressed,
        radius: const BorderRadius.all(Radius.circular(8)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Center(
              widthFactor: 1,
              child: Text(label,
                  style: text(context, 16, weight: FontWeight.w500, color: muted).copyWith(
                      decoration: TextDecoration.underline, decorationColor: muted)),
            ),
          ),
        ),
      ),
    );
  }
}

/// The look of the web app's inputs: the page colour, a 1 px line, round corners, at least 48 high.
InputDecoration nInput(BuildContext context, {String? hint}) {
  final c = NafasColors.of(context);
  final line = OutlineInputBorder(
    borderRadius: const BorderRadius.all(Radius.circular(12)),
    borderSide: BorderSide(color: c.line),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: text(context, 16, color: c.muted, height: 1.2),
    filled: true,
    fillColor: c.bg,
    // padding: 10px 12px inside a 1 px border; min-height: 48px. Not dense, so the drawn box is at least 48
    // (kMinInteractiveDimension) high with the text in its middle, and grows with large text.
    contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
    border: line,
    enabledBorder: line,
    focusedBorder: line,
    counterText: '',
  );
}

/// Keeps an input to [max] UTF-16 units, as the web app's maxlength did: when full a key does
/// nothing, and pasted text is cut to fit, never in the middle of a character.
class Utf16Limit extends TextInputFormatter {
  const Utf16Limit(this.max);

  final int max;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    if (newValue.text.length <= max) return newValue;
    if (oldValue.text.length >= max && oldValue.selection.isCollapsed) return oldValue;
    final text = cutUnits(newValue.text, max);
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

/// The text style of the web app's inputs.
TextStyle nInputText(BuildContext context) => text(context, 16, color: NafasColors.of(context).ink, height: 1.2);

/// The web app's focus ring (:focus-visible, 3 px teal2, 2 px out) around [child] while [focus] has
/// the focus, as an input shows it.
class FocusRing extends StatelessWidget {
  const FocusRing({super.key, required this.focus, required this.child, this.radius = 12});

  final FocusNode focus;
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: focus,
        builder: (context, child) => Stack(clipBehavior: Clip.none, children: [
          child!,
          if (focus.hasFocus)
            Positioned.fill(
              left: -2,
              top: -2,
              right: -2,
              bottom: -2,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(
                        color: NafasColors.of(context).teal2, width: 3, strokeAlign: BorderSide.strokeAlignOutside),
                    borderRadius: BorderRadius.all(Radius.circular(radius + 2)),
                  ),
                ),
              ),
            ),
        ]),
        child: child,
      );
}

/// The web app's .f: a label over its input (read together by screen readers), the error under it.
/// While the input has [focus], it shows the focus ring.
class NField extends StatelessWidget {
  const NField({super.key, required this.label, required this.child, this.error, this.focus});

  final String label;
  final Widget child;
  final String? error;
  final FocusNode? focus;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final f = focus;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
      MergeSemantics(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
          Text(label, style: text(context, 14, weight: FontWeight.w600, color: c.ink)),
          f == null ? child : FocusRing(focus: f, child: child),
        ]),
      ),
      if (error != null)
        Semantics(liveRegion: true, child: Text(error!, style: text(context, 14, color: c.coral))),
    ]);
  }
}

/// The dots that say where you are (.dots): on ones in mint.
class StepDots extends StatelessWidget {
  const StepDots({super.key, required this.count, required this.on, this.width});

  final int count;
  final bool Function(int i) on;

  /// Null: as wide as there is room.
  final double? width;

  @override
  Widget build(BuildContext context) {
    final mint = NafasColors.of(context).mint;
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        child: Row(spacing: 6, children: [
          for (var i = 0; i < count; i++)
            Expanded(
              child: Container(
                height: 5,
                decoration: BoxDecoration(
                  color: on(i) ? mint : const Color(0x29FFFFFF),
                  borderRadius: const BorderRadius.all(Radius.circular(5)),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}
