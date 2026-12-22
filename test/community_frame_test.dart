// The community's frame: its bar (index.html #cmBar, css/pages.css), the account card (js/community/account.js),
// the feed's states (feed.js renderFeed), joining (data.js joinCom), pictures kept on the phone and how long ago
// something was (data.js ago), on in-memory Firebase with the people of tools/mock.js.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/community/blob_image.dart';
import 'package:nafas/community/community.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/community/people.dart';
import 'package:nafas/ui/icons.dart';
import 'package:nafas/ui/router.dart';
import 'package:nafas/ui/scope.dart';
import 'package:nafas/ui/shell.dart';
import 'package:nafas/ui/theme.dart';
import 'package:nafas/ui/widgets.dart';

import '../test_screens/fonts.dart';
import '../test_screens/temp_dir.dart';
import '../test_screens/today_states.dart';
import 'support/community_seed.dart';
import 'support/fake_firebase.dart';

late I18n _words;
late Formats _formats;

String _en(String key, [Map<String, Object?>? vars]) => _words.t('en', key, vars);

Finder _key(String k) => find.byKey(Key(k));

/// Each finder finds as its matcher says.
void _expectAll(List<(Finder, Matcher)> l, {String? reason}) {
  for (final (f, m) in l) {
    expect(f, m, reason: reason);
  }
}

/// The community's clock.
var _comTime = now;

/// The community bar's buttons, in order.
const _barIds = ['community', 'explore', 'create', 'activity', 'inbox', 'user'];

/// The app on a phone with the web screenshots' system bars, smoke-free since 3 days, with the community on
/// the fake Firebase ([db]: tools/mock.js's people), [uid] signed in from an earlier visit.
class _Frame {
  _Frame(this.c, this.db, this.auth, this.store);

  final Community? c;
  final MemoryDb db;
  final FakeAuth auth;
  final LocalStore store;
}

Future<_Frame> _open(
  WidgetTester t, {
  MemoryDb? db,
  String? uid = 'me1',
  FakeAuth? auth,
  bool backend = true,
  String lang = 'en',
  Map<String, String> stored = const {},
}) async {
  t.view.devicePixelRatio = 2;
  t.view.physicalSize = const Size(720, 1600);
  t.view.padding = const FakeViewPadding(top: 56, bottom: 48);
  t.view.viewPadding = const FakeViewPadding(top: 56, bottom: 48);
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(() {
    t.view.reset();
    t.platformDispatcher.clearAccessibilityFeaturesTestValue();
  });
  final dir = Directory.systemTemp.createTempSync('nafas_frame');
  addTearDown(() => deleteTestDir(dir));
  final d = db ?? seedMock(now), a = auth ?? FakeAuth();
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
    final b = fakeBackend(store, db: d, auth: a, uid: uid, clock: () => now);
    c = Community(connect: () async => b, store: store, clock: () => _comTime);
    addTearDown(c.dispose);
  }
  await t.pumpWidget(
      NafasApp(store: store, photos: photos, i18n: _words, formats: _formats, clock: () => now, community: c));
  await _flush(t); // the community starts after the first frame
  return _Frame(c, d, a, store);
}

/// Lets what is under way finish (the fakes answer in microtasks).
Future<void> _flush(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump();
  }
}

/// Lets what waits on the phone's storage (real files) finish, and what follows it.
Future<void> _io(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await t.pump();
  }
}

NavModel _nav(WidgetTester t) => NafasScope.read(t.element(find.byType(Shell))).nav;

Future<void> _go(WidgetTester t, String page) async {
  _nav(t).go(page);
  await _flush(t);
}

/// The bar's buttons that are lit.
List<String> _lit(WidgetTester t) => [
      for (final id in _barIds)
        if (t.widget<Semantics>(_key('cm-$id')).properties.selected ?? false) id,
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
    t.state<EditableTextState>(find.descendant(of: _key(k), matching: find.byType(EditableText))).widget.focusNode
        .hasFocus;

/// A picture of one pixel.
final _png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9aw'
    'AAAABJRU5ErkJggg==');

