// Nafas outside its own screen: the reminders, the home screen widget's card and the icon's shortcuts follow
// the app's state and language; a tap on the widget, a shortcut or a notification opens what it asks for.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/core/core.dart' show kMin;
import 'package:nafas/core/formats.dart';
import 'package:nafas/core/reminders.dart';
import 'package:nafas/data/app_store.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/phone.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/data/widget_card.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/opener.dart';
import 'package:nafas/ui/router.dart';
import 'package:nafas/ui/scope.dart';
import 'package:nafas/ui/welcome.dart';

import '../test_screens/fonts.dart';
import '../test_screens/temp_dir.dart';
import '../test_screens/today_states.dart';
import 'support/fake_phone.dart';

late I18n i18n;
late Formats formats;

String en(String key, [Map<String, Object?>? vars]) => i18n.t('en', key, vars);

void main() {
  late Directory dir;
  setUpAll(() async {
    await loadAppFonts();
    i18n = await I18n.load();
    formats = await Formats.load();
  });
  setUp(() => dir = Directory.systemTemp.createTempSync('nafas_outside'));
  tearDown(() => deleteTestDir(dir));

  /// The app on a 360 x 800 phone at [now], on Today in the 'started' state (or the intro without a profile),
  /// reminders on at 09:00.
  Future<(AppStore, FakePhone)> start(
    WidgetTester t, {
    FakePhone? phone,
    String lang = 'en',
    int? quitAt,
    bool events = true,
    bool profile = true,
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
      if (profile) await s.setItem('nafas.v1', state('started', lang: lang, quitAt: quitAt, events: events));
      await s.setItem(AppStore.remindersKey, jsonEncode(const ReminderPrefs(on: true, asked: true).toJson()));
      return (s, await PhotoStore.open(dir, s));
    }))!;
    final p = phone ?? FakePhone();
    await t.pumpWidget(
      NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, clock: () => now, phone: p),
    );
    await t.pump();
    await t.pump();
    final at = profile ? find.byType(Opener, skipOffstage: false) : find.byType(Welcome); // under an open layer too
    return (NafasScope.of(t.element(at)).store, p);
  }

  // The store's changes are not awaited: their files are written on the real clock, which this test's
  // clock does not run; what they change shows at once.

  /// Lets a change reach the phone (it waits 300 ms for more changes).
  Future<void> settle(WidgetTester t) async {
    await t.pump(const Duration(milliseconds: 300));
    await t.pump();
  }

  NavModel nav(WidgetTester t) => NafasScope.read(t.element(find.byType(Opener))).nav;
  final sos = find.byKey(const Key('sosScreen'), skipOffstage: false); // one under another counts too

  testWidgets("reminders reach the phone in the app's language", (t) async {
    final (store, phone) = await start(t);
    expect(phone.scheduled, hasLength(7), reason: 'a promise each day of the week to come, nothing else due');
    final first = phone.scheduled.first;
    expect(first.title, en('pledge.title'));
    expect(first.body, "3 days smoke-free. Make today's promise.");
    expect(first.to, 'pledge');
    expect(DateTime.fromMillisecondsSinceEpoch(first.at), DateTime(2026, 12, 20, 9));
    expect((phone.channel, phone.channelNote), (en('rem.t'), en('rem.ch')));

    unawaited(store.pickLang('ar'));
    await settle(t);
    expect(phone.scheduled.first.title, i18n.t('ar', 'pledge.title'));
    expect(phone.scheduled.first.body, i18n.t('ar', 'rem.p.days', {'days': '3 ${i18n.dayWord('ar', 3)}'}));
    expect(phone.channel, i18n.t('ar', 'rem.t'));
  });

  testWidgets('switching reminders off cancels them', (t) async {
    final (store, phone) = await start(t);
    unawaited(store.setReminders(const ReminderPrefs(asked: true)));
    await settle(t);
    expect(phone.scheduled, isEmpty);
    expect(phone.scheduleCalls, 2);
  });

  testWidgets('nothing new, nothing sent again', (t) async {
    final (store, phone) = await start(t);
    expect((phone.scheduleCalls, phone.cards.length), (1, 1));
    unawaited(store.setBest('crush', 5)); // tells listeners, changes nothing outside
    await settle(t);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect((phone.scheduleCalls, phone.cards.length), (1, 1));
  });

  testWidgets('a reminder due within a minute is left out', (t) async {
    final (_, phone) = await start(t, quitAt: now - 19 * kMin - 30000, events: false);
    final titles = [for (final n in phone.scheduled) n.title];
    expect(titles, isNot(contains(en('rem.step', {'time': en('ms.m20')}))), reason: 'due in 30 seconds');
    expect(titles, contains(en('rem.step', {'time': en('ms.h12')})));
    expect(phone.scheduled.every((n) => n.at >= now + 60000), isTrue);
  });

  testWidgets('the card and the shortcuts follow the profile', (t) async {
    final (store, phone) = await start(t);
    expect(
      phone.cards.last,
      jsonEncode(
        widgetCard(profile: store.profile, events: store.events, now: now, i18n: i18n, formats: formats, lang: 'en'),
      ),
    );
    expect(phone.shortcuts, [IconShortcut('sos', en('home.sos')), IconShortcut('pledge', en('pledge.title'))]);

    unawaited(store.reset());
    await settle(t);
    expect(jsonDecode(phone.cards.last), {'v': 1, 'empty': en('hw.empty')});
    expect(phone.shortcuts, isEmpty);
    expect(phone.scheduled, isEmpty);
  });

  testWidgets('in Arabic the card and shortcuts are Arabic', (t) async {
    final (_, phone) = await start(t, lang: 'ar');
    final card = jsonDecode(phone.cards.last) as Map;
    expect(card['sos'], i18n.t('ar', 'home.sos'));
    expect(card['saved'], i18n.t('ar', 'hw.saved'));
    expect(phone.shortcuts!.map((s) => s.label), [i18n.t('ar', 'home.sos'), i18n.t('ar', 'pledge.title')]);
  });

  testWidgets('a phone that fails does not stop the rest', (t) async {
    final (store, phone) = await start(t, phone: FakePhone(failing: {'shortcuts', 'schedule'}));
    expect(phone.cards, hasLength(1));
    expect(phone.shortcuts, isNull);
    phone.failing.clear();
    unawaited(store.setBest('crush', 5));
    await settle(t);
    expect(phone.shortcuts, hasLength(2));
    expect(phone.scheduled, hasLength(7));
    expect(phone.cards, hasLength(1), reason: 'the card was sent and has not changed');
  });

  testWidgets('SOS from the widget opens the craving screen once', (t) async {
    final (_, phone) = await start(t);
    phone
      ..emit('sos')
      ..emit('sos');
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    expect(sos, findsOneWidget);
  });

  testWidgets('the promise shortcut shows the promise on Today', (t) async {
    final (_, phone) = await start(t);
    final pledge = find.byKey(const Key('pledge'));
    final screen = t.getRect(find.byType(Opener));
    expect(t.getRect(pledge).top, greaterThan(screen.bottom), reason: 'below the first screenful');
    nav(t).go('health');
    await t.pump();
    phone.emit('pledge');
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(nav(t).current, 'home');
    final r = t.getRect(pledge);
    expect(r.top >= screen.top && r.bottom <= screen.bottom - 64, isTrue, reason: '$r, above the bottom bar');
    expect(nav(t).reveal.value, isNull);
  });

  testWidgets('a reminder tap opens its page over any layer', (t) async {
    final (_, phone) = await start(t);
    phone.emit('sos');
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    expect(sos, findsOneWidget);
    phone.emit('health');
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    expect(sos, findsNothing);
    expect(nav(t).current, 'health');
    phone.emit('money');
    await t.pump();
    expect(nav(t).current, 'money');
  });

  testWidgets('the tap that started the app counts once', (t) async {
    final (store, phone) = await start(t, phone: FakePhone(launchTo: 'sos'));
    await t.pump(const Duration(milliseconds: 200));
    expect(sos, findsOneWidget);
    unawaited(store.pickLang('fr'));
    await t.pump();
    await t.pump();
    expect(phone.launches, 1);
  });

  testWidgets('without a profile taps from outside do nothing', (t) async {
    final (_, phone) = await start(t, profile: false);
    phone.emit('sos');
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    expect(sos, findsNothing);
    expect(phone.shortcuts, isEmpty);
    expect(jsonDecode(phone.cards.last), {'v': 1, 'empty': en('hw.empty')});
    expect(phone.scheduled, isEmpty);
  });
}
