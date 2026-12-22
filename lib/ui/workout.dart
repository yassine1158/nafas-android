/// The workout player (#work, js/features/move.js openWork … closeWork): 3 s to get ready, then each move
/// of the routine with its seconds, the drawn figure doing it and the next move named. Skip goes on at
/// once and Pause holds the clock. At the end the workout is saved and counted. Back or the × closes it
/// at any time; before the end nothing is saved.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/core.dart';
import '../core/rig.dart';
import 'icons.dart';
import 'live.dart';
import 'rig_painter.dart';
import 'router.dart';
import 'scope.dart';
import 'theme.dart';
import 'widgets.dart';

/// The seconds to get ready before the first move (READY).
const _ready = 3.0;

// The layer's colours (css/move.css with css/theme.css).
const _bg = Color(0xFF0B1D55);
const _white = Color(0xFFFFFFFF);
const _soft = Color(0xFFC3D1F5);
const _words = Color(0xFFD3DEFA);
const _faint = Color(0xFF9FB3E4);
const _mint = Color(0xFF9FE4FF);

/// What to do in each four seconds of box breathing (renderWorkTime).
const _boxPhases = ['sos.in', 'sos.hold', 'sos.out', 'sos.hold'];

/// The layer is dark whatever the app's theme (.ovl color-scheme: dark): its buttons take the dark
/// theme's colours.
final _layerTheme = nafasTheme(Brightness.dark);

/// [sec] seconds as whole minutes, at least one (move.js fmtMin).
String fmtMinutes(BuildContext context, int sec) =>
    context.t('dur.m', {'n': context.fmtInt(math.max(1, (sec / 60).round()))});

/// Opens [routine] (one of core.dart's routines) over everything (openWork).
Future<void> openWorkout(BuildContext context, String routine) =>
    openLayer<void>(context, WorkoutScreen(routine: routine));

