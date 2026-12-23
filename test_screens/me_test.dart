// Screenshots of Me, the settings and the reasons in the web screenshots' states (shots13.py), to compare
// with them side by side.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/scope.dart';
import 'package:nafas/ui/shell.dart';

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

  for (final (lang, locale, dark, kind) in [
    ('en', const Locale('en', 'GB'), false, 'rich'),
    ('ar', const Locale('ar', 'TN'), false, 'rich'),
    ('de', const Locale('de', 'DE'), false, 'rich'),
    ('en', const Locale('en', 'GB'), true, 'rich'),
    ('en', const Locale('en', 'GB'), false, 'soon'),
    ('en', const Locale('en', 'GB'), false, 'long'),
  ]) {
    final tag = '$kind-$lang${dark ? '-dark' : ''}';
    testWidgets('Me, settings and reasons, $tag', (t) async {
      if (dark) t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      t.platformDispatcher.localesTestValue = [locale];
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
        await s.setItem('nafas.v1', state(kind, lang: lang));
        return (s, await PhotoStore.open(dir, s));
      }))!;
      await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, clock: () => now));
      await t.pump();
      final nav = NafasScope.read(t.element(find.byType(Shell))).nav;
      ScrollPosition scroll() => t.state<ScrollableState>(find.byType(Scrollable).first).position;

      /// The page every 560 px down, as far as it goes (the web shots stop when 560 more is past the end).
      Future<void> pages(String name, {List<double>? at}) async {
        for (final y in at ?? [for (var y = 0.0; y < 6000; y += 560) y]) {
          // Scrolled at the web shots' size (snap leaves the view at another).
          t.view.physicalSize = const Size(720, 1600);
          await t.pump();
          if (at == null && y > 0 && y > scroll().maxScrollExtent + 560) break;
          scroll().jumpTo(y.clamp(0, scroll().maxScrollExtent));
          await t.pump();
          await snap(t, '$name-${y.toInt()}-$tag');
        }
        scroll().jumpTo(0);
        await t.pump();
      }

      for (final page in ['me', 'prefs', 'reasons', 'privacy']) {
        nav.go(page);
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
        await pages(page);
      }
      if (tag != 'rich-en') return;
      // The settings after a save with bad numbers and a restore of something else, then the reset
      // question (as shots13.py).
      nav.go('prefs');
      await t.pump(const Duration(milliseconds: 600));
      Finder key(String k) => find.byKey(Key(k));
      await t.enterText(key('pfPerDay'), '0');
      await t.enterText(key('pfPackPrice'), 'abc');
      await t.pump(const Duration(milliseconds: 400));
      await t.ensureVisible(key('pfSave'));
      await t.pump();
      await t.tap(key('pfSave'));
      await t.pump(const Duration(milliseconds: 400));
      await t.enterText(key('importText'), 'nope');
      await t.pump(const Duration(milliseconds: 400));
      await t.ensureVisible(key('importBtn'));
      await t.pump();
      await t.tap(key('importBtn'));
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pump(const Duration(milliseconds: 400));
      await pages('prefs-errors', at: [0, 560, 1120]);
      t.view.physicalSize = const Size(720, 1600);
      await t.ensureVisible(key('resetBtn'));
      await t.pump();
      await t.tap(key('resetBtn'));
      await t.pump(const Duration(milliseconds: 400));
      await snap(t, 'confirm-$tag');
    });
  }
}