void main() {
  setUp(() => _comTime = now);
  setUpAll(() async {
    WidgetController.hitTestWarningShouldBeFatal = true;
    await loadAppFonts();
    _words = await I18n.load();
    _formats = await Formats.load();
  });

  test('ago matches Intl.RelativeTimeFormat', () {
    final v = jsonDecode(File('test/fixtures/format_vectors.json').readAsStringSync()) as Map<String, dynamic>;
    final ago = v['ago'] as Map<String, dynamic>, dates = v['dates'] as Map<String, dynamic>;
    expect(ago.keys, hasLength(10));
    for (final MapEntry(key: lang, value: cases) in ago.entries) {
      for (final c in cases as List) {
        expect(_formats.ago(c[0] as num, c[1] as int, lang), c[2], reason: '$lang ago ${c[0]}');
      }
      for (final c in (dates[lang] as Map)['dm'] as List) {
        expect(_formats.dayMonth(c[0] as int, lang), c[1], reason: '$lang day and month ${c[0]}');
      }
    }
    String en(int back) => _formats.ago(now - back, now, 'en');
    expect([en(0), en(5 * minute), en(3 * hour), en(day), en(3 * day), en(7 * day)],
        ['now', '5 min ago', '3 hr ago', 'yesterday', '3 days ago', '12 Dec']);
    String fr(int back) => _formats.ago(now - back, now, 'fr');
    expect([fr(0), fr(5 * minute), fr(day), fr(2 * day), fr(7 * day)],
        ['maintenant', 'il y a 5\u00a0min', 'hier', 'avant-hier', '12 déc.']);
    expect(_formats.ago(now - 3 * hour, now, 'ar'), 'قبل 3 ساعات');
    expect(_formats.ago(now - 3 * day, now, 'de'), 'vor 3 Tagen');
    expect(_formats.ago(now - minute, now, 'xx'), '1 min ago', reason: 'an unknown language: English');
    expect(_formats.ago(-1e300, now, 'en'), 'Invalid Date', reason: 'as the browser, for a time too far back');
  });

  testWidgets("the bar: six buttons, the page's lit, the dot on activity, messages counted up to 9+", (t) async {
    final db = seedMock(now)..put('dm/u2', _dmDoc(10));
    final f = await _open(t, db: db, stored: {'nafas.actSeen': '$now'});
    await _go(t, 'community');
    final xs = [for (final id in _barIds) t.getCenter(_key('cm-$id')).dx];
    expect(xs, [...xs]..sort(), reason: 'in order, from the start side');
    expect([for (final id in _barIds) t.widget<Semantics>(_key('cm-$id')).properties.label], [
      _en('nav.community'),
      _en('c.explore'),
      _en('c.newPost'),
      _en('c.activity'),
      _en('c.messages'),
      _en('c.myProfile'),
    ]);
    expect(_lit(t), ['community']);
    final svg = find.descendant(of: _key('cm-community'), matching: find.byType(Svg));
    final teal = NafasColors.of(t.element(svg)).teal;
    expect(t.widget<Svg>(svg).color, teal);
    expect(t.widget<Svg>(find.descendant(of: _key('cm-explore'), matching: find.byType(Svg))).color, isNot(teal));

    await t.tap(_key('cm-explore'));
    await _flush(t);
    expect(_nav(t).current, 'explore');
    expect(_lit(t), ['explore']);

    // Messages: ten from Sami, none read yet.
    expect(t.widget<Text>(_key('dmCnt')).data, '9+');
    f.c!.markRead('u2');
    await _flush(t);
    expect(_key('dmCnt'), findsNothing);
    db.put('dm/u2', _dmDoc(2, last: now + 2 * minute));
    await _flush(t);
    expect(t.widget<Text>(_key('dmCnt')).data, '2');

    // Activity: nothing new since it was last opened, then a heart from Dr Leila.
    expect(_key('actDot'), findsNothing);
    _leilaLikes(db, now + minute);
    await _flush(t);
    expect(find.descendant(of: _key('cm-activity'), matching: _key('actDot')), findsOneWidget);

    // Your own button: your picture, here your initial (you have joined).
    expect(find.descendant(of: _key('cmMe'), matching: find.text('Y')), findsOneWidget);
    await _go(t, 'me');
    expect(_key('cmBar'), findsNothing, reason: 'only on the community pages');
  });

  testWidgets('the community tab has a dot when something is new', (t) async {
    final f = await _open(t, stored: {'nafas.actSeen': '$now'});
    Finder dot() => find.descendant(of: _key('tab-community'), matching: _key('navDot'));
    expect(dot(), findsNothing);
    _leilaLikes(f.db, now + minute);
    await _flush(t);
    expect(dot(), findsOneWidget);
    _comTime = now + 2 * minute;
    f.c!.enterActivity();
    await _flush(t);
    expect(dot(), findsNothing);
    f.db.put('dm/u2', _dmDoc(1, last: now + 3 * minute));
    await _flush(t);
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
    // The picture as the screen would get it, or the error, outside the test's fake time (files and
    // decoding are real).
    Future<Object> load(ImageProvider p) async => (await t.runAsync<Object>(() async {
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

  testWidgets('off: com.offApp', (t) async {
    await _open(t, backend: false);
    await _go(t, 'community');
    expect(find.descendant(of: _key('cmOff'), matching: find.text(_en('com.offApp'))), findsOneWidget);
    _expectAll([(_key('acForm'), findsNothing), (_key('cmJoin'), findsNothing), (_key('cmLoad'), findsNothing)]);
    expect(_key('cmBar'), findsOneWidget);
  });

  testWidgets(
      'the account card: sign up needs an email and 8 characters (acc.badEmail, acc.weak); errors in words; '
      'forgot sends the link (Arabic for aeb, French for aeb-latn) and says acc.resetSent even for an unknown email',
      (t) async {
    final auth = FakeAuth()..signedIn('u9', email: 'taken@nafas.test');
    await auth.signOut();
    final f = await _open(t, uid: null, auth: auth);
    await _go(t, 'community');
    expect(f.c!.st, ComState.signin);
    expect(_key('acForm'), findsOneWidget);
    expect(find.text(_en('acc.title')), findsOneWidget);
    String msg() => t.widget<Text>(_key('acMsg')).data!;
    Finder go(String k) => find.descendant(of: _key('acGo'), matching: find.text(_en(k)));
    _expectAll([
      (go('acc.up'), findsOneWidget),
      (_key('acHint'), findsOneWidget),
      (_key('acForgot'), findsNothing),
      (_key('acMsg'), findsNothing),
    ]);
    expect(t.widget<Text>(_key('acHint')).data, _en('acc.passHint'));

    // A tap on what may be under the tab bar: scrolled to first.
    Future<void> tap(String k) async {
      await t.ensureVisible(_key(k));
      await t.pump();
      await t.tap(_key(k));
      await _flush(t);
    }

    Future<void> submit(String email, String pass) async {
      await t.enterText(_key('acEmail'), email);
      await t.enterText(_key('acPass'), pass);
      await tap('acGo');
    }

    await submit('nope', 'password1');
    expect(msg(), _en('acc.badEmail'));
    expect(_focused(t, 'acEmail'), isTrue);
    await submit('amel@nafas.test', '1234567');
    expect(msg(), _en('acc.weak'));
    expect(_focused(t, 'acPass'), isTrue);
    await submit('taken@nafas.test', 'password1');
    expect(msg(), _en('acc.taken'));
    expect(t.widget<Text>(_key('acMsg')).style!.color, NafasColors.of(t.element(_key('acMsg'))).coral);

    // Signing in: the link to choose a new password, no hint.
    await tap('acMode-in');
    _expectAll([
      (go('acc.in'), findsOneWidget),
      (_key('acHint'), findsNothing),
      (_key('acForgot'), findsOneWidget),
      (_key('acMsg'), findsNothing),
    ]);
    bool? on(String m) => t.widget<Pressable>(_key('acMode-$m')).toggled;
    expect((on('in'), on('up')), (true, false));
    await submit('taken@nafas.test', 'wrong-pass');
    expect(msg(), _en('acc.badLogin'));
    await submit('taken@nafas.test', '');
    expect(_key('acMsg'), findsNothing, reason: 'no password: nothing to say, the box takes the focus');
    expect(_focused(t, 'acPass'), isTrue);

    await t.enterText(_key('acEmail'), 'nobody');
    await tap('acForgot');
    expect(msg(), _en('acc.badEmail'));
    await t.enterText(_key('acEmail'), ' amel@nafas.test ');
    await tap('acForgot');
    expect(msg(), _en('acc.resetSent'));
    expect(t.widget<Text>(_key('acMsg')).style!.color, NafasColors.of(t.element(_key('acMsg'))).muted);
    auth.resetError = 'auth/user-not-found';
    await tap('acForgot');
    expect(msg(), _en('acc.resetSent'), reason: "it doesn't tell who has an account");
    auth.resetError = 'auth/too-many-requests';
    await tap('acForgot');
    expect(msg(), _en('acc.many'));
    auth.resetError = null;
    final s = NafasScope.read(t.element(find.byType(Shell))).store;
    for (final lang in ['aeb', 'aeb-latn', 'de']) {
      await t.runAsync(() => s.pickLang(lang));
      await _flush(t);
      await tap('acForgot');
    }
    expect([for (final (e, l) in auth.resets) '$e $l'],
        ['amel@nafas.test en', 'amel@nafas.test ar', 'amel@nafas.test fr', 'amel@nafas.test de']);
    await t.runAsync(() => s.pickLang('en'));

    // A new account: the card goes, the feed comes with its nickname box.
    await tap('acMode-up');
    await submit('amel@nafas.test', 'password1');
    await _io(t); // the new account's key, kept on the phone
    expect(f.c!.st, ComState.ready);
    _expectAll([(_key('acForm'), findsNothing), (_key('cmJoin'), findsOneWidget)]);
  });

  testWidgets('join: the rules, a nickname, then the feed', (t) async {
    final db = seedMock(now)..put('feed/me1', null);
    final f = await _open(t, db: db);
    await _go(t, 'explore');
    expect(f.c!.needJoin(), isTrue);
    await _flush(t);
    await t.pump(const Duration(milliseconds: 100));
    expect(_nav(t).current, 'community');
    expect(find.text(_en('c.joinFirst')), findsOneWidget);
    expect(_focused(t, 'cmNick'), isTrue);

    expect(find.descendant(of: _key('cmJoin'), matching: find.text(_en('com.rulesT'))), findsOneWidget);
    expect(find.descendant(of: _key('cmJoin'), matching: find.text(_en('com.rules'))), findsOneWidget);
    expect(find.descendant(of: _key('cmJoin'), matching: find.text(_en('com.nick'))), findsOneWidget);
    expect(find.descendant(of: _key('cmJoin'), matching: find.text(_en('com.nickHint'))), findsOneWidget);
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pump();
    expect(_focused(t, 'cmNick'), isFalse);
    await t.tap(_key('cmJoinBtn'));
    await _flush(t);
    expect(db.raw('feed/me1'), isNull, reason: 'no nickname: nothing written');
    expect(_focused(t, 'cmNick'), isTrue, reason: 'the box takes the focus');

    await t.enterText(_key('cmNick'), '  Yassine \u202e ');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await _flush(t);
    expect(db.raw('feed/me1')!['nick'], 'Yassine');
    expect(db.raw('feed/me1')!['last'], now);
    expect(find.text(_en('toast.saved')), findsOneWidget);
    expect(_key('cmJoin'), findsNothing);
    expect(f.c!.joined, isTrue);
    expect(_key('cmEmpty'), findsNothing, reason: 'there are posts');
    f.c!.filter = 'saved';
    await _flush(t);
    expect(t.widget<Text>(_key('cmEmpty')).data, _en('com.empty'));
    f.c!.filter = 'follow';
    await _flush(t);
    expect(t.widget<Text>(_key('cmEmpty')).data, _en('c.noFollowPosts'), reason: 'I follow no one yet');
  });

  testWidgets('read-only: com.readOnly', (t) async {
    final db = seedMock(now)
      ..put('feed/me1', null)
      ..refuseOnce('feed/');
    final f = await _open(t, db: db);
    await _go(t, 'community');
    expect(_key('cmRO'), findsNothing);
    await t.enterText(_key('cmNick'), 'Yassine');
    await t.tap(_key('cmJoinBtn'));
    await _flush(t);
    expect(f.c!.ro, isTrue);
    expect(find.descendant(of: _key('cmRO'), matching: find.text(_en('com.readOnly'))), findsOneWidget);
    expect(_key('cmJoin'), findsNothing, reason: 'nothing can be written');
  });

  testWidgets("pages under the bar have no header, sub-pages show a person's name", (t) async {
    await _open(t);
    for (final page in ['community', 'explore', 'create', 'activity', 'inbox']) {
      await _go(t, page);
      _expectAll([(_key('cmBar'), findsOneWidget), (_key('brand'), findsNothing), (_key('back'), findsNothing)],
          reason: page);
      expect(pages[page]!.tab, 'community');
    }
    final ctx = t.element(find.byType(Shell));
    Future<void> open(void Function(BuildContext) f) async {
      f(ctx);
      await _flush(t);
    }

    String title() => t.widget<Text>(_key('subT')).data!;
    await open((c) => openUser(c, 'u2'));
    expect((_nav(t).current, title()), ('person', 'Sami'));
    _expectAll([(_key('cmBar'), findsNothing), (_key('back'), findsOneWidget)]);
    await open((c) => openUser(c, 'u3'));
    expect((_nav(t).current, title()), ('person', 'Dr Leila'), reason: 'another person on the same page');
    await open((c) => openChat(c, 'u2'));
    expect((_nav(t).current, title()), ('chat', 'Sami'));
    expect(find.descendant(of: _key('subX'), matching: find.byType(ComAvatar)), findsOneWidget);
    await t.tap(_key('back'));
    await _flush(t);
    expect(_nav(t).current, 'person');
    await open((c) => openPost(c, 'u2:p1'));
    expect((_nav(t).current, title()), ('post', _en('c.postT')));
    await open((c) => openUser(c, 'me1'));
    expect(_nav(t).current, 'user');
    _expectAll([(_key('cmBar'), findsOneWidget), (_key('back'), findsNothing)]);
    expect(_lit(t), ['user']);
    await _go(t, 'mod');
    expect((_nav(t).current, title()), ('mod', _en('mod.title')));
    expect(pages['mod']!.parent, 'me');
    await _go(t, 'me');
    _expectAll([(_key('brand'), findsOneWidget), (_key('cmBar'), findsNothing)]);
  });
}
