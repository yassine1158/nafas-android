// Screenshots of the first start after a move that failed: the person's progress is still on the phone;
// they try again or start without it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/migration.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';

import 'fonts.dart';
import 'snap.dart';
import 'temp_dir.dart';

/// A WebView whose reads fail.
class _Failing implements LegacySource {
  @override
  Widget view() => const SizedBox(width: 1, height: 1);

  @override
  Future<LegacyExport?> read() async => null;
}

void main() {
  late I18n i18n;
  late Formats formats;
  setUpAll(() async {
    await loadAppFonts();
    i18n = await I18n.load();
    formats = await Formats.load();
  });

  for (final (lang, locale, dark) in [
    ('en', const Locale('en', 'GB'), false),
    ('ar', const Locale('ar'), false),
    ('aeb', const Locale('aeb', 'TN'), false),
    ('de', const Locale('de', 'DE'), false),
    ('en', const Locale('en', 'GB'), true),
  ]) {
    final tag = '$lang${dark ? '-dark' : ''}';
    testWidgets('the move failed, $tag', (t) async {
      if (dark) t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      t.platformDispatcher.localesTestValue = [locale];
      t.view.padding = const FakeViewPadding(top: 56, bottom: 48);
      t.view.viewPadding = const FakeViewPadding(top: 56, bottom: 48);
      addTearDown(() {
        t.platformDispatcher.clearPlatformBrightnessTestValue();
        t.platformDispatcher.clearLocalesTestValue();
        t.view.reset();
      });
      final dir = Directory.systemTemp.createTempSync('nafas_shot');
      addTearDown(() => deleteTestDir(dir));
      final (store, photos) = (await t.runAsync(() async {
        final s = await LocalStore.open(dir);
        return (s, await PhotoStore.open(dir, s));
      }))!;
      await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, legacy: _Failing()));
      for (var i = 0; i < 50 && find.byKey(const Key('updRetry')).evaluate().isEmpty; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump();
      }
      expect(find.byKey(const Key('updRetry')), findsOneWidget);
      await snap(t, 'move-failed-$tag');
    });
  }
}
