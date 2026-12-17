import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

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

/// The web app's button kinds: .btn, .btn.ghost and .btn.danger.
enum ButtonKind { primary, ghost, danger }

/// The web app's .btn: at least 48 high, round corners, 600 weight. Put it in an Expanded for
/// .btn.wide.
class NButton extends StatelessWidget {
  const NButton({super.key, required this.label, this.onPressed, this.kind = ButtonKind.primary, this.icon});

  final String label;

  /// Null makes it disabled.
  final VoidCallback? onPressed;
  final ButtonKind kind;

  /// Shown before the label, 8 apart.
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final (Color? bg, Color fg, Color border) = switch (kind) {
      ButtonKind.primary => (c.teal, c.onTeal, c.teal),
      ButtonKind.ghost => (null, c.teal, c.line),
      ButtonKind.danger => (null, c.coral, c.coral.withValues(alpha: .45)),
    };
    const radius = BorderRadius.all(Radius.circular(14));
    return Pressable(
      onTap: onPressed,
      radius: radius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: bg,
          border: Border.all(color: border),
          borderRadius: radius,
          boxShadow: kind == ButtonKind.primary ? [cssShadow(0, 10, 22, -12, c.teal.withValues(alpha: .8))] : null,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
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
                      textAlign: TextAlign.center, style: text(context, 16, weight: FontWeight.w600, color: fg)),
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
