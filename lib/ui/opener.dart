/// Opens what a tap from outside asks for: the craving screen from the widget's button or the shortcut, the
/// promise on Today, or the page of a notification. Only with a profile: before it, the intro stays.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/phone.dart';
import 'scope.dart';
import 'sos.dart';

class Opener extends StatefulWidget {
  const Opener({super.key, required this.child});

  final Widget child;

  @override
  State<Opener> createState() => _OpenerState();
}

class _OpenerState extends State<Opener> {
  StreamSubscription<String>? _taps;

  @override
  void initState() {
    super.initState();
    final phone = PhoneScope.maybeOf(context);
    if (phone == null) return;
    _taps = phone.opens.listen(_open);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final to = await phone.launch();
      if (to != null) _open(to);
    });
  }

  @override
  void dispose() {
    unawaited(_taps?.cancel());
    super.dispose();
  }

  void _open(String to) {
    if (!mounted) return;
    final s = NafasScope.read(context);
    if (s.store.profile == null) return;
    switch (to) {
      case 'sos':
        unawaited(openSos(context));
      case 'pledge':
        _closeLayers();
        s.nav.go('home');
        s.nav.reveal.value = 'pledge';
      case 'home' || 'health' || 'money':
        _closeLayers();
        s.nav.go(to);
    }
  }

  /// What is open over the pages (a layer, a window) closes first, as Back would close it.
  void _closeLayers() => Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst);

  @override
  Widget build(BuildContext context) => widget.child;
}
