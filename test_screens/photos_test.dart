// Screenshots of the face photos in the web screenshots' states and photos (shots14.py): Today's reminder,
// the photos page and onboarding's selfie, to compare with them side by side.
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
import 'today_states.dart';

/// The photo sets (id, time, `test/fixtures/face<n>.jpg`): one 10 days old; three on days 1, 15 and 39.
final sets = <String, List<(String, int, int)>>{
  'none': [],
  'one': [('ph1', now - 10 * day, 1)],
  'three': [('ph1', richQuit + 2 * hour, 1), ('ph2', richQuit + 14 * day + 3 * hour, 2), ('ph3', now - 2 * day, 3)],
};

void main() {
  late I18n i18n;
  late Formats formats;
  setUpAll(() async {
    await loadAppFonts();
    i18n = await I18n.load();
    formats = await Formats.load();
  });

  for (final (lang, locale, dark, set) in [
    ('en', const Locale('en', 'GB'), false, 'none'),
    ('en', const Locale('en', 'GB'), false, 'one'),
    ('en', const Locale('en', 'GB'), false, 'three'),
    ('ar', const Locale('ar', 'TN'), false, 'three'),
    ('de', const Locale('de', 'DE'), false, 'one'),
    ('en', const Locale('en', 'GB'), true, 'three'),
  ]) {
    final tag = '$set-$lang${dark ? '-dark' : ''}';

    /// The app on the web shots' phone, in the 'rich' state (or none: the intro) with [photos] saved; the
    /// photos are read before anything is drawn.
    Future<NafasScope> start(WidgetTester t, {required bool profile, required List<(String, int, int)> photos}) async {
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
      final (store, kept) = (await t.runAsync(() async {
        final s = await LocalStore.open(dir);
        if (profile) await s.setItem('nafas.v1', state('rich', lang: lang));
        final p = await PhotoStore.open(dir, s);
        for (final (id, at, n) in photos) {
          await p.put(PhotoRec(id: id, at: at, type: 'image/jpeg'), File('test/fixtures/face$n.jpg').readAsBytesSync());
        }
        return (s, p);
      }))!;
      await t.pumpWidget(NafasApp(store: store, photos: kept, i18n: i18n, formats: formats, clock: () => now));
      await t.pump();
      final context = t.element(find.byKey(Key(profile ? 'page-home' : 'intro')));
      for (final p in kept.all()) {
        await t.runAsync(() => precacheImage(FileImage(kept.file(p.id)), context));
      }
      return NafasScope.read(context);
    }

    ScrollPosition scroll(WidgetTester t) => t.state<ScrollableState>(find.byType(Scrollable).first).position;

    testWidgets('Today and the photos page, $tag', (t) async {
      final scope = await start(t, profile: true, photos: sets[set]!);
      // Today scrolled as the web shot: the slip link's bottom 700 px down the screen.
      final slip = find.byKey(const Key('slip'));
      while (slip.evaluate().isEmpty) {
        scroll(t).jumpTo(scroll(t).pixels + 300);
        await t.pump();
      }
      final bottom = t.getRect(slip).bottom + scroll(t).pixels;
      scroll(t).jumpTo((bottom - 700).clamp(0, scroll(t).maxScrollExtent));
      await t.pump();
      await snap(t, 'home-rem-$tag');

      scope.nav.go('photos');
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      for (final y in [0.0, 560.0]) {
        t.view.physicalSize = const Size(720, 1600);
        await t.pump();
        if (y > scroll(t).maxScrollExtent + 560) break;
        scroll(t).jumpTo(y.clamp(0, scroll(t).maxScrollExtent));
        await t.pump();
        await snap(t, 'photos-${y.toInt()}-$tag');
      }
    });

    if (dark) continue;
    testWidgets('onboarding with the selfie, $tag', (t) async {
      // The web shot kept the set's last photo only.
      await start(t, profile: false, photos: [...sets[set]!.reversed.take(1)]);
      Future<void> tap(String k) async {
        await t.ensureVisible(find.byKey(Key(k)));
        await t.pump();
        await t.tap(find.byKey(Key(k)));
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
      }

      await tap('inSkip');
      await tap('obNext');
      await t.enterText(find.byKey(const Key('perDay')), '20');
      await t.enterText(find.byKey(const Key('packPrice')), '10');
      await t.pump();
      await tap('obNext');
      await tap('reason-health');
      await tap('obNext');
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pump();
      await snap(t, 'ob4-$tag');
    });
  }
}
