/// The app around its pages: the bottom bar with the five tabs, the pages you went through (each
/// kept as you left it) and the phone's Back button (js/app/nav.js).
library;

import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../community/community.dart';
import 'community/com_bar.dart';
import 'icons.dart';
import 'router.dart';
import 'scope.dart';
import 'sub_page.dart';
import 'theme.dart';
import 'widgets.dart';

class Shell extends StatelessWidget {
  const Shell({super.key, this.pageBuilder = buildPage});

  /// Builds the page with a given name (tests give their own).
  final Widget Function(String id) pageBuilder;

  @override
  Widget build(BuildContext context) {
    final nav = NafasScope.read(context).nav;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final fade = MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 160);
    return ListenableBuilder(
      listenable: nav,
      builder: (context, _) => PopScope(
        // On Today Back leaves the app; anywhere else it goes back. What is open on top (a layer,
        // a window) is a route above this one and closes first.
        canPop: nav.atToday,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          // An open post menu closes first (nav.js closeLayer).
          final com = NafasScope.read(context).community;
          if (com.menu != null) {
            com.menu = null;
          } else {
            nav.back();
          }
        },
        child: AnnotatedRegion(
          value: pageBars(dark),
          child: Scaffold(
            extendBody: true,
            body: Navigator(
              pages: [
                for (final k in nav.stack) _FadePage(key: ValueKey(k), duration: fade, child: pageBuilder(k)),
              ],
              // A page closed by the navigator itself rather than by the list: go back past it.
              onDidRemovePage: (page) {
                if (page.key == ValueKey(nav.current)) nav.back();
              },
            ),
            // The bottom bar steps aside while the keyboard is open.
            bottomNavigationBar: keyboard ? null : _TabBar(selected: pages[nav.current]!.tab),
          ),
        ),
      ),
    );
  }
}

/// A page in the list; it fades in when it opens (css/motion.css: pageIn .16s ease-out).
class _FadePage extends Page<void> {
  const _FadePage({required super.key, required this.duration, required this.child});

  final Duration duration;
  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => _FadeRoute(this);
}

class _FadeRoute extends PageRoute<void> {
  _FadeRoute(_FadePage page) : super(settings: page);

  _FadePage get _page => settings as _FadePage;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => _page.duration;

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) =>
      _page.child;

  @override
  Widget buildTransitions(
          BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) =>
      FadeTransition(opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut), child: child);
}

/// The five tabs at the bottom: frosted card colour over the page, a line and a soft shadow above.
class _TabBar extends StatelessWidget {
  const _TabBar({required this.selected});

  final String selected;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    // The system's navigation bar is under this bar: its icons follow the bar, not the page under it.
    return AnnotatedRegion(
      value: pageBars(Theme.of(context).brightness == Brightness.dark),
      child: DecoratedBox(
        decoration: BoxDecoration(boxShadow: [cssShadow(0, -10, 30, -18, const Color(0x59102A78))]),
        child: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: c.card.withValues(alpha: .9),
                border: Border(top: BorderSide(color: c.line)),
              ),
              child: Padding(
                padding: EdgeInsets.only(top: 1, bottom: MediaQuery.paddingOf(context).bottom),
                // As high as its tallest tab (a name on two lines), every tab as high (a CSS grid row).
                child: IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (final id in tabs) Expanded(child: _Tab(id: id, on: id == selected)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One tab: its icon in a pill and its name. Tapping the tab you are on brings its page to the top.
class _Tab extends StatefulWidget {
  const _Tab({required this.id, required this.on});

  final String id;
  final bool on;

  @override
  State<_Tab> createState() => _TabState();
}

class _TabState extends State<_Tab> {
  bool _down = false;
  bool _ring = false;

  void _press(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  void _open() {
    final nav = NafasScope.read(context).nav;
    if (nav.current == widget.id) {
      nav.toTop(animate: !MediaQuery.disableAnimationsOf(context));
    } else {
      nav.go(widget.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final narrow = MediaQuery.sizeOf(context).width <= 400;
    final colour = widget.on ? c.teal : c.muted;
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      key: Key('tab-${widget.id}'),
      container: true,
      button: true,
      selected: widget.on,
      child: FocusableActionDetector(
        onShowFocusHighlight: (v) => setState(() => _ring = v),
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => _open())},
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _press(true),
          onTapUp: (_) => _press(false),
          onTapCancel: () => _press(false),
          onTap: _open,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              border: _ring ? Border.all(color: c.teal2, width: 3) : null,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 62),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  AnimatedScale(
                    scale: _down ? .88 : 1,
                    duration: still ? Duration.zero : const Duration(milliseconds: 160),
                    curve: Curves.ease,
                    child: Container(
                      width: narrow ? 46 : 56,
                      height: 30,
                      decoration: BoxDecoration(
                        color: widget.on ? c.soft : null,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
                        Center(child: Svg(Glyph.tabs[widget.id]!, size: 22, color: colour)),
                        // Something new in the community: a heart, a follow, a reply or a message (#navDot).
                        if (widget.id == 'community' && _news(context.com))
                          PositionedDirectional(top: 0, end: 8, child: RedDot(key: const Key('navDot'), edge: c.bg)),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 3),
                  _TabLabel(
                    context.t('nav.${widget.id}'),
                    style: text(context, narrow ? 12 : 13, weight: FontWeight.w600, color: colour, height: 1.15),
                    // The tab's share of the bar, less its 2 px sides. (Measured from the screen:
                    // a LayoutBuilder cannot sit in the bar's IntrinsicHeight.)
                    room: MediaQuery.sizeOf(context).width / tabs.length - 4,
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

bool _news(Community com) => com.actUnseen() > 0 || com.dmUnread() > 0;

/// A tab's name, centred, on two lines if it must, but never cut inside a word: a word too wide for
/// the tab gets smaller until it fits (the web app let it run over the tab's edges).
class _TabLabel extends StatelessWidget {
  const _TabLabel(this.label, {required this.style, required this.room});

  final String label;
  final TextStyle style;
  final double room;

  @override
  Widget build(BuildContext context) {
    final size = style.fontSize!;
    var widest = 0.0;
    for (final word in label.split(RegExp(r'\s+'))) {
      final p = TextPainter(
        text: TextSpan(text: word, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      widest = math.max(widest, p.width);
      p.dispose();
    }
    // As the web app's fitText: in proportion, a quarter pixel under, never below 60%.
    final fit = widest <= room ? size : math.max(size * .6, size * room / widest - .25);
    return Text(label, textAlign: TextAlign.center, style: style.copyWith(fontSize: fit));
  }
}
