// Screenshots of the app around its pages: header, sub-page bar and bottom bar, under a phone's
// system bars, in a few languages and both themes.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/router.dart';
import 'package:nafas/ui/scope.dart';
import 'package:nafas/ui/sub_page.dart';
import 'package:nafas/ui/widgets.dart';

import 'fonts.dart';
import 'snap.dart';
import 'temp_dir.dart';
import 'today_states.dart' show allIds;

const now = 1780000000000;

/// Placeholder pages with some cards, so the bottom bar has something under it.
Widget cards(String id) {
  final info = pages[id]!;
  return Builder(
    builder: (context) => NafasPage(
      id: id,
      hero: info.parent == null ? BandHero(title: context.t(info.title), sub: context.t('home.lifeNote')) : null,
      children: [
        for (var i = 0; i < 6; i++)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Panel(children: [Text(context.t('home.saved')), const SizedBox(height: 40)]),
          ),
      ],
    ),
  );
}

void main() {
  late I18n i18n;
  late Formats formats;
  setUpAll(() async {
    await loadAppFonts();
    i18n = await I18n.load();
    formats = await Formats.load();
  });

  for (final (lang, dark, go, scroll) in [
    ('en', false, 'home', 0.0),
    ('en', false, 'home', 900.0),
    ('ar', false, 'progress', 0.0),
    ('de', false, 'me', 0.0),
    ('pt', false, 'community', 0.0),
    ('aeb', true, 'symptoms', 0.0),
    ('en', true, 'health', 300.0),
  ]) {
    final name = 'shell-$go-$lang${dark ? '-dark' : ''}${scroll > 0 ? '-scrolled' : ''}';
    testWidgets(name, (t) async {
      if (dark) t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      t.view.padding = const FakeViewPadding(top: 56, bottom: 48); // a status bar and a gesture bar
      t.view.viewPadding = const FakeViewPadding(top: 56, bottom: 48);
      addTearDown(() {
        t.platformDispatcher.clearPlatformBrightnessTestValue();
        t.view.reset();
      });
      final dir = Directory.systemTemp.createTempSync('nafas_shot');
      addTearDown(() => deleteTestDir(dir));
      final (store, photos) = (await t.runAsync(() async {
        final s = await LocalStore.open(dir);
        await s.setItem('nafas.v1', jsonEncode({
          'profile': {'quitAt': now - 86400000, 'perDay': 12, 'perPack': 20, 'packPrice': 10, 'currency': 'EUR',
            'lang': lang, 'reasons': [], 'updatedAt': now, 'seen': allIds, 'goal': null},
          'events': [],
        }));
        return (s, await PhotoStore.open(dir, s));
      }))!;
      await t.pumpWidget(
          NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, clock: () => now, pageBuilder: cards));
      await t.pumpAndSettle();
      final nav = NafasScope.of(t.element(find.byType(Scaffold))).nav;
      if (go != 'home') {
        if (pages[go]!.parent != null) nav.go(pages[go]!.parent!);
        nav.go(go);
      }
      await t.pumpAndSettle();
      if (scroll > 0) {
        t.state<ScrollableState>(find.byType(Scrollable).last).position.jumpTo(scroll);
        await t.pumpAndSettle();
      }
      await snap(t, name);
    });
  }
}
