/// Pages whose numbers move on with the clock (js/app/boot.js: a tick every second).
library;

import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Builds [builder] again every [period] while its page is on screen and the app is in front, and at
/// once when either comes back (the web app rendered again when the page showed again).
class Live extends StatefulWidget {
  const Live({super.key, this.period = const Duration(seconds: 1), required this.builder});

  final Duration period;
  final WidgetBuilder builder;

  @override
  State<Live> createState() => _LiveState();
}

class _LiveState extends State<Live> with WidgetsBindingObserver {
  Timer? _timer;
  bool _front = true;
  bool _shown = true;

  @override
  void initState() {
    super.initState();
    final s = WidgetsBinding.instance.lifecycleState;
    _front = s == null || s == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A page under another one (or under a full-screen layer) has its tickers off.
    _shown = TickerMode.valuesOf(context).enabled;
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final front = state == AppLifecycleState.resumed;
    if (front == _front) return;
    setState(() => _front = front);
    _sync();
  }

  @override
  void didUpdateWidget(Live old) {
    super.didUpdateWidget(old);
    if (old.period == widget.period) return;
    _timer?.cancel();
    _timer = null;
    _sync();
  }

  void _sync() {
    final on = _front && _shown;
    if (on && _timer == null) {
      _timer = Timer.periodic(widget.period, (_) => setState(() {}));
    } else if (!on) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

/// Calls [onTick] on every frame with the seconds since the frame before, counting only the time the app
/// is in front (the web app's workout and games skipped the time the page was hidden): 0 for every frame
/// while the app is hidden or paused, and for the first frame after it comes back or after [start].
/// Inactive (the notification shade pulled over it, split screen) counts as in front.
class FrontTicker with WidgetsBindingObserver {
  FrontTicker(TickerProvider vsync, this.onTick) {
    _ticker = vsync.createTicker(_frame);
    _away = _isAway(WidgetsBinding.instance.lifecycleState);
    WidgetsBinding.instance.addObserver(this);
  }

  final void Function(double dt) onTick;
  late final Ticker _ticker;
  late bool _away;

  /// The time of the frame before, from the ticker's start; null before the first frame (or after one
  /// that did not count).
  Duration? _last;

  static bool _isAway(AppLifecycleState? s) =>
      s == AppLifecycleState.hidden || s == AppLifecycleState.paused || s == AppLifecycleState.detached;

  bool get isActive => _ticker.isActive;

  void start() {
    if (_ticker.isActive) return;
    _last = null;
    _ticker.start();
  }

  void stop() {
    _ticker.stop();
    _last = null;
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final away = _isAway(state);
    if (away == _away) return;
    _away = away;
    _last = null;
  }

  void _frame(Duration elapsed) {
    final last = _last;
    _last = _away ? null : elapsed;
    onTick(_away || last == null ? 0 : (elapsed - last).inMicroseconds / 1e6);
  }
}
