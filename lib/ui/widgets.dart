import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/core.dart' show cutUnits;
import 'icons.dart';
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
    this.autofocus = false,
  });

  final Widget child;

  /// Null makes it disabled: no press, no shrink.
  final VoidCallback? onTap;
  final double scale;

  /// The control's corners, for the focus ring.
  final BorderRadius radius;

  /// For toggles (aria-pressed): whether it is on.
  final bool? toggled;

  /// Takes the focus when it shows (the web app's focus() on a layer's main button).
  final bool autofocus;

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
        autofocus: widget.autofocus,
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

/// Press and hold for [duration] to do [onDone] (base.js holdable): [builder] draws the control as it
/// fills (f from 0 to 1) and shrinks while pressed. Let go too soon and it empties. A screen reader's
/// tap does it at once; Space or Enter held does it from a keyboard. The control keeps the finger: the
/// page does not scroll from it (touch-action: none).
class Holdable extends StatefulWidget {
  const Holdable({
    super.key,
    required this.duration,
    required this.onDone,
    required this.builder,
    this.done = false,
    this.child,
  });

  final Duration duration;

  /// Called on the frame it is full. It stays full, and holding does nothing, until [done] is set and
  /// then cleared again.
  final VoidCallback onDone;

  /// True while what holding does is done; set back to false, the control empties and can be held again.
  final bool done;

  /// The control: how full it is, whether it is pressed, whether the keyboard's focus ring shows, and
  /// [child] (built once, not on every frame).
  final Widget Function(BuildContext context, double f, bool down, bool ring, Widget? child) builder;
  final Widget? child;

  @override
  State<Holdable> createState() => _HoldableState();
}

class _HoldableState extends State<Holdable> with SingleTickerProviderStateMixin {
  // Done on the frame it is full, as the web app's holdable() was.
  late final AnimationController _hold = AnimationController(vsync: this, duration: widget.duration)
    ..addListener(() {
      if (!_fired && _hold.value >= 1) _complete();
    });
  final _focus = FocusNode(debugLabel: 'hold');
  bool _fired = false, _down = false;

  @override
  void didUpdateWidget(Holdable old) {
    super.didUpdateWidget(old);
    _hold.duration = widget.duration;
    if (old.done && !widget.done) {
      _fired = false;
      _hold.value = 0;
    }
  }

