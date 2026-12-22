// Screenshots of the workout player in the web screenshots' states (shots15.py): getting ready, jumping
// jacks 1.1 s in, box breathing 5 s in (its phase: hold), and done; with the boxes of its parts, to
// compare with the web's.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/today.dart';
import 'package:nafas/ui/workout.dart';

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

  /// The app on the web shots' phone, on Today in the 'started' state, with motion (the figure moves).
  Future<void> start(WidgetTester t, String lang) async {
    t.platformDispatcher.localesTestValue = [locales[lang]!];
    t.view.padding = const FakeViewPadding(top: 56, bottom: 48);
    t.view.viewPadding = const FakeViewPadding(top: 56, bottom: 48);
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(720, 1600);
    addTearDown(() {
      t.platformDispatcher.clearLocalesTestValue();
      t.view.reset();
    });
    final dir = Directory.systemTemp.createTempSync('nafas_shot');
    addTearDown(() => deleteTestDir(dir));
    final (store, photos) = (await t.runAsync(() async {
      final s = await LocalStore.open(dir);
      await s.setItem('nafas.v1', state('started', lang: lang));
      return (s, await PhotoStore.open(dir, s));
    }))!;
    await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, clock: () => now));
    await t.pump();
  }

  /// The app goes to the background, so the workout's clock stands still while the pictures are taken.
  Future<void> freeze(WidgetTester t) async {
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    addTearDown(() {
      for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        t.binding.handleAppLifecycleStateChanged(s);
      }
    });
    await t.pump();
  }

  Future<void> skip(WidgetTester t, int n) async {
    for (var i = 0; i < n; i++) {
      await t.tap(find.byKey(const Key('wkSkip')));
      await t.pump();
    }
  }

  /// The boxes of the parts on screen, as x, y, w, h (the web's m15 lines).
  void boxes(WidgetTester t, String name) {
    final out = StringBuffer();
    for (final k in ['wkT', 'wkSub', 'wkClose', 'man', 'wkArc', 'wkName', 'wkSec', 'wkPh', 'wkTx', 'wkNext',
        'wkPause', 'wkSkip', 'wkCount', 'wkFinish']) {
      final f = find.byKey(Key(k));
      if (f.evaluate().isEmpty) continue;
      final r = t.getRect(f.first);
      String n(double v) => '${(v * 10).round() / 10}'.replaceAll(RegExp(r'\.0$'), '');
      out.writeln('#$k ${n(r.left)} ${n(r.top)} ${n(r.width)} ${n(r.height)}');
    }
    File('test_screens/out/$name.txt').writeAsStringSync(out.toString());
  }

  for (final lang in ['en', 'ar', 'de']) {
    for (final kind in ['ready', 'move', 'box', 'done']) {
      testWidgets('workout $kind, $lang', (t) async {
        await start(t, lang);
        openWorkout(t.element(find.byType(TodayPage)), kind == 'move' ? 'craving' : 'anywhere');
        await t.pump();
        await t.pump(); // the clock's first frame
        switch (kind) {
          case 'move':
            await t.pump(const Duration(seconds: 3));
            await t.pump(const Duration(milliseconds: 1100));
          case 'box':
            await t.pump(const Duration(milliseconds: 300));
            await skip(t, 5);
            await t.pump(const Duration(seconds: 5));
          case 'done':
            await t.pump(const Duration(milliseconds: 300));
            await skip(t, 6);
        }
        await freeze(t);
        await t.pump(const Duration(milliseconds: 300));
        boxes(t, 'work-$kind-$lang');
        await snap(t, 'work-$kind-$lang');
      });
    }
  }
}
