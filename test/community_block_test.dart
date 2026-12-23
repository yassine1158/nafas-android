// Blocking someone: from a post's menu, a profile, a chat and a story, the question first; what is gone after,
// the note on their profile, and the list in Settings that brings them back.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nafas/ui/community/stories.dart';
import 'package:nafas/ui/router.dart';
import 'package:nafas/ui/shell.dart';

import '../test_screens/today_states.dart';
import 'support/com_app.dart';
import 'support/community_seed.dart';

Future<void> _tap(WidgetTester t, String k) async {
  await Scrollable.ensureVisible(t.element(comKey(k)), alignment: .5);
  await t.pump();
  await t.tap(comKey(k));
  await comFlush(t);
}

/// The app on the community's feed, on a phone tall enough for every post to be on screen.
Future<ComApp> _feed(WidgetTester t, {Map<String, String> stored = const {}}) async {
  final a = await openCommunity(t, stored: stored);
  t.view.physicalSize = const Size(720, 16000);
  await comGo(t, 'community');
  return a;
}

BuildContext _app(WidgetTester t) => t.element(find.byType(Shell));

String _blockedSami() => jsonEncode({
      'u2': {'n': 'Sami', 'at': now},
    });

void main() {
  setUpAll(loadCommunityTests);

  testWidgets("a post's menu blocks its author, after asking", (t) async {
    final a = await _feed(t);
    expect(comKey('post-u2:p1'), findsOneWidget);

    // No: nothing happens.
    await _tap(t, 'menu-u2:p1');
    await _tap(t, 'pmBlock');
    expectAll([
      (find.text(comEn('blk.askT', {'name': 'Sami'})), findsOneWidget),
      (find.text(comEn('blk.ask')), findsOneWidget),
    ]);
    await _tap(t, 'blkNo');
    expectAll([(comKey('blkAskT'), findsNothing), (comKey('post-u2:p1'), findsOneWidget)]);
    expect(a.c!.isBlocked('u2'), isFalse);

    // Yes: their posts and stories are gone, I don't follow them, and the phone keeps it.
    await _tap(t, 'menu-u2:p1');
    await _tap(t, 'pmBlock');
    await _tap(t, 'blkYes');
    expectAll([
      (comKey('blkAskT'), findsNothing),
      (comKey('post-u2:p1'), findsNothing),
      (comKey('post-u2:p2'), findsNothing),
      (comKey('sty-u2'), findsNothing),
      (find.text(comEn('blk.done', {'name': 'Sami'})), findsOneWidget),
    ]);
    expect(a.c!.following('u2'), isFalse);
    expect(jsonDecode(a.store.getItem('nafas.blocked')!), {
      'u2': {'n': 'Sami', 'at': now},
    });

    // My own posts have no Block.
    await _tap(t, 'menu-me1:m1');
    expect(comKey('pmBlock'), findsNothing);
  });

  testWidgets("blocking on the post's own page goes back to the feed", (t) async {
    await _feed(t);
    openPost(_app(t), 'u2:p1');
    await comFlush(t);
    expect(comNav(t).current, 'post');
    await _tap(t, 'menu-u2:p1');
    await _tap(t, 'pmBlock');
    await _tap(t, 'blkYes');
    expectAll([(comKey('poGone'), findsNothing), (comKey('post-u2:p2'), findsNothing)]);
    expect(comNav(t).current, 'community');
  });

  testWidgets("a blocked person's profile says so, and Unblock brings them back", (t) async {
    final a = await _feed(t);
    openUser(_app(t), 'u2');
    await comFlush(t);
    expect(comKey('uTabs'), findsOneWidget);

    await _tap(t, 'pMore');
    expect(find.text('Sami'), findsWidgets);
    await _tap(t, 'paBlock');
    await _tap(t, 'blkYes');
    expectAll([
      (comKey('uBlocked'), findsOneWidget),
      (comKey('uGone'), findsNothing),
      (comKey('uTabs'), findsNothing),
      (find.descendant(of: comKey('subT'), matching: find.text('Sami'), matchRoot: true), findsOneWidget),
    ]);
    expect(comNav(t).current, 'person', reason: 'stays on their page');

    // The ⋯ unblocks too.
    await _tap(t, 'pMore');
    await _tap(t, 'paUnblock');
    expectAll([(comKey('uBlocked'), findsNothing), (comKey('uTabs'), findsOneWidget)]);
    expect(find.text(comEn('blk.undone', {'name': 'Sami'})), findsOneWidget);

    // And the note's button.
    await _tap(t, 'pMore');
    await _tap(t, 'paBlock');
    await _tap(t, 'blkYes');
    await _tap(t, 'uUnblock');
    expectAll([(comKey('uBlocked'), findsNothing), (comKey('uTabs'), findsOneWidget)]);
    expect(a.c!.isBlocked('u2'), isFalse);

    // Mine has no ⋯.
    await comGo(t, 'user');
    expect(comKey('pMore'), findsNothing);
  });

  testWidgets('blocking from a chat goes back to the inbox, without them', (t) async {
    final a = await openCommunity(t, stored: {'nafas.dmRead': chatReadAt(now)});
    seedChats(a.db, now);
    await comFlush(t);
    await comGo(t, 'inbox');
    expectAll([(comKey('in-u2'), findsOneWidget), (comKey('in-u3'), findsOneWidget)]);
    openChat(_app(t), 'u2');
    await comFlush(t);

    await _tap(t, 'pMore');
    await _tap(t, 'paBlock');
    await _tap(t, 'blkYes');
    expect(comNav(t).current, 'inbox');
    expectAll([(comKey('in-u2'), findsNothing), (comKey('in-u3'), findsOneWidget)]);
    expect(a.c!.dmUnread(), 0, reason: "Sami's two unread went with him");
  });

  testWidgets("blocking from a story closes it; the story waits while it's asked", (t) async {
    await _feed(t);
    expect(comKey('sty-u2'), findsOneWidget);
    unawaited(openStory(_app(t), 'u2'));
    await comFlush(t);
    expect(find.byType(StoryViewer), findsOneWidget);
    final shown = find.byKey(const ValueKey('st-u2:s1'));
    expect(shown, findsOneWidget);

    await t.tap(comKey('stMore'));
    await comFlush(t);
    expect(comKey('paBlock'), findsOneWidget);
    // Twenty seconds with the question open: the story is still there under it.
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expectAll([(shown, findsOneWidget), (comKey('paBlock'), findsOneWidget)]);

    await t.tap(comKey('paBlock'));
    await comFlush(t);
    await t.tap(comKey('blkYes'));
    await comFlush(t);
    await t.pump(const Duration(milliseconds: 400));
    expectAll([(find.byType(StoryViewer), findsNothing), (comKey('sty-u2'), findsNothing)]);
  });

  testWidgets('my own story has no ⋯', (t) async {
    final a = await _feed(t);
    expect(await a.c!.share(story: true, text: 'Mine', bg: 1), isTrue);
    await comFlush(t);
    unawaited(openStory(_app(t), 'me1'));
    await comFlush(t);
    expectAll([(comKey('stDel'), findsOneWidget), (comKey('stMore'), findsNothing)]);
  });

  testWidgets('Settings lists the people blocked; Unblock brings them back', (t) async {
    final a = await openCommunity(t, stored: {'nafas.blocked': _blockedSami()});
    await comGo(t, 'prefs');
    expectAll([
      (comKey('blkPanel'), findsOneWidget),
      (find.descendant(of: comKey('blk-u2'), matching: find.text('Sami')), findsOneWidget),
      (find.text(comEn('blk.title')), findsOneWidget),
    ]);
    await _tap(t, 'unblock-u2');
    expectAll([(comKey('blkPanel'), findsNothing), (find.text(comEn('blk.undone', {'name': 'Sami'})), findsOneWidget)]);
    expect(a.c!.isBlocked('u2'), isFalse);
    await comGo(t, 'community');
    expect(comKey('post-u2:p1'), findsOneWidget);
  });

  testWidgets('Settings has no blocked list while no one is blocked', (t) async {
    await openCommunity(t);
    await comGo(t, 'prefs');
    expect(comKey('blkPanel'), findsNothing);
  });
  testWidgets("a profile's ⋯ reports them; a story's ⋯ reports the story or them", (t) async {
    final a = await _feed(t);
    openUser(_app(t), 'u2');
    await comFlush(t);
    await _tap(t, 'pMore');
    expectAll([
      (find.text(comEn('com.reportPerson', {'name': 'Sami'})), findsOneWidget),
      (comKey('paReportStory'), findsNothing),
    ]);
    await _tap(t, 'paReport');
    expect(a.db.raw('reports/me1'), {
      'keys': ['u2:_person'],
      'at': now,
    });
    expect(find.text(comEn('com.reported')), findsOneWidget);
    expect(comNav(t).current, 'person');

    await comGo(t, 'community');
    unawaited(openStory(_app(t), 'u2'));
    await comFlush(t);
    await t.tap(comKey('stMore'));
    await comFlush(t);
    expect(find.text(comEn('com.reportStory')), findsOneWidget);
    await t.tap(comKey('paReportStory'));
    await comFlush(t);
    expect(a.db.raw('reports/me1')!['keys'], ['u2:_person', 'u2:s1']);
    expect(find.byType(StoryViewer), findsOneWidget, reason: 'a report keeps the story open');
  });
}