  @override
  void dispose() {
    _hold.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool get _locked => _fired || widget.done;

  void _begin() {
    if (_locked || _hold.isAnimating) return;
    HapticFeedback.lightImpact();
    _hold.forward(from: 0);
  }

  void _end() {
    if (_hold.isAnimating) _hold.value = 0;
  }

  void _complete() {
    _hold.stop();
    _fired = true;
    widget.onDone();
  }

  /// A screen reader's tap: done at once.
  void _tap() {
    if (!_locked && !_hold.isAnimating) _hold.value = 1;
  }

  void _press(bool down) {
    // The finger may come up after the hold is done and this button is gone.
    if (mounted && _down != down) setState(() => _down = down);
  }

  KeyEventResult _key(FocusNode node, KeyEvent e) {
    final k = e.logicalKey;
    if (k != LogicalKeyboardKey.space && k != LogicalKeyboardKey.enter && k != LogicalKeyboardKey.numpadEnter) {
      return KeyEventResult.ignored;
    }
    if (e is KeyDownEvent) _begin();
    if (e is KeyUpEvent) _end();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final ring = _focus.hasFocus && FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return Semantics(
      container: true,
      button: true,
      onTap: _tap,
      child: Focus(
        focusNode: _focus,
        onKeyEvent: _key,
        onFocusChange: (_) => setState(() {}),
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: {
            EagerGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(EagerGestureRecognizer.new, (_) {}),
          },
          child: Listener(
            onPointerDown: (e) {
              if (e.buttons & kPrimaryButton == 0) return;
              _press(true);
              _begin();
            },
            onPointerUp: (_) {
              _press(false);
              _end();
            },
            onPointerCancel: (_) {
              _press(false);
              _end();
            },
            child: AnimatedBuilder(
              animation: _hold,
              builder: (context, child) => widget.builder(context, _hold.value, _down, ring, child),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// The web app's button kinds: .btn, .btn.ghost and .btn.danger; on the blue band (the intro, the
/// celebration, the craving layer) mint with dark words, or a white outline; and coral, as the reset
/// question's Yes (#confirmYes); [layer] is the outline of the dark layers (a workout, a game: .ovl
/// .btn.ghost).
enum ButtonKind { primary, ghost, danger, mint, onBand, coral, layer }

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
    this.minHeight,
    this.autofocus = false,
    this.radius = 14,
    this.padding = 21,
    this.fontSize,
    this.flat = false,
  });

  final String label;

  /// Null makes it disabled.
  final VoidCallback? onPressed;
  final ButtonKind kind;

  /// The corners' radius, and the room each side of the words (the CSS padding and the 1 px border).
  final double radius, padding;

  /// The words' size, in place of 16 (17 when [big]).
  final double? fontSize;

  /// Without the shadow (box-shadow: none).
  final bool flat;

  /// Shown before the label, 8 apart.
  final Widget? icon;

  /// The band's big buttons: 56 high, 17 px words.
  final bool big;

  /// At least this high, in place of 48 (56 when [big]).
  final double? minHeight;

  /// Takes the focus when it shows.
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final (Color? bg, Color fg, Color border) = switch (kind) {
      ButtonKind.primary => (c.teal, c.onTeal, c.teal),
      ButtonKind.ghost => (null, c.teal, c.line),
      ButtonKind.danger => (null, c.coral, c.coral.withValues(alpha: .45)),
      ButtonKind.mint => (c.mint, const Color(0xFF06204A), c.mint),
      ButtonKind.onBand => (null, const Color(0xFFFFFFFF), const Color(0x3DFFFFFF)),
      ButtonKind.coral => (c.coral, c.onCoral, c.coral),
      ButtonKind.layer => (null, const Color(0xFFEEF3FF), const Color(0xFF2C4590)),
    };
    // .btn's teal shadow; ghost and danger have none (an inline colour leaves the coral one its shadow).
    final shadow = !flat && (kind == ButtonKind.primary || kind == ButtonKind.mint || kind == ButtonKind.coral);
    final radius = BorderRadius.all(Radius.circular(this.radius));
    return Pressable(
      onTap: onPressed,
      radius: radius,
      autofocus: autofocus,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: bg,
          border: Border.all(color: border),
          borderRadius: radius,
          boxShadow: shadow ? [cssShadow(0, 10, 22, -12, c.teal.withValues(alpha: .8))] : null,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight ?? (big ? 56 : 48)),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: padding),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 8,
              children: [
                if (icon != null) IconTheme(data: IconThemeData(color: fg, size: 20), child: icon!),
                Flexible(
                  child: Text(label,
                      textAlign: TextAlign.center,
                      style: text(context, fontSize ?? (big ? 17 : 16), weight: FontWeight.w600, color: fg)),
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
  const NChip(
      {super.key,
      required this.label,
      this.selected = false,
      this.onTap,
      this.onRemove,
      this.removeLabel,
      this.icon,
      this.colors});

  final String label;
  final bool selected;

  /// An 18 px picture before the words (.trigs .chip), drawn in the words' colour.
  final String? icon;

  /// Null makes it a plain label (not a button).
  final VoidCallback? onTap;
  final VoidCallback? onRemove;
  final String? removeLabel;

  /// Its own background, line and words colours, in place of the page's (the craving screen's chips).
  final ({Color background, Color line, Color words})? colors;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final own = colors;
    final fg = selected ? c.onTeal : own?.words ?? c.ink;
    const radius = BorderRadius.all(Radius.circular(999));
    final body = DecoratedBox(
      decoration: BoxDecoration(
        color: selected ? c.teal : own?.background ?? c.bg,
        border: Border.all(color: selected ? c.teal : own?.line ?? c.line),
        borderRadius: radius,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
          child: Row(mainAxisSize: MainAxisSize.min, spacing: icon == null ? 6 : 8, children: [
            if (icon != null) Svg(icon!, size: 18, color: fg),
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
  const FitText(this.data, {super.key, required this.style, this.textAlign, this.overflow = TextOverflow.visible});

  final String data;
  final TextStyle style;
  final TextAlign? textAlign;

  /// What shows of a text still too wide at 60 %: all of it, past the box (the default), or the start
  /// and "…" (text-overflow: ellipsis).
  final TextOverflow overflow;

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
          overflow: overflow,
          textAlign: textAlign,
        );
      });
}

/// Gives [child] the width CSS gives a grid's auto track or a shrink-to-fit box: as wide as it would
/// like, no wider than the room, but never narrower than its widest unbreakable part, which may then
/// stick out of the room on both sides, centred (Today's dial centre: display: grid; place-content:
/// center).
class AutoWidth extends SingleChildRenderObjectWidget {
  const AutoWidth({super.key, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderAutoWidth();
}

class _RenderAutoWidth extends RenderShiftedBox {
  _RenderAutoWidth() : super(null);

  double _width(double room) {
    final c = child!;
    return math.max(c.getMinIntrinsicWidth(double.infinity), math.min(c.getMaxIntrinsicWidth(double.infinity), room));
  }

  @override
  double computeMinIntrinsicWidth(double height) => child!.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) => child!.getMaxIntrinsicWidth(height);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final w = _width(constraints.maxWidth);
    return constraints.constrain(Size(w, child!.getDryLayout(BoxConstraints.tightFor(width: w)).height));
  }

  @override
  void performLayout() {
    final c = child!;
    final w = _width(constraints.maxWidth);
    c.layout(BoxConstraints.tightFor(width: w), parentUsesSize: true);
    size = constraints.constrain(Size(w, c.size.height));
    (c.parentData! as BoxParentData).offset = Offset((size.width - w) / 2, (size.height - c.size.height) / 2);
  }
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
  const BalancedText(this.data,
      {super.key,
      required this.style,
      this.textAlign = TextAlign.center,
      this.maxWidth,
      this.shrinkWrap = false,
      this.wholeWords = false});

  final String data;
  final TextStyle style;
  final TextAlign textAlign;
  final double? maxWidth;

  /// As wide as the text when it fits on one line (a shrink-to-fit box, such as a centred grid item),
  /// else the whole width.
  final bool shrinkWrap;

  /// No word cut in two: where a word is wider than the box (a long word, a big font), the font gets
  /// smaller until it fits, down to 60 % of its size, as [FitText]'s does.
  final bool wholeWords;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        var most = math.min(box.maxWidth, maxWidth ?? double.infinity);
        final fitted = wholeWords && most.isFinite ? _fitWords(context, most) : style;
        if (shrinkWrap) most = math.min(most, textWidth(context, data, fitted));
        final shown = most.isFinite && !data.contains('\n') ? _balanced(context, most, fitted) : null;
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
          widthFactor: shrinkWrap ? 1 : null,
          child: SizedBox(
            width: most.isFinite ? most : null,
            child: Text(shown ?? data,
                semanticsLabel: shown == null ? null : data, style: fitted, textAlign: textAlign),
          ),
        );
      });

  /// [style], its font made smaller where a word of [data] is wider than [width], down to 60 %.
  TextStyle _fitWords(BuildContext context, double width) {
    final size = DefaultTextStyle.of(context).style.merge(style).fontSize ?? 14;
    final words = data.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    var fit = size;
    // Twice: Android 14 scales a smaller font up by more, so one step in proportion may fall short.
    for (var i = 0; i < 2; i++) {
      final look = style.copyWith(fontSize: fit);
      final widest = words.fold(0.0, (w, word) => math.max(w, textWidth(context, word, look)));
      if (widest <= width) break;
      fit = math.max(size * .6, fit * width / widest - .25);
    }
    return fit == size ? style : style.copyWith(fontSize: fit);
  }

  /// [data] in [style] with a line break where balancing breaks a line, or null where plain wrapping
  /// does the same.
  String? _balanced(BuildContext context, double width, TextStyle style) {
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

/// The width of [data] on one line in [style], over the text style around [context].
double textWidth(BuildContext context, String data, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: data, style: DefaultTextStyle.of(context).style.merge(style)),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final w = painter.width;
  painter.dispose();
  return w;
}

/// The web app's .linkCard: a card that opens another page, with its icon on a soft square, a title, a
/// line under it and an arrow at the end.
class LinkCard extends StatelessWidget {
  const LinkCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.big = false,
  });

  /// A [Glyph] source.
  final String icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  /// .linkCard.big: a bigger coral icon on a coral tint (the games corner).
  final bool big;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    const radius = BorderRadius.all(Radius.circular(22));
    return Pressable(
      onTap: onTap,
      scale: .985,
      radius: radius,
      child: DecoratedBox(
        decoration:
            BoxDecoration(color: c.card, border: Border.all(color: c.line), borderRadius: radius, boxShadow: cardShadow),
        child: Padding(
          // 14 px 16 px inside the 1 px border.
          padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 15),
          child: Row(spacing: 14, children: [
            Container(
              key: const Key('linkIcon'),
              width: big ? 54 : 40,
              height: big ? 54 : 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: big ? c.coral.withValues(alpha: .14) : c.soft,
                borderRadius: BorderRadius.all(Radius.circular(big ? 16 : 12)),
              ),
              child: Svg(icon, size: big ? 28 : 22, color: big ? c.coral : c.teal),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 2, children: [
                Text(title,
                    style: display(context, 17, tracking: 0, height: 1.3, rtlHeight: null, color: c.ink)),
                Text(subtitle, style: text(context, 14, height: 1.4, color: c.muted)),
              ]),
            ),
            Svg(Glyph.next, key: const Key('linkGo'), size: 20, color: c.muted, mirror: true),
          ]),
        ),
      ),
    );
  }
}

