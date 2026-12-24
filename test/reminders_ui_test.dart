// The question about reminders after a promise, and the reminders and widget panels in the settings.
import 'dart:convert';
import 'dart:math' as math;
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/core/reminders.dart';
import 'package:nafas/data/app_store.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/scope.dart';
import 'package:nafas/ui/shell.dart';
import 'package:nafas/ui/theme.dart';

import '../test_screens/fonts.dart';
import '../test_screens/temp_dir.dart';
import '../test_screens/today_states.dart';
import 'support/fake_phone.dart';

late I18n i18n;
late Formats formats;

String en(String key, [Map<String, Object?>? vars]) => i18n.t('en', key, vars);
Finder key(String k) => find.byKey(Key(k));

void main() {
  late Directory dir;
  var clock = now;
  setUpAll(() async {
    WidgetController.hitTestWarningShouldBeFatal = true;
    await loadAppFonts();
    i18n = await I18n.load();
    formats = await Formats.load();
  });
  setUp(() {
    dir = Directory.systemTemp.createTempSync('nafas_rem_ui');
    clock = now;
  });
  tearDown(() => deleteTestDir(dir));

  // The store's changes are not awaited in these tests: their files are written on the real clock, which
  // a widget test's clock does not run; what they change shows at once.

  /// The app on a 360 x 800 phone in English on Today, in the 'started' state (no promise yet today),
  /// with [prefs] saved.
  Future<(AppStore, FakePhone)> start(
    WidgetTester t, {
    FakePhone? phone,
    ReminderPrefs prefs = const ReminderPrefs(),
  }) async {
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(720, 1600);
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(() {
      t.view.reset();
      t.platformDispatcher.clearAccessibilityFeaturesTestValue();
    });
    final (store, photos) = (await t.runAsync(() async {
      final s = await LocalStore.open(dir);
      await s.setItem('nafas.v1', state('started'));
      await s.setItem(AppStore.remindersKey, jsonEncode(prefs.toJson()));
      return (s, await PhotoStore.open(dir, s));
    }))!;
    final p = phone ?? FakePhone();
    await t.pumpWidget(const SizedBox()); // a second app in a test starts afresh
    await t.pumpWidget(
      NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, clock: () => clock, phone: p),
    );
    await t.pump();
    await t.pump();
    return (NafasScope.of(t.element(find.byType(Shell))).store, p);
  }

  /// Holds today's promise until it is made, then waits [after].
  Future<void> promise(WidgetTester t, {Duration after = const Duration(milliseconds: 700)}) async {
    await t.scrollUntilVisible(key('pledge'), 300, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(key('pledge'));
    await t.pump();
    final g = await t.startGesture(t.getCenter(key('pledge')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 1250));
    await g.up();
    await t.pump();
    await t.pump(after);
    await t.pump();
  }

  /// Taps [k] and lets what it opens or closes settle.
  Future<void> tap(WidgetTester t, String k) async {
    await t.tap(key(k));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
  }

  /// The settings, scrolled to [k].
  Future<void> prefs(WidgetTester t, String k) async {
    NafasScope.read(t.element(find.byType(Shell))).nav.go('prefs');
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.scrollUntilVisible(key(k), 300, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(key(k));
    await t.pump();
  }

  bool switchOn(WidgetTester t) => t.widget<Switch>(key('remOn')).value;
  String shown(WidgetTester t, String k) =>
      t.widget<Text>(find.descendant(of: key(k), matching: find.byType(Text), matchRoot: true).first).data!;

  group('the question after a promise', () {
    testWidgets('the first promise asks once', (t) async {
      final (store, phone) = await start(t);
      await promise(t, after: const Duration(milliseconds: 600));
      expect(key('remAsk'), findsNothing, reason: 'the promise shows first');
      await t.pump(const Duration(milliseconds: 100));
      await t.pump();
      expect(key('remAsk'), findsOneWidget);
      expect(find.text(en('rem.ask.t')), findsOneWidget);
      expect(find.text(en('rem.ask.b')), findsOneWidget);
      await tap(t, 'remAskYes');
      expect(phone.asks, 1);
      expect(store.reminders, const ReminderPrefs(on: true, asked: true));
      expect(key('remAsk'), findsNothing);
      expect(find.text(en('rem.on')), findsOneWidget);

      await t.pump(const Duration(seconds: 4)); // the toast goes
      clock = now + day; // the next day's promise
      await t.pump(const Duration(seconds: 1));
      await promise(t);
      expect(store.events.where((e) => e.type == 'pledge' && e.at == now + day), hasLength(1));
      expect(key('remAsk'), findsNothing);
      expect(phone.asks, 1);
    });

    testWidgets("the question's buttons are one above the other, as wide as the window", (t) async {
      await start(t);
      await promise(t);
      final yes = t.getRect(key('remAskYes')), no = t.getRect(key('remAskNo'));
      expect(yes.width, no.width);
      expect(yes.bottom, lessThanOrEqualTo(no.top), reason: 'Yes first, as Save in the slip window');
    });

    testWidgets('refused by the phone: off, asked, and told where to allow them', (t) async {
      final (store, phone) = await start(t, phone: FakePhone(allowed: false, answer: false));
      await promise(t);
      await tap(t, 'remAskYes');
      expect(phone.asks, 1);
      expect(store.reminders, const ReminderPrefs(asked: true));
      expect(find.text(en('rem.denied')), findsOneWidget);
    });

    testWidgets('Not now asks nothing of the phone', (t) async {
      final (store, phone) = await start(t);
      await promise(t);
      await tap(t, 'remAskNo');
      expect(key('remAsk'), findsNothing);
      expect(phone.asks, 0);
      expect(store.reminders, const ReminderPrefs(asked: true));
    });

    testWidgets('Back is Not now', (t) async {
      final (store, phone) = await start(t);
      await promise(t);
      await t.binding.handlePopRoute();
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(key('remAsk'), findsNothing);
      expect(phone.asks, 0);
      expect(store.reminders, const ReminderPrefs(asked: true));
    });

    testWidgets('no window while reminders are on', (t) async {
      final (_, phone) = await start(t, prefs: const ReminderPrefs(on: true));
      await promise(t, after: const Duration(seconds: 2));
      expect(key('remAsk'), findsNothing);
      expect(phone.asks, 0);
    });

    testWidgets('no window over another one', (t) async {
      final (store, phone) = await start(t);
      await promise(t, after: Duration.zero);
      phone.emit('sos'); // the craving screen opens before the question would
      await t.pump();
      await t.pump(const Duration(milliseconds: 800));
      expect(key('sosScreen'), findsOneWidget);
      expect(key('remAsk'), findsNothing);
      expect(store.reminders.asked, isFalse, reason: 'the next promise asks');
    });
  });

  group('the reminders panel', () {
    testWidgets('the switch asks the phone, then shows the time', (t) async {
      final (store, phone) = await start(t, phone: FakePhone(allowed: false));
      await prefs(t, 'remPanel');
      expect(find.text(en('rem.t')), findsOneWidget);
      expect(find.text(en('rem.switch')), findsOneWidget);
      expect(find.text(en('rem.note')), findsOneWidget);
      expect(switchOn(t), isFalse);
      expect(key('remAt'), findsNothing);
      expect(key('remBlocked'), findsNothing, reason: 'nothing is wanted yet');

      await tap(t, 'remOn');
      expect(phone.asks, 1);
      expect(store.reminders, const ReminderPrefs(on: true, asked: true));
      expect(switchOn(t), isTrue);
      expect(find.text(en('rem.on')), findsOneWidget);
      expect(find.text(en('rem.at')), findsOneWidget);
      expect(shown(t, 'remAt'), '09:00');

      await tap(t, 'remOn');
      expect(store.reminders, const ReminderPrefs(asked: true));
      expect(switchOn(t), isFalse);
      expect(key('remAt'), findsNothing);
      expect(phone.asks, 1, reason: 'off asks the phone nothing');
    });

    testWidgets('the switch can be seen when off', (t) async {
      await start(t);
      await prefs(t, 'remPanel');
      final sw = t.widget<Switch>(key('remOn'));
      final edge = sw.trackOutlineColor!.resolve(const {})!, card = NafasColors.light.card;
      double lum(Color c) {
        double f(double v) => v <= .03928 ? v / 12.92 : math.pow((v + .055) / 1.055, 2.4).toDouble();
        return .2126 * f(c.r) + .7152 * f(c.g) + .0722 * f(c.b);
      }

      final (a, b) = (lum(edge), lum(card));
      expect((math.max(a, b) + .05) / (math.min(a, b) + .05), greaterThanOrEqualTo(3), reason: 'its edge on the card');
    });

    testWidgets('blocked by the phone: the switch is off and the settings button opens them', (t) async {
      final phone = FakePhone(allowed: false, answer: false);
      final (store, _) = await start(t, phone: phone, prefs: const ReminderPrefs(on: true, asked: true));
      await prefs(t, 'remPanel');
      expect(switchOn(t), isFalse, reason: 'never on while nothing can come');
      expect(key('remAt'), findsNothing);
      expect(shown(t, 'remBlocked'), en('rem.blocked'));
      await tap(t, 'remOpen');
      expect(phone.settingsOpened, 1);

      phone.allowed = true; // allowed in the phone's settings, then back to the app
      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        t.binding.handleAppLifecycleStateChanged(s);
      }
      await t.pump();
      await t.pump();
      expect(switchOn(t), isTrue);
      expect(key('remBlocked'), findsNothing);
      expect(shown(t, 'remAt'), '09:00');
      expect(store.reminders, const ReminderPrefs(on: true, asked: true));
    });

    testWidgets('a refusal from the switch shows where to allow them', (t) async {
      final (store, phone) = await start(t, phone: FakePhone(allowed: false, answer: false));
      await prefs(t, 'remPanel');
      await tap(t, 'remOn');
      expect(phone.asks, 1);
      expect(store.reminders, const ReminderPrefs(asked: true));
      expect(switchOn(t), isFalse);
      expect(find.text(en('rem.denied')), findsOneWidget);
      expect(key('remBlocked'), findsOneWidget);
      expect(key('remOpen'), findsOneWidget);
    });

    testWidgets('the daily time can be changed', (t) async {
      final (store, _) = await start(t, prefs: const ReminderPrefs(on: true, asked: true));
      await prefs(t, 'remAt');
      await t.tap(key('remAt'));
      await t.pumpAndSettle();
      final l = MaterialLocalizations.of(t.element(find.byType(TimePickerDialog)));
      await t.tap(find.byTooltip(l.inputTimeModeButtonLabel));
      await t.pumpAndSettle();
      final fields = find.descendant(of: find.byType(TimePickerDialog), matching: find.byType(TextField));
      await t.enterText(fields.at(0), '10');
      await t.enterText(fields.at(1), '30');
      await t.tap(find.text(l.okButtonLabel));
      await t.pumpAndSettle();
      expect(store.reminders, const ReminderPrefs(on: true, at: 630, asked: true));
      expect(shown(t, 'remAt'), '10:30');
    });

    testWidgets('the widget panel adds the widget', (t) async {
      final (_, phone) = await start(t, phone: FakePhone(canPin: true));
      await prefs(t, 'wPanel');
      expect(find.text(en('hw.t')), findsOneWidget);
      expect(find.text(en('hw.note')), findsOneWidget);
      await tap(t, 'wAdd');
      expect(phone.pins, 1);

      await start(t, phone: FakePhone(canPin: false));
      await prefs(t, 'remPanel');
      await t.drag(find.byType(Scrollable).first, const Offset(0, -2000));
      await t.pump();
      expect(key('wPanel'), findsNothing);
      expect(key('dataPanel'), findsOneWidget);
    });

    testWidgets('without a phone the settings have neither panel', (t) async {
      final (store, photos) = (await t.runAsync(() async {
        final s = await LocalStore.open(dir);
        await s.setItem('nafas.v1', state('started'));
        return (s, await PhotoStore.open(dir, s));
      }))!;
      t.view.devicePixelRatio = 2;
      t.view.physicalSize = const Size(720, 1600);
      addTearDown(t.view.reset);
      await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, clock: () => now));
      await t.pump();
      await prefs(t, 'dataPanel');
      expect(key('remPanel'), findsNothing);
      expect(key('wPanel'), findsNothing);
    });
  });
}
