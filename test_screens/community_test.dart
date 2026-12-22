// Screenshots of the community's frame in the web screenshots' states (shots20.py): the account card, the
// rules and nickname box, and a feed with no posts, to compare with them side by side.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/community/community.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/scope.dart';
import 'package:nafas/ui/shell.dart';

import '../test/support/community_seed.dart';
import '../test/support/fake_firebase.dart';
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

  // Never signed in on this phone; signed in, no nickname yet; joined, and no one has posted.
  final states = <String, (String?, MemoryDb Function())>{
    'signin': (null, MemoryDb.new),
    'join': ('me1', () => seedMock(now)..put('feed/me1', null)),
    'empty': (
      'me1',
      () => MemoryDb()
        ..put('feed/me1', {...mockYassine(now), 'posts': <Object?>[], 'hearts': <Object?>[], 'follow': <Object?>[]})
        ..put('mod/state', mockMod()),
    ),
  };

  for (final (lang, locale, dark) in [
    ('en', const Locale('en', 'GB'), false),
    ('ar', const Locale('ar', 'TN'), false),
    ('de', const Locale('de', 'DE'), false),
    ('fr', const Locale('fr', 'FR'), false),
    ('en', const Locale('en', 'GB'), true),
  ]) {
    for (final MapEntry(key: name, value: (uid, db)) in states.entries) {
      final tag = 'community-$name-$lang${dark ? '-dark' : ''}';
      testWidgets(tag, (t) async {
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
          await s.setItem('nafas.v1', state('started', lang: lang));
          return (s, await PhotoStore.open(dir, s));
        }))!;
        final b = fakeBackend(store, db: db(), uid: uid, clock: () => now);
        final com = Community(connect: () async => b, store: store, clock: () => now);
        addTearDown(com.dispose);
        await t.pumpWidget(
            NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, clock: () => now, community: com));
        for (var i = 0; i < 6; i++) {
          await t.pump();
        }
        NafasScope.read(t.element(find.byType(Shell))).nav.go('community');
        for (var i = 0; i < 6; i++) {
          await t.pump();
        }
        await snap(t, tag);
      });
    }
  }
}