/// Choose a file (label.filel): a dashed outline round teal words, at least 48 high.
class FileButton extends StatelessWidget {
  const FileButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    const radius = BorderRadius.all(Radius.circular(14));
    return Pressable(
      onTap: onTap,
      radius: radius,
      child: CustomPaint(
        painter: DashedOutline(color: c.line),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 17),
            child: Center(
              widthFactor: 1,
              child: Text(label, style: text(context, 16, weight: FontWeight.w600, color: c.teal)),
            ),
          ),
        ),
      ),
    );
  }
}

/// A 1 px dashed line round a box with [radius] corners (border: 1px dashed), 3 px on and 3 off.
class DashedOutline extends CustomPainter {
  const DashedOutline({required this.color, this.radius = 14});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = Path()
      ..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(.5), Radius.circular(radius - .5)));
    final dashes = Path();
    for (final m in outline.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 6) {
        dashes.addPath(m.extractPath(d, d + 3), Offset.zero);
      }
    }
    canvas.drawPath(
        dashes,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
  }

  @override
  bool shouldRepaint(DashedOutline old) => old.color != color || old.radius != radius;
}

/// The web app's .link: a quiet underlined button, such as Cancel under a dialog's list.
class LinkButton extends StatelessWidget {
  const LinkButton({super.key, required this.label, this.onPressed, this.start = false});

