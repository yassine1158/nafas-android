// The create page (js/community/create.js): a post or a story, its preview, a picture, a mood or a colour, and
// sharing it; and pictures.dart's JPEG (data.js shrinkTo), measured against the web page (shots23.py).
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/community/community.dart';
import 'package:nafas/community/pictures.dart';
import 'package:nafas/ui/community/post_card.dart';
import 'package:nafas/ui/widgets.dart';

import '../test_screens/today_states.dart';
import 'support/com_app.dart';
import 'support/community_seed.dart';
import 'support/fake_firebase.dart';

/// The create page, after the feed.
Future<ComApp> _crOpen(WidgetTester t,
    {MemoryDb? db, String? uid = 'me1', String bucket = 'nafas-test.firebasestorage.app'}) async {
  final a = await openCommunity(t, db: db, uid: uid, bucket: bucket);
  await comGo(t, 'create');
  return a;
}

/// Taps [k], once it is in the middle of the screen: clear of the bars.
Future<void> _crTap(WidgetTester t, String k) async {
  await Scrollable.ensureVisible(t.element(comKey(k)), alignment: .5);
  await t.pump();
  await t.tap(comKey(k));
  await comFlush(t);
}

/// Back to the top of the page, where the web page's measures were taken.
Future<void> _crTop(WidgetTester t) async {
  Scrollable.of(t.element(comKey('crForm'))).position.jumpTo(0);
  await t.pump();
}

Future<void> _crType(WidgetTester t, String words) async {
  await t.enterText(comKey('crText'), words);
  await comFlush(t);
}

/// Lets what runs for real (the JPEG, made in another isolate) finish, and what follows it, until [done].
Future<void> _crWork(WidgetTester t, bool Function() done) async {
  for (var i = 0; i < 400 && !done(); i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await t.pump();
  }
  await comFlush(t);
  expect(done(), isTrue, reason: 'the work never finished');
}

/// Whether the button at or under [k] is pressed (aria-pressed).
bool? _crPressed(WidgetTester t, String k) => t
    .widget<Pressable>(find.descendant(of: comKey(k), matching: find.byType(Pressable), matchRoot: true).first)
    .toggled;

/// What the preview sits on.
Gradient? _crGrad(WidgetTester t) =>
    (t.widget<Container>(comKey('crPrev')).decoration! as BoxDecoration).gradient;

List<Map<String, Object?>> _crItems(ComApp a, String list) =>
    [for (final x in a.db.raw('feed/me1')![list]! as List) x as Map<String, Object?>];

bool _crFocused(WidgetTester t) =>
    t.state<EditableTextState>(find.descendant(of: comKey('crText'), matching: find.byType(EditableText))).widget
        .focusNode
        .hasFocus;

String _crToast(WidgetTester t) =>
    t.widget<Text>(find.descendant(of: comKey('toast'), matching: find.byType(Text)).first).data ?? '';

/// A [w] x [h] photo, as the phone's picker gives one: a JPEG.
Uint8List _crJpg(int w, int h) {
  final p = img.Image(width: w, height: h);
  for (final px in p) {
    px
      ..r = px.x * 255 ~/ w
      ..g = px.y * 255 ~/ h
      ..b = 90;
  }
  return img.encodeJpg(p, quality: 90);
}

(int, int) _crSize(Uint8List jpeg) {
  final p = img.decodeJpg(jpeg)!;
  return (p.width, p.height);
}

/// Replaces the phone's picture picker while the test runs; what it was asked for goes in the list it returns.
List<(int, ImageSource)> _crPicker(Future<Uint8List?> Function() give) {
  final asked = <(int, ImageSource)>[];
  final old = phonePicker;
  addTearDown(() => phonePicker = old);
  phonePicker = (max, source) {
    asked.add((max, source));
    return give();
  };
  return asked;
}

