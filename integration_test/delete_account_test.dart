// Deleting the community account on a phone, against the Firebase emulators: the real startFirebase and
// Community in a NAFAS_EMU build. A new account joins and shares a post and a story with pictures, then deletes
// itself in Settings with its password: its pictures are gone from Storage, it can't sign in again, and another
// account doesn't see it any more.
// Run (the emulators of tools/firebase-test up, an Android emulator on):
//   flutter test integration_test/delete_account_test.dart --dart-define=NAFAS_EMU=10.0.2.2 -d emulator-5554
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/community/blob_image.dart';
import 'package:nafas/community/community.dart';
import 'package:nafas/community/firebase.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';

import '../test_screens/today_states.dart' show state;

Finder _k(String k) => find.byKey(Key(k));

/// Pumps frames until [done] holds: the emulator without hardware help is slow, so the wait is long.
Future<void> _until(WidgetTester t, bool Function() done, String what,
    {Duration limit = const Duration(minutes: 12)}) async {
  final end = DateTime.now().add(limit);
  while (!done()) {
    if (DateTime.now().isAfter(end)) throw TestFailure('timed out: $what');
    await t.pump(const Duration(milliseconds: 250));
  }
  // ignore: avoid_print
  print('ok   $what');
}

Future<void> _show(WidgetTester t, Finder f) async {
  await _until(t, () => f.evaluate().isNotEmpty, 'shows ${f.describeMatch(Plurality.one)}');
  await Scrollable.ensureVisible(t.element(f), alignment: .5);
  await t.pump(const Duration(milliseconds: 300));
}

/// Scrolls the page down until [f] is built: a page builds only what is near the screen.
Future<void> _scrollTo(WidgetTester t, Finder f) async {
  final page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;
  for (var i = 0; f.evaluate().isEmpty; i++) {
    if (i == 40) throw TestFailure('not on the page: ${f.describeMatch(Plurality.one)}');
    await t.drag(page, const Offset(0, -300));
    await t.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await _show(t, f);
  await t.tap(f);
  await t.pump(const Duration(milliseconds: 300));
}

Future<void> _type(WidgetTester t, Finder f, String words) async {
  await _show(t, f);
  await t.enterText(f, words);
  await t.pump(const Duration(milliseconds: 300));
}

/// What the Storage emulator answers for a picture's public link: 200 while it is there, 404 once deleted.
Future<int> _status(String url) async {
  final c = HttpClient();
  try {
    final res = await (await c.getUrl(Uri.parse(url))).close();
    await res.drain<void>();
    return res.statusCode;
  } finally {
    c.close();
  }
}

final _jpeg = Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3, 4, 0xff, 0xd9]);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('delete my account in Settings: its pictures, docs and sign-in go', (t) async {
    WidgetController.hitTestWarningShouldBeFatal = true;
    t.testTextInput.register();
    final dir = Directory.systemTemp.createTempSync('nafas_delete');
    addTearDown(() => dir.deleteSync(recursive: true));
    final store = await LocalStore.open(dir);
    await store.setItem('nafas.v1', state('started'));
    final photos = await PhotoStore.open(dir, store);
    final (i18n, formats) = await (I18n.load(), Formats.load()).wait;
    BlobImage.dir = dir;
    final com = Community(
        connect: () => startFirebase(store), store: store, clock: () => DateTime.now().millisecondsSinceEpoch);
    await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, community: com));
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final email = 'dalia$stamp@delete.test', other = 'omar$stamp@delete.test', pass = 'delete-pass-1';

    // 1. A new account joins and shares a post and a story with pictures.
    await _tap(t, _k('tab-community'));
    await _until(t, () => com.st == ComState.signin, 'not signed in: the account card',
        limit: const Duration(minutes: 3));
    await _type(t, _k('acEmail'), email);
    await _type(t, _k('acPass'), pass);
    await _tap(t, _k('acGo'));
    await _until(t, () => com.st == ComState.ready && com.mineReady, 'signed up: vault made, own doc read');
    final uid = com.me!;
    await _type(t, _k('cmNick'), 'Dalia');
    await _tap(t, _k('cmJoinBtn'));
    await _until(t, () => com.mine?.nick == 'Dalia', 'joined as Dalia');
    await _until(t, () => com.myDm?.pub != null, 'the messages key is up');
    expect(await com.share(story: false, text: 'Bye soon', picture: () async => _jpeg), isTrue);
    expect(await com.share(story: true, text: 'A story', picture: () async => _jpeg), isTrue);
    final pics = [
      for (final p in com.mine!.posts) ?p.img,
      for (final s in com.mine!.stories) ?s.img,
    ];
    expect(pics, hasLength(2));
    for (final id in pics) {
      expect(await _status(com.blobUrl(id)), 200, reason: 'the picture is up');
    }

    // 2. Me → Settings → Delete my account, with the password.
    await _tap(t, _k('tab-me'));
    await t.pump(const Duration(seconds: 2));
    await _scrollTo(t, _k('row-prefs'));
    await _tap(t, _k('row-prefs'));
    await t.pump(const Duration(seconds: 2));
    await _scrollTo(t, _k('acDel'));
    await _tap(t, _k('acDel'));
    await _type(t, _k('delPass'), pass);
    await _tap(t, _k('delYes'));
    await _until(t, () => com.st == ComState.signin && com.me == null, 'deleted: signed out');
    await _until(t, () => _k('acForm').evaluate().isNotEmpty, 'the account card shows');
    expect(store.getItem('nafas.vault.$uid'), isNull);
    expect(store.getItem('nafas.v1'), state('started'), reason: "the phone's progress stays");

    // 3. Gone from the server: the pictures, the sign-in, the profile and posts.
    for (final id in pics) {
      expect(await _status(com.blobUrl(id)), 404, reason: 'the picture is deleted');
    }
    expect(await com.signIn(email, pass), 'acc.badLogin');
    expect(await com.signUp(other, pass), isNull);
    await _until(t, () => com.st == ComState.ready && com.mineReady, 'another account signed up');
    await t.pump(const Duration(seconds: 3));
    expect(com.people.containsKey(uid), isFalse, reason: 'her profile is gone');
    expect(com.feed.where((p) => p.uid == uid), isEmpty, reason: 'her posts are gone');
    expect(com.storyList().where((p) => p.uid == uid), isEmpty, reason: 'her story is gone');

    // The other account goes the same way (no Settings this time).
    expect(await com.deleteAccount(pass), isNull);
    await _until(t, () => com.st == ComState.signin, 'the other account deleted');
    // ignore: avoid_print
    print('ok');
  }, timeout: const Timeout(Duration(minutes: 60)));
}
