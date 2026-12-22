// The community's feed and a post's page (js/community/feed.js, css/community.css .feed … .bigHeart): how a
// post looks, cheering, its menu, comments and replies, the filters, read-only, and a post that is gone,
// on in-memory Firebase with the people of tools/mock.js.
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/community/blob_image.dart';
import 'package:nafas/ui/community/people.dart';
import 'package:nafas/ui/community/post_card.dart';
import 'package:nafas/ui/icons.dart';
import 'package:nafas/ui/router.dart';
import 'package:nafas/ui/shell.dart';
import 'package:nafas/ui/theme.dart';
import 'package:nafas/ui/widgets.dart';

import '../test_screens/today_states.dart';
import 'support/com_app.dart';
import 'support/community_seed.dart';
import 'support/fake_firebase.dart';

/// What the Text keyed [k] says, as read out: without its pictures, nor the marks that space its words.
String _plain(WidgetTester t, String k) =>
    t.widget<Text>(comKey(k)).textSpan?.toPlainText(includePlaceholders: false) ?? t.widget<Text>(comKey(k)).data!;

/// Where the comment keyed [k] draws its time (its last words), on the screen.
Rect _timeBox(WidgetTester t, String k) {
  final p = t.renderObject<RenderParagraph>(find.descendant(of: comKey(k), matching: find.byType(RichText)));
  final all = p.text.toPlainText(includeSemanticsLabels: false);
  var when = '';
  p.text.visitChildren((s) {
    if (s is TextSpan && s.text != null) when = s.text!;
    return true;
  });
  final boxes = p.getBoxesForSelection(TextSelection(baseOffset: all.length - when.length, extentOffset: all.length));
  return MatrixUtils.transformRect(
      p.getTransformTo(null), boxes.map((b) => b.toRect()).reduce((a, b) => a.expandToInclude(b)));
}

/// Whether [f] holds a widget that says [s].
Finder _says(Finder f, String s) => find.descendant(of: f, matching: find.text(s, findRichText: true));

bool _focusedIn(WidgetTester t, String k) =>
    t.state<EditableTextState>(find.descendant(of: comKey(k), matching: find.byType(EditableText))).widget.focusNode
        .hasFocus;

TextEditingController _field(WidgetTester t, String k) =>
    t.widget<EditableText>(find.descendant(of: comKey(k), matching: find.byType(EditableText))).controller;

/// Taps [k], in the middle of the screen: clear of the bars.
Future<void> _tap(WidgetTester t, String k) async {
  await _centre(t, k);
  await t.tap(comKey(k));
  await comFlush(t);
}

Future<void> _centre(WidgetTester t, String k) async {
  await Scrollable.ensureVisible(t.element(comKey(k)), alignment: .5);
  await t.pump();
}

/// The app on the community's feed, on a phone tall enough for every post to be on screen.
Future<ComApp> _feed(WidgetTester t, {MemoryDb? db, bool animations = false, String lang = 'en'}) async {
  final f = await openCommunity(t, db: db, animations: animations, lang: lang);
  t.view.physicalSize = const Size(720, 16000);
  await comGo(t, 'community');
  return f;
}

/// The posts on the page, top to bottom.
List<String> _posts(WidgetTester t) {
  final cards = find.byType(PostCard).evaluate().toList()
    ..sort((a, b) => t.getTopLeft(find.byWidget(a.widget)).dy.compareTo(t.getTopLeft(find.byWidget(b.widget)).dy));
  return [for (final e in cards) (e.widget as PostCard).post.key];
}

bool? _pressed(WidgetTester t, String k) => t.widget<Pressable>(comKey(k)).toggled;

/// What the button with key [k] tells a screen reader (its Semantics with a label).
SemanticsProperties _sem(WidgetTester t, String k) => t
    .widgetList<Semantics>(find.descendant(of: comKey(k), matching: find.byType(Semantics)))
    .firstWhere((s) => s.properties.label != null)
    .properties;

Color? _iconColour(WidgetTester t, String k) =>
    t.widget<Svg>(find.descendant(of: comKey(k), matching: find.byType(Svg))).color;

Map<String, Object?> _mine(ComApp f) => f.db.raw('feed/me1')!;

/// Each value is as its matcher says (matchers can't look inside records).
void _all(List<(Object?, Object?)> l) {
  for (final (actual, matcher) in l) {
    expect(actual, matcher);
  }
}