  final String label;
  final VoidCallback? onPressed;

  /// For a card aligned to the start (put it in such a column): only as wide as its words, which line up
  /// with the text above it, rather than centred under a form.
  final bool start;

  @override
  Widget build(BuildContext context) {
    final muted = NafasColors.of(context).muted;
    final link = Pressable(
      onTap: onPressed,
      radius: const BorderRadius.all(Radius.circular(8)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: start ? const EdgeInsetsDirectional.only(end: 12) : const EdgeInsets.symmetric(horizontal: 12),
          child: Center(
            widthFactor: 1,
            child: Text(label,
                style: text(context, 16, weight: FontWeight.w500, color: muted).copyWith(
                    decoration: TextDecoration.underline, decorationColor: muted)),
          ),
        ),
      ),
    );
    return start ? link : Center(child: link);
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
/// While the input has [focus], it shows the focus ring. A [note] (p.note) goes between the label and
/// the input, a hint [after] it (span.note, keyed [afterKey]).
class NField extends StatelessWidget {
  const NField({
    super.key,
    required this.label,
    required this.child,
    this.error,
    this.focus,
    this.note,
    this.after,
    this.afterKey,
  });

  final String label;
  final Widget child;
  final String? error;
  final FocusNode? focus;
  final String? note, after;
  final Key? afterKey;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final f = focus;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
      MergeSemantics(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
          Text(label, style: text(context, 14, weight: FontWeight.w600, color: c.ink)),
          if (note case final note?) Text(note, style: text(context, 14, color: c.muted)),
          f == null ? child : FocusRing(focus: f, child: child),
          if (after case final after?) Text(after, key: afterKey, style: text(context, 14, color: c.muted)),
        ]),
      ),
      if (error != null)
        Semantics(liveRegion: true, child: Text(error!, style: text(context, 14, color: c.coral))),
    ]);
  }
}

/// A panel's title (h2): balanced lines, read as a heading.
class PanelHeading extends StatelessWidget {
  const PanelHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child: BalancedText(text,
            textAlign: TextAlign.start, style: display(context, 19, color: NafasColors.of(context).ink)),
      );
}

