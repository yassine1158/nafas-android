// The backend (js/app/backend.js in Dart) on in-memory fakes of Firestore, Auth and Storage.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nafas/community/backend.dart';
import 'package:nafas/community/crypto.dart';
import 'package:nafas/community/vault.dart';
import 'package:nafas/data/local_store.dart';

import 'support/fake_firebase.dart';

void main() {
  late Directory dir;
  late LocalStore store;
  setUp(() async {
    dir = Directory.systemTemp.createTempSync('nafas_backend');
    store = await LocalStore.open(dir);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Matcher refusedWith(String code) => throwsA(isA<BackendError>().having((e) => e.code, 'code', code));

  test('sign up makes the vault the web app makes and keeps its key on the phone', () async {
    final db = MemoryDb(), auth = FakeAuth(), b = fakeBackend(store, db: db, auth: auth);
    await b.start();
    await b.signUp('sami@nafas.test', 'a long password');
    final uid = b.uid!;
    expect(auth.uid, uid);
    final doc = db.docs('vault')[uid]!;
    expect(doc.keys.toSet(), {'salt', 'it', 'iv', 'ct'});
    expect(doc['it'], 1000);
    expect(unb64(doc['salt']! as String), hasLength(16));
    expect(unb64(doc['iv']! as String), hasLength(12));
    final key = unb64(store.getItem('nafas.vault.$uid')!);
    expect(key, hasLength(32));
    expect(await openVault(uid, 'a long password', doc, derive: syncDerive), key);
  });

  test('sign in opens the vault with the password', () async {
    final db = MemoryDb(), auth = FakeAuth(), b = fakeBackend(store, db: db, auth: auth);
    await b.signUp('sami@nafas.test', 'a long password');
    final uid = b.uid!, vault = db.docs('vault')[uid];
    await b.doc('data/users/$uid/dmkey').set({'priv': 'p', 'pub': 'q'});
    await b.signOut();
    expect(b.uid, isNull);
    await expectLater(b.signIn('sami@nafas.test', 'wrong'), refusedWith('auth/invalid-credential'));
    await b.signIn('sami@nafas.test', 'a long password');
    expect(b.uid, uid);
    expect(db.docs('vault')[uid], vault, reason: 'the same vault, not a new one');
    expect((await b.doc('data/users/$uid/dmkey').get()).data, {'priv': 'p', 'pub': 'q'});
  });

  test('an older password makes a new vault', () async {
    final db = MemoryDb(), auth = FakeAuth(), b = fakeBackend(store, db: db, auth: auth);
    await b.signUp('sami@nafas.test', 'first password');
    final uid = b.uid!, old = db.docs('vault')[uid];
    await b.doc('data/users/$uid/dmkey').set({'priv': 'p'});
    await b.signOut();
    auth.setPassword('sami@nafas.test', 'second password'); // a reset
    await b.signIn('sami@nafas.test', 'second password');
    final now = db.docs('vault')[uid]!;
    expect(now['ct'], isNot(old!['ct']));
    expect(await openVault(uid, 'second password', now, derive: syncDerive), unb64(store.getItem('nafas.vault.$uid')!));
    final snap = await b.doc('data/users/$uid/dmkey').get();
    expect(snap.exists, isFalse);
    expect(snap.data, isNull);
  });

  test('a session without its vault key on the phone signs out', () async {
    final auth = FakeAuth()..signedIn('u1');
    final b = fakeBackend(store, auth: auth);
    expect(b.uid, isNull, reason: 'nobody before start');
    await b.start();
    expect(b.uid, isNull);
    expect(auth.uid, isNull);

    final auth2 = FakeAuth();
    final kept = fakeBackend(store, auth: auth2, uid: 'u2');
    await kept.start();
    expect(kept.uid, 'u2');
    expect(kept.canWrite, isTrue);

    await store.setItem('nafas.vault.u3', 'not base64!');
    final broken = fakeBackend(store, auth: FakeAuth()..signedIn('u3'));
    await broken.start();
    expect(broken.uid, isNull);
  });

  test('private docs are sealed with their path, everything else is written as it is', () async {
    final db = MemoryDb(), b = fakeBackend(store, db: db, uid: 'u1');
    await b.start();
    final key = unb64(store.getItem('nafas.vault.u1')!);
    await b.doc('data/users/u1/dmkey').set({'priv': {'d': 'x'}, 'n': 2});
    final raw = db.raw('data/users/u1/dmkey')!;
    expect(raw.keys.toSet(), {'v', 'iv', 'ct'});
    expect(raw['v'], 1);
    expect(unsealDoc(key, 'data/users/u1/dmkey', raw), {'priv': {'d': 'x'}, 'n': 2});
    expect(unsealDoc(key, 'data/users/u1/other', raw), isNull);
    final feed = {'nick': 'Sami', 'last': 1766400000000, 'posts': <Object?>[], 'since': 0};
    await b.collection('feed').doc('u1').set(feed);
    expect(db.raw('feed/u1'), feed);
    expect(db.raw('feed/u1')!['last'], isA<int>());
    final back = await b.doc('data/users/u1/dmkey').get();
    expect(back.id, 'dmkey');
    expect(back.data, {'priv': {'d': 'x'}, 'n': 2});
    final list = await b.collection('data/users/u1').get();
    expect(list.docs.single.data, {'priv': {'d': 'x'}, 'n': 2});
    await b.signOut();
    await expectLater(b.doc('data/users/u1/dmkey').set({'a': 1}), refusedWith('not_granted'));
  });

  test('a sealed doc another vault made reads as not there', () async {
    final db = MemoryDb(), b = fakeBackend(store, db: db, uid: 'u1');
    await b.start();
    const path = 'data/users/u1/dmkey';
    db.put(path, sealDoc(randomBytes(32), path, {'priv': 'old'}));
    db.put('data/users/u1/broken', {'v': 1, 'iv': 'AAAA', 'ct': 5});
    expect((await b.doc(path).get()).exists, isFalse);
    final list = await b.collection('data/users/u1').get();
    expect(list.docs.map((d) => (d.id, d.exists)), [('broken', false), ('dmkey', false)]);
  });

  test('listen passes on only a change of data or of fromCache', () async {
    final db = MemoryDb()..cacheFirst = true, b = fakeBackend(store, db: db, uid: 'u1');
    await b.start();
    db.put('feed/u2', {'nick': 'Sami', 'last': 1});
    final docs = <DocSnap>[], lists = <ListSnap>[];
    final s1 = b.doc('feed/u2').listen(docs.add);
    final s2 = b.collection('feed').orderBy('last', descending: true).limit(120).listen(lists.add);
    await pumpEventQueue();
    expect(docs.map((d) => d.fromCache), [true, false]);
    expect(lists.map((l) => l.fromCache), [true, false]);
    expect(docs.last.data, {'nick': 'Sami', 'last': 1});
    db.touch('feed/u2'); // metadata only
    db.put('feed/u2', {'nick': 'Sami', 'last': 1}); // the same data again
    await pumpEventQueue();
    expect(docs, hasLength(2));
    expect(lists, hasLength(2));
    db.put('feed/u2', {'last': 2, 'nick': 'Sami'});
    await pumpEventQueue();
    expect(docs, hasLength(3));
    expect(lists, hasLength(3));
    db.put('feed/u3', {'nick': 'Leila', 'last': 3});
    await pumpEventQueue();
    expect(docs, hasLength(3), reason: 'another doc');
    expect(lists.last.docs.map((d) => d.id), ['u3', 'u2']);
    await s1.cancel();
    await s2.cancel();
    db.put('feed/u2', {'nick': 'Sami', 'last': 4});
    await pumpEventQueue();
    expect((docs.length, lists.length), (3, 4));
  });

  test('refused writes throw not_granted', () async {
    final db = MemoryDb()..refuse('feed/'), b = fakeBackend(store, db: db, uid: 'u1');
    await b.start();
    await expectLater(b.doc('feed/u1').set({'nick': 'x'}), refusedWith('not_granted'));
    await expectLater(b.doc('feed/u1').delete(), refusedWith('not_granted'));
    final errors = <BackendError>[];
    db.refuseReads('mod/');
    b.doc('mod/state').listen((_) {}, errors.add);
    await pumpEventQueue();
    expect(errors.map((e) => e.code), ['not_granted']);
    expect(const BackendError('x').toString(), contains('x'));
  });

  test('pictures: ids <uid>_<time36><8 chars>, stored at u/<uid>/<name>, links like the web\'s', () async {
    const now = 1766400000000;
    final blobs = FakeBlobs();
    final b = fakeBackend(store, uid: 'u1', blobs: blobs, bucket: 'nafas-b1071.firebasestorage.app', clock: () => now);
    await b.start();
    expect(b.hasBlobs, isTrue);
    final id = await b.upload(Uint8List.fromList([0xff, 0xd8, 1, 2]));
    expect(id, matches(RegExp('^u1_${now.toRadixString(36)}[0-9a-z]{8}\$')));
    final name = id.substring(3);
    expect(blobs.files['u/u1/$name'], [0xff, 0xd8, 1, 2]);
    expect(RegExp(r'^[a-z0-9]{8,40}$').hasMatch(name), isTrue, reason: 'storage.rules');
    expect(b.blobUrl('abc_x1y2'),
        'https://firebasestorage.googleapis.com/v0/b/nafas-b1071.firebasestorage.app/o/u%2Fabc%2Fx1y2?alt=media');
    expect(b.blobUrl('a_b_c'), endsWith('/o/u%2Fa_b%2Fc?alt=media'));
    for (final bad in ['nounderscore', '_x', 'x_', '']) {
      expect(b.blobUrl(bad), '', reason: bad);
    }
    await b.drop(id);
    expect(blobs.files, isEmpty);
    await b.drop('nounderscore');

    final none = fakeBackend(store, uid: 'u1', bucket: '');
    await none.start();
    expect(none.hasBlobs, isFalse);
    expect(none.blobUrl('abc_x1y2'), '');
    final emu = fakeBackend(store, uid: 'u1', bucket: 'demo-nafas.appspot.com', blobHost: 'http://10.0.2.2:9199');
    expect(emu.blobUrl('abc_x1y2'), 'http://10.0.2.2:9199/v0/b/demo-nafas.appspot.com/o/u%2Fabc%2Fx1y2?alt=media');

    await b.signOut();
    await expectLater(b.upload(Uint8List(3)), refusedWith('not_granted'));
  });

  test('isOwner reads owners/<uid>', () async {
    final db = MemoryDb();
    final owner = fakeBackend(store, db: db, uid: 'me1', owner: true);
    await owner.start();
    expect(await owner.isOwner(), isTrue);
    final other = fakeBackend(store, db: db, uid: 'u2');
    await other.start();
    expect(await other.isOwner(), isFalse);
    await owner.signOut();
    expect(await owner.isOwner(), isFalse);
  });

  test('sign out forgets the vault key', () async {
    final db = MemoryDb(), auth = FakeAuth(), b = fakeBackend(store, db: db, auth: auth, uid: 'u1');
    await b.start();
    await b.doc('data/users/u1/dmkey').set({'priv': 'p'});
    expect(b.email, isNotEmpty);
    await b.signOut();
    expect(store.getItem('nafas.vault.u1'), isNull);
    expect((b.uid, auth.uid, b.email, b.canWrite), (null, null, '', false));
    expect((await b.doc('data/users/u1/dmkey').get()).exists, isFalse, reason: 'locked');
    final file = File('${dir.path}/${LocalStore.fileName}');
    expect(jsonDecode(file.readAsStringSync()), isNot(contains('nafas.vault.u1')));
  });

  test('a failed sign-up signs out again', () async {
    final db = MemoryDb()..refuse('vault/'), auth = FakeAuth(), b = fakeBackend(store, db: db, auth: auth);
    await expectLater(b.signUp('sami@nafas.test', 'a long password'), refusedWith('not_granted'));
    expect((b.uid, auth.uid), (null, null));
    expect(store.keys.where((k) => k.startsWith('nafas.vault.')), isEmpty);
    await expectLater(b.signUp('bad', 'a long password'), refusedWith('auth/invalid-email'));
    await b.reset('sami@nafas.test', 'fr');
    expect(auth.resets, [('sami@nafas.test', 'fr')]);
  });

  test('a failed sign-in signs out and leaves no vault', () async {
    final db = MemoryDb(), auth = FakeAuth(), b = fakeBackend(store, db: db, auth: auth);
    await b.signUp('sami@nafas.test', 'a long password');
    await b.signOut();
    db.refuseReads('vault/');
    await expectLater(b.signIn('sami@nafas.test', 'a long password'), refusedWith('not_granted'));
    expect((b.uid, auth.uid), (null, null));
    expect(store.keys.where((k) => k.startsWith('nafas.vault.')), isEmpty);
  });
  group('deleting the account', () {
    const pass = 'a long password';
    final jpeg = Uint8List.fromList([0xff, 0xd8, 1, 2]);

    /// Sami with a profile picture, a post and a story with pictures, a picture no doc names any more (an old
    /// story's), and every doc a person has; and Leila's doc and picture.
    Future<(Backend, MemoryDb, FakeAuth, FakeBlobs, String)> sami() async {
      final db = MemoryDb(), auth = FakeAuth(), blobs = FakeBlobs();
      final b = fakeBackend(store, db: db, auth: auth, blobs: blobs);
      await b.signUp('sami@nafas.test', pass);
      final u = b.uid!;
      final av = await b.upload(jpeg), post = await b.upload(jpeg), story = await b.upload(jpeg);
      await b.upload(jpeg);
      await b.doc('feed/$u').set({
        'nick': 'Sami',
        'av': av,
        'posts': [
          {'id': 'p1', 'at': 1, 'text': '', 'img': post},
        ],
        'stories': [
          {'id': 's1', 'at': 1, 'text': '', 'img': story},
        ],
      });
      await b.doc('dm/$u').set({'out': <Object?>[]});
      await b.doc('apply/$u').set({'name': 'Dr Sami'});
      await b.doc('reports/$u').set({'keys': <Object?>[], 'at': 1});
      await b.doc('data/users/$u/dmkey').set({'priv': 'p'});
      db
        ..put('feed/u2', {'nick': 'Leila'})
        ..put('dm/u2', {'out': <Object?>[]})
        ..put('mod/state', {'hidden': <Object?>[], 'banned': <Object?>[], 'doctors': <String, Object?>{}});
      blobs.files['u/u2/abc12345'] = jpeg;
      return (b, db, auth, blobs, u);
    }

    List<String> mine(MemoryDb db, String u) => [
          for (final c in ['feed', 'dm', 'apply', 'reports', 'vault'])
            if (db.raw('$c/$u') != null) c,
          if (db.raw('data/users/$u/dmkey') != null) 'dmkey',
        ];

    test("every doc and picture of mine, then the account and the vault key; nobody else's", () async {
      final (b, db, auth, blobs, u) = await sami();
      expect((mine(db, u).length, blobs.files.length), (6, 5));
      db.writes.clear();
      await b.deleteAccount(pass);
      expect(blobs.files.keys, ['u/u2/abc12345'], reason: 'the picture no doc names too');
      expect(mine(db, u), isEmpty);
      expect([for (final (p, v) in db.writes) (p, v)], [
        ('feed/$u', null),
        ('dm/$u', null),
        ('apply/$u', null),
        ('reports/$u', null),
        ('data/users/$u/dmkey', null),
        ('vault/$u', null),
      ]);
      expect(db.raw('feed/u2'), {'nick': 'Leila'});
      expect((db.raw('dm/u2') != null, db.raw('mod/state') != null), (true, true));
      expect((auth.uid, b.uid, store.getItem('nafas.vault.$u')), (null, null, null));
      await expectLater(b.signIn('sami@nafas.test', pass), refusedWith('auth/invalid-credential'));
    });

    test('a wrong password deletes nothing', () async {
      final (b, db, auth, blobs, u) = await sami();
      await expectLater(b.deleteAccount('wrong'), refusedWith('auth/invalid-credential'));
      expect((mine(db, u).length, blobs.files.length, b.uid, store.getItem('nafas.vault.$u') != null), (6, 5, u, true));
    });

    test('a failed step keeps the account; trying again finishes', () async {
      final (b, db, auth, blobs, u) = await sami();
      db.refuseOnce('dm/$u');
      await expectLater(b.deleteAccount(pass), refusedWith('not_granted'));
      expect((b.uid, auth.uid, store.getItem('nafas.vault.$u') != null), (u, u, true), reason: 'still signed in');
      expect(mine(db, u), ['dm', 'apply', 'reports', 'vault', 'dmkey']);
      await b.deleteAccount(pass);
      expect(mine(db, u), isEmpty);
      expect((blobs.files.length, b.uid), (1, null));
    });

    test('Storage rules without list: the pictures the profile names; one already gone is no error', () async {
      final (b, db, auth, blobs, u) = await sami();
      blobs.refuseList = true;
      db.refuseOnce('feed/$u');
      await expectLater(b.deleteAccount(pass), refusedWith('not_granted'));
      expect(blobs.files.length, 2, reason: "the profile's three went; the unnamed one and Leila's stay");
      await b.deleteAccount(pass);
      expect(mine(db, u), isEmpty);
      expect((blobs.files.length, b.uid), (2, null));
    });

    test('signed out: nothing to delete', () async {
      final b = fakeBackend(store);
      await b.start();
      await expectLater(b.deleteAccount(pass), refusedWith('not_granted'));
    });
  });
}

/// Lets the fakes' microtasks and timers run.
Future<void> pumpEventQueue() => Future<void>.delayed(Duration.zero);
