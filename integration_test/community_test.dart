// The community on a phone against the Firebase emulators, side by side with the web app: the real
// startFirebase and Community in a NAFAS_EMU build. tools/firebase-test/cross.cjs clears the emulators, starts
// the web app (account W) and this test (account F), and each waits for what the other wrote:
//   F signs up, joins, posts; cheers and answers W's post; reads W's message and answers it; signs out;
//   F's phone then signs in as W (a vault and a messages key the web app made): W's messages open; signs out.
// Run: node tools/firebase-test/cross.cjs (see tools/firebase-test/README.md).
import 'dart:io';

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

// What cross.cjs writes and reads: keep the two files the same.
const _wEmail = 'wafa@cross.test', _wPass = 'cross-pass-w1', _wNick = 'Wafa';
const _fEmail = 'fares@cross.test', _fPass = 'cross-pass-f1', _fNick = 'Fares';
const _wPost = 'Salam from the web 🌿', _fPost = 'Salam from the phone 💪';
const _fReply = 'Bravo from the phone', _wMsg = 'Ahla Fares, from the web', _fMsg = 'Choukran Wafa, from the phone';

Finder _k(String k) => find.byKey(Key(k));

/// The words under [f], as a person reads them: line breaks (a balanced post breaks its lines) are spaces.
String _words(WidgetTester t, Finder f) => t
    .widgetList<RichText>(find.descendant(of: f, matching: find.byType(RichText), matchRoot: true))
    .map((r) => r.text.toPlainText())
    .join(' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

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

/// Waits for [f], then scrolls it to the middle of the page: clear of the community bar at the top and of the
/// tabs at the bottom, which stay over the page.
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

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the community with the web app, on the same emulators', (t) async {
    // A tap that would land on something else (a bar over the page) is a failure, not a warning.
    WidgetController.hitTestWarningShouldBeFatal = true;
    t.testTextInput.register();
    final dir = Directory.systemTemp.createTempSync('nafas_cross');
    addTearDown(() => dir.deleteSync(recursive: true));
    final store = await LocalStore.open(dir);
    await store.setItem('nafas.v1', state('started'));
    final photos = await PhotoStore.open(dir, store);
    final (i18n, formats) = await (I18n.load(), Formats.load()).wait;
    BlobImage.dir = dir;
    final com = Community(
        connect: () => startFirebase(store), store: store, clock: () => DateTime.now().millisecondsSinceEpoch);
    await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, community: com));

    bool readable(String uid, List<String> all) {
      final c = com.convos().where((c) => c.uid == uid).firstOrNull;
      return c != null && all.every((w) => c.msgs.any((m) => com.textOf(m) == w));
    }

    Future<void> chatShows(String uid, List<String> all) async {
      await _tap(t, _k('cm-inbox'));
      await _tap(t, _k('in-$uid'));
      await _until(t, () => all.every((w) => _words(t, _k('chMsgs')).contains(w)), 'the chat shows $all');
    }

    // Settings → the account → Sign out. Each page keeps where it was scrolled to: wait for the page to come
    // in, then find the row lower down if it is not there yet.
    Future<void> signOut(String uid) async {
      await _tap(t, _k('tab-me'));
      await t.pump(const Duration(seconds: 2));
      await _scrollTo(t, _k('row-prefs'));
      await _tap(t, _k('row-prefs'));
      await t.pump(const Duration(seconds: 2));
      await _scrollTo(t, _k('acOut'));
      await _tap(t, _k('acOut'));
      await _until(t, () => com.st == ComState.signin && com.me == null, 'signed out');
      await _until(t, () => store.getItem('nafas.vault.$uid') == null, 'the vault key is gone from the phone');
      await _until(t, () => _k('acForm').evaluate().isNotEmpty, 'the account card shows');
    }

    // 1. F: a new account, a nickname, a post.
    await _tap(t, _k('tab-community'));
    await _until(t, () => com.st == ComState.signin, 'not signed in: the account card',
        limit: const Duration(minutes: 3));
    await _type(t, _k('acEmail'), _fEmail);
    await _type(t, _k('acPass'), _fPass);
    await _tap(t, _k('acGo'));
    await _until(t, () => com.st == ComState.ready && com.mineReady, 'F signed up: vault made, own doc read');
    final fId = com.me!;
    await _type(t, _k('cmNick'), _fNick);
    await _tap(t, _k('cmJoinBtn'));
    await _until(t, () => com.mine?.nick == _fNick, 'F joined as $_fNick');
    await _until(t, () => com.myDm?.pub != null, "F's messages key is up");
    await _tap(t, _k('cm-create'));
    await _type(t, _k('crText'), _fPost);
    await _tap(t, _k('crGo'));
    await _until(t, () => com.mine!.posts.any((p) => p.text == _fPost), "F's post is up");

    // 2. W's post, made by the web app: in the feed; a cheer and a reply.
    await _tap(t, _k('cm-community'));
    await _until(t, () => com.feed.any((p) => p.uid != fId && p.text == _wPost), "W's post is in the feed",
        limit: const Duration(minutes: 20));
    final wPost = com.feed.firstWhere((p) => p.uid != fId && p.text == _wPost), wId = wPost.uid, key = wPost.key;
    await _scrollTo(t, _k('pText-$key'));
    await _until(t, () => _words(t, _k('pText-$key')) == _wPost, "the feed shows W's words");
    await _until(t, () => _words(t, _k('who-$key')).contains(_wNick), "the feed shows W's nickname");
    await _tap(t, _k('heart-$key'));
    await _until(t, () => com.mine!.hearts.contains(key) && com.items[key]?.hearts == 1, "F cheered W's post");
    await _tap(t, _k('reply-$key'));
    await _type(t, find.descendant(of: _k('rpF-$key'), matching: find.byType(TextField)), _fReply);
    await _tap(t, _k('rpGo-$key'));
    await _until(t, () => com.mine!.replies.any((r) => r.to == key && r.text == _fReply), 'F answered W');

    // 3. W's message, sealed by the web app: it opens; F answers it.
    await _until(t, () => readable(wId, [_wMsg]), "W's message opens", limit: const Duration(minutes: 20));
    await chatShows(wId, [_wMsg]);
    await _type(t, _k('chIn'), _fMsg);
    await _tap(t, _k('chSend'));
    await _until(t, () => readable(wId, [_wMsg, _fMsg]), 'F sent the answer');
    await _until(t, () => _words(t, _k('chMsgs')).contains(_fMsg), 'the chat shows the answer');

    // 4. Signed out, then in as W: the vault and the messages key the web app made open; W's messages too.
    await signOut(fId);
    await _tap(t, _k('acMode-in'));
    await _type(t, _k('acEmail'), _wEmail);
    await _type(t, _k('acPass'), _wPass);
    await _tap(t, _k('acGo'));
    await _until(t, () => com.st == ComState.ready && com.me == wId && com.mine?.nick == _wNick,
        'signed in as W, made by the web app');
    await _until(t, () => com.items[key]?.hearts == 1 && com.items[key]!.replies.any((r) => r.text == _fReply),
        "W's post has F's cheer and reply");
    await _until(t, () => readable(fId, [_wMsg, _fMsg]), "W's messages open with the web app's key");
    await chatShows(fId, [_wMsg, _fMsg]);
    await signOut(wId);
    // ignore: avoid_print
    print('ok');
  }, timeout: const Timeout(Duration(minutes: 90)));
}