/// The web app's .seg as the account card has it: pill buttons sharing a rounded box's width, the chosen
/// one teal (aria-pressed). Each is keyed `<keyPrefix>-<id>`.
class Seg extends StatelessWidget {
  const Seg(
      {super.key,
      required this.keyPrefix,
      required this.items,
      required this.value,
      required this.onChanged,
      this.stretch = true});

  final String keyPrefix;

  /// Each button's id and words.
  final List<(String, String)> items;
  final String value;
  final ValueChanged<String> onChanged;

  /// The buttons share the whole width (.acc .seg); else each is as wide as its word, from the start, and
  /// what does not fit scrolls sideways (.seg: inline-flex, overflow-x: auto).
  final bool stretch;

  static const _round = BorderRadius.all(Radius.circular(999));

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final buttons = [
      for (final (id, label) in items)
        Pressable(
          key: Key('$keyPrefix-$id'),
          toggled: id == value,
          radius: _round,
          onTap: () => onChanged(id),
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: id == value ? c.teal : null, borderRadius: _round),
            // white-space: nowrap; a word wider than the button runs past its end, as in CSS.
            child: Text(label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.visible,
                style: text(context, 16, weight: FontWeight.w600, color: id == value ? c.onTeal : c.muted)),
          ),
        ),
    ];
    final box = BoxDecoration(color: c.card, border: Border.all(color: c.line), borderRadius: _round);
    if (stretch) {
      return Container(
        // padding: 4px, inside the 1 px border (a Container adds the border's width).
        padding: const EdgeInsets.all(4),
        decoration: box,
        child: Row(spacing: 4, children: [for (final b in buttons) Expanded(child: b)]),
      );
    }
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: DecoratedBox(
        decoration: box,
        child: Padding(
          padding: const EdgeInsets.all(1),
          // What scrolls is cut at the inside of the border (overflow clips to the padding box).
          child: ClipRRect(
            borderRadius: _round,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.all(4),
              child: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: buttons),
            ),
          ),
        ),
      ),
    );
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

/// [children] side by side in equal columns [gap] apart, each as tall as the tallest (a CSS grid row:
/// grid-template-columns: repeat(n, minmax(0, 1fr)), its items stretched). Each child is laid out
/// twice, so it may hold a LayoutBuilder (which IntrinsicHeight cannot measure).
class EvenRow extends MultiChildRenderObjectWidget {
  const EvenRow({super.key, this.gap = 0, required super.children});

  final double gap;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderEvenRow(gap, Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) => (renderObject as _RenderEvenRow)
    ..gap = gap
    ..direction = Directionality.of(context);
}

class _EvenRowData extends ContainerBoxParentData<RenderBox> {}

class _RenderEvenRow extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _EvenRowData>, RenderBoxContainerDefaultsMixin<RenderBox, _EvenRowData> {
  _RenderEvenRow(this._gap, this._direction);

  double _gap;
  set gap(double v) {
    if (v == _gap) return;
    _gap = v;
    markNeedsLayout();
  }

  TextDirection _direction;
  set direction(TextDirection v) {
    if (v == _direction) return;
    _direction = v;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _EvenRowData) child.parentData = _EvenRowData();
  }

  double _column(double width) => childCount == 0 ? 0 : math.max(0, (width - _gap * (childCount - 1)) / childCount);

  /// How much narrower than its column a child may be (see performLayout): far below a pixel.
  static const _hair = 1e-6;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final w = _column(constraints.maxWidth);
    var h = 0.0;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      h = math.max(h, c.getDryLayout(BoxConstraints.tightFor(width: w)).height);
    }
    return constraints.constrain(Size(constraints.maxWidth, h));
  }

  @override
  void performLayout() {
    final full = constraints.maxWidth;
    final w = _column(full);
    var h = 0.0;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      c.layout(BoxConstraints.tightFor(width: w), parentUsesSize: true);
      h = math.max(h, c.size.height);
    }
    h = constraints.constrainHeight(h);
    var i = 0;
    for (var c = firstChild; c != null; c = childAfter(c), i++) {
      // As wide as the column and as tall as the tallest, but a hair loose in width: laid out tight, a child
      // would be its own relayout boundary, and when it grew (a new language, a bigger font) it would
      // re-measure alone and be cut at the old height; loose, its growth reaches the row, which measures
      // again.
      c.layout(BoxConstraints(minWidth: math.max(0, w - _hair), maxWidth: w, minHeight: h, maxHeight: h),
          parentUsesSize: true);
      final x = i * (w + _gap);
      (c.parentData! as _EvenRowData).offset = Offset(_direction == TextDirection.rtl ? full - w - x : x, 0);
    }
    size = constraints.constrain(Size(full, h));
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// [children] one under another [gap] apart, as the rows of a CSS grid (display: grid; gap): when the box
/// is given more height than they take, as a card in an [EvenRow] beside a taller one, each row gets an
/// equal share of the rest (align-content: normal), its child at the row's top.
class GridRows extends MultiChildRenderObjectWidget {
  const GridRows({super.key, this.gap = 0, required super.children});