class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({super.key, required this.routine});

  final String routine;

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> with SingleTickerProviderStateMixin {
  late final List<(String, int)> _steps = routines[widget.routine]!;
  late final FrontTicker _ticker;

  /// The move on screen; -1 while getting ready.
  int _i = -1;

  /// Seconds left of the step, and its length.
  double _left = _ready, _len = _ready;

  /// How far into the move the figure is, in seconds.
  double _at = 0;
  bool _paused = false;

  /// Asks for less motion: the figure stands still.
  bool _still = false;

  /// The workouts done, this one with them, once it is over.
  int? _done;

  /// How much of the step is behind (the bar), on every frame.
  final _bar = ValueNotifier<double>(0);

  /// The figure's shapes, and the pose they were drawn for (drawMan's key).
  final _man = ValueNotifier<List<RigShape>>(const []);
  String _drawn = '';

  /// The seconds and the breathing phase on screen: the page is built again when they change.
  (int, String?)? _shown;

  @override
  void initState() {
    super.initState();
    _ticker = FrontTicker(this, _frame)..start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    _draw();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _bar.dispose();
    _man.dispose();
    super.dispose();
  }

  String get _move => _steps[_i.clamp(0, _steps.length - 1)].$1;

  /// The whole seconds left (renderWorkTime: ceil, never below 0).
  int get _sec => math.max(0, _left.ceil());

  /// In box breathing, what to do now.
  String? get _phase => _i >= 0 && _move == 'box' ? _boxPhases[((_at % 16) / 4).floor()] : null;

  /// One frame of the clock (workTick and workFrame): the time goes by unless paused; at the end of a
  /// step the next one starts (what went past the end is dropped).
  void _frame(double dt) {
    if (_done != null || _paused) return;
    _left -= dt;
    if (_i >= 0) _at += dt;
    if (_left <= 0) return _next();
    _show();
  }

  /// The next move, or the end (workNext).
  void _next() {
    if (_done != null) return;
    _i += 1;
    if (_i >= _steps.length) return _finish();
    _left = _len = _steps[_i].$2.toDouble();
    _at = 0;
    HapticFeedback.mediumImpact();
    setState(() {});
    _show();
  }

  /// Saves the workout and shows how many are done (workDone).
  void _finish() {
    _ticker.stop();
    final store = NafasScope.read(context).store;
    store.record('move', kind: widget.routine);
    HapticFeedback.heavyImpact();
    setState(() => _done = store.events.where((e) => e.type == 'move').length);
  }

  void _pause() {
    setState(() => _paused = !_paused);
    _paused ? _ticker.stop() : _ticker.start();
  }

  /// The bar and the figure on every frame; the rest when the seconds or the phase change.
  void _show() {
    _bar.value = 1 - math.max(0, _left) / _len;
    _draw();
    final shown = (_sec, _phase);
    if (shown != _shown) setState(() => _shown = shown);
  }

  /// The figure, about 30 poses a second; still while getting ready or for less motion (drawMan).
  void _draw() {
    if (_done != null) return;
    final still = _i < 0 || _still;
    final key = still ? '$_move:still' : '$_move:${(_at * 30).round()}';
    if (key == _drawn) return;
    _drawn = key;
    _man.value = rigShapes(_move, still ? null : _at);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final width = media.size.width;
    final g = math.max(16.0, width * .05);
    double side(double inset) => math.max(g, inset);
    final inner = math.min(width, 560.0) - side(media.padding.left) - side(media.padding.right);
    final title = context.t('r.${widget.routine}');
    final done = _done;

    // .sosTop: the routine and its minutes, the × at the end.
    final head = Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
          Semantics(
            header: true,
            child: BalancedText(title,
                key: const Key('wkT'),
                textAlign: TextAlign.start,
                style: display(context, (width * .08).clamp(32, 44), weight: FontWeight.w700, color: _white)),
          ),
          Text(fmtMinutes(context, routineSec(widget.routine)),
              key: const Key('wkSub'), style: text(context, 16, color: _soft)),
        ]),
      ),
      CloseRing(key: const Key('wkClose'), label: context.t('sos.close'), onTap: () => Navigator.maybePop(context)),
    ]);

    // .ovIn: under the status bar; at the bottom, the actions' own padding clears the navigation bar
    // (.wkAct's negative margin), while the done panel keeps clear of it.
    final top = 16 + media.padding.top;
    final bottom = done == null ? 20.0 : 20 + media.padding.bottom;
    return Theme(
      data: _layerTheme,
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: title,
        child: Material(
          color: _bg,
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(side(media.padding.left), top, side(media.padding.right), bottom),
                    child: FillColumn(
                      minHeight: box.maxHeight - top - bottom,
                      gap: 14,
                      centerLast: done != null,
                      children: [
                        head,
                        if (done == null) ...[
                          _dots(),
                          _stage(context, inner, media.size.height),
                          _actions(context, media),
                        ] else
                          // .wkDone: in the middle of what is left (margin: auto 0).
                          Center(child: _donePanel(context, width, inner, done)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// .wkDots: a dash for each move, mint once done, white for the one on screen.
  Widget _dots() => ExcludeSemantics(
        child: Wrap(alignment: WrapAlignment.center, spacing: 5, runSpacing: 5, children: [
          for (var k = 0; k < _steps.length; k++)
            Container(
              width: 22,
              height: 5,
              decoration: BoxDecoration(
                color: k < _i ? _mint : (k == _i ? _white : const Color.fromRGBO(255, 255, 255, .16)),
                borderRadius: const BorderRadius.all(Radius.circular(5)),
              ),
            ),
        ]),
      );

  /// .wkStage: the figure with the bar, the move and its seconds, the breathing phase, how to do it and
  /// what comes next.
  Widget _stage(BuildContext context, double inner, double screenHeight) {
    final width = MediaQuery.sizeOf(context).width;
    final ready = _i < 0;
    final name = context.t('ex.$_move');
    final sec = _sec;
    final phase = _phase;
    final next = !ready && _i + 1 < _steps.length
        ? context.t('w.next', {'name': context.t('ex.${_steps[_i + 1].$1}')})
        : '';
    // --fw: min(100%, min(46vh, 460px) * .8)
    final fw = math.min(inner, math.min(screenHeight * .46, 460) * .8);
    return Column(spacing: 6, children: [
      _Figure(width: fw, man: _man, bar: _bar),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: SizedBox(
          width: fw,
          child: Row(spacing: 12, children: [
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: BalancedText(ready ? context.t('w.ready') : name,
                    key: const Key('wkName'),
                    textAlign: TextAlign.start,
                    style: display(context, (width * .058).clamp(21, 27), color: _white, height: 1.25)),
              ),
            ),
            ExcludeSemantics(
              child: Text(ready ? '$sec' : '${sec ~/ 60}:${(sec % 60).toString().padLeft(2, '0')}',
                  key: const Key('wkSec'),
                  textDirection: TextDirection.ltr,
                  style: display(context, (width * .1).clamp(34, 46),
                          weight: FontWeight.w700, color: _white, tracking: 0, height: 1, rtlHeight: 1)
                      .copyWith(fontFeatures: tabular)),
            ),
          ]),
        ),
      ),
      if (phase != null)
        // min-height: 1.4em, the words at its top.
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 18 * 1.4),
          child: Text(context.t(phase),
              key: const Key('wkPh'),
              textAlign: TextAlign.center,
              style: display(context, 18,
                  color: _mint, tracking: 0, height: displayNormal(18), rtlHeight: displayNormalArabic(18))),
        ),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 26 * 16),
        child: Text(ready ? context.t('w.next', {'name': name}) : context.t('ex.$_move.t'),
            key: const Key('wkTx'), textAlign: TextAlign.center, style: text(context, 16, color: _words)),
      ),
      if (next.isEmpty)
        const SizedBox(key: Key('wkNext'))
      else
        Text(next, key: const Key('wkNext'), textAlign: TextAlign.center, style: text(context, 15, color: _faint)),
    ]);
  }

  /// .wkAct: Pause or Resume, and Skip; held at the bottom of the screen.
  Widget _actions(BuildContext context, MediaQueryData media) => StickyBottom(
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x000B1D55), _bg],
              stops: [0, .3],
            ),
          ),
          child: Padding(
            padding: EdgeInsets.only(top: 10, bottom: 4 + media.padding.bottom),
            child: Row(spacing: 10, children: [
              Expanded(
                child: NButton(
                  key: const Key('wkPause'),
                  label: context.t(_paused ? 'w.resume' : 'w.pause'),
                  kind: ButtonKind.layer,
                  big: true,
                  minHeight: 54,
                  onPressed: _pause,
                ),
              ),
              Expanded(
                child: NButton(
                  key: const Key('wkSkip'),
                  label: context.t('w.skip'),
                  kind: ButtonKind.mint,
                  big: true,
                  minHeight: 54,
                  autofocus: true,
                  onPressed: _next,
                ),
              ),
            ]),
          ),
        ),
      );

  /// .wkDone: the tick, well done, the count of workouts and the button that closes.
  Widget _donePanel(BuildContext context, double width, double inner, int count) =>
      Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
        ExcludeSemantics(
          child: Container(
            width: 84,
            height: 84,
            alignment: Alignment.center,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: Color.fromRGBO(159, 228, 255, .14)),
            child: const Svg(Glyph.win, size: 44, color: _mint),
          ),
        ),
        Semantics(
          header: true,
          liveRegion: true,
          child: BalancedText(context.t('w.done'),
              style: display(context, (width * .07).clamp(26, 34), color: _white)),
        ),
        Text(context.t('w.doneSub'), textAlign: TextAlign.center, style: text(context, 16, color: _soft)),
        Text(context.t('move.count', {'n': context.fmtInt(count)}),
            key: const Key('wkCount'),
            textAlign: TextAlign.center,
            style: display(context, 15,
                color: _soft, tracking: 0, height: displayNormal(15), rtlHeight: displayNormalArabic(15))),
        ConstrainedBox(
          constraints: BoxConstraints(minWidth: inner * .6),
          child: NButton(
            key: const Key('wkFinish'),
            label: context.t('party.go'),
            kind: ButtonKind.mint,
            big: true,
            minHeight: 54,
            autofocus: true,
            onPressed: () => Navigator.maybePop(context),
          ),
        ),
      ]);
}

