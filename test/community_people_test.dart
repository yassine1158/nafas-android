// Profiles (js/community/profile.js), the followers and following lists and the edit window, explore
// (explore.js) and activity (activity.js), measured against the web pages (shots24.py, tools/mock.js's people).
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:nafas/community/pictures.dart';
import 'package:nafas/ui/community/people.dart';
import 'package:nafas/ui/community/post_card.dart';
import 'package:nafas/ui/pickers.dart';
import 'package:nafas/ui/router.dart';
import 'package:nafas/ui/shell.dart';
import 'package:nafas/ui/widgets.dart';

import '../test_screens/today_states.dart';
import 'support/com_app.dart';
import 'support/community_seed.dart';

/// [r] is the web's box [l, t, w, h], to within [tol] px (the web's line heights are not whole pixels).
void _ppNear(Rect r, List<double> web, {double tol = 1}) {
  final [l, t, w, h] = web;
  expect([r.left, r.top, r.width, r.height], [closeTo(l, tol), closeTo(t, tol), closeTo(w, tol), closeTo(h, tol)]);
}

Rect _ppRect(WidgetTester t, String k) => t.getRect(comKey(k));

/// The words under [k], without the marks that only space them.
String _ppText(WidgetTester t, String k) => t
    .widgetList<RichText>(find.descendant(of: comKey(k), matching: find.byType(RichText)))
    .map((r) => r.text.toPlainText())
    .join('|')
    .replaceAll(RegExp('[\u200E\u200F\u2060\uFFFC]'), '');

/// Taps [k], once it is in the middle of the screen: clear of the bars.
Future<void> _ppTap(WidgetTester t, String k) async {
  await Scrollable.ensureVisible(t.element(comKey(k)), alignment: .5);
  await t.pump();
  await t.tap(comKey(k));
  await comFlush(t);
}

Future<void> _ppOpenUser(WidgetTester t, String uid) async {
  openUser(t.element(find.byType(Shell)), uid);
  await comFlush(t);
}

/// Lets what runs for real (a JPEG made in another isolate) finish, and what follows it, until [done].
Future<void> _ppWork(WidgetTester t, bool Function() done) async {
  for (var i = 0; i < 400 && !done(); i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await t.pump();
  }
  await comFlush(t);
  expect(done(), isTrue, reason: 'the work never finished');
}

String _ppToast(WidgetTester t) =>
    t.widget<Text>(find.descendant(of: comKey('toast'), matching: find.byType(Text)).first).data ?? '';

Map<String, Object?> _ppMine(ComApp a) => a.db.raw('feed/me1')!;

/// A [w] x [h] photo, as the phone's picker gives one.
Uint8List _ppJpg(int w, int h, int shade) =>
    img.encodeJpg(img.Image(width: w, height: h)..clear(img.ColorRgb8(shade, 90, 40)));

/// The phone's picture picker gives [give]'s photos, one per pick.
List<int> _ppPicker(List<Uint8List> give) {
  final asked = <int>[];
  final old = phonePicker;
  addTearDown(() => phonePicker = old);
  phonePicker = (max, source) async {
    asked.add(max);
    return give.removeAt(0);
  };
  return asked;
}

/// Someone in the community, at [t0].
Map<String, Object?> _ppPerson(String nick,
        {String bio = '', int ago = 3600000, List<String> follows = const [], List<Map<String, Object?>>? posts}) =>
    {
      'nick': nick,
      'last': now - ago,
      'bio': bio,
      'posts': posts ?? <Object?>[],
      'replies': <Object?>[],
      'hearts': <Object?>[],
      'stories': <Object?>[],
      'follow': [for (final u in follows) {'u': u, 'at': now - ago}],
    };

/// The widgets under [under] keyed `<prefix><something>`.
Finder _ppKeyed(Finder under, String prefix) => find.descendant(
    of: under, matching: find.byWidgetPredicate((w) => _ppKeyOf(w)?.startsWith(prefix) ?? false));

String? _ppKeyOf(Widget w) => switch (w.key) { ValueKey<String>(:final value) => value, _ => null };

/// The people in the rows of [list] (keyed `pRow-` and their uid), top to bottom.
List<String> _ppRows(WidgetTester t, String list) {
  final rows = _ppKeyed(comKey(list), 'pRow-');
  final tops = [
    for (final e in rows.evaluate())
      (t.getTopLeft(find.byWidget(e.widget)).dy, _ppKeyOf(e.widget)!.substring('pRow-'.length)),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, uid) in tops) uid];
}