  final double gap;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderGridRows(gap);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderGridRows).gap = gap;
}

class _GridRowsData extends ContainerBoxParentData<RenderBox> {}

class _RenderGridRows extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _GridRowsData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _GridRowsData> {
  _RenderGridRows(this._gap);

  double _gap;
  set gap(double v) {
    if (v == _gap) return;
    _gap = v;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _GridRowsData) child.parentData = _GridRowsData();
  }

  double get _gaps => childCount == 0 ? 0 : _gap * (childCount - 1);

  @override
  double computeMinIntrinsicWidth(double height) {
    var w = 0.0;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      w = math.max(w, c.getMinIntrinsicWidth(double.infinity));
    }
    return w;
  }

  @override
  double computeMaxIntrinsicWidth(double height) {
    var w = 0.0;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      w = math.max(w, c.getMaxIntrinsicWidth(double.infinity));
    }
    return w;
  }

  @override
  double computeMinIntrinsicHeight(double width) {
    var h = _gaps;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      h += c.getMinIntrinsicHeight(width);
    }
    return h;
  }

  @override
  double computeMaxIntrinsicHeight(double width) => computeMinIntrinsicHeight(width);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    var h = _gaps;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      h += c.getDryLayout(BoxConstraints.tightFor(width: constraints.maxWidth)).height;
    }
    return constraints.constrain(Size(constraints.maxWidth, h));
  }

  @override
  void performLayout() {
    final w = constraints.maxWidth;
    var h = _gaps;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      c.layout(BoxConstraints.tightFor(width: w), parentUsesSize: true);
      h += c.size.height;
    }
    size = constraints.constrain(Size(w, h));
    final share = childCount == 0 ? 0.0 : math.max(0.0, size.height - h) / childCount;
    var y = 0.0;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      (c.parentData! as _GridRowsData).offset = Offset(0, y);
      y += c.size.height + share + _gap;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// Keeps [child] in view at the bottom of the scrolling page while its own place is further down, and
/// lets it scroll up with the rest once its place comes into view (CSS position: sticky; bottom: 0).
/// It must be the last thing painted over what scrolls under it (the last child of its column).
class StickyBottom extends SingleChildRenderObjectWidget {
  const StickyBottom({super.key, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => RenderStickyBottom(Scrollable.maybeOf(context)?.position);

  @override
  void updateRenderObject(BuildContext context, RenderStickyBottom renderObject) =>
      renderObject.position = Scrollable.maybeOf(context)?.position;
}

/// The render object of a [StickyBottom], moved up by as much as its place is below the scrolling box.
class RenderStickyBottom extends RenderProxyBox {
  RenderStickyBottom(this._position);

  ScrollPosition? _position;

  /// How far it is drawn above its place, as last painted.
  double _lift = 0;

  set position(ScrollPosition? p) {
    if (p == _position) return;
    if (attached) _position?.removeListener(markNeedsPaint);
    _position = p;
    if (attached) _position?.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _position?.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _position?.removeListener(markNeedsPaint);
    super.detach();
  }

  /// How far its bottom is below the bottom of the scrolling box it is in.
  double _below() {
    final viewport = RenderAbstractViewport.maybeOf(this);
    if (viewport is! RenderBox) return 0;
    final box = viewport as RenderBox;
    final top = getTransformTo(box).getTranslation().y;
    return math.max(0, top + size.height - box.size.height);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _lift = _below();
    super.paint(context, offset.translate(0, -_lift));
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => result.addWithPaintOffset(
        offset: Offset(0, -_lift),
        position: position,
        hitTest: (result, shifted) => super.hitTest(result, position: shifted),
      );

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.translateByDouble(0, -_lift, 0, 1);
    super.applyPaintTransform(child, transform);
  }
}

/// The × of the full-screen layers (.close): a 44 px ring with the close glyph. [label] is what screen
/// readers say.
class CloseRing extends StatelessWidget {
  const CloseRing({
    super.key,
    required this.label,
    required this.onTap,
    this.line = const Color(0xFF2C4590),
    this.color = const Color(0xFFEEF3FF),
  });

  final String label;
  final VoidCallback onTap;

  /// The ring's colour.
  final Color line;

  /// The ×'s colour.
  final Color color;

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
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: line)),
            child: Svg(Glyph.close, size: 18, color: color),
          ),
        ),
      );
}