void main() {
  setUpAll(loadCommunityTests);

  testWidgets('a text post shows its name, badge, day, mood, colour and size like the web', (t) async {
    final db = seedMock(now);
    db.put('feed/u2', {
      ...mockSami(now),
      'posts': [
        ...mockSami(now)['posts']! as List,
        {'id': 'p3', 'at': now - 40 * hour, 'text': 'Rough one.', 'mood': 'hard'},
      ],
    });
    final f = await _feed(t, db: db);
    final c = f.c!;

    // PG by the post's key, the warm one on a hard day (data.js bgOf).
    CssLinearGradient pg(int from, int to) => CssLinearGradient(140, colors: [Color(from), Color(to)]);
    expect(postBackground(c.items['u2:p1']!), pg(0xFF0F9B8E, 0xFF5FD3A6));
    expect(postBackground(c.items['me1:m1']!), pg(0xFFFF6A5C, 0xFFFFB347));
    expect(postBackground(c.items['u3:d1']!), pg(0xFFE8325F, 0xFFFF9A6B));
    expect(postBackground(c.items['u2:p3']!), pg(0xFFC2185B, 0xFFFF7262));
    // fsOf: by the number of characters, clamped to the screen's width.
    expect([for (final n in [49, 50, 119, 120, 259, 260]) postFontSize('x' * n, 360)], [
      closeTo(25.2, 1e-9),
      20,
      20,
      17,
      17,
      15,
    ]);
    expect([for (final n in [10, 100, 200]) postFontSize('x' * n, 600)], [34, closeTo(26, 1e-9), closeTo(21, 1e-9)]);
    expect([for (final n in [10, 100, 200]) postFontSize('x' * n, 300)], [24, 20, 17]);
    expect(postFontSize('🏃' * 49, 360), closeTo(25.2, 1e-9), reason: 'characters, not UTF-16 units');

    // Sami's post: his story ring, his name, the day, no badge; the media the phone's whole width, 4:5.
    final post = comKey('post-u2:p1');
    expectAll([
      (_says(post, 'Day 12'), findsOneWidget),
      (find.descendant(of: post, matching: find.byType(StoryRing)), findsOneWidget),
      (find.descendant(of: comKey('who-u2:p1'), matching: find.byType(VerifiedBadge)), findsNothing),
      (find.descendant(of: comKey('post-me1:m1'), matching: find.byType(StoryRing)), findsNothing),
    ]);
    expect(_plain(t, 'who-u2:p1'), 'Sami');
    expect(t.widget<StoryRing>(find.descendant(of: post, matching: find.byType(StoryRing))).unseen, isTrue);
    final who = t.widget<Text>(comKey('who-u2:p1')).style!;
    expect((who.fontSize, who.fontWeight, who.height), (15, FontWeight.w700, 1.3));
    // Under the stories row: 106.6 px high on the web (305.6 and 253.6), 107 here (its names' line is 16 px).
    expect(t.getRect(comKey('pM-u2:p1')), const Rect.fromLTWH(0, 306, 360, 450));
    expect(t.getRect(comKey('ring-u2:p1')), const Rect.fromLTWH(18, 254, 44, 44));
    final media = t.widget<DecoratedBox>(comKey('pM-u2:p1')).decoration as BoxDecoration;
    expect(media.gradient, postBackground(c.items['u2:p1']!));
    final words = t.widget<BalancedText>(comKey('pText-u2:p1'));
    expect((words.data, words.style.fontSize, words.style.fontWeight, words.style.color), (
      'Day 12 without smoking. The mornings are the hardest, but coffee tastes better now.',
      20,
      FontWeight.w600,
      const Color(0xFFFFFFFF),
    ));
    // text-shadow: 0 2px 16px rgba(0,0,0,.18): a sigma of 8, as CSS blurs it.
    expect(words.style.shadows,
        [const Shadow(color: Color(0x2E000000), offset: Offset(0, 2), blurRadius: 7.5 / .57735)]);
    // The mood, at the media's bottom start.
    expect(_plain(t, 'mt-u2:p1'), 'Proud');
    final mood = t.getRect(comKey('mood-u2:p1'));
    expect((mood.left, mood.bottom), (14, 306 + 450 - 14));
    expect(t.widget<BalancedText>(comKey('pText-me1:m1')).style.fontSize, closeTo(25.2, 1e-9));

    // A hard day: the warm colour and its word.
    await _centre(t, 'pM-u2:p3');
    expect(_plain(t, 'mt-u2:p3'), 'Hard day');

    // On a wide screen the media stays inside the column, with round corners.
    t.view.physicalSize = const Size(1400, 1600);
    await t.pump();
    await _centre(t, 'pM-u2:p1');
    final wide = t.getRect(comKey('pM-u2:p1'));
    expect((wide.left, wide.width, wide.height), (75, 550, 687.5));
    expect((t.widget<DecoratedBox>(comKey('pM-u2:p1')).decoration as BoxDecoration).borderRadius,
        const BorderRadius.all(Radius.circular(8)));
  });

  testWidgets("a doctor's post: white card and the Doctor label", (t) async {
    final f = await _feed(t);
    await _centre(t, 'pM-u3:d1');
    // The verified name and speciality, and a follow button: I don't follow Dr Leila.
    expect(_plain(t, 'who-u3:d1'), 'Dr Leila');
    expect(find.descendant(of: comKey('who-u3:d1'), matching: find.byType(VerifiedBadge)), findsOneWidget);
    expect(_says(comKey('post-u3:d1'), 'Pulmonology'), findsOneWidget);
    final media = t.widget<DecoratedBox>(comKey('pM-u3:d1')).decoration as BoxDecoration;
    expect(media.gradient, const CssLinearGradient(160, colors: [Color(0xFFFFFFFF), Color(0xFFE3ECFF)]));
    final words = t.widget<BalancedText>(comKey('pText-u3:d1')).style;
    _all([(words.color, const Color(0xFF0B1533)), (words.shadows, isNull)]);
    // "Verified doctor" with the badge, at the top start; the mood at the bottom.
    expect(_says(comKey('drT-u3:d1'), 'Verified doctor'), findsOneWidget);
    final label = t.getRect(comKey('drT-u3:d1'));
    final box = t.getRect(comKey('pM-u3:d1'));
    expect((label.left, label.top - box.top), (14, 14));
    final badge =
        t.widget<VerifiedBadge>(find.descendant(of: comKey('drT-u3:d1'), matching: find.byType(VerifiedBadge)));
    expect((badge.size, badge.color), (18, const Color(0xFF1846D1)));
    expect(_plain(t, 'mt-u3:d1'), 'Tip');

    await _tap(t, 'fol-u3:d1');
    expect([for (final x in _mine(f)['follow']! as List) (x as Map)['u']], ['u2', 'u3']);
    expect(comKey('fol-u3:d1'), findsNothing, reason: 'followed: the button goes');
    expect(comKey('fol-u2:p1'), findsNothing, reason: 'Sami is followed already');
    expect(comKey('fol-me1:m1'), findsNothing, reason: 'not on my own posts');
  });

  testWidgets('double tap cheers (never un-cheers) and pops a heart; the heart button toggles', (t) async {
    final f = await _feed(t, animations: true);
    await _centre(t, 'pM-u3:d1');
    await t.pumpAndSettle();
    final at = t.getCenter(comKey('pM-u3:d1'));
    Future<void> doubleTap() async {
      await t.tapAt(at);
      await t.pump(const Duration(milliseconds: 120));
      await t.tapAt(at);
      await comFlush(t);
    }

    List<Object?> hearts() => _mine(f)['hearts']! as List;
    expect(_plain(t, 'lkN-u3:d1'), '1 cheers');
    await doubleTap();
    expect(hearts(), ['u2:p1', 'u3:d1']);
    expect(_plain(t, 'lkN-u3:d1'), '2 cheers');
    expect(t.getCenter(comKey('bigHeart')), at);
    expect(t.getSize(comKey('bigHeart')), const Size(110, 110));
    await t.pump(const Duration(milliseconds: 960));
    expect(comKey('bigHeart'), findsNothing);
    expect((_pressed(t, 'heart-u3:d1'), _iconColour(t, 'heart-u3:d1')), (true, const Color(0xFFFF3040)));
    expect(_sem(t, 'heart-u3:d1').label, 'Support');

    // Again: still cheered, nothing written, the heart pops all the same.
    await t.pump(const Duration(seconds: 1));
    final writes = f.db.writes.length;
    await doubleTap();
    _all([(hearts(), ['u2:p1', 'u3:d1']), (f.db.writes.length, writes)]);
    expect(comKey('bigHeart'), findsOneWidget);
    await t.pump(const Duration(seconds: 1));

    // The button takes the cheer back, and gives it again.
    await _tap(t, 'heart-u3:d1');
    _all([(hearts(), ['u2:p1']), (_pressed(t, 'heart-u3:d1'), false), (_plain(t, 'lkN-u3:d1'), '1 cheers')]);
    expect(_iconColour(t, 'heart-u3:d1'), NafasColors.light.ink);
    await _tap(t, 'heart-u3:d1');
    expect(hearts(), ['u2:p1', 'u3:d1']);

    // With animations off, no heart pops; the cheer still counts.
    await _tap(t, 'heart-u3:d1');
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    await t.pump(const Duration(seconds: 1));
    await doubleTap();
    _all([(hearts(), ['u2:p1', 'u3:d1']), (comKey('bigHeart'), findsNothing)]);
    await t.pump(const Duration(seconds: 1)); // the double tap's own timers
  });

  testWidgets('the menu: delete mine (and its picture), report another\'s, share copies "text\\n— name · Nafas", '
      'view profile', (t) async {
    final db = seedMock(now)
      ..put('feed/me1', {
        ...mockYassine(now),
        'posts': [
          {'id': 'm2', 'at': now - 60000, 'text': 'My lungs thank me', 'img': 'me1_pic1', 'mood': 'proud'},
          ...mockYassine(now)['posts']! as List,
        ],
      });
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final f = await _feed(t, db: db);
    f.blobs.files['u/me1/pic1'] = Uint8List(4);

    // My picture post: the picture, the mood over it, the words under it after my name.
    final img = t.widget<Image>(find.descendant(of: comKey('pM-me1:m2'), matching: find.byType(Image)));
    expect((img.image as BlobImage).id, 'me1_pic1');
    expect(_plain(t, 'mt-me1:m2'), 'Proud');
    expect(comKey('pText-me1:m2'), findsNothing);
    expect(_plain(t, 'cap-me1:m2'), 'YassineMy lungs thank me', reason: 'the name, then the words 4 px after');

    // Another's post: report, share, their profile.
    await _tap(t, 'menu-u2:p1');
    _all([(_sem(t, 'menu-u2:p1').label, 'More'), (_sem(t, 'menu-u2:p1').expanded, isTrue)]);
    final menu = comKey('pMenu-u2:p1');
    expectAll([
      (_says(menu, 'Report'), findsOneWidget),
      (_says(menu, 'Share'), findsOneWidget),
      (_says(menu, 'View profile'), findsOneWidget),
      (comKey('pmDel'), findsNothing),
    ]);
    // Under the menu button, at the column's end, over the media.
    final r = t.getRect(menu);
    expect((r.top - t.getRect(comKey('ring-u2:p1')).top, r.right, r.width), (48, 342, 210));
    await _tap(t, 'pmShare');
    expect(copied,
        'Day 12 without smoking. The mornings are the hardest, but coffee tastes better now.\n— Sami · Nafas');
    expectAll([(find.text('Copied'), findsOneWidget), (menu, findsNothing)]);

    await _tap(t, 'menu-u2:p1');
    await _tap(t, 'pmReport');
    expect(f.db.raw('reports/me1'), {'keys': ['u2:p1'], 'at': now});
    expect(find.text(comEn('com.reported')), findsOneWidget);

    // A tap anywhere else closes the menu, and does what it does.
    await _tap(t, 'menu-u2:p1');
    await _tap(t, 'save-u2:p1');
    _all([(menu, findsNothing), (f.c!.isSaved('u2:p1'), isTrue)]);
    // Back closes it first (nav.js closeLayer).
    await _tap(t, 'menu-u2:p1');
    await t.binding.handlePopRoute();
    await comFlush(t);
    _all([(menu, findsNothing), (comNav(t).current, 'community')]);

    await _tap(t, 'menu-u2:p1');
    await _tap(t, 'pmUser');
    expect((comNav(t).current, f.c!.viewUser), ('person', 'u2'));
    await comGo(t, 'community');

    // Mine: delete (and its picture), share; not report, not my profile.
    await _tap(t, 'menu-me1:m2');
    expectAll(
        [(comKey('pmReport'), findsNothing), (comKey('pmUser'), findsNothing), (comKey('pmShare'), findsOneWidget)]);
    await _tap(t, 'pmDel');
    expect([for (final p in _mine(f)['posts']! as List) (p as Map)['id']], ['m1']);
    expect(f.blobs.files.containsKey('u/me1/pic1'), isFalse);
    expectAll([(find.text('Deleted'), findsOneWidget), (comKey('post-me1:m2'), findsNothing)]);

    // Deleting on the post's own page goes back to the feed.
    openPost(t.element(find.byType(Shell)), 'me1:m1');
    await comFlush(t);
    expect(comNav(t).current, 'post');
    await _tap(t, 'menu-me1:m1');
    await _tap(t, 'pmDel');
    _all([(comNav(t).current, 'community'), (_mine(f)['posts'], isEmpty)]);
  });

  testWidgets('comments: the last two, then "view all n" opens the post page', (t) async {
    final db = seedMock(now)
      ..put('feed/me1', {
        ...mockYassine(now),
        'replies': [
          {'id': 'q1', 'to': 'u2:p2', 'at': now - 10 * hour, 'text': 'Same here.'},
        ],
      });
    final f = await _feed(t, db: db);
    await _centre(t, 'vall-u2:p2');
    // Four comments: "view all 4", then the last two, oldest first.
    expect(_says(comKey('vall-u2:p2'), 'View all 4 comments'), findsOneWidget);
    expectAll([
      (comKey('cmt-u3:r2'), findsNothing),
      (comKey('cmt-u3:r3'), findsNothing),
      (comKey('cmt-u3:r4'), findsOneWidget),
      (comKey('cmt-me1:q1'), findsOneWidget),
    ]);
    expect(t.getTopLeft(comKey('cmt-u3:r4')).dy, lessThan(t.getTopLeft(comKey('cmt-me1:q1')).dy));
    // The name, the badge for a doctor, the words, how long ago; a flag for another's, a bin for mine.
    expect(_plain(t, 'cmtT-u3:r4'), 'Dr Leila Chewing gum helps too. 18 hr ago');
    expect(find.descendant(of: comKey('cmtT-u3:r4'), matching: find.byType(VerifiedBadge)), findsOneWidget);
    // The time keeps to the last word, as on the web (nothing between them there to break at): "too." goes down
    // with it, the time after it (web: x 52.2), not alone at the start of the next line.
    final ago = _timeBox(t, 'cmtT-u3:r4'), words = t.getRect(comKey('cmtT-u3:r4'));
    _all([(ago.left, moreOrLessEquals(52.2, epsilon: 2)), (ago.top - words.top, greaterThan(20))]);
    expect((_sem(t, 'cmtX-u3:r4').label, _sem(t, 'cmtX-me1:q1').label), ('Report', 'Delete'));
    // Comments on a post with two or fewer: all, no "view all".
    expect(comKey('vall-me1:m1'), findsNothing);

    await _tap(t, 'vall-u2:p2');
    expect((comNav(t).current, f.c!.viewPost), ('post', 'u2:p2'));
    expectAll([
      for (final k in ['cmt-u3:r2', 'cmt-u3:r3', 'cmt-u3:r4', 'cmt-me1:q1']) (comKey(k), findsOneWidget),
      (comKey('vall-u2:p2'), findsNothing),
      (comKey('rpF-u2:p2'), findsOneWidget),
    ], reason: "a post's page has every comment and the reply box");

    await _tap(t, 'cmtX-me1:q1');
    _all([(_mine(f)['replies'], isEmpty), (comKey('cmt-me1:q1'), findsNothing)]);
    await _tap(t, 'cmtX-u3:r2');
    expect(f.db.raw('reports/me1'), {'keys': ['u3:r2'], 'at': now});
  });

  testWidgets("a comment's time: 8 px after its last word, whichever way each of them reads", (t) async {
    await _feed(t, lang: 'ar');
    // Sami's and Dr Leila's words read left to right, their times right to left. The web's times: x 231.7 on the
    // first line, then 101.2 and 92.2 on the second.
    for (final (k, left, line) in [('cmtT-u2:r1', 231.7, 0), ('cmtT-u3:r3', 101.2, 1), ('cmtT-u3:r4', 92.2, 1)]) {
      final box = _timeBox(t, k), words = t.getRect(comKey(k));
      _all([(box.left, moreOrLessEquals(left, epsilon: 2)), ((box.top - words.top) ~/ 21.75, line)]);
    }
  });

  testWidgets('the reply box reads the way its words do; empty, the way the page does', (t) async {
    // As the web's dir="auto", but for the empty box, which the web reads left to right and so puts the Arabic
    // hint at the far side.
    await _feed(t, lang: 'ar');
    await _tap(t, 'reply-u2:p1');
    final box = find.descendant(of: comKey('rpF-u2:p1'), matching: find.byType(EditableText));
    TextDirection dir() => t.state<EditableTextState>(box).renderEditable.textDirection;
    expect(dir(), TextDirection.rtl);
    await t.enterText(box, 'Bravo Sami');
    await t.pump();
    expect(dir(), TextDirection.ltr);
    await t.enterText(box, '12 برافو');
    await t.pump();
    expect(dir(), TextDirection.rtl);
  });

  testWidgets('a reply: cleaned to 300, 5 s apart, the typed text kept while the feed redraws', (t) async {
    final f = await _feed(t);
    expect(comKey('rpF-u2:p1'), findsNothing);
    await _tap(t, 'reply-u2:p1');
    expect(comKey('addC-u2:p1'), findsNothing);
    expect(_focusedIn(t, 'rpF-u2:p1'), isTrue);
    await t.enterText(find.descendant(of: comKey('rpF-u2:p1'), matching: find.byType(EditableText)), 'Bra');
    await t.pump();

    // A new post at the top and new cheers: the box keeps what was typed, and the focus.
    f.db.put('feed/u3', {
      ...mockLeila(now),
      'last': now,
      'hearts': ['u2:p1', 'me1:m1'],
      'posts': [
        {'id': 'd2', 'at': now - 1000, 'text': 'Sleep helps.'},
        ...mockLeila(now)['posts']! as List,
      ],
    });
    await comFlush(t);
    expect(_posts(t).first, 'u3:d2');
    _all([(_field(t, 'rpF-u2:p1').text, 'Bra'), (_focusedIn(t, 'rpF-u2:p1'), isTrue)]);
    // Away and back: still open, with what was typed.
    await comGo(t, 'explore');
    await comGo(t, 'community');
    expect(_field(t, 'rpF-u2:p1').text, 'Bra');

    // Nothing but spaces: nothing sent, the box keeps the focus.
    await t.enterText(find.descendant(of: comKey('rpF-u2:p1'), matching: find.byType(EditableText)), '   ');
    await _tap(t, 'rpGo-u2:p1');
    _all([(_mine(f)['replies'], isEmpty), (_focusedIn(t, 'rpF-u2:p1'), isTrue)]);

    // Sent cleaned (no control or direction marks, no spaces around), with the keyboard's send.
    await t.enterText(find.descendant(of: comKey('rpF-u2:p1'), matching: find.byType(EditableText)),
        '  \u202eBravo Sami\u0007  ');
    await t.testTextInput.receiveAction(TextInputAction.send);
    await comFlush(t);
    final sent = (_mine(f)['replies']! as List).single as Map;
    expect((sent['to'], sent['text'], sent['at']), ('u2:p1', 'Bravo Sami', now));
    expect(_mine(f)['last'], now);
    expectAll([(comKey('rpF-u2:p1'), findsNothing), (comKey('cmt-me1:${sent['id']}'), findsOneWidget)]);

    // Another within 5 s: "wait", nothing sent; 5 s on it goes, cut to 300.
    await _tap(t, 'reply-u2:p1');
    await t.enterText(find.descendant(of: comKey('rpF-u2:p1'), matching: find.byType(EditableText)), 'y' * 400);
    expect(_field(t, 'rpF-u2:p1').text, 'y' * 300);
    comNow = now + 4999;
    await _tap(t, 'rpGo-u2:p1');
    _all([((_mine(f)['replies']! as List).length, 1), (find.text(comEn('com.wait')), findsOneWidget)]);
    comNow = now + 5000;
    await _tap(t, 'rpGo-u2:p1');
    expect(((_mine(f)['replies']! as List).first as Map)['text'], 'y' * 300);
  });

  testWidgets('filters: all, following (with mine), doctors (with the note), saved', (t) async {
    final f = await _feed(t);
    // Not stretched: each as wide as its word.
    final filter = t.getRect(comKey('cmFilter'));
    expect((filter.left, filter.top), (18, 204), reason: 'under the stories row (203.6 on the web)');
    expect(t.getSize(comKey('f-all')).width, lessThan(60));
    expect((_pressed(t, 'f-all'), _pressed(t, 'f-follow')), (true, false));
    expect(_posts(t), ['u2:p1', 'me1:m1', 'u3:d1', 'u2:p2']);
    expect(t.getTopLeft(comKey('post-u2:p1')).dy, filter.bottom, reason: 'the posts right under the filter');

    await _tap(t, 'f-follow');
    _all([(_posts(t), ['u2:p1', 'me1:m1', 'u2:p2']), (comKey('cmDrNote'), findsNothing)]);
    await _tap(t, 'f-dr');
    _all([(_posts(t), ['u3:d1']), (_plain(t, 'cmDrNote'), comEn('dr.note'))]);
    expect(t.getTopLeft(comKey('cmDrNote')).dy, filter.bottom);
    await _tap(t, 'f-saved');
    _all([(_posts(t), isEmpty), (_plain(t, 'cmEmpty'), comEn('com.empty'))]);

    await _tap(t, 'f-all');
    await _tap(t, 'save-u2:p2');
    _all([(_pressed(t, 'save-u2:p2'), true), (f.store.getItem('nafas.saved'), '["u2:p2"]')]);
    await _tap(t, 'f-saved');
    expect(_posts(t), ['u2:p2']);
    await _tap(t, 'save-u2:p2');
    _all([(_posts(t), isEmpty), (f.store.getItem('nafas.saved'), '[]')]);
  });

  testWidgets('read-only: no cheering, no commenting', (t) async {
    final f = await _feed(t);
    expect(comKey('chat-u2:p1'), findsOneWidget, reason: "another's post: a message button");
    expect(comKey('share-me1:m1'), findsOneWidget, reason: 'mine: share');
    f.db.refuseOnce('feed/');
    await _tap(t, 'heart-u2:p2');
    _all([(f.c!.ro, isTrue), (find.text(comEn('com.readOnly')), findsWidgets)]);
    for (final k in ['u2:p1', 'me1:m1', 'u3:d1', 'u2:p2']) {
      expect(t.widget<Pressable>(comKey('heart-$k')).onTap, isNull, reason: k);
      expectAll([
        (comKey('reply-$k'), findsNothing),
        (comKey('addC-$k'), findsNothing),
        (comKey('rpF-$k'), findsNothing),
        (comKey('chat-$k'), findsNothing),
        (comKey('share-$k'), findsOneWidget),
        (comKey('fol-$k'), findsNothing),
      ], reason: k);
    }
    expect(comKey('cmtX-u3:r4'), findsNothing, reason: 'no reporting');
    await _tap(t, 'menu-u2:p1');
    expectAll(
        [(comKey('pmReport'), findsNothing), (comKey('pmShare'), findsOneWidget), (comKey('pmUser'), findsOneWidget)]);
  });

  testWidgets('a post that is gone: c.gone', (t) async {
    final f = await _feed(t);
    final shell = t.element(find.byType(Shell));
    openPost(shell, 'u2:nope');
    await comFlush(t);
    expect((comNav(t).current, _plain(t, 'poGone')), ('post', comEn('c.gone')));

    // Open, then taken down by its author.
    openPost(shell, 'u2:p1');
    await comFlush(t);
    expect(comKey('post-u2:p1'), findsOneWidget);
    f.db.put('feed/u2', {
      ...mockSami(now),
      'posts': [(mockSami(now)['posts']! as List)[1]],
    });
    await comFlush(t);
    _all([(comKey('post-u2:p1'), findsNothing), (_plain(t, 'poGone'), comEn('c.gone'))]);
  });

  testWidgets('a post page before the community is ready says what to do', (t) async {
    await openCommunity(t, uid: null);
    openPost(t.element(find.byType(Shell)), 'u2:p1');
    await comFlush(t);
    expect(_plain(t, 'poWait'), comEn('acc.first'));
  });
}
