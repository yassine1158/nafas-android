// The community's state (lib/community/community.dart) on in-memory Firebase (test/support/fake_firebase.dart),
// with the people of the web app's tools/mock.js: Sami (u2), Dr Leila (u3) and you, Yassine (me1).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nafas/community/community.dart';
import 'package:nafas/community/crypto.dart';
import 'package:nafas/community/vault.dart';
import 'package:nafas/core/community.dart';
import 'package:nafas/core/model.dart';
import 'package:nafas/data/local_store.dart';

import 'support/community_seed.dart';
import 'support/fake_firebase.dart';

const _t0 = 1766400000000, _oneHour = 3600000, _oneDay = 86400000;
var _clockNow = _t0;

/// Smoke-free since 3 days and 5 hours before [_t0]: a post at [_t0] is on day 4.
const _quitProfile = Profile(
    quitAt: _t0 - 3 * _oneDay - 5 * _oneHour, perDay: 15, perPack: 20, packPrice: 9.5, currency: 'TND', updatedAt: _t0);

/// tools/mock.js's seed, at [_t0].
MemoryDb _seed([MemoryDb? into]) => seedMock(_t0, into);

/// One phone: its storage, its account, and what the app said (toasts: the key, then the values as JSON).
class _Phone {
  _Phone(this.c, this.db, this.store, this.auth, this.blobs, this.said);

  final Community c;
  final MemoryDb db;
  final LocalStore store;
  final FakeAuth auth;
  final FakeBlobs blobs;
  final List<String> said;
}

Future<_Phone> _phone({
  MemoryDb? db,
  String? uid = 'me1',
  bool owner = false,
  Map<String, String> stored = const {},
  bool noBackend = false,
  bool brokenBackend = false,
}) async {
  final d = db ?? _seed();
  final store = await LocalStore.open(Directory.systemTemp.createTempSync('nafas_com_'));
  for (final MapEntry(:key, :value) in stored.entries) {
    await store.setItem(key, value);
  }
  final auth = FakeAuth(), blobs = FakeBlobs();
  final b = fakeBackend(store, db: d, auth: auth, blobs: blobs, uid: uid, owner: owner, clock: () => _clockNow);
  final said = <String>[];
  final c = Community(
    connect: () async {
      if (brokenBackend) throw Exception('no Firebase');
      return noBackend ? null : b;
    },
    store: store,
    clock: () => _clockNow,
  )
    ..attach(profile: () => _quitProfile, lang: () => 'en')
    ..say = (key, [vars]) => said.add(vars == null ? key : '$key ${jsonEncode(vars)}');
  addTearDown(c.dispose);
  return _Phone(c, d, store, auth, blobs, said);
}

