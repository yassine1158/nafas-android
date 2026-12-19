/// Pages whose numbers move on with the clock (js/app/boot.js: a tick every second).
library;

import 'dart:async';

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
