// The app on a phone with the web screenshots' system bars, smoke-free for 3 days, with the community on
// in-memory Firebase (tools/mock.js's people by default): what the community's widget tests share.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/community/community.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/router.dart';
import 'package:nafas/ui/scope.dart';
import 'package:nafas/ui/shell.dart';

import '../../test_screens/fonts.dart';
import '../../test_screens/temp_dir.dart';
import '../../test_screens/today_states.dart';
import 'community_seed.dart';
import 'fake_firebase.dart';

late I18n comWords;
late Formats comFormats;

/// The fonts and the words, once per test file (setUpAll).
Future<void> loadCommunityTests() async {
  WidgetController.hitTestWarningShouldBeFatal = true;
  await loadAppFonts();
  comWords = await I18n.load();
  comFormats = await Formats.load();
}

/// The community's clock; [openCommunity] sets it to [now].
var comNow = now;

/// [key] in English.
String comEn(String key, [Map<String, Object?>? vars]) => comWords.t('en', key, vars);

Finder comKey(String k) => find.byKey(Key(k));

/// Each finder finds as its matcher says (matchers can't look inside records).
void expectAll(List<(Finder, Matcher)> l, {String? reason}) {
  for (final (f, m) in l) {
    expect(f, m, reason: reason);
  }
}

class ComApp {
  ComApp(this.c, this.db, this.auth, this.blobs, this.store);

  /// Null without a backend (the community off).
  final Community? c;
  final MemoryDb db;
  final FakeAuth auth;
  final FakeBlobs blobs;
  final LocalStore store;
}

/// The app with the community on [db] (tools/mock.js's people at [now]), [uid] signed in from an earlier
/// visit, in [lang]. [animations] off is the phone's "remove animations"; an empty [bucket] is no Storage.
Future<ComApp> openCommunity(
  WidgetTester t, {
  MemoryDb? db,
  String? uid = 'me1',
  FakeAuth? auth,
  bool backend = true,
  String lang = 'en',
  bool animations = false,
  Map<String, String> stored = const {},
  String bucket = 'nafas-test.firebasestorage.app',
}) async {
  comNow = now;
  t.view.devicePixelRatio = 2;
  t.view.physicalSize = const Size(720, 1600);
  t.view.padding = const FakeViewPadding(top: 56, bottom: 48);
  t.view.viewPadding = const FakeViewPadding(top: 56, bottom: 48);
  t.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: !animations);
  addTearDown(() {
    t.view.reset();
    t.platformDispatcher.clearAccessibilityFeaturesTestValue();
  });
  final dir = Directory.systemTemp.createTempSync('nafas_com');
  addTearDown(() => deleteTestDir(dir));
  final d = db ?? seedMock(now), a = auth ?? FakeAuth(), blobs = FakeBlobs();
  final (store, photos) = (await t.runAsync(() async {
    final s = await LocalStore.open(dir);
    await s.setItem('nafas.v1', state('started', lang: lang));
    for (final MapEntry(:key, :value) in stored.entries) {
      await s.setItem(key, value);
    }
    return (s, await PhotoStore.open(dir, s));
  }))!;
  Community? c;
  if (backend) {
    final b = fakeBackend(store, db: d, auth: a, blobs: blobs, uid: uid, bucket: bucket, clock: () => now);
    c = Community(connect: () async => b, store: store, clock: () => comNow);
    addTearDown(c.dispose);
  }
  await t.pumpWidget(
      NafasApp(store: store, photos: photos, i18n: comWords, formats: comFormats, clock: () => now, community: c));
  await comFlush(t); // the community starts after the first frame
  return ComApp(c, d, a, blobs, store);
}

/// Lets what is under way finish: the fakes answer in microtasks, and opening messages waits a zero-length
/// timer between two people (a frame for the app), which only time passing runs.
Future<void> comFlush(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(Duration.zero);
  }
}

/// Lets what waits on the phone's storage (real files) finish, and what follows it: until [until] holds,
/// by the clock (a disk that is slow to sync, as on a CI machine, takes seconds), else for a few turns.
Future<void> comIo(WidgetTester t, {bool Function()? until}) async {
  final waited = Stopwatch()..start();
  bool more(int i) => until == null ? i < 8 : !until() && waited.elapsed < const Duration(seconds: 10);
  for (var i = 0; more(i); i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await t.pump();
  }
}

NavModel comNav(WidgetTester t) => NafasScope.read(t.element(find.byType(Shell))).nav;

Future<void> comGo(WidgetTester t, String page) async {
  comNav(t).go(page);
  await comFlush(t);
}
