// Screenshots of the craving screen, the trigger window and its toast, and the celebrations, in the web
// screenshots' states and clock (shots10.py: tips 3, 8 and 9), to compare with them side by side.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/celebrate.dart';
import 'package:nafas/ui/sos.dart';
import 'package:nafas/ui/today.dart';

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

  const locales = {'en': Locale('en', 'GB'), 'ar': Locale('ar', 'TN'), 'de': Locale('de', 'DE')};
  var clock = now;

  /// The app on the web shots' phone, on Today in the 'started' state ([seen]: what was already celebrated).
  Future<void> start(WidgetTester t, String lang, {bool dark = false, List<String>? reasons, List<String>? seen}) async {
    clock = now;
    if (dark) t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    t.platformDispatcher.localesTestValue = [locales[lang]!];
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    t.view.padding = const FakeViewPadding(top: 56, bottom: 48);
    t.view.viewPadding = const FakeViewPadding(top: 56, bottom: 48);
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(720, 1600);
    addTearDown(() {
      t.platformDispatcher.clearPlatformBrightnessTestValue();
      t.platformDispatcher.clearLocalesTestValue();
      t.platformDispatcher.clearAccessibilityFeaturesTestValue();
      t.view.reset();
    });
    final dir = Directory.systemTemp.createTempSync('nafas_shot');
    addTearDown(() => deleteTestDir(dir));
    final (store, photos) = (await t.runAsync(() async {
      final s = await LocalStore.open(dir);
      await s.setItem('nafas.v1', state('started', lang: lang, reasons: reasons, seen: seen));
      return (s, await PhotoStore.open(dir, s));
    }))!;
    await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, clock: () => clock));
    await t.pump();
  }

  Future<void> openFixed(WidgetTester t) async {
    openSos(t.element(find.byType(TodayPage)), tips: const [3, 8, 9]);
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
  }

  ScrollPosition sosScroll(WidgetTester t) => t
      .state<ScrollableState>(find.descendant(of: find.byKey(const Key('sosScreen')), matching: find.byType(Scrollable)))
      .position;

  /// Scrolled to the end at the web shots' size (snap leaves the view at another).
  Future<void> toEnd(WidgetTester t) async {
    t.view.physicalSize = const Size(720, 1600);
    await t.pump();
    sosScroll(t).jumpTo(sosScroll(t).maxScrollExtent);
    await t.pump();
  }

  Future<void> tap(WidgetTester t, String key) async {
    await t.tap(find.byKey(Key(key)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
  }

  for (final (lang, dark) in [('en', false), ('ar', false), ('de', false), ('en', true)]) {
    final tag = '$lang${dark ? '-dark' : ''}';
    testWidgets('craving screen and trigger window, $tag', (t) async {
      await start(t, lang, dark: dark);
      await openFixed(t);
      await snap(t, 'sos-0-$tag');
      if (tag == 'en') {
        clock = now + 65500;
        await t.pump(const Duration(milliseconds: 250));
        await snap(t, 'sos-65-$tag');
        clock = now + 181000;
        await t.pump(const Duration(milliseconds: 250));
        await snap(t, 'sos-181-$tag');
        clock = now;
      }
      await toEnd(t);
      await snap(t, 'sos-end-$tag');
      await tap(t, 'sosDone');
      await snap(t, 'trig-dlg-$tag');
      await tap(t, 'trig-stress');
      await snap(t, 'trig-toast-$tag');
    });
  }

  testWidgets('craving screen without reasons', (t) async {
    await start(t, 'en', reasons: []);
    await openFixed(t);
    await snap(t, 'sosnr-0-en');
    await toEnd(t);
    await snap(t, 'sosnr-end-en');
  });

  for (final (kind, lang, dark) in [
    ('ms', 'en', false), ('ms', 'ar', false), ('ms', 'de', false), ('ms', 'en', true), //
    ('badge', 'en', false), ('badge', 'ar', false), ('badge', 'en', true), //
    ('start', 'en', false), ('start', 'de', false),
  ]) {
    final tag = '$kind-$lang${dark ? '-dark' : ''}';
    testWidgets('celebration, $tag', (t) async {
      final missing = switch (kind) { 'ms' => ['h48', 'h72'], 'badge' => ['d3'], _ => <String>[] };
      await start(t, lang, dark: dark, seen: [for (final id in allIds) if (!missing.contains(id)) id]);
      if (kind == 'start') {
        openParty(t.element(find.byType(TodayPage)),
            title: i18n.t(lang, 'party.start'), sub: i18n.t(lang, 'party.startSub'), art: const PartyArt.sun());
        await t.pump();
      } else {
        await t.pump(const Duration(milliseconds: 900));
        await t.pump();
      }
      expect(find.byKey(const Key('party')), findsOneWidget);
      await snap(t, 'party-$tag');
    });
  }
}
