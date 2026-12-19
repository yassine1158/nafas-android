/// The first screens, before there is a profile: the intro, then onboarding. What was set on one is
/// still there when you come back to it.
library;

import 'package:material_ui/material_ui.dart';

import '../core/core.dart';
import 'intro.dart';
import 'onboarding.dart';
import 'scope.dart';

class Welcome extends StatefulWidget {
  const Welcome({super.key});

  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> {
  bool _onboarding = false;

  /// The slide the intro opens on: the last one when coming back from onboarding.
  int _slide = 0;

  /// The calculator's cigarettes a day, and whether it was changed (then it fills step 2).
  int _calcN = 15;
  bool _calcSet = false;

  ObDraft? _draft;

  ObDraft get _d => _draft ??= ObDraft(currency: guessCurrency(NafasScope.read(context).store.deviceLangs));

  @override
  void dispose() {
    _draft?.dispose();
    super.dispose();
  }

  void _startOnboarding() {
    if (_calcSet && _d.perDay.text.isEmpty) _d.perDay.text = '$_calcN';
    setState(() => _onboarding = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_onboarding) {
      return Onboarding(
        draft: _d,
        onBack: () => setState(() {
          _onboarding = false;
          _slide = Intro.last;
        }),
      );
    }
    return Intro(
      slide: _slide,
      calcN: _calcN,
      onCalcStep: (d) {
        final v = (_calcN + d).clamp(1, 80);
        if (v != _calcN) {
          setState(() {
            _calcN = v;
            _calcSet = true;
          });
        }
      },
      onDone: _startOnboarding,
    );
  }
}
