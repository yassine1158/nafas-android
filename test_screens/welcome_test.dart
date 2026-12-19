// Screenshots of the first screens: the intro's slides, the language and currency pickers and the
// onboarding steps, under a phone's system bars, in a few languages and both themes.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/scope.dart';

import 'fonts.dart';
import 'snap.dart';
import 'temp_dir.dart';

const now = 1780000000000;

void main() {
  late I18n i18n;
  late Formats formats;
  setUpAll(() async {
    await loadAppFonts();
    i18n = await I18n.load();
    formats = await Formats.load();
  });

  /// The app with nothing saved, on a phone in [locale], pictures still (as with less motion).
  Future<void> start(WidgetTester t, Locale locale, {bool dark = false}) async {
    if (dark) t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    t.platformDispatcher.localesTestValue = [locale];
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    t.view.padding = const FakeViewPadding(top: 56, bottom: 48); // a status bar and a gesture bar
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
      return (s, await PhotoStore.open(dir, s));
    }))!;
    await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, clock: () => now));
    await t.pump();
    await t.runAsync(() => precacheImage(const AssetImage('assets/img/breathe.jpg'), t.element(find.byKey(const Key('intro')))));
    await t.pump();
  }

  Future<void> tap(WidgetTester t, String key) async {
    await t.ensureVisible(find.byKey(Key(key)));
    await t.pump();
    await t.tap(find.byKey(Key(key)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
  }

  Future<void> type(WidgetTester t, String key, String text) async {
    await t.enterText(find.byKey(Key(key)), text);
    await t.pump();
  }

  /// Leaves the keyboard's focus, so no cursor shows.
  Future<void> unfocus(WidgetTester t) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pump();
  }

  for (final (lang, locale, dark) in [
    ('en', const Locale('en', 'GB'), false),
    ('ar', const Locale('ar', 'TN'), false),
    ('de', const Locale('de', 'DE'), false),
    ('en', const Locale('en', 'GB'), true),
  ]) {
    final tag = '$lang${dark ? '-dark' : ''}';
    testWidgets('intro $tag', (t) async {
      await start(t, locale, dark: dark);
      if (lang == 'ar') {
        await tap(t, 'introLang');
        await snap(t, 'intro-lang-$tag');
        await t.tapAt(const Offset(4, 4)); // the backdrop closes it
        await t.pump(const Duration(milliseconds: 600));
      }
      for (var i = 0; i < 6; i++) {
        if (i > 0) await tap(t, 'inNext');
        if (dark && i != 1 && i != 3) continue;
        await snap(t, 'intro-$i-$tag');
      }
    });

    testWidgets('onboarding $tag', (t) async {
      await start(t, locale, dark: dark);
      await tap(t, 'inSkip');
      await tap(t, 'quitPick');
      await snap(t, 'ob-1-$tag');
      await tap(t, 'obNext');
      await tap(t, 'obNext'); // nothing typed: the errors
      await unfocus(t);
      await snap(t, 'ob-2-errors-$tag');
      await type(t, 'perDay', '20');
      await type(t, 'packPrice', '10');
      await unfocus(t);
      await snap(t, 'ob-2-$tag');
      await tap(t, 'currency');
      await unfocus(t);
      await snap(t, 'ob-currency-$tag');
      await t.tapAt(const Offset(4, 4));
      await t.pump(const Duration(milliseconds: 600));
      await tap(t, 'obNext');
      await tap(t, 'reason-health');
      await tap(t, 'reason-money');
      final appLang = NafasScope.of(t.element(find.byKey(const Key('ob')))).store.lang; // ar-TN: Tunisian
      await type(t, 'ownReason', i18n.t(appLang, 'reason.kids'));
      await tap(t, 'ownAdd');
      await unfocus(t);
      await snap(t, 'ob-3-$tag');
      await tap(t, 'obNext');
      await snap(t, 'ob-4-$tag');
    });
  }
}