void main() {
  setUpAll(loadCommunityTests);

  testWidgets("post or story: the preview's colour and font follow the text", (t) async {
    final a = await _crOpen(t);
    expect(comNav(t).current, 'create');
    // .seg, Post pressed; under it the preview, 4:5 on the post colour, "Aa" until there are words.
    expect((_crPressed(t, 'crKind-post'), _crPressed(t, 'crKind-story')), (true, false));
    expect(t.getTopLeft(comKey('crKind-post')), const Offset(23, 102));
    expect(t.getRect(comKey('crPrev')), const Rect.fromLTWH(18, 161, 324, 405));
    expect(_crGrad(t), postGradients[0]);
    expect(t.widget<Opacity>(find.ancestor(of: comKey('crAa'), matching: find.byType(Opacity)).first).opacity, .6);
    expect(comKey('crPrevT'), findsNothing);
    // The box: 96 px high whatever is in it (a textarea), the words scrolling inside.
    final box = t.widget<TextField>(comKey('crText'));
    expect((box.decoration!.hintText, box.maxLines, box.expands), (comEn('c.caption'), null, true));
    expect(t.getRect(comKey('crText')), const Rect.fromLTWH(18, 642, 324, 96));

    await _crType(t, 'First week done!');
    expectAll([(comKey('crAa'), findsNothing), (comKey('crPrevT'), findsOneWidget)]);
    var words = t.widget<Text>(comKey('crPrevT'));
    expect((words.data, words.textAlign), ('First week done!', TextAlign.center));
    expect(words.style!.fontSize, closeTo(25.2, 1e-9)); // clamp(24px, 7vw, 34px)
    expect((words.style!.fontWeight, words.style!.color, words.style!.height, words.style!.shadows),
        (FontWeight.w600, const Color(0xFFFFFFFF), 1.38, const [postTextShadow]));
    await _crTop(t);
    expect(t.getCenter(comKey('crPrevT')).dy, closeTo(161 + 405 / 2, 1));
    expect(a.c!.newPost.text, 'First week done!');
    await _crType(t, 'x' * 60);
    expect(t.widget<Text>(comKey('crPrevT')).style!.fontSize, 20); // clamp(20px, 5.4vw, 26px)
    await _crType(t, 'y' * 700);
    expect(t.widget<TextField>(comKey('crText')).controller!.text, 'y' * 600, reason: 'maxlength 600');

    // A story: 9:16, on its colour, 200 characters, no moods but six colours.
    await _crType(t, '');
    await _crTap(t, 'crKind-story');
    expect((_crPressed(t, 'crKind-post'), _crPressed(t, 'crKind-story'), a.c!.newPost.kind), (false, true, 'story'));
    await _crTop(t);
    expect(t.getRect(comKey('crPrev')), const Rect.fromLTWH(18, 161, 324, 576));
    expect(_crGrad(t), postGradients[0]);
    expect(t.widget<TextField>(comKey('crText')).decoration!.hintText, comEn('c.storyText'));
    expectAll([(comKey('crMoods'), findsNothing), (comKey('crBgs'), findsOneWidget)]);
    await _crType(t, 'z' * 250);
    expect(t.widget<TextField>(comKey('crText')).controller!.text, 'z' * 200, reason: 'maxlength 200');
    expect(t.widget<Text>(comKey('crPrevT')).style!.fontSize, 17); // clamp(17px, 4.4vw, 21px)

    // On a wide screen a story is at most 340 px wide, in the middle of the column.
    t.view.physicalSize = const Size(1400, 1600);
    await comFlush(t);
    await _crTop(t);
    final wide = t.getRect(comKey('crPrev'));
    expect((wide.left, wide.width), (180, 340));
    expect(wide.height, closeTo(340 * 16 / 9, 1e-9));
    await _crTap(t, 'crKind-post');
    expect(t.getRect(comKey('crPrev')).size, const Size(550, 687.5));
  });

  testWidgets('moods toggle; story backgrounds pick one of six', (t) async {
    final a = await _crOpen(t);
    final moods = ['proud', 'hard', 'tip', 'question'];
    expect([for (final m in moods) _crPressed(t, 'crMood-$m')], [false, false, false, false]);
    expect([for (final m in moods) find.descendant(of: comKey('crMood-$m'), matching: find.byType(Text))],
        everyElement(findsOneWidget));
    expect(find.descendant(of: comKey('crMoods'), matching: find.text('Hard day')), findsOneWidget);
    // Under the box, 44 px chips 8 apart, the fourth on a second row (as the web's at 360 px).
    expect(t.getTopLeft(comKey('crMood-proud')), const Offset(18, 752));
    expect(t.getRect(comKey('crMood-question')).topLeft, const Offset(18, 804));
    expect(t.getRect(comKey('crGo')), const Rect.fromLTWH(18, 862, 324, 48));
    await _crTap(t, 'crMood-proud');
    expect([for (final m in moods) _crPressed(t, 'crMood-$m')], [true, false, false, false]);
    await _crTap(t, 'crMood-proud');
    expect([for (final m in moods) _crPressed(t, 'crMood-$m')], [false, false, false, false]);
    expect(a.c!.newPost.mood, isNull);
    await _crTap(t, 'crMood-tip');
    expect(a.c!.newPost.mood, 'tip');

    await _crTap(t, 'crKind-story');
    expect([for (var i = 0; i < 6; i++) _crPressed(t, 'crBg-$i')], [true, false, false, false, false, false]);
    await _crTop(t);
    expect([for (var i = 0; i < 6; i++) t.getRect(comKey('crBg-$i'))],
        [for (var i = 0; i < 6; i++) Rect.fromLTWH(18 + 52.0 * i, 923, 42, 42)]);
    final ring = (t.widget<Container>(find.descendant(of: comKey('crBg-0'), matching: find.byType(Container)).first)
        .decoration! as BoxDecoration);
    expect((ring.gradient, ring.border, ring.boxShadow!.single.spreadRadius),
        (postGradients[0], Border.all(color: const Color(0xFFF4F7FD), width: 3), 2.5));
    final handle = t.ensureSemantics();
    expect(t.getSemantics(comKey('crBg-3')).label, '4');
    handle.dispose();
    await _crTap(t, 'crBg-3');
    expect([for (var i = 0; i < 6; i++) _crPressed(t, 'crBg-$i')], [false, false, false, true, false, false]);
    expect((_crGrad(t), a.c!.newPost.bg), (postGradients[3], 3));
    await _crTop(t);
    expect(t.getRect(comKey('crGo')).top, 979);

    // Back to a post: the mood it had, on the post colour.
    await _crTap(t, 'crKind-post');
    expect((_crPressed(t, 'crMood-tip'), _crGrad(t)), (true, postGradients[0]));
    expect(comKey('crBgs'), findsNothing);
  });

  testWidgets('share a text post: day = smoke-free day + 1, then the feed and com.posted', (t) async {
    final a = await _crOpen(t);
    final before = _crItems(a, 'posts').length;
    // Nothing to share: the box takes the focus.
    await _crTap(t, 'crGo');
    expect((_crFocused(t), _crItems(a, 'posts').length, comNav(t).current), (true, before, 'create'));

    await _crType(t, '  Hello world  ');
    await _crTap(t, 'crMood-proud');
    await _crTap(t, 'crGo');
    final p = _crItems(a, 'posts').first;
    expect(p['id'], matches(RegExp(r'^[a-z0-9]{8,40}$')));
    expect({...p}..remove('id'), {'at': now, 'text': 'Hello world', 'img': null, 'mood': 'proud', 'day': 4});
    expect((_crItems(a, 'posts').length, a.db.raw('feed/me1')!['last']), (before + 1, now));
    expect((comNav(t).current, _crToast(t)), ('community', comEn('com.posted')));
    expect(comKey('post-me1:${p['id']}'), findsOneWidget);

    // Next time the page is empty again, with no mood.
    await comGo(t, 'create');
    expect(t.widget<TextField>(comKey('crText')).controller!.text, '');
    expect((_crPressed(t, 'crMood-proud'), a.c!.newPost.mood, a.c!.newPost.text), (false, null, ''));
  });

  testWidgets('posts 20 s apart, stories with no wait', (t) async {
    final a = await _crOpen(t);
    final before = _crItems(a, 'posts').length;
    await _crType(t, 'One');
    await _crTap(t, 'crGo');
    await comGo(t, 'create');
    await _crType(t, 'Two');
    await _crTap(t, 'crGo');
    expect((_crToast(t), comNav(t).current, _crItems(a, 'posts').length), (comEn('com.wait'), 'create', before + 1));
    expect(t.widget<TextField>(comKey('crText')).controller!.text, 'Two');
    comNow = now + 20000;
    await _crTap(t, 'crGo');
    expect((comNav(t).current, _crItems(a, 'posts').first['text'], _crItems(a, 'posts').length),
        ('community', 'Two', before + 2));

    // Stories one after the other; the page keeps to stories, on the colour picked.
    await comGo(t, 'create');
    await _crTap(t, 'crKind-story');
    await _crTap(t, 'crBg-2');
    await _crType(t, 'S1');
    await _crTap(t, 'crGo');
    await comGo(t, 'create');
    expect((_crPressed(t, 'crKind-story'), _crPressed(t, 'crBg-2')), (true, true));
    await _crType(t, 'S2');
    await _crTap(t, 'crGo');
    expect(comNav(t).current, 'community');
    expect([for (final s in _crItems(a, 'stories')) ({...s}..remove('id'))], [
      {'at': now + 20000, 'text': 'S1', 'img': null, 'bg': 2},
      {'at': now + 20000, 'text': 'S2', 'img': null, 'bg': 2},
    ]);
  });

  testWidgets('a picture is uploaded at 1080 (posts) or 1280 (stories)', (t) async {
    final photo = _crJpg(1600, 800);
    final asked = _crPicker(() async => photo);
    final a = await _crOpen(t);
    expect(t.getRect(comKey('crPick')).topLeft, const Offset(18, 580));
    await _crTap(t, 'crPick');
    expect(asked, [(1280, ImageSource.gallery)]);
    // It fills the preview, without a post's words; it can be taken off.
    final shown = t.widget<Image>(find.descendant(of: comKey('crPrev'), matching: find.byKey(const Key('crImg'))));
    expect((shown.image, shown.fit), (MemoryImage(a.c!.newPost.pic!), BoxFit.cover));
    expect(identical(a.c!.newPost.pic, photo), isTrue);
    await _crType(t, 'not on a post picture');
    expectAll([(comKey('crPrevT'), findsNothing), (comKey('crAa'), findsNothing), (comKey('crNoPic'), findsOneWidget)]);
    expect(t.getTopLeft(comKey('crNoPic')).dx, t.getRect(comKey('crPick')).right + 10);
    await _crTap(t, 'crGo');
    expect(find.descendant(of: comKey('crGo'), matching: find.text(comEn('c.uploading'))), findsOneWidget);
    await _crWork(t, () => !a.c!.posting);
    final p = _crItems(a, 'posts').first, id = p['img']! as String;
    expect(id, startsWith('me1_'));
    final up = a.blobs.files['u/me1/${id.substring(4)}']!;
    expect(up.sublist(0, 3), [0xFF, 0xD8, 0xFF]);
    expect((_crSize(up), p['text']), ((1080, 540), 'not on a post picture'));
    expect(comNav(t).current, 'community');

    // A story: 1280 px, its words on it in a dark box at the bottom, no colours to pick.
    await comGo(t, 'create');
    expect(comKey('crImg'), findsNothing);
    await _crTap(t, 'crKind-story');
    await _crTap(t, 'crPick');
    expect(comKey('crBgs'), findsNothing);
    await _crType(t, 'pic');
    final cap = t.widget<Text>(comKey('crPrevT'));
    expect(cap.style!.fontSize, 18);
    final back = find.ancestor(of: comKey('crPrevT'), matching: find.byType(Container)).first;
    expect((t.widget<Container>(back).decoration! as BoxDecoration).color, const Color(0x59000000));
    expect(t.getRect(comKey('crPrev')).bottom - t.getRect(back).bottom, 30, reason: 'padding: 30px; place-items: end');
    await _crTap(t, 'crGo');
    await _crWork(t, () => !a.c!.posting);
    final s = _crItems(a, 'stories').last;
    expect((_crSize(a.blobs.files['u/me1/${(s['img']! as String).substring(4)}']!), s['text']), ((1280, 640), 'pic'));

    // Taking a picture off: back to the colours.
    await comGo(t, 'create');
    await _crTap(t, 'crPick');
    await _crTap(t, 'crNoPic');
    expect((a.c!.newPost.pic, find.byKey(const Key('crImg')).evaluate().length), (null, 0));
    expectAll(
        [(comKey('crBgs'), findsOneWidget), (comKey('crNoPic'), findsNothing), (comKey('crPick'), findsOneWidget)]);
  });

  testWidgets('a failed upload says c.photoErr and writes nothing', (t) async {
    Future<Uint8List?> Function() give = () async => _crJpg(400, 300);
    _crPicker(() => give());
    final a = await _crOpen(t);
    final before = _crItems(a, 'posts');
    a.blobs.fail = true;
    await _crTap(t, 'crPick');
    await _crType(t, 'x');
    await _crTap(t, 'crGo');
    await _crWork(t, () => !a.c!.posting);
    expect((_crToast(t), comNav(t).current), (comEn('c.photoErr'), 'create'));
    expect(a.blobs.files, isEmpty);
    expect(_crItems(a, 'posts'), before);
    expect(find.descendant(of: comKey('crGo'), matching: find.text(comEn('c.share'))), findsOneWidget);
    expect((a.c!.newPost.text, a.c!.newPost.pic == null), ('x', false), reason: 'kept for another go');

    // A picture that can't be read: the same, once the toast that sits over Share has gone.
    a.blobs.fail = false;
    await t.pump(const Duration(milliseconds: 3300));
    give = () async => Uint8List.fromList([1, 2, 3, 4]);
    await _crTap(t, 'crNoPic');
    await _crTap(t, 'crPick');
    await _crTap(t, 'crGo');
    await _crWork(t, () => !a.c!.posting);
    expect(_crToast(t), comEn('c.photoErr'));
    expect(a.blobs.files, isEmpty);
    expect(_crItems(a, 'posts'), before);

    // A picker that fails says so too; nothing changes.
    await _crTap(t, 'crNoPic');
    give = () => Future.error(StateError('already_active'));
    await _crTap(t, 'crPick');
    expect((_crToast(t), a.c!.newPost.pic), (comEn('c.photoErr'), null));
    // None picked: nothing.
    give = () async => null;
    await _crTap(t, 'crPick');
    expect(a.c!.newPost.pic, isNull);
  });

  testWidgets('a failed write drops the uploaded picture', (t) async {
    _crPicker(() async => _crJpg(400, 300));
    final a = await _crOpen(t);
    await _crTap(t, 'crKind-story');
    await _crTap(t, 'crPick');
    a.db.refuseOnce('feed/me1');
    await _crTap(t, 'crGo');
    await _crWork(t, () => !a.c!.posting);
    await comFlush(t);
    expect((comNav(t).current, _crToast(t)), ('create', comEn('com.readOnly')));
    expect(a.blobs.files, isEmpty);
    expect(_crItems(a, 'stories'), isEmpty);
  });

  testWidgets('no Storage: c.photoOff and no photo button', (t) async {
    final a = await _crOpen(t, bucket: '');
    expect(a.c!.hasBlobs, isFalse);
    expect(comKey('crPick'), findsNothing);
    final note = t.widget<Text>(comKey('crPhotoOff'));
    expect((note.data, note.style!.fontSize), (comEn('c.photoOff'), 14));
    // Where the photo button would be there is nothing, but the gaps around it stay (the web's empty .btns).
    expect(t.getTopLeft(comKey('crPhotoOff')).dy, 594);
    expect(t.getTopLeft(comKey('crText')).dy, closeTo(651.4, .7));
  });

  testWidgets('not joined: the gate', (t) async {
    final a = await _crOpen(t, db: seedMock(now)..put('feed/me1', null));
    expect(a.c!.joined, isFalse);
    expectAll([(comKey('crForm'), findsNothing), (comKey('crGate'), findsOneWidget)]);
    final note = t.widget<RichText>(find.descendant(of: comKey('crGate'), matching: find.byType(RichText)));
    expect(note.text.toPlainText(), '${comEn('c.joinFirst')} ${comEn('com.join')}');
    TextSpan? link;
    note.text.visitChildren((s) {
      if (s is TextSpan && s.text == comEn('com.join')) link = s;
      return true;
    });
    expect((link!.style!.fontWeight, link!.style!.color), (FontWeight.w700, const Color(0xFF1A4FD6)));
    // The link is the second "Join the community" in the note.
    await t.tapOnText(find.textRange.ofSubstring(comEn('com.join')).last);
    await comFlush(t);
    expect((comNav(t).current, comKey('cmJoin').evaluate().length), ('community', 1));
  });

  testWidgets('signed out: the gate', (t) async {
    await _crOpen(t, uid: null);
    expectAll([(comKey('crGate'), findsOneWidget), (comKey('crForm'), findsNothing)]);
  });

  testWidgets('signing out forgets what was being written', (t) async {
    _crPicker(() async => _crJpg(400, 300));
    final a = await _crOpen(t);
    await _crTap(t, 'crKind-story');
    await _crTap(t, 'crBg-4');
    await _crTap(t, 'crPick');
    await _crType(t, 'not for the next person');
    var signedOut = false;
    final out = a.c!.signOut().whenComplete(() => signedOut = true);
    await _crWork(t, () => a.c!.st == ComState.signin);
    await comIo(t, until: () => signedOut);
    await out;
    final d = a.c!.newPost;
    expect((d.kind, d.text, d.mood, d.bg, d.pic), ('post', '', null, 0, null));
    expect(comKey('crGate'), findsOneWidget);
  });

  testWidgets('a share that ends once the page was left and opened again empties the new page', (t) async {
    _crPicker(() async => _crJpg(1600, 800));
    final a = await _crOpen(t);
    await _crTap(t, 'crPick');
    await _crType(t, 'sent while away');
    await _crTap(t, 'crGo');
    expect(a.c!.posting, isTrue);
    await comGo(t, 'community');
    await comGo(t, 'create');
    expect(t.widget<TextField>(comKey('crText')).controller!.text, 'sent while away');
    await _crWork(t, () => !a.c!.posting);
    // The words went with the post: none to share twice. The page stays where you are.
    expect(_crItems(a, 'posts').first['text'], 'sent while away');
    expect((t.widget<TextField>(comKey('crText')).controller!.text, a.c!.newPost.pic), ('', null));
    expect((comNav(t).current, _crToast(t)), ('create', comEn('com.posted')));
  });

  testWidgets('read-only: neither the gate nor the form', (t) async {
    final a = await _crOpen(t);
    a.db.refuseOnce('feed/');
    await a.c!.toggleHeart('u2:p2');
    await comFlush(t);
    expect(a.c!.ro, isTrue);
    expectAll([(comKey('crGate'), findsNothing), (comKey('crForm'), findsNothing)]);
  });

  test('toJpeg lays a transparent PNG on black and gives a JPEG no wider than max', () {
    final png = img.Image(width: 400, height: 200, numChannels: 4);
    for (final px in png) {
      // The left half is red but quite transparent: it comes out black, as a canvas makes it.
      px
        ..r = 255
        ..g = 0
        ..b = 0
        ..a = px.x < 200 ? 0 : 255;
    }
    final out = toJpeg(img.encodePng(png), 100);
    expect(out.sublist(0, 3), [0xFF, 0xD8, 0xFF]);
    final back = img.decodeJpg(out)!;
    expect((back.width, back.height), (100, 50));
    final l = back.getPixel(20, 25), r = back.getPixel(80, 25);
    expect([l.r, l.g, l.b], everyElement(lessThan(16)));
    expect([r.r, r.g, r.b], [greaterThan(230), lessThan(30), lessThan(30)]);
    // Smaller than max: as it is; 1080 x 1 keeps a line of 1.
    expect(_crSize(toJpeg(img.encodePng(png), 1080)), (400, 200));
    expect(_crSize(toJpeg(img.encodePng(img.Image(width: 3000, height: 2)), 1080)), (1080, 1));
    expect(() => toJpeg(Uint8List.fromList([1, 2, 3]), 1080), throwsA(isA<FormatException>()));
  });

  test('pickJpeg: what the phone gives, made a JPEG; nothing picked, nothing', () async {
    final png = img.Image(width: 900, height: 300, numChannels: 4);
    final asked = _crPicker(() async => img.encodePng(png));
    final out = (await pickJpeg(600))!;
    expect(asked, [(600, ImageSource.gallery)]);
    expect(out.sublist(0, 2), [0xFF, 0xD8]);
    expect(_crSize(out), (600, 200));
    _crPicker(() async => null);
    expect(await pickJpeg(600, source: ImageSource.camera), isNull);
    _crPicker(() async => Uint8List(0));
    expect(await pickJpeg(600), isNull);
  });

  test("toJpeg turns a photo upright and keeps nothing of where it was taken", () {
    final photo = img.Image(width: 300, height: 100);
    photo.exif.imageIfd.orientation = 6; // to be turned a quarter clockwise
    photo.exif.gpsIfd.setGpsLocation(latitude: 36.8, longitude: 10.18);
    final src = img.encodeJpg(photo);
    expect(img.decodeJpg(src)!.exif.gpsIfd.hasGPSLatitude, isTrue);
    final out = img.decodeJpg(toJpeg(src, 1280))!;
    expect((out.width, out.height), (100, 300));
    expect((out.exif.isEmpty, out.exif.gpsIfd.hasGPSLatitude), (true, false));
  });
}