/// Lets every listener, write and decryption under way finish.
Future<void> _settle() async {
  for (var i = 0; i < 30; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<_Phone> _ready({MemoryDb? db, String uid = 'me1', bool owner = false}) async {
  final p = await _phone(db: db, uid: uid, owner: owner);
  await p.c.start();
  await _settle();
  return p;
}

/// The writes of [path] that went through, oldest first.
List<Map<String, Object?>?> _writesOf(MemoryDb db, String path) => [
      for (final (p, v) in db.writes)
        if (p == path) v,
    ];

Map<String, Object?> _pubOf(P256Keys k) => {'kty': 'EC', 'crv': 'P-256', 'x': k.pub['x'], 'y': k.pub['y']};

void main() {
  setUp(() => _clockNow = _t0);

  test('off without a backend, sign-in card without an account, then loading and ready', () async {
    final off = await _phone(noBackend: true);
    expect(off.c.st, ComState.idle);
    await off.c.start();
    expect(off.c.st, ComState.off);
    expect(off.c.waitKey, 'com.offApp');

    final broken = await _phone(brokenBackend: true);
    await broken.c.start();
    expect(broken.c.st, ComState.error);

    final denied = await _phone();
    denied.db.refuseReads('feed/');
    await denied.c.start();
    await _settle();
    expect((denied.c.st, denied.c.slow), (ComState.error, true));

    final p = await _phone(uid: null);
    final states = <ComState>[];
    p.c.addListener(() => states.add(p.c.st));
    await p.c.start();
    expect(p.c.st, ComState.signin);
    expect(p.c.waitKey, 'acc.first');
    expect(states, [ComState.loading, ComState.signin]);
    expect((p.c.me, p.c.email), (null, ''));

    // what the account card says
    expect(await p.c.signUp('nope', 'longpassword'), 'acc.badEmail');
    expect(await p.c.signUp('new@nafas', 'longpassword'), 'acc.badEmail');
    expect(await p.c.signUp('new@nafas.test', 'seven77'), 'acc.weak');
    expect(await p.c.signIn('new@nafas.test', ''), '');
    expect(await p.c.signIn('new@nafas.test', 'whatever1'), 'acc.badLogin');
    expect(p.c.st, ComState.signin);

    states.clear();
    expect(await p.c.signUp('  new@nafas.test ', 'longpassword'), isNull);
    expect(states.first, ComState.loading);
    expect((p.c.me, p.c.email), ('uid1', 'new@nafas.test'));
    expect(p.c.waitKey, 'com.loading');
    await _settle();
    expect(p.c.st, ComState.ready);
    expect(p.c.slow, isFalse);
    expect(p.c.feed.map((x) => x.key), ['u2:p1', 'me1:m1', 'u3:d1', 'u2:p2']);
    expect((p.c.mineReady, p.c.mine, p.c.joined), (true, null, false));
    expect(p.c.hasBlobs, isTrue);
  });

  test('the reset email: in the app\'s language, and the same answer whether or not there is an account', () async {
    final p = await _phone(uid: null);
    await p.c.start();
    expect(await p.c.forgot('nope'), 'acc.badEmail');
    for (final (lang, mail) in [('aeb', 'ar'), ('aeb-latn', 'fr'), ('de', 'de')]) {
      p.c.attach(profile: () => null, lang: () => lang);
      expect(await p.c.forgot(' a@nafas.test '), 'acc.resetSent');
      expect(p.auth.resets.last, ('a@nafas.test', mail));
    }
    p.auth.resetError = 'auth/user-not-found';
    expect(await p.c.forgot('a@nafas.test'), 'acc.resetSent');
    p.auth.resetError = 'auth/too-many-requests';
    expect(await p.c.forgot('a@nafas.test'), 'acc.many');
    p.auth.resetError = 'auth/network-request-failed';
    expect(await p.c.forgot('a@nafas.test'), 'com.err');
  });

  testWidgets('slow after 10 s without the server', (t) async {
    final store = (await t.runAsync(() => LocalStore.open(Directory.systemTemp.createTempSync('nafas_com_'))))!;
    final db = _seed()..holdServer = true;
    final c = Community(
      connect: () async => fakeBackend(store, db: db, uid: 'me1', clock: () => _clockNow),
      store: store,
      clock: () => _clockNow,
    );
    await c.start();
    await t.pump();
    expect((c.st, c.slow, c.mineReady), (ComState.ready, false, false)); // the cache's copy
    await t.pump(const Duration(seconds: 9));
    expect(c.slow, isFalse);
    await t.pump(const Duration(seconds: 1));
    expect(c.slow, isTrue);
    db.release();
    await t.pump();
    expect((c.slow, c.mineReady), (false, true));
    c.dispose();
  });

  test('feed, people and followers from every doc, mine included, banned and hidden left out', () async {
    final p = await _ready();
    final c = p.c;
    expect((c.st, c.me, c.mineReady, c.joined, c.owner, c.ro), (ComState.ready, 'me1', true, true, false, false));
    expect(c.feed.map((x) => x.key), ['u2:p1', 'me1:m1', 'u3:d1', 'u2:p2']);
    expect(c.items['u3:d1']!.doctor!.name, 'Dr Leila');
    expect(c.items['u2:p1']!.hearts, 2);
    expect(c.items['u2:p2']!.replies.map((r) => r.key), ['u3:r2', 'u3:r3', 'u3:r4']);
    expect(c.items['me1:m1']!.replies.map((r) => r.text), ['Bravo, keep going!']);
    expect(c.people.keys.toSet(), {'u2', 'u3', 'me1'});
    expect((c.people['u3']!.name, c.people['u3']!.nick), ('Dr Leila', 'drleila'));
    expect(c.people['me1']!.followers.map((f) => (f.u, f.at)), [('u2', _t0 - 5 * _oneHour)]);
    expect(c.people['u2']!.followers.map((f) => f.u), ['me1']);
    expect(c.people['u3']!.followers, isEmpty);
    expect([c.nameOf('u3'), c.nameOf('me1'), c.nameOf('nobody')], ['Dr Leila', 'Yassine', '…']);
    expect([c.following('u2'), c.following('u3')], [true, false]);

    // the feed's filters
    expect(c.shown().length, 4);
    c.filter = 'dr';
    expect(c.shown().map((x) => x.key), ['u3:d1']);
    c.filter = 'follow';
    expect(c.shown().map((x) => x.key), ['u2:p1', 'me1:m1', 'u2:p2']);
    c.filter = 'saved';
    expect(c.shown(), isEmpty);
    c.toggleSaved('u2:p2');
    expect(c.shown().map((x) => x.key), ['u2:p2']);

    // the owner hides a post and bans someone
    p.db.put('mod/state', mockMod(hidden: ['u2:p1'], banned: ['u3']));
    await _settle();
    c.filter = 'all';
    expect(c.feed.map((x) => x.key), ['me1:m1', 'u2:p2']);
    expect(c.items['u2:p2']!.replies, isEmpty);
    expect(c.people.keys.toSet(), {'u2', 'me1'});

    // my own doc counts when the newest 120 leave it out
    final db = _seed();
    for (var i = 0; i < 120; i++) {
      db.put('feed/x$i', {'nick': 'X$i', 'last': _t0 - 60000});
    }
    final q = await _ready(db: db);
    expect(q.c.feed.map((x) => x.key), ['me1:m1']);
    expect(q.c.people.length, 121);
  });

  test('writes wait for the server copy and go one at a time', () async {
    final p = await _phone(db: _seed()..holdServer = true);
    await p.c.start();
    await _settle();
    expect((p.c.st, p.c.mineReady, p.c.joined), (ComState.ready, false, true));
    expect(await p.c.toggleHeart('u2:p2'), isFalse);
    expect(p.said, ['com.loading']);
    expect(_writesOf(p.db, 'feed/me1'), isEmpty);

    p.db.release();
    await _settle();
    expect(p.c.mineReady, isTrue);
    final quick = [p.c.toggleHeart('u2:p2'), p.c.toggleHeart('u3:d1'), p.c.toggleHeart('u2:s1')];
    expect(await Future.wait(quick), [true, true, true]);
    expect([for (final w in _writesOf(p.db, 'feed/me1')) w!['hearts']], [
      ['u2:p1', 'u2:p2'],
      ['u2:p1', 'u2:p2', 'u3:d1'],
      ['u2:p1', 'u2:p2', 'u3:d1', 'u2:s1'],
    ]);
    expect(p.c.mine!.hearts, ['u2:p1', 'u2:p2', 'u3:d1', 'u2:s1']);
    expect(p.c.items['u3:d1']!.hearts, 2);

    // a write that breaks says so, and the next one runs
    final broken = p.c.writeMine((d) => throw const FormatException('broken'));
    final next = p.c.writeMine((d) => d..bio = 'ok');
    expect([await broken, await next], [false, true]);
    expect((p.said.last, p.c.ro, p.db.raw('feed/me1')!['bio']), ('com.err', false, 'ok'));
    expect(p.said, isNot(contains('com.readOnly')));

    // one refused by the rules: read-only, and the next one still runs, from the last written copy
    p.db.refuseOnce('feed/me1');
    final refused = p.c.writeMine((d) => d..bio = 'never'), after = p.c.writeMine((d) => d..nick = 'Yass');
    expect([await refused, await after], [false, true]);
    expect((p.c.ro, p.said.last), (true, 'com.readOnly'));
    expect((p.db.raw('feed/me1')!['bio'], p.db.raw('feed/me1')!['nick']), ('ok', 'Yass'));
    expect(await p.c.toggleHeart('u2:p1'), isFalse); // read-only now
  });

  test('join cleans the nickname', () async {
    final p = await _ready(uid: 'n1');
    var asked = 0;
    p.c.onJoinFirst = () => asked++;
    expect((p.c.mine, p.c.joined), (null, false));
    expect(p.c.needJoin(), isTrue);
    expect(asked, 1);
    expect(p.said, ['c.joinFirst']);
    expect(await p.c.toggleHeart('u2:p1'), isFalse); // writing needs a nickname first
    expect(await p.c.toggleFollow('u2'), isFalse);
    expect(await p.c.addReply('u2:p1', 'Hi'), isFalse);
    expect(await p.c.share(story: false, text: 'Hi'), isFalse);
    expect(asked, 5);
    expect(await p.c.join(' \u202e \t'), isFalse);
    expect(p.db.raw('feed/n1'), isNull);

    expect(await p.c.join('  \u202eYa\u0007ssine of Tunis, the long name  '), isTrue);
    final doc = p.db.raw('feed/n1')!;
    expect(doc.keys,
        unorderedEquals(['nick', 'last', 'bio', 'av', 'since', 'posts', 'stories', 'follow', 'replies', 'hearts']));
    expect((doc['nick'], doc['last'], doc['bio'], doc['av'], doc['since']),
        ('Yassine of Tunis, the lo', _t0, '', '', 0));
    expect((p.c.joined, p.said.last, p.c.needJoin()), (true, 'toast.saved', false));
    expect(p.c.people['n1']!.name, 'Yassine of Tunis, the lo');

    _clockNow += 1000;
    expect(await p.c.join('Yass'), isTrue);
    expect((p.db.raw('feed/n1')!['nick'], p.db.raw('feed/n1')!['last']), ('Yass', _t0)); // when they first wrote
  });

  test('follow, hearts, reply 5 s apart, post 20 s apart, story with no wait, delete drops the picture', () async {
    final p = await _ready();
    final c = p.c;
    final jpeg = Uint8List.fromList([0xff, 0xd8, 0xff, 0xd9]);

    expect(await c.toggleFollow('u3'), isTrue);
    expect(c.mine!.follow.map((f) => (f.u, f.at)), [('u2', _t0 - 6 * _oneHour), ('u3', _t0)]);
    expect((c.following('u3'), c.mine!.last), (true, _t0));
    expect(c.people['u3']!.followers.map((f) => f.u), ['me1']);
    expect(await c.toggleFollow('u3'), isTrue);
    expect(c.following('u3'), isFalse);
    expect(await c.toggleFollow('me1'), isFalse);

    expect(await c.toggleHeart('u2:p2'), isTrue);
    expect(c.items['u2:p2']!.hearts, 1);
    expect(await c.toggleHeart('u2:p2', onlyOn: true), isFalse); // a double tap keeps it on
    expect(c.mine!.hearts, ['u2:p1', 'u2:p2']);
    expect(await c.toggleHeart('u2:p2'), isTrue);
    expect(c.mine!.hearts, ['u2:p1']);
    expect(await c.toggleHeart('u3:d1', onlyOn: true), isTrue);
    expect(c.mine!.hearts, ['u2:p1', 'u3:d1']);

    c
      ..reply = 'u2:p1'
      ..replyText = 'Great';
    expect(await c.addReply('u2:p1', '  Great job!  '), isTrue);
    final r = c.mine!.replies.first;
    expect((r.to, r.at, r.text, pidOk(r.id)), ('u2:p1', _t0, 'Great job!', true));
    expect((c.reply, c.replyText), (null, ''));
    expect(c.items['u2:p1']!.replies.map((x) => x.text), ['Great job!']);
    expect(await c.addReply('u2:p1', 'Again'), isFalse);
    expect(p.said.last, 'com.wait');
    expect(await c.addReply('nope', 'x'), isFalse);
    expect(await c.addReply('u2:p1', '   '), isFalse);
    _clockNow += 5000;
    expect(await c.addReply('u2:p1', 'Again'), isTrue);

    expect(await c.share(story: false, text: ' Hello ', mood: 'proud'), isTrue);
    final post = c.mine!.posts.first;
    expect((post.text, post.mood, post.day, post.at, post.img), ('Hello', 'proud', 4, _t0 + 5000, null));
    expect((p.said.last, c.items['me1:${post.id}']!.text), ('com.posted', 'Hello'));
    expect(await c.share(story: false, text: 'Again'), isFalse);
    expect(p.said.last, 'com.wait');
    expect(await c.share(story: true, text: 'Up now', bg: 3), isTrue);
    expect(c.mine!.stories.map((s) => (s.text, s.bg, s.at)), [('Up now', 3, _t0 + 5000)]);
    expect(c.people['me1']!.stories.map((s) => s.text), ['Up now']);
    expect(await c.share(story: true, text: '   '), isFalse); // nothing to share

    // a picture goes up first, and goes with its post
    _clockNow += 20000;
    expect(await c.share(story: false, text: '', picture: () async => jpeg), isTrue);
    final pic = c.mine!.posts.first;
    expect(pic.img, startsWith('me1_'));
    expect(p.blobs.files.keys, ['u/me1/${pic.img!.substring(4)}']);
    expect(c.blobUrl(pic.img!), contains('/o/u%2Fme1%2F${pic.img!.substring(4)}?alt=media'));
    expect(await c.deletePost(pic.id), isTrue);
    await _settle();
    expect(p.blobs.files, isEmpty);
    expect((c.items['me1:${pic.id}'], p.said.last), (null, 'toast.deleted'));

    expect(await c.share(story: true, text: 'pic', picture: () async => jpeg), isTrue);
    final sk = 'me1:${c.mine!.stories.firstWhere((s) => s.text == 'pic').id}'; // newest first, as written
    expect(p.blobs.files, hasLength(1));
    expect(await c.deleteStory(sk), isTrue);
    await _settle();
    expect(p.blobs.files, isEmpty);
    expect(c.mine!.stories.map((s) => s.text), ['Up now']);

    final rid = c.mine!.replies.first.id;
    expect(await c.deleteReply(rid), isTrue);
    expect(c.mine!.replies.map((x) => x.id), isNot(contains(rid)));

    // the profile: nickname, bio, picture and days smoke-free
    expect(await c.saveProfile(nick: ' Yass ', bio: ' Day 4 ', avatar: jpeg, showDays: true), isTrue);
    final m = c.mine!;
    expect((m.nick, m.bio, m.since, m.av.startsWith('me1_')), ('Yass', 'Day 4', _quitProfile.quitAt, true));
    expect((p.blobs.files.length, p.said.last), (1, 'toast.saved'));
    expect(await c.saveProfile(nick: 'Yass', bio: '', avatar: jpeg, showDays: true), isTrue);
    await _settle();
    expect(p.blobs.files.keys, ['u/me1/${c.mine!.av.substring(4)}']); // the old picture went
    expect(await c.saveProfile(nick: 'Yass', bio: '', dropAvatar: true, showDays: false), isTrue);
    await _settle();
    expect((c.mine!.av, c.mine!.since), ('', 0));
    expect(p.blobs.files, isEmpty);
    expect(await c.saveProfile(nick: '  ', bio: '', showDays: false), isFalse);

    // a write that fails drops the picture it put up
    p.db.refuseOnce('feed/me1');
    expect(await c.share(story: true, text: 'x', picture: () async => jpeg), isFalse);
    await _settle();
    expect(p.blobs.files, isEmpty);
    expect(p.said.last, 'com.readOnly');
  });

  test('a picture that does not go up says so', () async {
    final db = _seed();
    final store = await LocalStore.open(Directory.systemTemp.createTempSync('nafas_com_'));
    final said = <String>[];
    final c = Community(
      connect: () async => fakeBackend(store, db: db, uid: 'me1', bucket: '', clock: () => _clockNow),
      store: store,
      clock: () => _clockNow,
    )..say = (key, [vars]) => said.add(key);
    addTearDown(c.dispose);
    await c.start();
    await _settle();
    expect(c.hasBlobs, isFalse);
    expect(await c.share(story: false, text: 'x', picture: () async => Uint8List(4)), isFalse);
    expect((said.last, c.posting), ('c.photoErr', false));
    expect(db.raw('feed/me1')!['posts'], mockYassine(_t0)['posts']);
    expect(await c.saveProfile(nick: 'Y', bio: '', avatar: Uint8List(4), showDays: false), isFalse);
    expect(said.last, 'c.photoErr');
  });

  test('report keeps the last 50 keys', () async {
    final db = _seed()..put('reports/me1', {'keys': [for (var i = 0; i < 50; i++) 'u9:x$i'], 'at': 1});
    final p = await _ready(db: db);
    expect(await p.c.report('u2:p1'), isTrue);
    expect(p.db.raw('reports/me1'), {
      'keys': [for (var i = 1; i < 50; i++) 'u9:x$i', 'u2:p1'],
      'at': _t0,
    });
    expect(p.said.last, 'com.reported');
    expect(await p.c.report('u2:p1'), isTrue);
    expect((p.db.raw('reports/me1')!['keys']! as List).where((k) => k == 'u2:p1').length, 1);
    p.db.refuse('reports/');
    expect(await p.c.report('u3:d1'), isFalse);
    expect((p.said.last, p.c.ro), ('com.readOnly', false));
  });

  test('saved, seen, read marks and actSeen are kept like the web\'s', () async {
    final p = await _phone(stored: {
      'nafas.seen': '{"not":"a list"}',
      'nafas.saved': '["u2:p1", 7, null, "u3:d1"]',
      'nafas.dmRead': '[1]',
      'nafas.actSeen': '"soon"',
    });
    final c = p.c;
    expect(c.seen('u2:s1'), isFalse);
    expect([c.isSaved('u2:p1'), c.isSaved('u3:d1'), c.isSaved('7')], [true, true, false]);
    c.toggleSaved('u2:p1');
    expect(p.store.getItem('nafas.saved'), '["u3:d1"]');
    c.toggleSaved('u2:p1');
    expect(p.store.getItem('nafas.saved'), '["u3:d1","u2:p1"]');
    c.markSeen('u2:s1');
    expect(p.store.getItem('nafas.seen'), '["u2:s1"]');
    for (var i = 0; i < 600; i++) {
      c.markSeen('u9:s$i');
    }
    final kept = jsonDecode(p.store.getItem('nafas.seen')!) as List;
    expect((kept.length, kept.first, kept.last, c.seen('u2:s1')), (600, 'u9:s0', 'u9:s599', true));
    c.markRead('u2');
    expect(p.store.getItem('nafas.dmRead'), '{"u2":$_t0}');

    await c.start();
    await _settle();
    expect(c.actUnseen(), 3);
    c.enterActivity();
    expect((c.actPrev, p.store.getItem('nafas.actSeen'), c.actUnseen()), (0, '$_t0', 0));
    _clockNow += 1000;
    c.enterActivity();
    expect((c.actPrev, p.store.getItem('nafas.actSeen')), (_t0, '${_t0 + 1000}'));

    // the next start of the app reads them back
    final again = Community(connect: () async => null, store: p.store, clock: () => _clockNow);
    addTearDown(again.dispose);
    expect([again.isSaved('u2:p1'), again.isSaved('u3:d1'), again.seen('u9:s599'), again.seen('u2:s1')],
        [true, true, true, false]);
  });

  test('two people write to each other', () async {
    final db = _seed();
    final a = await _ready(db: db), b = await _ready(db: db, uid: 'u2');
    await _settle();
    for (final (uid, p) in [('me1', a), ('u2', b)]) {
      final pub = db.raw('dm/$uid')!['pub']! as Map;
      expect(pub.keys, ['kty', 'crv', 'x', 'y']);
      expect((pub['kty'], pub['crv']), ('EC', 'P-256'));
      final sealed = db.raw('data/users/$uid/dmkey')!;
      expect(sealed.keys, unorderedEquals(['v', 'iv', 'ct'])); // the private key stays locked
      final vault = unb64(p.store.getItem('nafas.vault.$uid')!);
      final open = unsealDoc(vault, 'data/users/$uid/dmkey', sealed)! as Map;
      expect((open['pub'] as Map)['x'], pub['x']);
      expect((open['priv'] as Map)['key_ops'], ['deriveKey']);
    }
    expect((a.c.hasKey('u2'), a.c.hasKey('u3')), (true, false));

    expect(await a.c.sendDm('u2', 'Salam 👋 عسلامة'), isTrue);
    await _settle();
    expect(jsonEncode(db.raw('dm/me1')), isNot(contains('Salam')));
    final cb = b.c.convos();
    expect((cb.single.uid, cb.single.msgs.single.from, cb.single.msgs.single.to), ('me1', 'me1', 'u2'));
    expect(b.c.textOf(cb.single.msgs.single), 'Salam 👋 عسلامة');
    expect(a.c.textOf(a.c.convos().single.msgs.single), 'Salam 👋 عسلامة');
    expect((b.c.dmUnread(), a.c.dmUnread()), (1, 0));
    expect(b.c.unreadOf(cb.single), 1);
    b.c.markRead('me1');
    expect(b.c.dmUnread(), 0);

    _clockNow += 1000;
    expect(await b.c.replyToStory('me1', 'Story reply', '  Nice run!  '), isTrue);
    expect(await b.c.replyToStory('me1', 'Story reply', '   '), isFalse);
    await _settle();
    final ca = a.c.convos().single;
    expect([for (final m in ca.msgs) (m.from, a.c.textOf(m))], [
      ('me1', 'Salam 👋 عسلامة'),
      ('u2', '↩ Story reply: Nice run!'),
    ]);
    expect((a.c.dmUnread(), ca.last.at), (1, _t0 + 1000));

    expect(await a.c.sendDm('u3', 'Hello doctor'), isFalse);
    expect(a.said.last, 'c.noKey {"name":"Dr Leila"}');

    db.put('mod/state', mockMod(banned: ['u2']));
    await _settle();
    expect(a.c.convos(), isEmpty);
  });

  test('a message key is never replaced from a cache copy', () async {
    final db = _seed();
    final p = await _phone(db: db);
    final kp = p256Generate();
    final vault = unb64(p.store.getItem('nafas.vault.me1')!);
    db.put('data/users/me1/dmkey', sealDoc(vault, 'data/users/me1/dmkey', {'priv': kp.priv, 'pub': kp.pub}));
    final before = db.raw('data/users/me1/dmkey');
    db.cacheGets('data/users/');
    await p.c.start();
    await _settle();
    expect(db.raw('data/users/me1/dmkey'), before);
    expect(db.raw('dm/me1'), isNull);
    expect(await p.c.sendDm('u2', 'hi'), isFalse);
    expect(p.said.last, 'com.loading');

    db.serverGets();
    db.put('feed/u2', {...mockSami(_t0), 'bio': 'online again'}); // a copy from the server
    await _settle();
    expect(db.raw('data/users/me1/dmkey'), before);
    expect(db.raw('dm/me1')!['pub'], _pubOf(kp));
  });

  test('a broken message reads as c.cantRead', () async {
    final db = _seed();
    final p = await _ready(db: db);
    final mine = (db.raw('dm/me1')!['pub']! as Map).cast<String, Object?>();
    final u2 = p256Generate(), k = p256Shared(u2.priv, mine)!, iv = randomBytes(12);
    Map<String, Object?> msg(String id, int at, String iv, Uint8List ct) =>
        {'id': id, 'to': 'me1', 'at': at, 'iv': iv, 'ct': b64(ct)};
    db.put('dm/u2', {
      'pub': _pubOf(u2),
      'out': [
        msg('g1', _t0 - 4 * _oneHour, b64(iv),
            aesGcmSeal(k, iv, utf8.encode('Hi from the web'), utf8.encode('u2>me1'))),
        msg('b1', _t0 - 3 * _oneHour, b64(iv), randomBytes(40)),
        msg('b2', _t0 - 2 * _oneHour, '-_-_', aesGcmSeal(k, iv, utf8.encode('x'), utf8.encode('u2>me1'))),
        msg('b3', _t0 - _oneHour, b64(iv), aesGcmSeal(k, iv, utf8.encode('to Leila'), utf8.encode('u2>u3'))),
      ],
    });
    await _settle();
    final msgs = p.c.convos().single.msgs;
    expect([for (final m in msgs) (m.id, p.c.textOf(m), p.c.triedToOpen(m))], [
      ('g1', 'Hi from the web', true),
      ('b1', null, true),
      ('b2', null, true),
      ('b3', null, true),
    ]);

    // a public key off the curve: never used, never a crash
    final off = {..._pubOf(p256Generate()), 'y': base64Url.encode(Uint8List(32)).replaceAll('=', '')};
    db.put('dm/u3', {
      'pub': off,
      'out': [msg('o1', _t0, b64(iv), randomBytes(40))],
    });
    await _settle();
    final fromU3 = p.c.convos().firstWhere((x) => x.uid == 'u3').msgs.single;
    expect((p.c.hasKey('u3'), p.c.textOf(fromU3), p.c.triedToOpen(fromU3)), (true, null, false));
    expect(await p.c.sendDm('u3', 'hi'), isFalse);
    expect(p.said.last, 'c.noKey {"name":"Dr Leila"}');
  });

  test('activity: cheers, comments and follows of mine, newest first, unseen since last opened', () async {
    final p = await _ready();
    List<(String, String, String?, num, String?)> rows() =>
        [for (final a in p.c.activity()) (a.kind, a.uid, a.key, a.at, a.text)];
    expect(rows(), [
      ('like', 'u2', 'me1:m1', _t0 - _oneHour, null),
      ('reply', 'u2', 'me1:m1', _t0 - _oneHour, 'Bravo, keep going!'),
      ('follow', 'u2', null, _t0 - 5 * _oneHour, null),
    ]);
    expect(p.c.actUnseen(), 3);
    p.c.enterActivity();
    expect(p.c.actUnseen(), 0);

    _clockNow += 60000;
    p.db.put('feed/u3', {
      ...mockLeila(_t0),
      'last': _clockNow,
      'hearts': ['u2:p1', 'me1:m1'],
      'follow': [
        {'u': 'me1', 'at': _clockNow},
      ],
    });
    await _settle();
    expect(rows().take(2), [('like', 'u3', 'me1:m1', _clockNow, null), ('follow', 'u3', null, _clockNow, null)]);
    expect(p.c.actUnseen(), 2);
  });

  test('stories: mine first, doctors, unseen, newest', () async {
    final db = _seed()
      ..put('feed/u3', {
        ...mockLeila(_t0),
        'stories': [
          {'id': 't1', 'at': _t0 - 4 * _oneHour, 'text': 'Drink water', 'bg': 1},
        ],
      })
      ..put('feed/u4', {
        'nick': 'Amel',
        'last': _t0 - _oneHour,
        'stories': [
          {'id': 'a1', 'at': _t0 - _oneHour, 'text': 'Day 2', 'bg': 0},
        ],
      })
      ..put('feed/me1', {
        ...mockYassine(_t0),
        'stories': [
          {'id': 'ms', 'at': _t0 - 2 * _oneHour, 'text': 'Me', 'bg': 4},
        ],
      });
    final p = await _ready(db: db);
    expect(p.c.storyList().map((x) => x.uid), ['me1', 'u3', 'u4', 'u2']);
    p.c.markSeen('u4:a1');
    expect(p.c.storyList().map((x) => x.uid), ['me1', 'u3', 'u2', 'u4']);
    p.c.markSeen('u3:t1');
    expect(p.c.storyList().map((x) => x.uid), ['me1', 'u3', 'u2', 'u4']);
    expect([for (final x in p.c.storyList()) p.c.hasUnseen(x)], [true, false, true, false]);
  });

  test('moderation: approve, reject, hide, ban, revoke', () async {
    final db = _seed()
      ..put('apply/u4', {'name': 'Dr Sam', 'spec': 'GP', 'country': 'Tunisia', 'reg': 'TN-1', 'at': _t0 - _oneDay})
      ..put('apply/u5', {'name': 'Dr Nour', 'spec': 'Dentist', 'country': 'Tunisia', 'reg': 'TN-2', 'at': 1})
      ..put('apply/u6', {'name': 'No number', 'reg': ''})
      ..put('reports/u2', {
        'keys': ['u3:d1'],
        'at': 1,
      });
    final p = await _ready(db: db, owner: true);
    final c = p.c;
    expect(c.owner, isTrue);
    expect(c.apps.keys, ['u4', 'u5']);
    expect(c.reps, {
      'u2': ['u3:d1'],
    });

    expect(await c.approve('u4'), isTrue);
    await _settle();
    expect((db.raw('mod/state')!['doctors']! as Map)['u4'], {'name': 'Dr Sam', 'spec': 'GP'});
    expect(db.raw('apply/u4'), isNull);
    expect(c.apps.keys, ['u5']);
    expect(await c.approve('u9'), isFalse);
    expect(await c.reject('u5'), isTrue);
    await _settle();
    expect(db.raw('apply/u5'), isNull);
    expect(c.apps, isEmpty);

    expect(await c.hide('u2:p1'), isTrue);
    expect(await c.hide('u2:p1'), isTrue);
    expect(c.items['u2:p1'], isNull);
    expect(db.raw('mod/state')!['hidden'], ['u2:p1']);
    expect(await c.ban('u2'), isTrue);
    expect(c.people.containsKey('u2'), isFalse);
    expect(await c.revoke('u3'), isTrue);
    expect((c.people['u3']!.doctor, c.people['u3']!.name), (null, 'drleila'));
    expect(db.raw('mod/state'), {
      'hidden': ['u2:p1'],
      'banned': ['u2'],
      'doctors': {
        'u4': {'name': 'Dr Sam', 'spec': 'GP'},
      },
    });

    // a refused moderator write says com.err, as the web's
    db.refuseOnce('mod/');
    expect(await c.hide('u3:d1'), isFalse);
    expect((p.said.last, c.ro), ('com.err', false));

    // anyone else hears no requests or reports
    final q = await _ready(db: db, uid: 'u3');
    expect(q.c.owner, isFalse);
    expect(q.c.apps, isEmpty);
    expect(q.c.reps, isEmpty);
  });

  test('doctor\'s request: cleaned, written to apply/<uid>', () async {
    final p = await _ready();
    final ask = {'name': ' Dr\u0007 Amel ', 'spec': 'Cardiology\u202e', 'country': 'Tunisia', 'reg': 'A-12'};
    expect(await p.c.applyDoctor({...ask, 'reg': '  '}), isFalse);
    expect(await p.c.applyDoctor({...ask, 'spec': ''}), isFalse);
    expect(p.db.raw('apply/me1'), isNull);
    expect(await p.c.applyDoctor(ask), isTrue);
    expect(p.db.raw('apply/me1'),
        {'name': 'Dr Amel', 'spec': 'Cardiology', 'country': 'Tunisia', 'reg': 'A-12', 'at': _t0});
    expect((p.c.myApp!.name, p.said.last), ('Dr Amel', 'dr.pending'));

    p.db.refuseOnce('apply/');
    expect(await p.c.applyDoctor(ask), isFalse);
    expect((p.c.ro, p.said.last), (true, 'com.readOnly'));
  });

  test('signing out forgets the account', () async {
    final db = _seed();
    final p = await _ready(db: db);
    db.put('dm/u2', {'pub': _pubOf(p256Generate()), 'out': <Object?>[]});
    await _settle();
    expect(await p.c.sendDm('u2', 'secret'), isTrue);
    p.c
      ..filter = 'saved'
      ..reply = 'u2:p1'
      ..viewChat = 'u2'
      ..viewUser = 'u3';
    final sent = (db.raw('dm/me1')!['out']! as List).single as Map;
    final sentMsg = ConvoMsg(id: sent['id'] as String, from: 'me1', to: 'u2', at: sent['at'] as num, iv: '', ct: '');
    expect(p.c.textOf(sentMsg), 'secret');

    expect(db.listening, 6); // the feed, my doc, mod/state, every dm, my dm, my request
    await p.c.signOut();
    expect(db.listening, 0);
    expect(p.c.st, ComState.signin);
    expect(p.store.getItem('nafas.vault.me1'), isNull);
    expect((p.c.me, p.c.mine, p.c.myDm, p.c.myApp, p.c.owner, p.c.mineReady), (null, null, null, null, false, false));
    expect((p.c.filter, p.c.reply, p.c.viewChat, p.c.viewUser), ('all', null, null, null));
    for (final gone in [p.c.feed, p.c.people, p.c.items, p.c.dms, p.c.convos(), p.c.activity(), p.c.storyList()]) {
      expect(gone, isEmpty);
    }
    expect(p.c.textOf(sentMsg), isNull);

    var heard = 0;
    p.c.addListener(() => heard++);
    db
      ..put('feed/u2', {...mockSami(_t0), 'bio': 'changed'})
      ..put('feed/me1', {...mockYassine(_t0), 'bio': 'changed'})
      ..put('dm/u2', {'pub': _pubOf(p256Generate()), 'out': <Object?>[]});
    await _settle();
    expect(heard, 0);

    // someone else on this phone
    expect(await p.c.signUp('me@nafas.test', 'longpassword'), 'acc.taken');
    expect(await p.c.signUp('amel@nafas.test', 'longpassword'), isNull);
    await _settle();
    expect((p.c.st, p.c.me, p.c.mine, p.c.joined), (ComState.ready, 'uid1', null, false));
    expect(p.c.convos(), isEmpty);
    expect(p.c.feed.map((x) => x.key), contains('u2:p1')); // what everyone sees
    expect(p.c.textOf(sentMsg), isNull);
    expect(db.raw('dm/uid1')!['pub'], isNotNull);
    expect(db.raw('data/users/uid1/dmkey'), isNotNull);
    expect(p.store.getItem('nafas.vault.uid1'), isNotNull);
  });
  test('cleanBlocked keeps only good entries', () {
    expect(cleanBlocked(null), isEmpty);
    expect(cleanBlocked(['u2']), isEmpty);
    final b = cleanBlocked({
      'u2': {'n': 'Sami', 'at': 5},
      'bad/id': {'n': 'x', 'at': 1},
      'u4': {'n': 5, 'at': 'x'},
      'u5': 'Sami',
      'u6': {'n': 'Six\u202E', 'at': 7.5},
    });
    expect(b.keys, unorderedEquals(['u2', 'u4', 'u6']));
    expect((b['u2']!.name, b['u2']!.at), ('Sami', 5));
    expect((b['u4']!.name, b['u4']!.at), ('', 0), reason: 'a broken name or time reads as nothing');
    expect(b['u6']!.name, 'Six', reason: 'cleaned like any name from someone');
    final many = cleanBlocked({for (var i = 0; i < 1200; i++) 'u$i': {'n': 'P$i', 'at': i}});
    expect(many.length, 1000);
    expect(many.containsKey('u1199') && !many.containsKey('u199'), isTrue, reason: 'the newest 1000');
  });

  test('blocked people vanish everywhere and come back on unblock', () async {
    final p = await _ready();
    expect(p.c.feed.map((x) => x.key), contains('u3:d1'));
    expect(p.c.items['u2:p1']!.hearts, 2);
    p.c.filter = 'dr';
    expect(p.c.shown().map((x) => x.key), ['u3:d1']);

    await p.c.block('u3');
    await _settle();
    expect(p.c.isBlocked('u3'), isTrue);
    expect(p.c.feed.map((x) => x.uid), isNot(contains('u3')));
    expect(p.c.items['u2:p2']!.replies, isEmpty, reason: "Dr Leila's three replies go");
    expect(p.c.items['u2:p1']!.hearts, 1, reason: 'her cheer is not counted');
    expect(p.c.shown(), isEmpty);
    expect(p.c.people.containsKey('u3'), isFalse);
    expect(p.c.nameOf('u3'), 'Dr Leila', reason: 'the name kept with the block');
    expect(jsonDecode(p.store.getItem('nafas.blocked')!), {
      'u3': {'n': 'Dr Leila', 'at': _t0},
    });
    expect(p.said.last, 'blk.done {"name":"Dr Leila"}');
    expect(p.c.blockedList().map((x) => (x.uid, x.name)), [('u3', 'Dr Leila')]);

    await p.c.block('me1');
    expect(p.c.isBlocked('me1'), isFalse, reason: 'not myself');

    p.c.unblock('u3');
    await _settle();
    expect(p.c.isBlocked('u3'), isFalse);
    expect(p.c.shown().map((x) => x.key), ['u3:d1']);
    expect(p.c.items['u2:p2']!.replies.length, 3);
    expect(jsonDecode(p.store.getItem('nafas.blocked')!), isEmpty);
    expect(p.said.last, 'blk.undone {"name":"Dr Leila"}');
  });

  test('blocking someone I follow stops following them; their story and activity go', () async {
    final p = await _ready();
    expect(p.c.following('u2'), isTrue);
    expect(p.c.storyList().map((x) => x.uid), contains('u2'));
    expect(p.c.activity().map((x) => x.uid), contains('u2'));
    await p.c.block('u2');
    await _settle();
    expect(p.c.following('u2'), isFalse);
    expect((_writesOf(p.db, 'feed/me1').last!['follow']! as List).map((f) => (f as Map)['u']), isNot(contains('u2')));
    expect(p.c.storyList().map((x) => x.uid), isNot(contains('u2')));
    expect(p.c.activity().map((x) => x.uid), isNot(contains('u2')));
    expect(p.c.people['me1']!.followers, isEmpty, reason: 'Sami followed me');
  });

  test('blocked people are kept on the phone and read back', () async {
    final p = await _phone(stored: {
      'nafas.blocked': jsonEncode({
        'u2': {'n': 'Sami', 'at': 1},
      }),
    });
    await p.c.start();
    await _settle();
    expect(p.c.isBlocked('u2'), isTrue);
    expect(p.c.people.containsKey('u2'), isFalse);
    final broken = await _phone(stored: {'nafas.blocked': '{oops'});
    expect(broken.c.blocked, isEmpty);
  });

  test('blocked messages: the conversation and its unread count go', () async {
    final p = await _ready();
    seedChats(p.db, _t0);
    await _settle();
    expect(p.c.convos().map((x) => x.uid), unorderedEquals(['u2', 'u3']));
    final before = p.c.dmUnread();
    final sami = p.c.unreadOf(p.c.convos().firstWhere((x) => x.uid == 'u2'));
    expect(sami, greaterThan(0));
    await p.c.block('u2');
    await _settle();
    expect(p.c.convos().map((x) => x.uid), ['u3']);
    expect(p.c.dmUnread(), before - sami);
  });
  test('personKey passes keyOk and never matches an item id', () {
    expect(personKey('u2'), 'u2:_person');
    expect(keyOk(personKey('u2')), isTrue);
    expect((personOfKey('u2:_person'), personOfKey('u2:p1'), personOfKey('_person'), personOfKey('a:b:_person')),
        ('u2', null, null, 'a:b'));
    for (var i = 0; i < 200; i++) {
      expect(newItemId(_t0 + i), matches(RegExp(r'^[0-9a-z]+$')), reason: 'no "_": never "_person"');
    }
  });

  test('report a story and a person; never myself', () async {
    final p = await _ready();
    expect(await p.c.report('u2:s1'), isTrue);
    expect(await p.c.reportPerson('u2'), isTrue);
    expect(await p.c.reportPerson('me1'), isFalse);
    expect(p.db.raw('reports/me1'), {
      'keys': ['u2:s1', 'u2:_person'],
      'at': _t0,
    });
    expect(p.said, ['com.reported', 'com.reported']);
  });

  test('the moderator still sees what was reported about people they blocked', () async {
    final db = seedModeration(_seed(), _t0)
      ..put('reports/u4', {
        'keys': ['u2:p2', 'u2:s1', 'u2:_person'],
        'at': _t0,
      });
    final p = await _ready(db: db, owner: true);
    await p.c.block('u2');
    await _settle();
    expect(p.c.people.containsKey('u2'), isFalse);
    expect(p.c.modItems.containsKey('u2:p2'), isTrue);
    expect(p.c.modItems['u2:p2']!.replies.length, 3);
    expect(p.c.modPeople['u2']?.stories.map((s) => s.key), ['u2:s1']);
    expect(p.c.modItems.keys,
        unorderedEquals(['u2:p1', 'u2:p2', 'u3:d1', 'me1:m1', 'u2:r1', 'u3:r2', 'u3:r3', 'u3:r4']),
        reason: 'every post and reply, by key');

    final other = await _ready();
    expect(other.c.modItems, isEmpty, reason: 'only the moderator needs them');
    expect(other.c.modPeople, isEmpty);
  });
  test('deleteAccount: the password first; then everything goes, the sign-in card next', () async {
    final p = await _ready();
    p.auth.setPassword('me@nafas.test', 'my password');
    expect(await p.c.deleteAccount(''), '');
    expect(await p.c.deleteAccount('wrong'), 'del.badPass');
    p.auth.reauthError = 'auth/too-many-requests';
    expect(await p.c.deleteAccount('my password'), 'acc.many');
    p.auth.reauthError = 'auth/network-request-failed';
    expect(await p.c.deleteAccount('my password'), 'com.err');
    await _settle();
    expect((p.c.st, p.c.me, p.db.raw('feed/me1') != null, p.said.length), (ComState.ready, 'me1', true, 0));
    p.auth.reauthError = null;
    final blocked = p.store.getItem('nafas.blocked');
    expect(await p.c.deleteAccount('my password'), isNull);
    await _settle();
    expect((p.c.st, p.c.me, p.c.email), (ComState.signin, null, ''));
    expect([for (final d in ['feed/me1', 'dm/me1', 'data/users/me1/dmkey', 'vault/me1']) p.db.raw(d)], everyElement(isNull));
    expect((p.store.getItem('nafas.vault.me1'), p.store.getItem('nafas.blocked')), (null, blocked));
    expect(p.said, ['del.done']);
  });

  test('while the account is deleted nothing writes its docs back; a failed delete keeps it signed in', () async {
    final p = await _ready();
    p.auth.setPassword('me@nafas.test', 'my password');
    expect(p.db.raw('dm/me1')?['pub'], isNotNull, reason: 'my public key, put back whenever it goes');
    p.db.refuseOnce('apply/me1');
    expect(await p.c.deleteAccount('my password'), 'com.err');
    await _settle();
    expect((p.c.st, p.c.me), (ComState.ready, 'me1'), reason: 'still signed in; trying again finishes');
    expect(await p.c.deleteAccount('my password'), isNull);
    await _settle();
    expect((p.db.raw('dm/me1'), p.db.raw('feed/me1'), p.c.st), (null, null, ComState.signin));
  });
  test("pictures my doc no longer names leave Storage: an old story's, a post's past the limit", () async {
    final db = _seed();
    db.put('feed/me1', {
      ...db.raw('feed/me1')!,
      'posts': [
        for (var i = 0; i < 25; i++)
          {'id': 'q$i', 'at': _t0 - 1000 * (i + 1), 'text': 'p$i', 'img': 'me1_pq$i', 'mood': null, 'day': 1},
      ],
      'stories': [
        {'id': 'old', 'at': _t0 - 3 * storyMs, 'text': '', 'img': 'me1_sold', 'bg': 0},
        {'id': 'new', 'at': _t0 - 1000, 'text': '', 'img': 'me1_snew', 'bg': 0},
      ],
    });
    final p = await _ready(db: db);
    for (final n in ['sold', 'snew', for (var i = 0; i < 25; i++) 'pq$i']) {
      p.blobs.files['u/me1/$n'] = Uint8List(1);
    }
    _clockNow = _t0 + 60000;
    expect(await p.c.share(story: false, text: 'One more'), isTrue);
    await _settle();
    expect(p.blobs.files.keys.toSet(), {'u/me1/snew', for (var i = 0; i < 24; i++) 'u/me1/pq$i'},
        reason: 'the story older than two days and the 26th post left the doc, and their pictures Storage');
  });
}
