// Screenshots of the question about reminders after a promise, and of the reminders and widget panels in
// the settings (on, and blocked by the phone), in the 10 languages.
import 'dart:convert';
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

import '../test/support/fake_phone.dart';
import 'fonts.dart';
import 'snap.dart';
import 'temp_dir.dart';
import 'today_states.dart';

void main() {
  late I18n i18n;
  late Formats formats;
  setUpAll(() async {
    await loadAppFonts();
    i18n = await I18n.load();
    formats = await Formats.load();
  });

  Finder key(String k) => find.byKey(Key(k));

  /// The app in [lang] on Today, in the 'started' state, with [prefs] saved, on a phone that allows
  /// notifications or not.
  Future<void> open(WidgetTester t, String lang, ReminderPrefs prefs, {bool allowed = true}) async {
    t.platformDispatcher.localesTestValue = const [Locale('en', 'GB')];
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    t.view.padding = const FakeViewPadding(top: 56, bottom: 48);
    t.view.viewPadding = const FakeViewPadding(top: 56, bottom: 48);
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(720, 1600);
    addTearDown(() {
      t.platformDispatcher.clearLocalesTestValue();
      t.platformDispatcher.clearAccessibilityFeaturesTestValue();
      t.view.reset();
    });
    final dir = Directory.systemTemp.createTempSync('nafas_shot');
    addTearDown(() => deleteTestDir(dir));
    final (store, photos) = (await t.runAsync(() async {
      final s = await LocalStore.open(dir);
      await s.setItem('nafas.v1', state('started', lang: lang));
      await s.setItem(AppStore.remindersKey, jsonEncode(prefs.toJson()));
      return (s, await PhotoStore.open(dir, s));
    }))!;
    await t.pumpWidget(
      NafasApp(
        store: store,
        photos: photos,
        i18n: i18n,
        formats: formats,
        clock: () => now,
        phone: FakePhone(allowed: allowed),
      ),
    );
    await t.pump();
    await t.pump();
  }

  /// The settings, scrolled to the reminders panel.
  Future<void> panels(WidgetTester t) async {
    NafasScope.read(t.element(find.byType(Shell))).nav.go('prefs');
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.scrollUntilVisible(key('remPanel'), 300, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(key('remPanel'));
    await t.pump();
  }

  for (final lang in ['aeb', 'ar', 'en', 'fr', 'es', 'de', 'it', 'tr', 'pt', 'aeb-latn']) {
    testWidgets('the question after a promise, $lang', (t) async {
      await open(t, lang, const ReminderPrefs());
      await t.scrollUntilVisible(key('pledge'), 300, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(key('pledge'));
      await t.pump();
      final g = await t.startGesture(t.getCenter(key('pledge')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 1250));
      await g.up();
      await t.pump();
      await t.pump(const Duration(milliseconds: 800));
      expect(key('remAsk'), findsOneWidget);
      await snap(t, 'remAsk-$lang');
    });

    testWidgets('the reminders and widget panels, $lang', (t) async {
      await open(t, lang, const ReminderPrefs(on: true, asked: true));
      await panels(t);
      expect(key('remAt'), findsOneWidget);
      expect(key('wPanel'), findsOneWidget);
      await snap(t, 'remPanel-$lang');
    });

    testWidgets('reminders blocked by the phone, $lang', (t) async {
      await open(t, lang, const ReminderPrefs(on: true, asked: true), allowed: false);
      await panels(t);
      expect(key('remBlocked'), findsOneWidget);
      await snap(t, 'remBlocked-$lang');
    });
  }
}
