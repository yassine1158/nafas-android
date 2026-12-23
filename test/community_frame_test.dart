// The community's frame: its bar (index.html #cmBar, css/pages.css), the account card (js/community/account.js),
// the feed's states (feed.js renderFeed), joining (data.js joinCom), pictures kept on the phone and how long ago
// something was (data.js ago), on in-memory Firebase with the people of tools/mock.js.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:nafas/community/blob_image.dart';
import 'package:nafas/community/community.dart';
import 'package:nafas/ui/community/people.dart';
import 'package:nafas/ui/icons.dart';
import 'package:nafas/ui/router.dart';
import 'package:nafas/ui/scope.dart';
import 'package:nafas/ui/shell.dart';
import 'package:nafas/ui/theme.dart';
import 'package:nafas/ui/widgets.dart';

import '../test_screens/temp_dir.dart';
import '../test_screens/today_states.dart';
import 'support/com_app.dart';
import 'support/community_seed.dart';
import 'support/fake_firebase.dart';

/// The community bar's buttons, in order.
const _barIds = ['community', 'explore', 'create', 'activity', 'inbox', 'user'];

/// The bar's buttons that are lit.
List<String> _lit(WidgetTester t) => [
      for (final id in _barIds)
        if (t.widget<Semantics>(comKey('cm-$id')).properties.selected ?? false) id,
    ];

/// [n] messages from [from] to me1, [step] apart up to [last]. They are counted before they are opened.
Map<String, Object?> _dmDoc(int n, {int? last, int step = 60000}) => {
      'out': [
        for (var i = 0; i < n; i++)
          {'id': 'm$i', 'to': 'me1', 'at': (last ?? now) - (n - 1 - i) * step, 'iv': 'AAAAAAAAAAAAAAAA', 'ct': 'AAAA'},
      ],
    };

/// A heart on my post m1 from Dr Leila, at [at].
void _leilaLikes(MemoryDb db, int at) => db.put('feed/u3', {
      ...mockLeila(now),
      'last': at,
      'hearts': ['u2:p1', 'me1:m1'],
    });

bool _focused(WidgetTester t, String k) =>
    t.state<EditableTextState>(find.descendant(of: comKey(k), matching: find.byType(EditableText))).widget.focusNode
        .hasFocus;

/// A picture of one pixel.
final _png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9aw'
    'AAAABJRU5ErkJggg==');

