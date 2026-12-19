// The first screens (js/features/onboarding.js, js/features/currency.js): the intro's six slides and
// life calculator, then the four onboarding steps that make the profile. Back goes one step back.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/core/core.dart';
import 'package:nafas/core/model.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/data/app_store.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/onboarding.dart' show validQuit;
import 'package:nafas/ui/pickers.dart' show NDialog, upper;
import 'package:nafas/ui/scope.dart';
import 'package:nafas/ui/shell.dart';

import '../test_screens/fonts.dart';
import '../test_screens/temp_dir.dart';

late I18n i18n;
late Formats formats;
const now = 1780000000000; // 2026-05-28 22:26:40 in Paris (tools/test.sh runs the tests there)

String en(String key, [Map<String, Object?>? vars]) => i18n.t('en', key, vars);

/// A text as it reads: a balanced text breaks its lines with line breaks, and keeps the words as its
/// semantics label.
Finder shows(String s) =>
    find.byWidgetPredicate((w) => w is Text && (w.data == s || w.semanticsLabel == s), description: 'text "$s"');

void main() {
  late Directory dir;
  setUpAll(() async {
    WidgetController.hitTestWarningShouldBeFatal = true; // a tap that misses its target fails the test
    await loadAppFonts();
    i18n = await I18n.load();
    formats = await Formats.load();
  });
  setUp(() => dir = Directory.systemTemp.createTempSync('nafas_welcome'));
  tearDown(() => deleteTestDir(dir));

  /// The app with nothing saved, on a 390 x 844 phone whose languages are [locales].
  Future<(AppStore, LocalStore)> start(WidgetTester t,
      {List<Locale> locales = const [Locale('en', 'GB')], bool still = false}) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    t.platformDispatcher.localesTestValue = locales;
    if (still) {
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    }
    addTearDown(() {
      t.view.reset();
      t.platformDispatcher.clearLocalesTestValue();
      t.platformDispatcher.clearAccessibilityFeaturesTestValue();
    });
    final (store, photos) = (await t.runAsync(() async {
      final s = await LocalStore.open(dir);
      return (s, await PhotoStore.open(dir, s));
    }))!;
    await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, clock: () => now));
    await t.pump();
    return (NafasScope.of(t.element(find.byKey(const Key('intro')))).store, store);
  }

  /// Lets slides and steps finish moving (the intro's pictures never stop, so no pumpAndSettle).
  Future<void> settle(WidgetTester t) async {
    await t.pump();
    await t.pump(const Duration(seconds: 1));
  }

  Future<void> tapKey(WidgetTester t, String key) async {
    await t.ensureVisible(find.byKey(Key(key)));
    await t.pump();
    await t.tap(find.byKey(Key(key)));
    await settle(t);
  }

  /// The words of the celebration's part [k].
  String partyText(WidgetTester t, String k) => t
      .renderObject<RenderParagraph>(
          find.descendant(of: find.byKey(Key(k)), matching: find.byType(RichText)).first)
      .text
      .toPlainText();

  Future<void> back(WidgetTester t) async {
    await t.binding.handlePopRoute();
    await settle(t);
  }

  Future<void> type(WidgetTester t, String key, String text) async {
    await t.ensureVisible(find.byKey(Key(key)));
    await t.enterText(find.byKey(Key(key)), text);
    await t.pump();
  }

  String shown(WidgetTester t, String key) => t.widget<Text>(find.byKey(Key(key))).data!;
  String field(WidgetTester t, String key) => t.widget<TextField>(find.byKey(Key(key))).controller!.text;
  bool focused(WidgetTester t, String key) => t.widget<TextField>(find.byKey(Key(key))).focusNode!.hasFocus;
  bool toggled(WidgetTester t, String key) =>
      t.getSemantics(find.byKey(Key(key))).getSemanticsData().flagsCollection.isToggled == Tristate.isTrue;

  /// Records the calls the app makes to the platform (leaving the app, vibrations, system bars).
  List<MethodCall> platformCalls(WidgetTester t) {
    final calls = <MethodCall>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      calls.add(c);
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    return calls;
  }

  /// From the intro to onboarding step [n] (1 to 4), with good habits.
  Future<void> toStep(WidgetTester t, int n) async {
    await tapKey(t, 'inSkip');
    if (n == 1) return;
    await tapKey(t, 'obNext');
    if (n == 2) return;
    await type(t, 'perDay', '20');
    await type(t, 'packPrice', '10');
    await tapKey(t, 'obNext');
    if (n == 3) return;
    await tapKey(t, 'obNext');
  }

  group('intro', () {
    testWidgets('opens when nothing is saved, on its first slide', (t) async {
      await start(t);
      expect(find.text(en('intro.s0.t')), findsOneWidget);
      expect(find.text(en('intro.s0.sub')), findsOneWidget);
      expect(find.text(en('intro.skip')), findsOneWidget);
      expect(find.text(en('intro.next')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('introLang')), matching: find.text('English')), findsOneWidget);
      expect(t.widget<AnimatedOpacity>(find.byKey(const Key('inBg'))).opacity, 1, reason: 'the photo of the sea');
    });

    testWidgets('Next walks the six slides; the last says "I\'m ready" and has no Skip', (t) async {
      await start(t);
      for (final k in ['intro.s1.t', 'intro.s2.t', 'intro.calc.title', 'intro.s3.t', 'intro.s4.t']) {
        await tapKey(t, 'inNext');
        expect(shows(en(k)), findsOneWidget, reason: k);
      }
      expect(t.widget<AnimatedOpacity>(find.byKey(const Key('inBg'))).opacity, 0);
      expect(find.text(en('intro.start')), findsOneWidget);
      expect(find.text(en('intro.next')), findsNothing);
      expect(find.byKey(const Key('inSkip')), findsNothing);
      await tapKey(t, 'inNext');
      expect(find.text(en('ob.step', {'n': 1, 'total': 4})), findsOneWidget);
      expect(find.text(en('ob.quit.title')), findsOneWidget);
    });

    testWidgets('a swipe changes the slide too', (t) async {
      await start(t);
      await t.fling(find.text(en('intro.s0.t')), const Offset(-300, 0), 1000);
      await settle(t);
      expect(shows(en('intro.s1.t')), findsOneWidget);
    });

    testWidgets('arrow keys change the slide, the other way round in Arabic', (t) async {
      final (app, _) = await start(t);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await settle(t);
      expect(shows(en('intro.s1.t')), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await settle(t);
      expect(find.text(en('intro.s0.t')), findsOneWidget);
      await app.pickLang('ar');
      await settle(t);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await settle(t);
      expect(shows(i18n.t('ar', 'intro.s1.t')), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await settle(t);
      expect(find.text(i18n.t('ar', 'intro.s0.t')), findsOneWidget);
    });

    testWidgets('Skip opens the onboarding on its first step', (t) async {
      await start(t);
      await tapKey(t, 'inSkip');
      expect(find.text(en('ob.step', {'n': 1, 'total': 4})), findsOneWidget);
      expect(find.byKey(const Key('intro')), findsNothing);
    });

    testWidgets('Back goes to the slide before; on the first slide it leaves the app', (t) async {
      await start(t);
      final calls = platformCalls(t);
      await tapKey(t, 'inNext');
      await tapKey(t, 'inNext');
      expect(shows(en('intro.s2.t')), findsOneWidget);
      await back(t);
      expect(shows(en('intro.s1.t')), findsOneWidget);
      await back(t);
      expect(find.text(en('intro.s0.t')), findsOneWidget);
      expect(calls.where((c) => c.method == 'SystemNavigator.pop'), isEmpty);
      await back(t);
      expect(calls.where((c) => c.method == 'SystemNavigator.pop'), hasLength(1));
    });

    testWidgets('the calculator: days of life a year at this pace, 1 to 80 a day, tap or hold', (t) async {
      await start(t);
      for (var i = 0; i < 3; i++) {
        await tapKey(t, 'inNext');
      }
      expect(shows(en('intro.calc.title')), findsOneWidget);
      expect(shown(t, 'calcN'), '15');
      expect(shown(t, 'calcD'), '76'); // 15 a day x 365 x 20 min
      expect(shown(t, 'calcDU'), i18n.dayWord('en', 76));
      await t.tap(find.byKey(const Key('calcPlus')));
      await t.pump();
      expect(shown(t, 'calcN'), '16');
      expect(shown(t, 'calcD'), '81');
      // Held, it steps at once, then every 70 ms after 380 ms.
      var g = await t.startGesture(t.getCenter(find.byKey(const Key('calcPlus'))));
      await t.pump(const Duration(milliseconds: 380 + 70 * 10 + 20));
      await g.up();
      await t.pump(const Duration(seconds: 1));
      expect(shown(t, 'calcN'), '27');
      g = await t.startGesture(t.getCenter(find.byKey(const Key('calcPlus'))));
      await t.pump(const Duration(seconds: 10));
      await g.up();
      await t.pump();
      expect(shown(t, 'calcN'), '80');
      expect(shown(t, 'calcD'), '406');
      await t.tap(find.byKey(const Key('calcMinus')));
      await t.pump();
      expect(shown(t, 'calcN'), '79');
      g = await t.startGesture(t.getCenter(find.byKey(const Key('calcMinus'))));
      await t.pump(const Duration(seconds: 10));
      await g.up();
      await t.pump();
      expect(shown(t, 'calcN'), '1');
      expect(shown(t, 'calcD'), '5');
      expect(shown(t, 'calcDU'), i18n.dayWord('en', 5));
      // What was set becomes the cigarettes a day of step 2.
      await t.tap(find.byKey(const Key('calcPlus')));
      await settle(t);
      await toStep(t, 2);
      expect(field(t, 'perDay'), '2');
    });

    testWidgets('without the calculator, step 2 starts empty with 15 as a hint', (t) async {
      await start(t);
      await toStep(t, 2);
      expect(field(t, 'perDay'), '');
      expect(t.widget<TextField>(find.byKey(const Key('perDay'))).decoration!.hintText, '15');
      expect(field(t, 'perPack'), '20');
    });

    testWidgets('the language button changes the language and direction before there is a profile', (t) async {
      final (app, store) = await start(t);
      await tapKey(t, 'introLang');
      expect(find.text(en('ob.lang.title')), findsOneWidget);
      expect(toggled(t, 'lang-en'), isTrue);
      await tapKey(t, 'lang-ar');
      expect(find.text(en('ob.lang.title')), findsNothing, reason: 'the picker closed');
      expect(app.lang, 'ar');
      final title = find.text(i18n.t('ar', 'intro.s0.t'));
      expect(title, findsOneWidget);
      expect(Directionality.of(t.element(title)), TextDirection.rtl);
      expect(
          find.descendant(of: find.byKey(const Key('introLang')), matching: find.text('العربية')), findsOneWidget);
      expect(store.getItem('nafas.v1'), isNull);
    });

    testWidgets('Back closes the language picker first', (t) async {
      await start(t);
      final calls = platformCalls(t);
      await tapKey(t, 'introLang');
      await back(t);
      expect(find.text(en('ob.lang.title')), findsNothing);
      expect(find.text(en('intro.s0.t')), findsOneWidget);
      expect(calls.where((c) => c.method == 'SystemNavigator.pop'), isEmpty);
    });

    testWidgets('its pictures move, unless the phone asks for less motion', (t) async {
      await start(t);
      await tapKey(t, 'inNext');
      expect(t.binding.hasScheduledFrame, isTrue);
      await t.pumpWidget(const SizedBox());
      await start(t, still: true);
      await tapKey(t, 'inNext');
      expect(shows(en('intro.s1.t')), findsOneWidget);
      expect(t.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('light system bar icons over the blue', (t) async {
      platformCalls(t);
      await start(t);
      expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.light);
      expect(SystemChrome.latestStyle?.systemNavigationBarIconBrightness, Brightness.light);
    });
  });

  group('onboarding', () {
    testWidgets('step 1: just now, or a date and time picked', (t) async {
      await start(t);
      await toStep(t, 1);
      expect(toggled(t, 'quitNow'), isTrue);
      expect(toggled(t, 'quitPick'), isFalse);
      expect(find.byKey(const Key('quitAt')), findsNothing);
      await tapKey(t, 'quitPick');
      expect(toggled(t, 'quitPick'), isTrue);
      expect(toggled(t, 'quitNow'), isFalse);
      expect(find.text(en('f.quitAt')), findsOneWidget);
      expect(find.text('28/05/2026 22:26'), findsOneWidget, reason: 'it starts at the time it is now');
      await tapKey(t, 'quitAt');
      await t.pumpAndSettle();
      await t.tap(find.text('25'));
      await t.tap(find.text('OK'));
      await t.pumpAndSettle(); // then the time, kept as it was
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      expect(find.text('25/05/2026 22:26'), findsOneWidget);
      await tapKey(t, 'obNext');
      expect(find.text(en('ob.step', {'n': 2, 'total': 4})), findsOneWidget);
    });

    testWidgets('in Arabic the date button and pickers write Latin digits, as the web app does (ar-u-nu-latn, ar-TN)',
        (t) async {
      for (final lang in ['ar', 'aeb']) {
        await start(t, locales: const [Locale('ar', 'TN')]);
        NafasScope.of(t.element(find.byKey(const Key('intro')))).store.pickLang(lang);
        await settle(t);
        await toStep(t, 1);
        await tapKey(t, 'quitPick');
        final indic = find.byWidgetPredicate(
            (w) => w is RichText && RegExp('[\u0660-\u0669\u06F0-\u06F9]').hasMatch(w.text.toPlainText()));
        expect(find.textContaining('2026'), findsOneWidget, reason: '$lang: the button');
        expect(indic, findsNothing, reason: '$lang: the button');
        await tapKey(t, 'quitAt');
        await t.pumpAndSettle();
        expect(indic, findsNothing, reason: '$lang: the calendar');
        await t.tap(find.text(MaterialLocalizations.of(t.element(find.byKey(const Key('quitAt')))).okButtonLabel));
        await t.pumpAndSettle();
        expect(find.byType(TimePickerDialog), findsOneWidget);
        expect(indic, findsNothing, reason: '$lang: the clock');
        await t.pumpWidget(const SizedBox());
        dir.deleteSync(recursive: true);
        dir.createSync();
      }
    });

    test('a quit date is good from 1950 to a year and a day from now', () {
      expect(validQuit(now + 366 * kDay, now), isTrue);
      expect(validQuit(now + 366 * kDay + 1, now), isFalse);
      expect(validQuit(DateTime.utc(1950).millisecondsSinceEpoch, now), isTrue);
      expect(validQuit(DateTime.utc(1950).millisecondsSinceEpoch - 1, now), isFalse);
    });

    testWidgets('step 2 checks each number against the app limits', (t) async {
      await start(t);
      await toStep(t, 2);
      await tapKey(t, 'obNext');
      expect(find.text(en('err.perDay')), findsOneWidget);
      expect(focused(t, 'perDay'), isTrue);
      expect(find.text(en('ob.step', {'n': 2, 'total': 4})), findsOneWidget);
      await type(t, 'perDay', '0');
      await tapKey(t, 'obNext');
      expect(find.text(en('err.perDay')), findsOneWidget);
      await type(t, 'perDay', '7,5'); // a comma is a decimal mark
      await type(t, 'perPack', '101');
      await type(t, 'packPrice', '-1');
      await tapKey(t, 'obNext');
      expect(find.text(en('err.perDay')), findsNothing);
      expect(find.text(en('err.perPack')), findsOneWidget);
      expect(find.text(en('err.packPrice')), findsOneWidget);
      expect(focused(t, 'perPack'), isTrue);
      await type(t, 'perPack', '20');
      await type(t, 'packPrice', '0'); // free counts
      await tapKey(t, 'obNext');
      expect(find.text(en('ob.step', {'n': 3, 'total': 4})), findsOneWidget);
    });

    testWidgets("step 2 says what it costs a year, in the currency of the phone's region", (t) async {
      await start(t, locales: const [Locale('fr', 'TN')]);
      await toStep(t, 2);
      final cur = find.byKey(const Key('currency'));
      expect(find.descendant(of: cur, matching: find.text('TND')), findsOneWidget);
      expect(find.descendant(of: cur, matching: find.text('dinar tunisien')), findsOneWidget);
      expect(find.byKey(const Key('obPreview')), findsNothing);
      await type(t, 'perDay', '10');
      await type(t, 'packPrice', '12,5');
      expect(shown(t, 'obPreview'), i18n.t('fr', 'ob.preview', {'money': formats.money(2281.25, 'TND', 'fr')}));
      await type(t, 'perPack', '0');
      expect(find.byKey(const Key('obPreview')), findsNothing);
    });

    testWidgets('the currency picker suggests, searches without accents, and picks', (t) async {
      await start(t, locales: const [Locale('es', 'ES')]);
      await toStep(t, 2);
      await type(t, 'perDay', '10');
      await type(t, 'packPrice', '5');
      await tapKey(t, 'currency');
      final suggested = find.text(upper(i18n.t('es', 'cur.suggested'), 'es'));
      expect(suggested, findsOneWidget);
      expect(toggled(t, 'cur-EUR'), isTrue, reason: 'the one chosen, first');
      await type(t, 'curQ', 'ESTADOUNIDENSE');
      expect(find.byKey(const Key('cur-USD')), findsOneWidget);
      expect(find.byKey(const Key('cur-EUR')), findsNothing);
      await type(t, 'curQ', 'zzzz');
      expect(find.text(i18n.t('es', 'cur.none')), findsOneWidget);
      await type(t, 'curQ', 'tunec');
      await tapKey(t, 'cur-TND');
      expect(suggested, findsNothing, reason: 'the picker closed');
      final cur = find.byKey(const Key('currency'));
      expect(find.descendant(of: cur, matching: find.text('TND')), findsOneWidget);
      expect(find.descendant(of: cur, matching: find.text('dinar tunecino')), findsOneWidget);
      expect(shown(t, 'obPreview'), i18n.t('es', 'ob.preview', {'money': formats.money(912.5, 'TND', 'es')}));
    });

    test("the picker's headings are in capitals, with Turkish's dotted İ", () {
      expect(upper('istanbul', 'tr'), 'İSTANBUL');
      expect(upper('istanbul', 'en'), 'ISTANBUL');
    });

    testWidgets("the currency picker is as big as the web app's: 100% - 38 px wide (the dialog's own limit), its "
        'list at most 600 px high', (t) async {
      await start(t); // 390 x 844
      await toStep(t, 2);
      await tapKey(t, 'currency');
      final card = find.descendant(of: find.byType(NDialog), matching: find.byType(DecoratedBox)).first;
      expect(t.getSize(card), const Size(352, 628));
      final title = find.descendant(of: find.byType(NDialog), matching: find.text(en('f.currency')));
      expect(t.getSize(title).height, closeTo(19 * 1.05, .5), reason: 'an h2: 19 px, line-height 1.05');
    });

    testWidgets('Back closes the currency picker first', (t) async {
      await start(t);
      await toStep(t, 2);
      await tapKey(t, 'currency');
      await back(t);
      expect(find.byKey(const Key('curQ')), findsNothing);
      expect(find.text(en('ob.step', {'n': 2, 'total': 4})), findsOneWidget);
    });

    testWidgets('step 3: reasons from the list and your own', (t) async {
      await start(t);
      await toStep(t, 3);
      await tapKey(t, 'reason-health');
      expect(toggled(t, 'reason-health'), isTrue);
      await type(t, 'ownReason', '  For my mother  ');
      await tapKey(t, 'ownAdd');
      expect(find.text('For my mother'), findsOneWidget);
      expect(field(t, 'ownReason'), '');
      await type(t, 'ownReason', 'For my mother');
      await tapKey(t, 'ownAdd');
      expect(find.text('For my mother'), findsOneWidget, reason: 'no twice the same');
      // At most 200 units of text, as the web app's maxlength counted them, and no half emoji.
      await type(t, 'ownReason', 'x${'😀' * 150}');
      expect(field(t, 'ownReason'), 'x${'😀' * 99}');
      await type(t, 'ownReason', 'x' * 250);
      expect(field(t, 'ownReason'), 'x' * 200);
      // Full, a letter typed at the start changes nothing (it does not push the last one off).
      t.testTextInput.updateEditingValue(
          TextEditingValue(text: 'y${'x' * 200}', selection: const TextSelection.collapsed(offset: 1)));
      await t.pump();
      expect(field(t, 'ownReason'), 'x' * 200);
      await t.testTextInput.receiveAction(TextInputAction.done); // Enter adds too
      await settle(t);
      expect(find.text('x' * 200), findsOneWidget);
      await t.tap(find.descendant(
          of: find.byKey(const ValueKey('own-For my mother')), matching: find.bySemanticsLabel(en('common.remove'))));
      await settle(t);
      expect(find.text('For my mother'), findsNothing);
      await tapKey(t, 'reason-health');
      expect(toggled(t, 'reason-health'), isFalse);
    });

    testWidgets('Back goes to the step before, and from the first step to the last slide', (t) async {
      await start(t);
      await toStep(t, 3);
      await back(t);
      expect(find.text(en('ob.step', {'n': 2, 'total': 4})), findsOneWidget);
      await tapKey(t, 'obBack');
      expect(find.text(en('ob.step', {'n': 1, 'total': 4})), findsOneWidget);
      await back(t);
      expect(shows(en('intro.s4.t')), findsOneWidget);
      expect(find.text(en('intro.start')), findsOneWidget);
      await tapKey(t, 'inNext');
      await tapKey(t, 'obNext');
      expect(field(t, 'perDay'), '20', reason: 'what was typed is still there');
    });

    testWidgets('the promise: let go too soon and the ring empties; hold 1.6 s and Today opens', (t) async {
      final (app, store) = await start(t, locales: const [Locale('de', 'AT')]);
      final calls = platformCalls(t);
      await toStep(t, 3);
      await tapKey(t, 'reason-health');
      await type(t, 'ownReason', 'Kinder');
      await tapKey(t, 'ownAdd');
      await tapKey(t, 'obNext');
      expect(find.byKey(const Key('obNext')), findsNothing, reason: 'the promise is the way on');
      // Pages visited before a reset are forgotten: Today opens alone.
      NafasScope.of(t.element(find.byKey(const Key('ob')))).nav.go('prefs');
      final promise = find.byKey(const Key('promise'));
      await t.ensureVisible(promise);
      var g = await t.startGesture(t.getCenter(promise));
      await t.pump(); // the first frame of the hold
      await t.pump(const Duration(milliseconds: 1000));
      await g.up();
      await t.pump(const Duration(seconds: 2));
      expect(app.profile, isNull);
      g = await t.startGesture(t.getCenter(promise));
      await t.pump();
      await t.pump(const Duration(milliseconds: 1600));
      await t.pump();
      await g.up();
      await t.pump(const Duration(milliseconds: 500));
      await t.pumpAndSettle();
      final p = app.profile!;
      expect(p.toJson(), {
        'quitAt': now, 'perDay': 20, 'perPack': 20, 'packPrice': 10, 'currency': 'EUR', 'lang': 'de',
        'reasons': ['@health', 'Kinder'], 'updatedAt': now, 'seen': unlocked(computeStats(p, const [], now)),
        'goal': null,
      });
      expect((jsonDecode(store.getItem('nafas.v1')!) as Map)['profile'], p.toJson());
      expect(find.byType(Shell), findsOneWidget);
      expect(NafasScope.of(t.element(find.byType(Shell))).nav.stack, ['home']);
      // Today opens under a celebration: day one starts now (onboarding.js obFinish).
      expect(partyText(t, 'partyT').replaceAll('\n', ' '), i18n.t('de', 'party.start'));
      expect(partyText(t, 'partyS'), i18n.t('de', 'party.startSub'));
      expect(find.byKey(const Key('partyBig')), findsNothing);
      final buzz = [for (final c in calls) if (c.method == 'HapticFeedback.vibrate') c.arguments];
      expect(buzz, [
        'HapticFeedbackType.lightImpact', // the first hold
        'HapticFeedbackType.lightImpact', // the second
        'HapticFeedbackType.heavyImpact', // done
        'HapticFeedbackType.mediumImpact', // the celebration
      ]);
      await tapKey(t, 'partyGo');
      await t.pumpAndSettle();
      expect(find.byKey(const Key('party')), findsNothing);
      await t.pump(const Duration(seconds: 6));
      expect(find.byKey(const Key('party')), findsNothing, reason: 'what is reached at the start is already seen');
    });

    testWidgets('a picked quit date is saved, with what it has already unlocked', (t) async {
      final (app, _) = await start(t);
      await toStep(t, 1);
      await tapKey(t, 'quitPick');
      await tapKey(t, 'quitAt');
      await t.pumpAndSettle();
      await t.tap(find.text('25'));
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      await tapKey(t, 'obNext');
      await type(t, 'perDay', '12');
      await type(t, 'packPrice', '8');
      await tapKey(t, 'obNext');
      await tapKey(t, 'obNext');
      final g = await t.startGesture(t.getCenter(find.byKey(const Key('promise'))));
      await t.pump();
      await t.pump(const Duration(milliseconds: 1700));
      await g.up();
      await t.pump(const Duration(milliseconds: 500));
      await t.pumpAndSettle();
      final p = app.profile!;
      expect(p.quitAt, DateTime(2026, 5, 25, 22, 26).millisecondsSinceEpoch);
      expect(p.seen, unlocked(computeStats(p, const [], now)));
      expect(p.seen, containsAll(['m20', 'h12', 'h48', 'h72']));
      expect(partyText(t, 'partyT'), en('party.title'), reason: 'a date picked: congratulations');
      await tapKey(t, 'partyGo');
      await t.pump(const Duration(seconds: 6));
      expect(find.byKey(const Key('party')), findsNothing, reason: 'what was reached before is not celebrated again');
    });

    testWidgets('a screen reader makes the promise with one tap', (t) async {
      final semantics = t.ensureSemantics();
      final (app, _) = await start(t);
      await toStep(t, 4);
      t.semantics.tap(find.semantics.byLabel(en('ob.promise.btn')));
      await t.pump(const Duration(milliseconds: 500));
      await t.pumpAndSettle();
      expect(app.profile, isNotNull);
      semantics.dispose();
    });

    testWidgets('the promise can be held with the keyboard', (t) async {
      final (app, _) = await start(t);
      await toStep(t, 4);
      Focus.of(t.element(find.byKey(const Key('promiseIn')))).requestFocus();
      await t.pump();
      await t.sendKeyDownEvent(LogicalKeyboardKey.space);
      await t.pump();
      await t.pump(const Duration(milliseconds: 1700));
      await t.sendKeyUpEvent(LogicalKeyboardKey.space);
      await t.pump(const Duration(milliseconds: 500));
      await t.pumpAndSettle();
      expect(app.profile, isNotNull);
    });

    testWidgets('light status icons over the blue band, the page colour under the navigation bar', (t) async {
      platformCalls(t);
      await start(t);
      await toStep(t, 1);
      await t.pumpAndSettle();
      expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.light);
      expect(SystemChrome.latestStyle?.systemNavigationBarIconBrightness, Brightness.dark);
    });
  });

  testWidgets('a profile that already exists opens Today, not the intro', (t) async {
    final (store, photos) = (await t.runAsync(() async {
      final s = await LocalStore.open(dir);
      await s.setItem('nafas.v1', jsonEncode({
        'profile': const Profile(quitAt: now, perDay: 10, perPack: 20, packPrice: 5, currency: 'EUR', updatedAt: now)
            .toJson(),
        'events': [],
      }));
      return (s, await PhotoStore.open(dir, s));
    }))!;
    await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, clock: () => now));
    await t.pumpAndSettle();
    expect(find.byType(Shell), findsOneWidget);
    expect(find.byKey(const Key('intro')), findsNothing);
  });
}
