// The community's stories (js/community/stories.js, css/community.css .stories … .sty .plus, #story … .stFt):
// the row of rings on the feed and the full-screen viewer, on in-memory Firebase with the people of
// tools/mock.js and Nour (u4), whose story is an hour old.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/community/blob_image.dart';
import 'package:nafas/community/crypto.dart';
import 'package:nafas/ui/community/people.dart';
import 'package:nafas/ui/community/stories.dart';
import 'package:nafas/ui/icons.dart';
import 'package:nafas/ui/shell.dart';
import 'package:nafas/ui/widgets.dart';

import '../test_screens/today_states.dart';
import 'support/com_app.dart';
import 'support/community_seed.dart';
import 'support/fake_firebase.dart';

/// Sami's run (tools/mock.js): 22 characters.
Map<String, Object?> _stRun() => {'id': 's1', 'at': now - 3 * hour, 'text': 'First run in 5 years 🏃', 'bg': 2};

/// tools/mock.js's people, Sami with [sami] for stories (his run when null), Dr Leila with [leila], me with
/// [mine], and Nour (u4) with one story an hour old: 'Day 3'.
MemoryDb _stDb({List<Object?>? sami, List<Object?> leila = const [], List<Object?> mine = const []}) => seedMock(now)
  ..put('feed/u2', {...mockSami(now), 'stories': sami ?? [_stRun()]})
  ..put('feed/u3', {...mockLeila(now), 'stories': leila})
  ..put('feed/me1', {...mockYassine(now), 'stories': mine})
  ..put('feed/u4', {
    'nick': 'Nour',
    'last': now - hour,
    'bio': '',
    'posts': <Object?>[],
    'replies': <Object?>[],
    'hearts': <Object?>[],
    'stories': [
      {'id': 'n1', 'at': now - hour, 'text': 'Day 3', 'bg': 0},
    ],
    'follow': <Object?>[],
  });

/// The feed with the stories of [db] (_stDb's by default), in [lang].
Future<ComApp> _stOpen(WidgetTester t,
    {MemoryDb? db, String lang = 'en', Map<String, String> stored = const {}}) async {
  final a = await openCommunity(t, db: db ?? _stDb(), lang: lang, stored: stored);
  await comGo(t, 'community');
  return a;
}

Future<void> _stTap(WidgetTester t, String k) async {
  await t.tap(comKey(k));
  await comFlush(t);
}

/// A quick tap on the story, [x] of the way across it from the left.
Future<void> _stAt(WidgetTester t, double x) async {
  final r = t.getRect(comKey('stTap'));
  await t.tapAt(Offset(r.left + r.width * x, r.center.dy));
  await comFlush(t);
}

/// The story on screen (its key), or null when none is.
String? _stShown(WidgetTester t) {
  final shown = [
    for (final e in find.byWidgetPredicate((w) => w.key is ValueKey<String>).evaluate())
      if ((e.widget.key! as ValueKey<String>).value case final k when k.startsWith('st-')) k.substring(3),
  ];
  return shown.isEmpty ? null : shown.single;
}

/// How far each bar is filled, in order.
List<double> _stFills(WidgetTester t) => [
      for (final b in t.widgetList<FractionallySizedBox>(
          find.descendant(of: comKey('stBars'), matching: find.byType(FractionallySizedBox))))
        b.widthFactor!,
    ];

StoryRing _stRing(WidgetTester t, String k) =>
    t.widget<StoryRing>(find.descendant(of: comKey(k), matching: find.byType(StoryRing)));

Finder _stIn(String k, Finder f) => find.descendant(of: comKey(k), matching: f);

/// A published messages key (the pub of `dm/<uid>`).
Map<String, Object?> _dmPubOf(P256Keys k) => {'kty': 'EC', 'crv': 'P-256', 'x': k.pub['x'], 'y': k.pub['y']};