/// [children] one under the other, [gap] apart, the whole at least [minHeight] high (a CSS flex column
/// with min-height): the room to spare goes before the last child (its margin-top: auto), or around it
/// when [centerLast] (margin: auto 0). Each child is laid out once, as wide as the column, so it may hold
/// a LayoutBuilder (which IntrinsicHeight cannot measure).
class FillColumn extends MultiChildRenderObjectWidget {
  const FillColumn({
    super.key,
    required this.minHeight,
    this.gap = 0,
    this.centerLast = false,
    this.growLast = false,
    required super.children,
  });

  final double minHeight;
  final double gap;
  final bool centerLast;

  /// The last child takes the room left as its least height (flex: 1), instead of moving down into it.
  final bool growLast;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderFillColumn(minHeight, gap, centerLast, growLast);

  @override
  void updateRenderObject(BuildContext context, RenderFillColumn renderObject) => renderObject
    ..minHeight = minHeight
    ..gap = gap
    ..centerLast = centerLast
    ..growLast = growLast;
}

class _FillColumnData extends ContainerBoxParentData<RenderBox> {}

/// The render object of a [FillColumn].
class RenderFillColumn extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _FillColumnData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _FillColumnData> {
  RenderFillColumn(this._minHeight, this._gap, this._centerLast, [this._growLast = false]);

  double _minHeight;
  set minHeight(double v) {
    if (v == _minHeight) return;
    _minHeight = v;
    markNeedsLayout();
  }

  double _gap;
  set gap(double v) {
    if (v == _gap) return;
    _gap = v;
    markNeedsLayout();
  }

  bool _centerLast;
  set centerLast(bool v) {
    if (v == _centerLast) return;
    _centerLast = v;
    markNeedsLayout();
  }

  bool _growLast;
  set growLast(bool v) {
    if (v == _growLast) return;
    _growLast = v;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FillColumnData) child.parentData = _FillColumnData();
  }

  double get _gaps => childCount < 2 ? 0 : _gap * (childCount - 1);

  @override
  double computeMinIntrinsicHeight(double width) =>
      math.max(_minHeight, getChildrenAsList().fold(_gaps, (h, c) => h + c.getMinIntrinsicHeight(width)));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      math.max(_minHeight, getChildrenAsList().fold(_gaps, (h, c) => h + c.getMaxIntrinsicHeight(width)));

  @override
  double computeMinIntrinsicWidth(double height) =>
      getChildrenAsList().fold(0, (w, c) => math.max(w, c.getMinIntrinsicWidth(double.infinity)));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      getChildrenAsList().fold(0, (w, c) => math.max(w, c.getMaxIntrinsicWidth(double.infinity)));

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final each = BoxConstraints.tightFor(width: width);
    final last = lastChild;
    var used = _gaps;
    for (final c in getChildrenAsList()) {
      if (_growLast && identical(c, last)) continue;
      c.layout(each, parentUsesSize: true);
      used += c.size.height;
    }
    if (_growLast && last != null) {
      last.layout(BoxConstraints(minWidth: width, maxWidth: width, minHeight: math.max(0.0, _minHeight - used)),
          parentUsesSize: true);
      used += last.size.height;
    }
    final height = constraints.constrainHeight(math.max(_minHeight, used));
    final spare = _growLast ? 0.0 : math.max(0.0, height - used);
    var y = 0.0;
    for (final c in getChildrenAsList()) {
      if (identical(c, last)) y += _centerLast ? spare / 2 : spare;
      (c.parentData! as _FillColumnData).offset = Offset(0, y);
      y += c.size.height + _gap;
    }
    size = Size(width, height);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);
}