void main() {
  setUpAll(loadCommunityTests);

  test('ago matches Intl.RelativeTimeFormat', () {
    final v = jsonDecode(File('test/fixtures/format_vectors.json').readAsStringSync()) as Map<String, dynamic>;
    final ago = v['ago'] as Map<String, dynamic>, dates = v['dates'] as Map<String, dynamic>;
    expect(ago.keys, hasLength(10));
    for (final MapEntry(key: lang, value: cases) in ago.entries) {
      for (final c in cases as List) {
        expect(comFormats.ago(c[0] as num, c[1] as int, lang), c[2], reason: '$lang ago ${c[0]}');
      }
      for (final c in (dates[lang] as Map)['dm'] as List) {
        expect(comFormats.dayMonth(c[0] as int, lang), c[1], reason: '$lang day and month ${c[0]}');
      }
    }
    String en(int back) => comFormats.ago(now - back, now, 'en');
    expect([en(0), en(5 * minute), en(3 * hour), en(day), en(3 * day), en(7 * day)],
        ['now', '5 min ago', '3 hr ago', 'yesterday', '3 days ago', '12 Dec']);
    String fr(int back) => comFormats.ago(now - back, now, 'fr');
    expect([fr(0), fr(5 * minute), fr(day), fr(2 * day), fr(7 * day)],
        ['maintenant', 'il y a 5\u00a0min', 'hier', 'avant-hier', '12 déc.']);
    expect(comFormats.ago(now - 3 * hour, now, 'ar'), 'قبل 3 ساعات');
    expect(comFormats.ago(now - 3 * day, now, 'de'), 'vor 3 Tagen');
    expect(comFormats.ago(now - minute, now, 'xx'), '1 min ago', reason: 'an unknown language: English');
    expect(comFormats.ago(-1e300, now, 'en'), 'Invalid Date', reason: 'as the browser, for a time too far back');
  });

  testWidgets("the bar: six buttons, the page's lit, the dot on activity, messages counted up to 9+", (t) async {
    final db = seedMock(now)..put('dm/u2', _dmDoc(10));
    final f = await openCommunity(t, db: db, stored: {'nafas.actSeen': '$now'});
    await comGo(t, 'community');
    final xs = [for (final id in _barIds) t.getCenter(comKey('cm-$id')).dx];
    expect(xs, [...xs]..sort(), reason: 'in order, from the start side');
    expect([for (final id in _barIds) t.widget<Semantics>(comKey('cm-$id')).properties.label], [
      comEn('nav.community'),
      comEn('c.explore'),
      comEn('c.newPost'),
      comEn('c.activity'),
      comEn('c.messages'),
      comEn('c.myProfile'),
    ]);
    expect(_lit(t), ['community']);
    final svg = find.descendant(of: comKey('cm-community'), matching: find.byType(Svg));
    final teal = NafasColors.of(t.element(svg)).teal;
    expect(t.widget<Svg>(svg).color, teal);
    expect(t.widget<Svg>(find.descendant(of: comKey('cm-explore'), matching: find.byType(Svg))).color, isNot(teal));

    await t.tap(comKey('cm-explore'));
    await comFlush(t);
    expect(comNav(t).current, 'explore');
    expect(_lit(t), ['explore']);

    // Messages: ten from Sami, none read yet.
    expect(t.widget<Text>(comKey('dmCnt')).data, '9+');
    f.c!.markRead('u2');
    await comFlush(t);
    expect(comKey('dmCnt'), findsNothing);
    db.put('dm/u2', _dmDoc(2, last: now + 2 * minute));
    await comFlush(t);
    expect(t.widget<Text>(comKey('dmCnt')).data, '2');

    // Activity: nothing new since it was last opened, then a heart from Dr Leila.
    expect(comKey('actDot'), findsNothing);
    _leilaLikes(db, now + minute);
    await comFlush(t);
    expect(find.descendant(of: comKey('cm-activity'), matching: comKey('actDot')), findsOneWidget);

    // Your own button: your picture, here your initial (you have joined).
    expect(find.descendant(of: comKey('cmMe'), matching: find.text('Y')), findsOneWidget);
    await comGo(t, 'me');
    expect(comKey('cmBar'), findsNothing, reason: 'only on the community pages');
  });

  testWidgets('the community tab has a dot when something is new', (t) async {
    final f = await openCommunity(t, stored: {'nafas.actSeen': '$now'});
    Finder dot() => find.descendant(of: comKey('tab-community'), matching: comKey('navDot'));
    expect(dot(), findsNothing);
    _leilaLikes(f.db, now + minute);
    await comFlush(t);
    expect(dot(), findsOneWidget);
    comNow = now + 2 * minute;
    f.c!.enterActivity();
    await comFlush(t);
    expect(dot(), findsNothing);
    f.db.put('dm/u2', _dmDoc(1, last: now + 3 * minute));
    await comFlush(t);
    expect(dot(), findsOneWidget, reason: 'a message too');
  });

  testWidgets('BlobImage downloads once and then reads the file', (t) async {
    final dir = Directory.systemTemp.createTempSync('nafas_blobs');
    addTearDown(() => deleteTestDir(dir));
    final asked = <String>[];
    BlobImage.dir = dir;
    BlobImage.fetch = (url) async {
      asked.add(url);
      return _png;
    };
    addTearDown(() {
      BlobImage.dir = null;
      BlobImage.fetch = BlobImage.download;
    });
    Future<Object> load(ImageProvider p) => _loadPicture(t, p);
    Matcher pixel() => isA<ui.Image>().having((i) => (i.width, i.height), 'size', (1, 1));

    const a = BlobImage('me1_mjh0yu94cl7lcg00', 'https://blobs.test/u%2Fme1%2Fmjh0yu94cl7lcg00?alt=media');
    expect(await load(a), pixel());
    expect(asked, [a.url]);
    expect(File('${dir.path}/blobs/me1_mjh0yu94cl7lcg00').readAsBytesSync(), _png);

    PaintingBinding.instance.imageCache.clear();
    expect(await load(const BlobImage('me1_mjh0yu94cl7lcg00', 'https://elsewhere.test/x')), pixel());
    expect(asked, hasLength(1), reason: 'the second time, from the phone');
    expect(const BlobImage('a', 'x'), const BlobImage('a', 'y'), reason: 'an id is always the same picture');

    // A name that is not an asset id never reaches the disk; a failed download is not kept.
    BlobImage.fetch = (url) async {
      asked.add(url);
      throw const HttpException('404');
    };
    expect(await load(const BlobImage('../x', 'https://blobs.test/x')), isArgumentError);
    expect(await load(const BlobImage('u2_gone', 'https://blobs.test/gone')), isA<HttpException>());
    expect(asked, hasLength(2), reason: 'only the good id was asked for');
    final kept = dir.listSync(recursive: true).whereType<File>().map((f) => f.uri.pathSegments.last);
    expect(kept, ['me1_mjh0yu94cl7lcg00']);
  });

  testWidgets('BlobImage: a picture bigger than any the app makes opens smaller, the app\'s own as they are',
      (t) async {
    final pics = {
      'wide': img.encodePng(img.Image(width: 3000, height: 40, numChannels: 1)),
      'tall': img.encodePng(img.Image(width: 30, height: 2500, numChannels: 1)),
      'story': img.encodePng(img.Image(width: 720, height: 1280, numChannels: 1)),
    };
    BlobImage.fetch = (url) async => pics[url]!;
    addTearDown(() => BlobImage.fetch = BlobImage.download);
    Matcher size(int w, int h) => isA<ui.Image>().having((i) => (i.width, i.height), 'size', (w, h));
    // 2048 px on the longer side, the other side in proportion
    expect(await _loadPicture(t, const BlobImage('u2_wide', 'wide')), size(2048, 27));
    expect(await _loadPicture(t, const BlobImage('u2_tall', 'tall')), size(25, 2048));
    expect(await _loadPicture(t, const BlobImage('u2_story', 'story')), size(720, 1280));
  });

  testWidgets('BlobImage: a picture too big to open (made to crash the phones that show it) is not opened',
      (t) async {
    final dir = Directory.systemTemp.createTempSync('nafas_blobs');
    addTearDown(() => deleteTestDir(dir));
    // 25 million pixels in a few kB: opened whole, it would take 100 MB
    final huge = img.encodePng(img.Image(width: 5000, height: 5000, format: img.Format.uint1, numChannels: 1));
    BlobImage.dir = dir;
    BlobImage.fetch = (url) async => huge;
    addTearDown(() {
      BlobImage.dir = null;
      BlobImage.fetch = BlobImage.download;
    });
    expect(huge.length, lessThan(BlobImage.maxBytes));
    expect(await _loadPicture(t, const BlobImage('u2_huge', 'huge')), isUnsupportedError);
    expect(dir.listSync(recursive: true).whereType<File>(), isEmpty, reason: 'not kept either');
  });

  testWidgets('off: com.offApp', (t) async {
    await openCommunity(t, backend: false);
    await comGo(t, 'community');
    expect(find.descendant(of: comKey('cmOff'), matching: find.text(comEn('com.offApp'))), findsOneWidget);
    expectAll([(comKey('acForm'), findsNothing), (comKey('cmJoin'), findsNothing), (comKey('cmLoad'), findsNothing)]);
    expect(comKey('cmBar'), findsOneWidget);
  });

  testWidgets(
      'the account card: sign up needs an email and 8 characters (acc.badEmail, acc.weak); errors in words; '
      'forgot sends the link (Arabic for aeb, French for aeb-latn) and says acc.resetSent even for an unknown email',
      (t) async {
    final auth = FakeAuth()..signedIn('u9', email: 'taken@nafas.test');
    await auth.signOut();
    final f = await openCommunity(t, uid: null, auth: auth);
    await comGo(t, 'community');
    expect(f.c!.st, ComState.signin);
    expect(comKey('acForm'), findsOneWidget);
    expect(find.text(comEn('acc.title')), findsOneWidget);
    String msg() => t.widget<Text>(comKey('acMsg')).data!;
    Finder go(String k) => find.descendant(of: comKey('acGo'), matching: find.text(comEn(k)));
    expectAll([
      (go('acc.up'), findsOneWidget),
      (comKey('acHint'), findsOneWidget),
      (comKey('acForgot'), findsNothing),
      (comKey('acMsg'), findsNothing),
    ]);
    expect(t.widget<Text>(comKey('acHint')).data, comEn('acc.passHint'));

    // A tap on what may be under the tab bar: scrolled to first.
    Future<void> tap(String k) async {
      await t.ensureVisible(comKey(k));
      await t.pump();
      await t.tap(comKey(k));
      await comFlush(t);
    }

    Future<void> submit(String email, String pass) async {
      await t.enterText(comKey('acEmail'), email);
      await t.enterText(comKey('acPass'), pass);
      await tap('acGo');
    }

    await submit('nope', 'password1');
    expect(msg(), comEn('acc.badEmail'));
    expect(_focused(t, 'acEmail'), isTrue);
    await submit('amel@nafas.test', '1234567');
    expect(msg(), comEn('acc.weak'));
    expect(_focused(t, 'acPass'), isTrue);
    await submit('taken@nafas.test', 'password1');
    expect(msg(), comEn('acc.taken'));
    expect(t.widget<Text>(comKey('acMsg')).style!.color, NafasColors.of(t.element(comKey('acMsg'))).coral);

    // Signing in: the link to choose a new password, no hint.
    await tap('acMode-in');
    expectAll([
      (go('acc.in'), findsOneWidget),
      (comKey('acHint'), findsNothing),
      (comKey('acForgot'), findsOneWidget),
      (comKey('acMsg'), findsNothing),
    ]);
    bool? on(String m) => t.widget<Pressable>(comKey('acMode-$m')).toggled;
    expect((on('in'), on('up')), (true, false));
    await submit('taken@nafas.test', 'wrong-pass');
    expect(msg(), comEn('acc.badLogin'));
    await submit('taken@nafas.test', '');
    expect(comKey('acMsg'), findsNothing, reason: 'no password: nothing to say, the box takes the focus');
    expect(_focused(t, 'acPass'), isTrue);

    await t.enterText(comKey('acEmail'), 'nobody');
    await tap('acForgot');
    expect(msg(), comEn('acc.badEmail'));
    await t.enterText(comKey('acEmail'), ' amel@nafas.test ');
    await tap('acForgot');
    expect(msg(), comEn('acc.resetSent'));
    expect(t.widget<Text>(comKey('acMsg')).style!.color, NafasColors.of(t.element(comKey('acMsg'))).muted);
    auth.resetError = 'auth/user-not-found';
    await tap('acForgot');
    expect(msg(), comEn('acc.resetSent'), reason: "it doesn't tell who has an account");
    auth.resetError = 'auth/too-many-requests';
    await tap('acForgot');
    expect(msg(), comEn('acc.many'));
    auth.resetError = null;
    final s = NafasScope.read(t.element(find.byType(Shell))).store;
    for (final lang in ['aeb', 'aeb-latn', 'de']) {
      await t.runAsync(() => s.pickLang(lang));
      await comFlush(t);
      await tap('acForgot');
    }
    expect([for (final (e, l) in auth.resets) '$e $l'],
        ['amel@nafas.test en', 'amel@nafas.test ar', 'amel@nafas.test fr', 'amel@nafas.test de']);
    await t.runAsync(() => s.pickLang('en'));

    // A new account: the card goes, the feed comes with its nickname box.
    await tap('acMode-up');
    await submit('amel@nafas.test', 'password1');
    await comIo(t, until: () => f.c!.st == ComState.ready); // the new account's key, kept on the phone
    expect(f.c!.st, ComState.ready);
    expectAll([(comKey('acForm'), findsNothing), (comKey('cmJoin'), findsOneWidget)]);
  });

  testWidgets('the join card shows the rules, the consent line and opens the privacy page, Back returns to it',
      (t) async {
    final db = seedMock(now)..put('feed/me1', null);
    await openCommunity(t, db: db);
    await comGo(t, 'community');
    final rules = comEn('com.rules').split('\n');
    expect(rules, hasLength(8));
    for (final (i, r) in rules.indexed) {
      expect(find.descendant(of: comKey('cmJoin'), matching: comKey('rule-$i')), findsOneWidget, reason: 'rule $i');
      expect(t.widget<Text>(comKey('rule-$i')).data, r);
    }
    expect(find.descendant(of: comKey('cmJoin'), matching: find.text(comEn('com.agree'))), findsOneWidget);
    final link = find.descendant(of: comKey('cmJoin'), matching: comKey('cmPriv'));
    expect(find.descendant(of: link, matching: find.text(comEn('priv.title'))), findsOneWidget);
    expect(t.getTopLeft(find.text(comEn('priv.title'))).dx, t.getTopLeft(find.text(comEn('com.agree'))).dx,
        reason: 'the link lines up with the sentence above it, like the rest of the card');
    await Scrollable.ensureVisible(t.element(link), alignment: .5); // the top is under the community bar
    await t.pump();
    await t.tap(link);
    await comFlush(t);
    await t.pump(const Duration(milliseconds: 600));
    expect(comNav(t).current, 'privacy');
    expect(comNav(t).tab, 'community', reason: 'the community tab stays lit');
    expect(comKey('priv-rules'), findsOneWidget);
    await t.binding.handlePopRoute();
    await comFlush(t);
    await t.pump(const Duration(milliseconds: 600));
    expect(comNav(t).current, 'community');
    expect(comKey('cmJoin'), findsOneWidget);
  });

  testWidgets('join: the rules, a nickname, then the feed', (t) async {
    final db = seedMock(now)..put('feed/me1', null);
    final f = await openCommunity(t, db: db);
    await comGo(t, 'explore');
    expect(f.c!.needJoin(), isTrue);
    await comFlush(t);
    await t.pump(const Duration(milliseconds: 100));
    expect(comNav(t).current, 'community');
    expect(find.text(comEn('c.joinFirst')), findsOneWidget);
    expect(_focused(t, 'cmNick'), isTrue);

    expect(find.descendant(of: comKey('cmJoin'), matching: find.text(comEn('com.rulesT'))), findsOneWidget);
    for (final (i, r) in comEn('com.rules').split('\n').indexed) {
      expect(find.descendant(of: comKey('cmJoin'), matching: find.text(r)), findsOneWidget, reason: 'rule $i');
    }
    expect(find.descendant(of: comKey('cmJoin'), matching: find.text(comEn('com.nick'))), findsOneWidget);
    expect(find.descendant(of: comKey('cmJoin'), matching: find.text(comEn('com.nickHint'))), findsOneWidget);
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pump();
    expect(_focused(t, 'cmNick'), isFalse);
    await t.tap(comKey('cmJoinBtn'));
    await comFlush(t);
    expect(db.raw('feed/me1'), isNull, reason: 'no nickname: nothing written');
    expect(_focused(t, 'cmNick'), isTrue, reason: 'the box takes the focus');

    await t.enterText(comKey('cmNick'), '  Yassine \u202e ');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await comFlush(t);
    expect(db.raw('feed/me1')!['nick'], 'Yassine');
    expect(db.raw('feed/me1')!['last'], now);
    expect(find.descendant(of: comKey('toast'), matching: find.text(comEn('toast.saved'))), findsOneWidget);
    expect(comKey('cmJoin'), findsNothing);
    expect(f.c!.joined, isTrue);
    expect(comKey('cmEmpty'), findsNothing, reason: 'there are posts');
    f.c!.filter = 'saved';
    await comFlush(t);
    expect(t.widget<Text>(comKey('cmEmpty')).data, comEn('com.empty'));
    f.c!.filter = 'follow';
    await comFlush(t);
    expect(t.widget<Text>(comKey('cmEmpty')).data, comEn('c.noFollowPosts'), reason: 'I follow no one yet');
  });

  testWidgets('read-only: com.readOnly', (t) async {
    final db = seedMock(now)
      ..put('feed/me1', null)
      ..refuseOnce('feed/');
    final f = await openCommunity(t, db: db);
    await comGo(t, 'community');
    expect(comKey('cmRO'), findsNothing);
    await t.enterText(comKey('cmNick'), 'Yassine');
    // Under the rules and the consent line: scrolled to the middle (the top is under the community bar).
    await Scrollable.ensureVisible(t.element(comKey('cmJoinBtn')), alignment: .5);
    await t.pump();
    await t.tap(comKey('cmJoinBtn'));
    await comFlush(t);
    expect(f.c!.ro, isTrue);
    comNav(t).toTop(animate: false); // the note is at the top of the feed
    await t.pump();
    expect(find.descendant(of: comKey('cmRO'), matching: find.text(comEn('com.readOnly'))), findsOneWidget);
    expect(comKey('cmJoin'), findsNothing, reason: 'nothing can be written');
  });

  testWidgets("pages under the bar have no header, sub-pages show a person's name", (t) async {
    await openCommunity(t);
    for (final page in ['community', 'explore', 'create', 'activity', 'inbox']) {
      await comGo(t, page);
      expectAll([(comKey('cmBar'), findsOneWidget), (comKey('brand'), findsNothing), (comKey('back'), findsNothing)],
          reason: page);
      expect(pages[page]!.tab, 'community');
    }
    final ctx = t.element(find.byType(Shell));
    Future<void> open(void Function(BuildContext) f) async {
      f(ctx);
      await comFlush(t);
    }

    String title() => t.widget<Text>(comKey('subT')).data!;
    await open((c) => openUser(c, 'u2'));
    expect((comNav(t).current, title()), ('person', 'Sami'));
    expectAll([(comKey('cmBar'), findsNothing), (comKey('back'), findsOneWidget)]);
    await open((c) => openUser(c, 'u3'));
    expect((comNav(t).current, title()), ('person', 'Dr Leila'), reason: 'another person on the same page');
    await open((c) => openChat(c, 'u2'));
    expect((comNav(t).current, title()), ('chat', 'Sami'));
    expect(find.descendant(of: comKey('subX'), matching: find.byType(ComAvatar)), findsOneWidget);
    await t.tap(comKey('back'));
    await comFlush(t);
    expect(comNav(t).current, 'person');
    await open((c) => openPost(c, 'u2:p1'));
    expect((comNav(t).current, title()), ('post', comEn('c.postT')));
    await open((c) => openUser(c, 'me1'));
    expect(comNav(t).current, 'user');
    expectAll([(comKey('cmBar'), findsOneWidget), (comKey('back'), findsNothing)]);
    expect(_lit(t), ['user']);
    await comGo(t, 'mod');
    expect((comNav(t).current, title()), ('mod', comEn('mod.title')));
    expect(pages['mod']!.parent, 'me');
    await comGo(t, 'me');
    expectAll([(comKey('brand'), findsOneWidget), (comKey('cmBar'), findsNothing)]);
  });
}

/// The picture as the screen would get it, or the error, outside the test's fake time (files and decoding are
/// real).
Future<Object> _loadPicture(WidgetTester t, ImageProvider p) async => (await t.runAsync<Object>(() async {
      final done = Completer<ui.Image>();
      final stream = p.resolve(ImageConfiguration.empty);
      final l = ImageStreamListener((i, _) => done.complete(i.image.clone()),
          onError: (e, s) => done.isCompleted ? null : done.completeError(e, s ?? StackTrace.current));
      stream.addListener(l);
      try {
        return await done.future.timeout(const Duration(seconds: 5));
      } on Object catch (e) {
        return e;
      } finally {
        stream.removeListener(l);
      }
    }))!;