void main() {
  setUpAll(loadCommunityTests);

  testWidgets("the row: you first with +, a ring when unseen, grey when seen, doctors' blue", (t) async {
    final a = await _stOpen(t,
        db: _stDb(leila: [
          {'id': 'l1', 'at': now - 5 * hour, 'text': 'Drink water', 'bg': 0},
        ]),
        stored: {'nafas.seen': '["u4:n1"]'});
    // Me, then doctors, then the ones not seen yet, then the newest; 76 px apart from the page's margin, under
    // the bar, the filter under them (css .stories, .sty).
    expect([for (final k in ['me', 'u3', 'u2', 'u4']) t.getRect(comKey('sty-$k')).left], [18, 106, 194, 282]);
    final ring = t.getRect(_stIn('sty-u2', find.byType(StoryRing)));
    expect((ring.left, ring.top, ring.width, ring.height), (197, 99, 70, 70));
    expect(t.getRect(comKey('cmStories')).top, 97);
    expect(t.getRect(comKey('cmFilter')).top, closeTo(203.6, .5));
    expect([for (final u in ['u3', 'u2', 'u4']) (_stRing(t, 'sty-$u').unseen, _stRing(t, 'sty-$u').doctor)],
        [(true, true), (true, false), (false, false)]);
    expect(t.getSize(_stIn('sty-u2', find.byType(ComAvatar))), const Size(58, 58));
    // Mine: no story up, my picture as big as the ring, a +, "Your story".
    expectAll([
      (_stIn('sty-me', find.byType(StoryRing)), findsNothing),
      (_stIn('sty-me', find.text('Your story')), findsOneWidget),
      (_stIn('sty-u3', find.text('Dr Leila')), findsOneWidget),
      (_stIn('sty-u4', find.text('Nour')), findsOneWidget),
    ]);
    expect(t.getSize(_stIn('sty-me', find.byType(ComAvatar))), const Size(70, 70));
    final plus = t.getRect(_stIn('sty-me', find.byKey(const Key('styPlus'))));
    expect((plus.left, plus.top, plus.width, plus.height), (67, 145, 26, 26));
    expect(t.getSemantics(comKey('sty-u2')).label, 'Sami');

    // The + makes a story.
    await _stTap(t, 'sty-me');
    expect((comNav(t).current, a.c!.newPost.kind), ('create', 'story'));
    await comGo(t, 'community');

    // Nothing can be written: the others' stories, not mine.
    a.db.refuseOnce('feed/');
    final heart = a.c!.toggleHeart('u2:p1');
    await comFlush(t);
    expect((await heart, a.c!.ro), (false, true));
    expectAll([(comKey('sty-me'), findsNothing), (comKey('sty-u2'), findsOneWidget)]);
    expect(t.getRect(comKey('sty-u3')).left, 18);
  });

  testWidgets(
      'a text story lasts 4.5 s + 35 ms a character (at most 12 s), a photo 6 s, then the next one, '
      'then the next person, then it closes', (t) async {
    await _stOpen(t,
        db: _stDb(sami: [
          _stRun(),
          {'id': 's2', 'at': now - 150 * minute, 'text': '', 'img': 'u2_pic9', 'bg': 0},
          {'id': 's3', 'at': now - 2 * hour, 'text': 'a' * 200, 'bg': 5},
        ]));
    // Nour's is the newest: first.
    await _stTap(t, 'sty-u4');
    expect(_stShown(t), 'u4:n1');
    // 'Day 3': 4.5 s + 5 × 35 ms.
    await t.pump(const Duration(milliseconds: 4600));
    expect(_stShown(t), 'u4:n1');
    expect(_stFills(t), [closeTo(4600 / 4675, .001)]);
    await t.pump(const Duration(milliseconds: 100));
    expect(_stShown(t), 'u2:s1', reason: 'then the next person');
    expect(_stFills(t), [0, 0, 0]);
    // His run: 4.5 s + 22 × 35 ms.
    await t.pump(const Duration(milliseconds: 5200));
    expect(_stShown(t), 'u2:s1');
    expect(_stFills(t)[0], closeTo(5200 / 5270, .001));
    await t.pump(const Duration(milliseconds: 100));
    expect(_stShown(t), 'u2:s2', reason: 'his next');
    expect(_stFills(t), [1, 0, 0]);
    // A picture: 6 s.
    final img = t.widget<Image>(_stIn('st-u2:s2', find.byType(Image)));
    expect((img.image as BlobImage).id, 'u2_pic9');
    await t.pump(const Duration(milliseconds: 5950));
    expect(_stShown(t), 'u2:s2');
    await t.pump(const Duration(milliseconds: 100));
    expect(_stShown(t), 'u2:s3');
    expect(_stFills(t), [1, 1, 0]);
    // 200 characters, the most a story holds: 11.5 s.
    await t.pump(const Duration(milliseconds: 11450));
    expect(_stShown(t), 'u2:s3');
    await t.pump(const Duration(milliseconds: 100));
    expect((_stShown(t), comNav(t).current), (null, 'community'), reason: 'no one after him: closed');
  });

  for (final lang in ['en', 'ar']) {
    testWidgets('a tap on the start third goes back, elsewhere forward (mirrored in Arabic); a hold pauses ($lang)',
        (t) async {
      final rtl = lang == 'ar';
      // [f] of the way across from the start side.
      double from(double f) => rtl ? 1 - f : f;
      await _stOpen(t,
          lang: lang,
          db: _stDb(sami: [
            _stRun(),
            {'id': 's2', 'at': now - 2 * hour, 'text': 'Week 2', 'bg': 1},
          ]));
      // Nour's first (the newest), then Sami.
      await _stTap(t, 'sty-u2');
      expect(_stShown(t), 'u2:s1');
      await _stAt(t, from(.4));
      expect(_stShown(t), 'u2:s2', reason: 'past the start third: forward');
      await _stAt(t, from(.3));
      expect(_stShown(t), 'u2:s1', reason: 'the start third: back');
      await _stAt(t, from(.1));
      expect(_stShown(t), 'u4:n1', reason: 'back from his first: the person before, from their first');
      await _stAt(t, from(.9));
      expect(_stShown(t), 'u2:s1', reason: 'forward: his first not seen, or his first');
      // The arrows: right goes forward, left back; the other way round in Arabic.
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await comFlush(t);
      expect(_stShown(t), rtl ? 'u4:n1' : 'u2:s2');
      await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await comFlush(t);
      expect(_stShown(t), 'u2:s1');

      // A hold pauses, and is not a tap.
      final g = await t.startGesture(t.getCenter(comKey('stTap')));
      await t.pump(const Duration(seconds: 3));
      expect(_stFills(t), [0, 0]);
      await g.up();
      await t.pump(const Duration(seconds: 1));
      expect(_stShown(t), 'u2:s1');
      expect(_stFills(t)[0], closeTo(1000 / 5270, .001));
    });
  }

  testWidgets('time stands still while the app is away', (t) async {
    await _stOpen(t);
    await _stTap(t, 'sty-u4');
    await t.pump(const Duration(seconds: 2));
    expect(_stFills(t), [closeTo(2000 / 4675, .001)]);
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await t.pump(const Duration(seconds: 30));
    expect(_stShown(t), 'u4:n1');
    expect(_stFills(t)[0], closeTo(2000 / 4675, .001));
    for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await t.pump();
    await t.pump(const Duration(milliseconds: 2600));
    expect(_stShown(t), 'u4:n1');
    await t.pump(const Duration(milliseconds: 100));
    expect(_stShown(t), 'u2:s1');
  });

  testWidgets('seen marks are saved', (t) async {
    final a = await _stOpen(t,
        db: _stDb(sami: [
          _stRun(),
          {'id': 's2', 'at': now - 30 * minute, 'text': 'Week 2', 'bg': 1},
        ]));
    List<double> lefts() => [for (final k in ['u2', 'u4']) t.getRect(comKey('sty-$k')).left];
    expect(lefts(), [106, 194], reason: 'both new, his the newest');
    await _stTap(t, 'sty-u2');
    expect(_stShown(t), 'u2:s1');
    await _stTap(t, 'stClose');
    await comIo(t);
    expect(jsonDecode(a.store.getItem('nafas.seen')!), ['u2:s1']);
    expect(_stRing(t, 'sty-u2').unseen, isTrue, reason: 'one of his is still new');

    // Again: from his first not seen.
    await _stTap(t, 'sty-u2');
    expect(_stShown(t), 'u2:s2');
    await _stTap(t, 'stClose');
    await comIo(t);
    expect(jsonDecode(a.store.getItem('nafas.seen')!), ['u2:s1', 'u2:s2']);
    expect(_stRing(t, 'sty-u2').unseen, isFalse);
    expect(lefts(), [194, 106], reason: 'all seen: after the new ones');
  });

  testWidgets('a reply goes as a message: ↩ c.storyReply: text, and says c.sent', (t) async {
    final u2 = p256Generate();
    final a = await _stOpen(t, db: _stDb()..put('dm/u2', {'pub': _dmPubOf(u2), 'out': <Object?>[]}));
    await comIo(t);
    await _stTap(t, 'sty-u2');
    final box = _stIn('stReply', find.byType(EditableText));
    expect(find.text('Reply to Sami…'), findsOneWidget);
    bool focused() => t.state<EditableTextState>(box).widget.focusNode.hasFocus;

    // Nothing to send: back to the box.
    await _stTap(t, 'stSend');
    expect(focused(), isTrue);
    expect(a.c!.convos(), isEmpty);
    // The story waits while you write.
    await t.enterText(box, '  Nice run!  ');
    await t.pump(const Duration(seconds: 20));
    expect(_stShown(t), 'u2:s1');
    await _stTap(t, 'stSend');
    final c = a.c!.convos().single;
    expect((c.uid, a.c!.textOf(c.msgs.single)), ('u2', '↩ Replied to your story: Nice run!'));
    expect(_stIn('toast', find.text(comEn('c.sent'))), findsOneWidget);
    expect((t.state<EditableTextState>(box).widget.controller.text, focused()), ('', false));
    // And then it goes on, from where it was.
    await t.pump(const Duration(seconds: 1));
    expect(_stFills(t), [closeTo(1000 / 5270, .001)]);
  });

  testWidgets("the heart toggles the story's key", (t) async {
    final a = await _stOpen(t);
    await _stTap(t, 'sty-u2');
    List<Object?> hearts() => a.db.raw('feed/me1')!['hearts']! as List<Object?>;
    Svg icon() => t.widget<Svg>(_stIn('stLike', find.byType(Svg)));
    expect((t.widget<Pressable>(comKey('stLike')).toggled, icon().source), (false, Glyph.heartLine));
    await _stTap(t, 'stLike');
    expect(hearts(), ['u2:p1', 'u2:s1']);
    expect((t.widget<Pressable>(comKey('stLike')).toggled, icon().source, icon().color),
        (true, Glyph.heartFull, const Color(0xFFFF3040)));
    await _stTap(t, 'stLike');
    expect(hearts(), ['u2:p1']);
    expect((t.widget<Pressable>(comKey('stLike')).toggled, icon().color), (false, const Color(0xFFFFFFFF)));
  });

  testWidgets('my own story: delete drops its picture', (t) async {
    final a = await _stOpen(t,
        db: _stDb(mine: [
          {'id': 'y1', 'at': now - 2 * hour, 'text': 'One week!', 'img': 'me1_pic7', 'bg': 4},
        ]));
    a.blobs.files['u/me1/pic7'] = Uint8List(4);
    expect(_stRing(t, 'sty-me').unseen, isTrue);
    await _stTap(t, 'sty-me');
    expect(_stShown(t), 'me1:y1');
    // Mine: delete, and nothing to reply.
    expectAll([
      (comKey('stDel'), findsOneWidget),
      (comKey('stReply'), findsNothing),
      (comKey('stLike'), findsNothing),
      (_stIn('stTap', find.text('One week!')), findsOneWidget),
    ]);
    expect((t.widget<Image>(_stIn('st-me1:y1', find.byType(Image))).image as BlobImage).id, 'me1_pic7');
    expect(t.getSemantics(comKey('stDel')).label, comEn('prog.delete'));
    await _stTap(t, 'stDel');
    expect(a.db.raw('feed/me1')!['stories'], isEmpty);
    expect(a.blobs.files, isEmpty);
    expect(_stShown(t), isNull);
    expect(_stIn('toast', find.text(comEn('toast.deleted'))), findsOneWidget);
    expect(_stIn('sty-me', find.byType(StoryRing)), findsNothing, reason: 'the + makes a new one');
  });

  testWidgets('Back and × close it', (t) async {
    final a = await _stOpen(t);
    // A post's ring opens its writer's stories.
    expect(t.getSemantics(comKey('ring-u2:p1')).label, 'Sami');
    await _stTap(t, 'ring-u2:p1');
    expect(_stShown(t), 'u2:s1');
    await t.binding.handlePopRoute();
    await comFlush(t);
    expect((_stShown(t), comNav(t).current), (null, 'community'), reason: 'Back closed the story, not the page');

    await _stTap(t, 'sty-u2');
    expect(t.getSemantics(comKey('stClose')).label, comEn('sos.close'));
    await _stTap(t, 'stClose');
    expect(_stShown(t), isNull);
    // A keyboard's Escape.
    await _stTap(t, 'sty-u2');
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await comFlush(t);
    expect(_stShown(t), isNull);

    // Their picture: their profile.
    await _stTap(t, 'sty-u2');
    await _stTap(t, 'stUser');
    expect((_stShown(t), comNav(t).current, a.c!.viewUser), (null, 'person', 'u2'));
    // Someone with no story up: their profile.
    await comGo(t, 'community');
    unawaited(openStory(t.element(find.byType(Shell)), 'u3'));
    await comFlush(t);
    expect((_stShown(t), comNav(t).current, a.c!.viewUser), (null, 'person', 'u3'));
  });
}