/// .wkFig: the figure on its blue card, the floor line at the bottom and the bar of the step.
class _Figure extends StatelessWidget {
  const _Figure({required this.width, required this.man, required this.bar});

  final double width;
  final ValueListenable<List<RigShape>> man;
  final ValueListenable<double> bar;

  @override
  Widget build(BuildContext context) {
    final h = width * 5 / 4;
    const radius = BorderRadius.all(Radius.circular(28));
    return SizedBox(
      width: width,
      height: h,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          // radial-gradient(90% 70% at 50% 30%, #2a5fe6 0, #173fa8 60%, #102f86 100%)
          gradient: const RadialGradient(
            center: Alignment(0, -.4),
            radius: .5,
            colors: [Color(0xFF2A5FE6), Color(0xFF173FA8), Color(0xFF102F86)],
            stops: [0, .6, 1],
            transform: CssEllipse(Alignment(0, -.4), .9, .7),
          ),
          // The inset 1 px ring (a border draws inside the box, under what is in it).
          border: Border.all(color: const Color.fromRGBO(159, 228, 255, .16)),
          boxShadow: [cssShadow(0, 18, 40, -20, const Color.fromRGBO(0, 0, 0, .6))],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Stack(children: [
            // .man: from 1 % down, 91 % high, the figure fitted in the middle.
            Positioned(
              left: 0,
              right: 0,
              top: h * .01,
              height: h * .91,
              child: ExcludeSemantics(
                child: ValueListenableBuilder(
                  valueListenable: man,
                  builder: (context, shapes, _) => CustomPaint(key: const Key('man'), painter: RigPainter(shapes)),
                ),
              ),
            ),
            // ::after: the floor, a little darker under a faint line.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: h * .09,
              child: const DecoratedBox(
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
            // .wkBar: how much of the step is behind, filling from the start side.
            Positioned(
              left: 16,
              right: 16,
              bottom: 14,
              height: 6,
              child: ClipRRect(
                borderRadius: const BorderRadius.all(Radius.circular(6)),
                child: ColoredBox(
                  color: const Color.fromRGBO(255, 255, 255, .14),
                  child: ValueListenableBuilder(
                    valueListenable: bar,
                    builder: (context, done, _) => FractionallySizedBox(
                      key: const Key('wkArc'),
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: done.clamp(0, 1),
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          color: _mint,
                          borderRadius: BorderRadius.all(Radius.circular(6)),
                        ),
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
  }
}
