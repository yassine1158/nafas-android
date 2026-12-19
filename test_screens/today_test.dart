// Screenshots of Today, the money page, the "I smoked" and goal windows and the toast after a slip, in the
// web screenshots' states (shots9.py), to compare with them side by side.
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
    ('en', const Locale('en', 'GB'), false, 'started'),
    ('ar', const Locale('ar', 'TN'), false, 'started'),
    ('de', const Locale('de', 'DE'), false, 'started'),
    ('en', const Locale('en', 'GB'), true, 'started'),
    ('en', const Locale('en', 'GB'), false, 'soon'),
    ('en', const Locale('en', 'GB'), false, 'long'),
    ('en', const Locale('en', 'GB'), false, 'pledged'),
    ('ar', const Locale('ar', 'TN'), false, 'pledged'),
  ]) {
    final tag = '$kind-$lang${dark ? '-dark' : ''}';
    testWidgets('Today and money, $tag', (t) async {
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

      /// The page at 0, 560 and 1120 px down, as far as it goes (the web shots stop when 560 more is past
      /// the end).
      Future<void> pages(String name) async {
        for (final y in [0.0, 560.0, 1120.0]) {
          // Scrolled at the web shots' size (snap leaves the view at another).
          t.view.physicalSize = const Size(720, 1600);
          await t.pump();
          if (y > 0 && y > scroll().maxScrollExtent + 560) break;
          scroll().jumpTo(y.clamp(0, scroll().maxScrollExtent));
          await t.pump();
          await snap(t, '$name-${y.toInt()}-$tag');
        }
        scroll().jumpTo(0);
        await t.pump();
      }

      Future<void> tap(String key) async {
        // The page builds what is far below only when it comes near.
        if (find.byKey(Key(key)).evaluate().isEmpty) {
          await t.scrollUntilVisible(find.byKey(Key(key)), 300, scrollable: find.byType(Scrollable).first);
        }
        await t.ensureVisible(find.byKey(Key(key)));
        await t.pump();
        await t.tap(find.byKey(Key(key)));
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
      }

      await pages('today');
      if ((kind == 'started' || kind == 'soon') && !dark || tag == 'started-en-dark') {
        nav.go('money');
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
        await pages('money');
        if (kind == 'started' && !dark) {
          await tap('goalEdit');
          FocusManager.instance.primaryFocus?.unfocus();
          await t.pump();
          await snap(t, 'goal-dlg-$tag');
          await tap('goalCancel');
        }
        nav.back();
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
      }
      if (kind == 'started') {
        await tap('slip');
        await tap('slipPlus');
        await tap('trig-stress');
        await snap(t, 'slip-dlg-$tag');
        await tap('slipSave');
        await snap(t, 'slip-toast-$tag');
      }
    });
  }
}