const _hr = 3600000;

void main() {
  setUpAll(loadCommunityTests);

  testWidgets("my profile: numbers, days free, edit and share; another's: follow and message", (t) async {
    final a = await openCommunity(t);
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

    // The bar's picture opens mine, one of the community's own pages.
    await comGo(t, 'community');
    await t.tap(comKey('cm-user'));
    await comFlush(t);
    expect(comNav(t).current, 'user');
    // .uTop: my picture (no story: no ring), 94 px; the numbers share the rest, in the middle of its height.
    _ppNear(_ppRect(t, 'uAv'), [18, 97, 94, 94]);
    expect(find.descendant(of: comKey('uAv'), matching: find.byType(StoryRing)), findsNothing);
    _ppNear(_ppRect(t, 'uPosts'), [132, 118.5, 70, 50.9]);
    _ppNear(_ppRect(t, 'ppl-followers'), [202, 118.5, 70, 50.9]);
    _ppNear(_ppRect(t, 'ppl-following'), [272, 118.5, 70, 50.9]);
    expect([_ppText(t, 'uPosts'), _ppText(t, 'ppl-followers'), _ppText(t, 'ppl-following')],
        ['1|Posts', '1|Followers', '1|Following']);
    // My name; no title, no bio, no days (I don't show them); Edit profile and Share, 40 high.
    _ppNear(_ppRect(t, 'uName'), [18, 203, 324, 24.8]);
    expect(_ppText(t, 'uName'), 'Yassine');
    expectAll([(comKey('uSub'), findsNothing), (comKey('uBio'), findsNothing), (comKey('uDays'), findsNothing)]);
    _ppNear(_ppRect(t, 'uEdit'), [18, 241.8, 158, 40]);
    _ppNear(_ppRect(t, 'uShare'), [184, 241.8, 158, 40]);
    expect([_ppText(t, 'uEdit'), _ppText(t, 'uShare')], [comEn('c.editProfile'), comEn('c.share')]);
    expectAll([(comKey('uMsg'), findsNothing), (_ppKeyed(find.byType(Shell), 'follow-'), findsNothing)]);
    // My posts in a grid of three to the screen's edges, under a line.
    _ppNear(_ppRect(t, 'tile-me1:m1'), [0, 298.8, 118, 118]);
    expect(_ppText(t, 'tile-me1:m1'), 'Starting today. Wish me luck!');

    await _ppTap(t, 'uShare');
    expect(copied, 'Yassine · Nafas');
    expect(_ppToast(t), comEn('toast.copied'));

    // Sami's: a sub-page with his name, the ring of his story (it opens it), his days, Following and Message.
    await _ppOpenUser(t, 'u2');
    expect(comNav(t).current, 'person');
    expect(find.text('Sami'), findsWidgets);
    _ppNear(_ppRect(t, 'uAv'), [18, 86, 94, 94]);
    final ring = find.descendant(of: comKey('uAv'), matching: find.byType(StoryRing));
    expect(t.widget<StoryRing>(ring).unseen, isTrue);
    _ppNear(t.getRect(find.descendant(of: ring, matching: find.byType(ComAvatar))), [24, 92, 82, 82]);
    expect([_ppText(t, 'uPosts'), _ppText(t, 'ppl-followers'), _ppText(t, 'ppl-following')],
        ['2|Posts', '1|Followers', '1|Following']);
    _ppNear(_ppRect(t, 'uName'), [18, 192, 324, 24.8]);
    _ppNear(_ppRect(t, 'uBio'), [18, 220.8, 324, 21.8]);
    expect(_ppText(t, 'uBio'), 'Day by day. Running again!');
    _ppNear(_ppRect(t, 'uDays'), [18, 250.5, 173.4, 31.7], tol: 2);
    expect(_ppText(t, 'uDays'), '40 days smoke-free');
    _ppNear(_ppRect(t, 'follow-u2'), [18, 296.2, 158, 40]);
    _ppNear(_ppRect(t, 'uMsg'), [184, 296.2, 158, 40]);
    expect([_ppText(t, 'follow-u2'), _ppText(t, 'uMsg')], [comEn('c.followingBtn'), comEn('c.message')]);
    _ppNear(_ppRect(t, 'tile-u2:p1'), [0, 353.2, 118, 118]);
    _ppNear(_ppRect(t, 'tile-u2:p2'), [121, 353.2, 118, 118]);

    await _ppTap(t, 'uAv');
    expect(comKey('stIn'), findsOneWidget);
    await t.tap(comKey('stClose'));
    await comFlush(t);
    expect(t.widget<StoryRing>(find.descendant(of: comKey('uAv'), matching: find.byType(StoryRing))).unseen, isFalse);

    // Following → Follow: I stop following him, and he has one follower less; and back.
    await _ppTap(t, 'follow-u2');
    expect((_ppText(t, 'follow-u2'), _ppText(t, 'ppl-followers')), (comEn('c.follow'), '0|Followers'));
    expect(_ppMine(a)['follow'], isEmpty);
    await _ppTap(t, 'follow-u2');
    expect((_ppText(t, 'follow-u2'), _ppText(t, 'ppl-followers')), (comEn('c.followingBtn'), '1|Followers'));
    await _ppTap(t, 'uMsg');
    expect((comNav(t).current, a.c!.viewChat), ('chat', 'u2'));

    // Dr Leila's: her badge after her name, "Verified doctor · her field", then her bio.
    await _ppOpenUser(t, 'u3');
    expect(find.descendant(of: comKey('uName'), matching: find.byType(VerifiedBadge)), findsOneWidget);
    _ppNear(_ppRect(t, 'uSub'), [18, 220.8, 324, 21.7]);
    expect(_ppText(t, 'uSub'), 'Verified doctor · Pulmonology');
    _ppNear(_ppRect(t, 'uBio'), [18, 246.5, 324, 21.8]);
    _ppNear(_ppRect(t, 'follow-u3'), [18, 282.2, 158, 40]);
    expect(_ppText(t, 'follow-u3'), comEn('c.follow'));
    _ppNear(_ppRect(t, 'tile-u3:d1'), [0, 339.2, 118, 118]);

    // Read-only: no buttons, 14 px in their place.
    a.db.refuseOnce('feed/me1');
    await _ppTap(t, 'follow-u3');
    expect(a.c!.ro, isTrue);
    expectAll([(comKey('follow-u3'), findsNothing), (comKey('uMsg'), findsNothing)]);
    _ppNear(_ppRect(t, 'tile-u3:d1'), [0, 285.2, 118, 118]);
  });

  testWidgets('a profile while signed out, before joining, gone, or without posts', (t) async {
    var a = await openCommunity(t, uid: null);
    await comGo(t, 'user');
    expect(_ppText(t, 'uWait'), comEn('acc.first'));
    expect(a.c, isNotNull);

    await t.pumpWidget(const SizedBox());
    final db = seedMock(now)..put('feed/u4', _ppPerson('Nour'));
    a = await openCommunity(t, db: db);
    await _ppOpenUser(t, 'u4');
    expect(_ppText(t, 'uNone'), comEn('c.noPosts'));
    await _ppOpenUser(t, 'u9');
    expect(_ppText(t, 'uGone'), comEn('c.gone'));
    db.put('feed/me1', {...mockYassine(now), 'nick': ''});
    await comFlush(t);
    await comGo(t, 'user');
    expect(_ppText(t, 'uJoin'), '${comEn('c.joinFirst')} ${comEn('com.join')}');
    db.put('feed/me1', {...mockYassine(now), 'posts': <Object?>[]});
    await comFlush(t);
    expect(_ppText(t, 'uNone'), comEn('c.noPostsMe'));
    expect(a.c, isNotNull);
  });

  testWidgets('followers and following lists, newest first', (t) async {
    final db = seedMock(now)
      ..put('feed/u4', _ppPerson('Nour', follows: ['u2'], ago: _hr))
      ..put('feed/u2', {
        ...mockSami(now),
        'follow': [
          {'u': 'me1', 'at': now - 5 * _hr},
          {'u': 'u9', 'at': now - 2 * _hr}, // nobody the community knows
        ],
      });
    final a = await openCommunity(t, db: db);
    await _ppOpenUser(t, 'u2');
    // Counted as the web counts them (the unknown one too); listed only when known.
    expect([_ppText(t, 'ppl-followers'), _ppText(t, 'ppl-following')], ['2|Followers', '2|Following']);

    await _ppTap(t, 'ppl-following');
    final card = find.descendant(of: find.byType(NDialog), matching: find.byType(DecoratedBox)).first;
    _ppNear(t.getRect(card), [19, 305.6, 322, 192.9]); // centred between the bars: 2 px lower
    expect(_ppText(t, 'pplT'), comEn('c.following'));
    _ppNear(_ppRect(t, 'pplT'), [41, 327.6, 278, 19.9]);
    _ppNear(_ppRect(t, 'pRow-me1'), [41, 361.5, 278, 56.9]);
    _ppNear(t.getRect(find.descendant(of: comKey('pRow-me1'), matching: find.byType(ComAvatar))), [41, 370, 40, 40]);
    _ppNear(_ppRect(t, 'pw-me1'), [93, 367.5, 226, 44.9]);
    expect(_ppText(t, 'pw-me1'), 'Yassine|1 followers');
    expect(comKey('follow-me1'), findsNothing, reason: 'not on me');
    _ppNear(t.getRect(find.descendant(of: comKey('pplClose'), matching: find.byType(Pressable))),
        [147.6, 432.4, 64.7, 44], tol: 2);
    await t.tap(comKey('pplClose'));
    await comFlush(t);
    expect(find.byType(NDialog), findsNothing);

    // His followers, the newest first: Nour, then me; Follow on hers.
    await _ppTap(t, 'ppl-followers');
    expect(_ppText(t, 'pplT'), comEn('c.followers'));
    expect(_ppRows(t, 'pplList'), ['u4', 'me1']);
    expect(_ppText(t, 'pw-u4'), 'Nour|0 followers');
    expect(_ppText(t, 'follow-u4'), comEn('c.follow'));
    // .pRow .btn: 36 high, at the row's end, in the middle of its height (the window is taller with two rows).
    final row = _ppRect(t, 'pRow-u4'), fol = _ppRect(t, 'follow-u4');
    _ppNear(fol, [247.4, row.center.dy - 18, 71.6, 36], tol: 2);
    expect(fol.right, closeTo(319, .5));
    await t.tap(comKey('follow-u4'));
    await comFlush(t);
    expect(_ppText(t, 'follow-u4'), comEn('c.followingBtn'));
    expect([for (final f in _ppMine(a)['follow']! as List) (f as Map)['u']], ['u2', 'u4']);
    // A row opens that person's profile, and the list closes.
    await t.tap(comKey('pw-u4'));
    await comFlush(t);
    expect(find.byType(NDialog), findsNothing);
    expect((comNav(t).current, a.c!.viewUser), ('person', 'u4'));
    await _ppTap(t, 'ppl-followers');
    expect(_ppRows(t, 'pplList'), ['me1'], reason: 'I follow her now');
    await t.tap(comKey('pplClose'));
    await comFlush(t);
    // Dr Leila follows no one.
    await _ppOpenUser(t, 'u3');
    await _ppTap(t, 'ppl-following');
    expect(_ppText(t, 'pplNone'), comEn('c.nobody'));
  });

  testWidgets('edit: nickname needed, bio cut to 150, show days writes since = quit time, a new photo replaces (and '
      'drops) the old', (t) async {
    final a = await openCommunity(t);
    final asked = _ppPicker([_ppJpg(800, 600, 200), _ppJpg(600, 900, 60)]);
    await comGo(t, 'user');
    await _ppTap(t, 'uEdit');
    final card = find.descendant(of: find.byType(NDialog), matching: find.byType(DecoratedBox)).first;
    // Four lines a little taller (whole pixels): 1 px more in all.
    _ppNear(t.getRect(card), [19, 119.5, 322, 564.9], tol: 1.5);
    _ppNear(_ppRect(t, 'editT'), [41, 141.5, 278, 19.9]);
    _ppNear(_ppRect(t, 'edAv'), [41, 175.5, 76, 76]);
    _ppNear(_ppRect(t, 'edPick'), [131, 189.5, 148.9, 48], tol: 2);
    expect(comKey('edNoPic'), findsNothing);
    _ppNear(_ppRect(t, 'edNick'), [41, 293.2, 278, 48]);
    _ppNear(_ppRect(t, 'edBio'), [41, 382.9, 278, 96]);
    _ppNear(_ppRect(t, 'edDays'), [41, 492.9, 278, 49.6]);
    _ppNear(_ppRect(t, 'edDaysBox'), [45, 506.7, 22, 22]);
    _ppNear(_ppRect(t, 'edSave'), [41, 556.5, 278, 48]);
    _ppNear(t.getRect(find.descendant(of: comKey('edCancel'), matching: find.byType(Pressable))),
        [143.1, 618.5, 73.9, 44], tol: 2);
    TextField field(String k) => t.widget<TextField>(comKey(k));
    expect((field('edNick').controller!.text, field('edBio').controller!.text), ('Yassine', ''));
    bool days() =>
        t.widget<Pressable>(find.descendant(of: comKey('edDays'), matching: find.byType(Pressable))).toggled!;
    expect(days(), isFalse);

    // No nickname: nothing is written, the box takes the focus.
    await t.enterText(comKey('edNick'), '   ');
    await t.tap(comKey('edSave'));
    await comFlush(t);
    expect(find.byType(NDialog), findsOneWidget);
    expect(_ppMine(a)['nick'], 'Yassine');
    expect(field('edNick').focusNode!.hasFocus, isTrue);

    await t.enterText(comKey('edNick'), 'Yass');
    await t.enterText(comKey('edBio'), 'b' * 200);
    expect(field('edBio').controller!.text, 'b' * 150, reason: 'maxlength 150');
    await t.tap(comKey('edDays'));
    await comFlush(t);
    expect(days(), isTrue);
    await t.tap(comKey('edPick'));
    await comFlush(t);
    expect(asked, [400]);
    expect(find.descendant(of: comKey('edAv'), matching: find.byType(Image)), findsOneWidget);
    expect(comKey('edNoPic'), findsOneWidget);
    await t.tap(comKey('edSave'));
    await _ppWork(t, () => (_ppMine(a)['av'] as String? ?? '').isNotEmpty);
    final mine = _ppMine(a);
    expect([mine['nick'], mine['bio'], mine['since']], ['Yass', 'b' * 150, quit]);
    final first = mine['av']! as String;
    expect(a.blobs.files.length, 1);
    final photo = img.decodeJpg(a.blobs.files.values.single)!;
    expect((photo.width, photo.height), (400, 300), reason: 'made at 400 px, as uploadPic(file, 400)');
    expect(find.byType(NDialog), findsNothing);
    expect(_ppToast(t), comEn('toast.saved'));
    expect(_ppText(t, 'uName'), 'Yass');
    expect(_ppText(t, 'uDays'), '3 days smoke-free');

    // A second photo: the first is dropped from Storage.
    await _ppTap(t, 'uEdit');
    expect((field('edNick').controller!.text, field('edBio').controller!.text, days()), ('Yass', 'b' * 150, true));
    await t.tap(comKey('edPick'));
    await comFlush(t);
    await t.tap(comKey('edSave'));
    await _ppWork(t, () => _ppMine(a)['av'] != first);
    expect(a.blobs.files.length, 1);
    final second = _ppMine(a)['av']! as String;

    // Remove photo, and the days hidden: no picture, since 0.
    await _ppTap(t, 'uEdit');
    await t.tap(comKey('edNoPic'));
    await comFlush(t);
    expect(find.descendant(of: comKey('edAv'), matching: find.byType(Image)), findsNothing);
    expect(_ppText(t, 'edAv'), 'Y');
    await t.tap(comKey('edDays'));
    await t.tap(comKey('edSave'));
    await _ppWork(t, () => _ppMine(a)['av'] == '');
    expect((_ppMine(a)['since'], a.blobs.files.length, second.isNotEmpty), (0, 0, true));
    expect(comKey('uDays'), findsNothing);

    // Cancel writes nothing.
    await _ppTap(t, 'uEdit');
    await t.enterText(comKey('edNick'), 'Zed');
    await t.tap(comKey('edCancel'));
    await comFlush(t);
    expect(find.byType(NDialog), findsNothing);
    expect(_ppMine(a)['nick'], 'Yass');
  });

  testWidgets('edit without Storage: no photo to choose, a note says why', (t) async {
    await openCommunity(t, bucket: '');
    await comGo(t, 'user');
    await _ppTap(t, 'uEdit');
    expect(comKey('edPick'), findsNothing);
    expect(_ppText(t, 'edPhotoOff'), comEn('c.photoOff'));
  });

  testWidgets(
      'explore: suggestions (doctors, then most followed, not yet followed, 6), search by name, nickname or bio '
      'ignoring case and accents, c.noResults', (t) async {
    // As the web page: Dr Leila to follow, then every post.
    var a = await openCommunity(t);
    await comGo(t, 'community');
    await t.tap(comKey('cm-explore'));
    await comFlush(t);
    expect(comNav(t).current, 'explore');
    _ppNear(_ppRect(t, 'exSearch'), [18, 97, 324, 46]);
    _ppNear(_ppRect(t, 'exQ'), [60, 98, 268, 44]);
    expect(t.widget<TextField>(comKey('exQ')).decoration!.hintText, comEn('c.search'));
    expect(_ppRows(t, 'exPeople'), ['u3']);
    _ppNear(_ppRect(t, 'pRow-u3'), [18, 143, 324, 56.9]);
    _ppNear(_ppRect(t, 'pw-u3'), [70, 149, 188.4, 44.9], tol: 2);
    expect(_ppText(t, 'pw-u3'), 'Dr Leila|Pulmonologist');
    _ppNear(_ppRect(t, 'follow-u3'), [270.4, 153.5, 71.6, 36], tol: 2);
    _ppNear(_ppRect(t, 'tile-u2:p1'), [18, 199.9, 106, 106]);
    _ppNear(_ppRect(t, 'tile-me1:m1'), [127, 199.9, 106, 106]);
    _ppNear(_ppRect(t, 'tile-u3:d1'), [236, 199.9, 106, 106]);
    _ppNear(_ppRect(t, 'tile-u2:p2'), [18, 308.9, 106, 106]);
    expect(a.c, isNotNull);

    await t.pumpWidget(const SizedBox());
    final db = seedMock(now)
      ..put('feed/u4', _ppPerson('Nour', bio: 'Café au lait lover', ago: _hr))
      ..put('feed/u5', _ppPerson('Émile', ago: 2 * _hr, follows: ['u7']))
      ..put('feed/u6', _ppPerson('', bio: 'no nickname yet', ago: _hr))
      ..put('feed/u7', _ppPerson('Karim', ago: 10 * _hr, follows: ['u8']))
      ..put('feed/u8', _ppPerson('Sara', ago: 20 * _hr, follows: ['u7']))
      ..put('feed/u9', _ppPerson('Ali', ago: 30 * _hr))
      ..put('feed/u10', _ppPerson('Rim', ago: 40 * _hr))
      ..put('feed/u11', _ppPerson('سَامِي', ago: 50 * _hr));
    a = await openCommunity(t, db: db);
    await comGo(t, 'explore');
    // Not Sami (followed), not u6 (no nickname): the doctor, the most followed (Karim 2, Sara 1), then the newest.
    expect(_ppRows(t, 'exPeople'), ['u3', 'u7', 'u8', 'u4', 'u5', 'u9']);
    expect(_ppText(t, 'pw-u7'), 'Karim|2 followers');
    expect(_ppText(t, 'pw-u4'), 'Nour|Café au lait lover');

    Future<List<String>> search(String q) async {
      await t.enterText(comKey('exQ'), q);
      await comFlush(t);
      return _ppRows(t, 'exPeople');
    }

    expect(await search('NOUR'), ['u4']);
    expect(comKey('exGrid'), findsNothing);
    expect(await search('emile'), ['u5']);
    expect(await search('  CAFE '), ['u4']);
    expect(await search('drleila'), ['u3'], reason: 'her nickname');
    expect(await search('leila'), ['u3'], reason: 'her name');
    expect(await search('nickname'), ['u6'], reason: 'a bio finds someone without a nickname');
    expect(await search('ســامي'), ['u11'], reason: 'no vowel marks or tatweel');
    expect(await search('sami'), ['u2'], reason: 'followed, still found');
    expect(comKey('exNone'), findsNothing);
    expect(await search('Yassine'), isEmpty, reason: 'not me');
    expect(_ppText(t, 'exNone'), comEn('c.noResults'));
    expect(await search('zzz'), isEmpty);
    expect(comKey('exNone'), findsOneWidget);
    expect(await search(''), ['u3', 'u7', 'u8', 'u4', 'u5', 'u9']);
    expectAll([(comKey('exNone'), findsNothing), (comKey('exGrid'), findsOneWidget)]);
    // A suggestion followed goes from the list the next time it is drawn.
    await t.tap(comKey('follow-u7'));
    await comFlush(t);
    expect(_ppRows(t, 'exPeople'), ['u3', 'u8', 'u4', 'u5', 'u9', 'u10']);
    expect(a.c!.following('u7'), isTrue);
  });

  testWidgets("the grid shows a post's photo or its first 120 characters", (t) async {
    final long = List.generate(30, (i) => 'word$i').join(' ');
    final db = seedMock(now)
      ..put('feed/u4', _ppPerson('Nour', posts: [
        {'id': 'a1', 'at': now - _hr, 'text': long, 'mood': 'proud'},
        {'id': 'a2', 'at': now - 2 * _hr, 'text': 'With a photo', 'img': 'u4_1234567890_abcdefgh'},
        {'id': 'a3', 'at': now - 3 * _hr, 'text': '${'a' * 119}😀 and more'},
        {'id': 'a4', 'at': now - 4 * _hr, 'text': 'A hard one', 'mood': 'hard'},
      ]));
    final a = await openCommunity(t, db: db);
    await comGo(t, 'explore');
    // Words: the first 120 characters (never half of one), 13 px, five lines at most, white on the post's colour.
    final words = t.widget<Text>(find.descendant(of: comKey('tile-u4:a1'), matching: find.byType(Text)));
    expect(words.data, long.substring(0, 120));
    expect((words.maxLines, words.overflow, words.textAlign), (5, TextOverflow.ellipsis, TextAlign.center));
    expect((words.style!.fontSize, words.style!.fontWeight, words.style!.height, words.style!.color),
        (13, FontWeight.w600, 1.3, const Color(0xFFFFFFFF)));
    BoxDecoration paint(String k) => t.widget<Container>(comKey(k)).decoration! as BoxDecoration;
    final items = a.c!.items;
    expect(paint('tile-u4:a1').gradient, postBackground(items['u4:a1']!));
    expect(paint('tile-u4:a4').gradient, postBackground(items['u4:a4']!));
    expect(t.widget<Text>(find.descendant(of: comKey('tile-u4:a3'), matching: find.byType(Text))).data, 'a' * 119);
    // A doctor's: white going to pale blue, dark words.
    expect(paint('tile-u3:d1').gradient,
        const CssLinearGradient(160, colors: [Color(0xFFFFFFFF), Color(0xFFE3ECFF)]));
    expect(t.widget<Text>(find.descendant(of: comKey('tile-u3:d1'), matching: find.byType(Text))).style!.color,
        const Color(0xFF0B1533));
    // A photo: the picture alone, named for screen readers by who posted it.
    expect(find.descendant(of: comKey('tile-u4:a2'), matching: find.byType(Image)), findsOneWidget);
    expect(find.descendant(of: comKey('tile-u4:a2'), matching: find.byType(Text)), findsNothing);
    final handle = t.ensureSemantics();
    expect(t.getSemantics(comKey('tile-u4:a2')).label, 'Nour');
    handle.dispose();
    // A tile opens its post.
    await _ppTap(t, 'tile-u4:a1');
    expect((comNav(t).current, a.c!.viewPost), ('post', 'u4:a1'));
  });

  testWidgets(
      'activity: New and Earlier since last opened, cheers on posts and stories, comments with their text, follows '
      'with a follow button', (t) async {
    // As the web page: since 3 hours ago, Sami's cheer and comment are new, his follow earlier.
    var a = await openCommunity(t, stored: {'nafas.actSeen': '${now - 3 * _hr}'});
    await comGo(t, 'community');
    await t.tap(comKey('cm-activity'));
    await comFlush(t);
    expect(comNav(t).current, 'activity');
    _ppNear(_ppRect(t, 'actNew'), [18, 111, 324, 21]);
    _ppNear(_ppRect(t, 'act-like-u2-me1:m1'), [18, 134, 324, 62]);
    _ppNear(t.getRect(find.descendant(of: comKey('act-like-u2-me1:m1'), matching: find.byType(ComAvatar))),
        [18, 145, 40, 40]);
    _ppNear(_ppRect(t, 'actTh-like-u2-me1:m1'), [296, 142, 46, 46]);
    expect(_ppText(t, 'actP-like-u2-me1:m1'), 'Sami ${comEn('c.likedPost')} 1 hr ago');
    _ppNear(_ppRect(t, 'act-reply-u2-me1:m1'), [18, 196, 324, 62]);
    expect(_ppText(t, 'actP-reply-u2-me1:m1'), 'Sami ${comEn('c.commented')} Bravo, keep going! 1 hr ago');
    _ppNear(_ppRect(t, 'actOld'), [18, 272, 324, 21]);
    _ppNear(_ppRect(t, 'act-follow-u2'), [18, 295, 324, 56]);
    expect(_ppText(t, 'actP-follow-u2'), 'Sami ${comEn('c.followedYou')} 5 hr ago');
    expect(comKey('follow-u2'), findsNothing, reason: 'already followed');
    expect(comKey('actEmpty'), findsNothing);
    // The thumbnail: the post's first 30 characters on its colour.
    final th = t.widget<Text>(find.descendant(of: comKey('actTh-like-u2-me1:m1'), matching: find.byType(Text)));
    expect((th.data, th.style!.fontSize, th.style!.height), ('Starting today. Wish me luck!', 9, 1.1));
    expect(a.c, isNotNull);

    await t.pumpWidget(const SizedBox());
    final db = seedMock(now)
      ..put('feed/me1', {
        ...mockYassine(now),
        'stories': [
          {'id': 's9', 'at': now - 2 * _hr, 'text': 'Day 3!', 'bg': 1},
        ],
      })
      ..put('feed/u2', {
        ...mockSami(now),
        'hearts': ['me1:m1', 'u3:d1', 'me1:s9'],
      })
      ..put('feed/u3', {
        ...mockLeila(now),
        'follow': [
          {'u': 'me1', 'at': now - 50 * _hr},
        ],
      });
    a = await openCommunity(t, db: db, stored: {'nafas.actSeen': '${now - 3 * _hr}'});
    await comGo(t, 'activity');
    // A cheer on my story: no post to show, it opens Sami's profile.
    expect(_ppText(t, 'actP-like-u2-me1:s9'), 'Sami ${comEn('c.likedStory')} 1 hr ago');
    expect(comKey('actTh-like-u2-me1:s9'), findsNothing);
    // Dr Leila, who I don't follow: a Follow button, full size.
    expect(_ppText(t, 'actP-follow-u3'), 'Dr Leila ${comEn('c.followedYou')} 2 days ago');
    expect((_ppRect(t, 'follow-u3').right, _ppRect(t, 'follow-u3').height), (342, 48));
    final order = [
      for (final k in ['like-u2-me1:m1', 'like-u2-me1:s9', 'reply-u2-me1:m1', 'follow-u2', 'follow-u3']) 'act-$k',
    ];
    final tops = [for (final k in order) _ppRect(t, k).top];
    expect(tops, orderedEquals([...tops]..sort()));
    expect(_ppRect(t, 'actNew').top, lessThan(tops[0]));
    expect(_ppRect(t, 'actOld').top, allOf(greaterThan(tops[2]), lessThan(tops[3])));

    await _ppTap(t, 'follow-u3');
    expect(a.c!.following('u3'), isTrue);
    expect(comKey('follow-u3'), findsNothing);
    await _ppTap(t, 'actP-like-u2-me1:s9');
    expect((comNav(t).current, a.c!.viewUser), ('person', 'u2'));
    await t.binding.handlePopRoute();
    await comFlush(t);
    await _ppTap(t, 'actTh-reply-u2-me1:m1');
    expect((comNav(t).current, a.c!.viewPost), ('post', 'me1:m1'));
  });

  testWidgets('activity with nothing yet says so', (t) async {
    final db = seedMock(now)
      ..put('feed/u2', {...mockSami(now), 'hearts': <Object?>[], 'replies': <Object?>[], 'follow': <Object?>[]});
    await openCommunity(t, db: db);
    await comGo(t, 'activity');
    expect(_ppText(t, 'actEmpty'), comEn('c.noActivity'));
    expectAll([(comKey('actNew'), findsNothing), (comKey('actOld'), findsNothing)]);
  });

  testWidgets('opening activity clears the dot', (t) async {
    final a = await openCommunity(t, stored: {'nafas.actSeen': '${now - 3 * _hr}'});
    await comGo(t, 'community');
    expect(comKey('actDot'), findsOneWidget);
    await t.tap(comKey('cm-activity'));
    await comFlush(t);
    expect(comKey('actDot'), findsNothing);
    expect((a.c!.actPrev, a.store.getItem('nafas.actSeen')), (now - 3 * _hr, '$now'));
    expect([comKey('actNew'), comKey('actOld')], everyElement(findsOneWidget));
    // Opened again later: all of it is earlier now.
    await comGo(t, 'community');
    comNow = now + _hr;
    await comGo(t, 'activity');
    expectAll([(comKey('actNew'), findsNothing), (comKey('actOld'), findsOneWidget)]);
  });
}
