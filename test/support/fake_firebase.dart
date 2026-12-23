// In-memory stand-ins for Firestore, Firebase Auth and Storage, under the app's backend (lib/community/backend.dart).
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:nafas/community/backend.dart';
import 'package:nafas/community/crypto.dart';
import 'package:nafas/data/local_store.dart';

/// PBKDF2 in the test's own isolate (widget tests cannot wait for another one).
Future<Uint8List> syncDerive(String pass, Uint8List salt, int rounds) async =>
    pbkdf2Sha256(utf8.encode(pass), salt, rounds);

Map<String, Object?>? _jsonCopy(Map<String, Object?>? v) =>
    v == null ? null : (jsonDecode(jsonEncode(v)) as Map).cast<String, Object?>();

String _parentOf(String path) => path.contains('/') ? path.substring(0, path.lastIndexOf('/')) : '';
String _idOf(String path) => path.substring(path.lastIndexOf('/') + 1);

class _Listen<T> {
  _Listen(this.onData, this.onError);

  final void Function(T) onData;
  final void Function(Object) onError;
  var active = true;

  /// Heard only copies "from the cache" so far (see [MemoryDb.holdServer]).
  var held = false;
}

/// Firestore as one map of path → doc (a JSON copy). Listeners hear about every write, a moment later, as
/// Firestore's do; [cacheFirst] makes each new listen hear a copy "from the cache" before the server's.
class MemoryDb implements RawDb {
  final _docs = <String, Map<String, Object?>>{};
  final _refusedWrites = <String>{}, _refusedReads = <String>{}, _refusedOnce = <String>{}, _cachedGets = <String>{};
  final _docListens = <String, List<_Listen<RawDoc>>>{};
  final _queryListens = <(RawQuery, _Listen<RawList>)>[];

  /// Each new listen first gives a copy from the cache (fromCache: true), then the server's.
  bool cacheFirst = false;

  /// As if offline: new listens hear only copies from the cache until [release].
  bool holdServer = false;

  /// Every write that went through, in order: (path, data or null for a delete).
  final writes = <(String, Map<String, Object?>?)>[];

  /// The server answers: listens held by [holdServer] hear its copy.
  void release() {
    holdServer = false;
    for (final MapEntry(key: path, value: ls) in _docListens.entries) {
      for (final l in [...ls]) {
        if (!l.held) continue;
        l.held = false;
        final d = _doc(path);
        _later(() {
          if (l.active) l.onData(d);
        });
      }
    }
    for (final (q, l) in [..._queryListens]) {
      if (!l.held) continue;
      l.held = false;
      final docs = _run(q);
      _later(() {
        if (l.active) l.onData(RawList(docs));
      });
    }
  }

  /// How many listens are open.
  int get listening => _docListens.values.fold(0, (n, l) => n + l.length) + _queryListens.length;

  /// The next write under [pathPrefix] fails as the rules would refuse it.
  void refuseOnce(String pathPrefix) => _refusedOnce.add(pathPrefix);

  /// Gets under [pathPrefix] answer from an empty cache (no doc, fromCache: true), as offline.
  void cacheGets(String pathPrefix) => _cachedGets.add(pathPrefix);

  void serverGets() => _cachedGets.clear();

  /// Writes under [pathPrefix] fail as the rules would refuse them.
  void refuse(String pathPrefix) => _refusedWrites.add(pathPrefix);

  /// Reads under [pathPrefix] fail as the rules would refuse them.
  void refuseReads(String pathPrefix) => _refusedReads.add(pathPrefix);

  /// The docs right under [collection], by id.
  Map<String, Map<String, Object?>> docs(String collection) => {
        for (final e in _docs.entries)
          if (_parentOf(e.key) == collection) _idOf(e.key): _jsonCopy(e.value)!,
      };

  /// The doc at [path] as stored, or null.
  Map<String, Object?>? raw(String path) => _jsonCopy(_docs[path]);

  /// Writes as someone else (or the console) would: no rules, listeners hear it.
  void put(String path, Map<String, Object?>? v) => _write(path, _jsonCopy(v));

  /// A change of metadata only (as when Firestore confirms a write): listeners hear the same data again.
  void touch(String path) {
    _tellDoc(path);
    _tellQueries(_parentOf(path), 0);
  }

  bool _under(Set<String> prefixes, String path) => prefixes.any(path.startsWith);

  void _write(String path, Map<String, Object?>? v, {bool log = false}) {
    if (log) writes.add((path, _jsonCopy(v)));
    final before = jsonEncode(_docs[path]);
    if (v == null) {
      _docs.remove(path);
    } else {
      _docs[path] = v;
    }
    _tellDoc(path);
    _tellQueries(_parentOf(path), before == jsonEncode(v) ? 0 : 1);
  }

  RawDoc _doc(String path, {bool fromCache = false}) =>
      RawDoc(_idOf(path), _jsonCopy(_docs[path]), fromCache: fromCache);

  List<RawDoc> _run(RawQuery q) {
    // as Firestore: by id, unless ordered by a field (docs without it left out)
    var docs = [for (final p in _docs.keys) if (_parentOf(p) == q.collection) _doc(p)]
      ..sort((a, b) => a.id.compareTo(b.id));
    final field = q.orderBy;
    if (field != null) {
      docs = docs.where((d) => d.data![field] is num).toList()
        ..sort((a, b) {
          final c = (a.data![field]! as num).compareTo(b.data![field]! as num);
          final d = c != 0 ? c : a.id.compareTo(b.id);
          return q.descending ? -d : d;
        });
    }
    final n = q.limit;
    return n != null && docs.length > n ? docs.sublist(0, n) : docs;
  }

  void _later(void Function() f) => scheduleMicrotask(f);

  void _tellDoc(String path) {
    for (final l in [...?_docListens[path]]) {
      final d = _doc(path, fromCache: l.held);
      _later(() {
        if (l.active) l.onData(d);
      });
    }
  }

  void _tellQueries(String collection, int changes) {
    for (final (q, l) in [..._queryListens]) {
      if (q.collection != collection) continue;
      final docs = _run(q);
      _later(() {
        if (l.active) l.onData(RawList(docs, fromCache: l.held, changes: changes));
      });
    }
  }

  StreamSubscription<void> _subscription(void Function() stop) {
    final c = StreamController<void>(sync: true);
    c.onCancel = stop;
    return c.stream.listen(null);
  }

  Never _refused() => throw const BackendError('permission-denied');

  void _mayWrite(String path) {
    if (_under(_refusedWrites, path)) _refused();
    final once = _refusedOnce.where(path.startsWith).firstOrNull;
    if (once != null) {
      _refusedOnce.remove(once);
      _refused();
    }
  }

  @override
  Future<RawDoc> get(String path) async {
    if (_under(_refusedReads, path)) _refused();
    if (_under(_cachedGets, path)) return RawDoc(_idOf(path), null, fromCache: true);
    return _doc(path);
  }

  @override
  Future<void> set(String path, Map<String, Object?> v) async {
    _mayWrite(path);
    _write(path, _jsonCopy(v), log: true);
  }

  @override
  Future<void> delete(String path) async {
    _mayWrite(path);
    _write(path, null, log: true);
  }

  @override
  StreamSubscription<void> listenDoc(String path, void Function(RawDoc) onData, void Function(Object) onError) {
    final l = _Listen<RawDoc>(onData, onError)..held = holdServer;
    final refused = _under(_refusedReads, path);
    if (!refused) (_docListens[path] ??= []).add(l);
    _later(() {
      if (!l.active) return;
      if (refused) return l.onError(const BackendError('permission-denied'));
      if (cacheFirst || l.held) l.onData(_doc(path, fromCache: true));
      if (l.active && !l.held) l.onData(_doc(path));
    });
    return _subscription(() {
      l.active = false;
      _docListens[path]?.remove(l);
    });
  }

  @override
  Future<RawList> query(RawQuery q) async {
    if (_under(_refusedReads, '${q.collection}/')) _refused();
    final docs = _run(q);
    return RawList(docs, changes: docs.length);
  }

  @override
  StreamSubscription<void> listenQuery(RawQuery q, void Function(RawList) onData, void Function(Object) onError) {
    final l = _Listen<RawList>(onData, onError)..held = holdServer;
    final refused = _under(_refusedReads, '${q.collection}/');
    final entry = (q, l);
    if (!refused) _queryListens.add(entry);
    _later(() {
      if (!l.active) return;
      if (refused) return l.onError(const BackendError('permission-denied'));
      final docs = _run(q);
      if (cacheFirst || l.held) l.onData(RawList(docs, fromCache: true, changes: docs.length));
      if (l.active && !l.held) l.onData(RawList(_run(q), changes: cacheFirst ? 0 : docs.length));
    });
    return _subscription(() {
      l.active = false;
      _queryListens.remove(entry);
    });
  }
}

/// Email + password accounts, with Firebase's error codes.
class FakeAuth implements AuthApi {
  final _accounts = <String, ({String uid, String pass})>{};
  String? _uid, _email;
  var _made = 0;

  /// The reset emails asked for: (email, language).
  final resets = <(String, String?)>[];

  /// When set, asking for a reset email fails with this code.
  String? resetError;

  /// When set, giving the password again (before deleting the account) fails with this code.
  String? reauthError;

  /// Signed in on an earlier visit.
  void signedIn(String uid, {String email = 'me@nafas.test'}) {
    _accounts[email] = (uid: uid, pass: _accounts[email]?.pass ?? '');
    _uid = uid;
    _email = email;
  }

  /// The password after a reset.
  void setPassword(String email, String pass) => _accounts[email] = (uid: _accounts[email]!.uid, pass: pass);

  @override
  Future<void> ready() async {}

  @override
  String? get uid => _uid;

  @override
  String? get email => _email;

  @override
  Future<String> signUp(String email, String pass) async {
    if (!email.contains('@')) throw const BackendError('auth/invalid-email');
    if (pass.length < 6) throw const BackendError('auth/weak-password');
    if (_accounts.containsKey(email)) throw const BackendError('auth/email-already-in-use');
    final uid = 'uid${++_made}';
    _accounts[email] = (uid: uid, pass: pass);
    _uid = uid;
    _email = email;
    return uid;
  }

  @override
  Future<String> signIn(String email, String pass) async {
    final a = _accounts[email];
    if (a == null || a.pass != pass) throw const BackendError('auth/invalid-credential');
    _uid = a.uid;
    _email = email;
    return a.uid;
  }

  @override
  Future<void> sendReset(String email, String? lang) async {
    if (!email.contains('@')) throw const BackendError('auth/invalid-email');
    final e = resetError;
    if (e != null) throw BackendError(e);
    resets.add((email, lang));
  }

  @override
  Future<void> signOut() async {
    _uid = null;
    _email = null;
  }

  @override
  Future<void> reauthenticate(String pass) async {
    final e = reauthError;
    if (e != null) throw BackendError(e);
    final a = _accounts[_email];
    if (_uid == null || a == null) throw const BackendError('auth/no-current-user');
    if (a.pass != pass) throw const BackendError('auth/invalid-credential');
  }

  @override
  Future<void> deleteUser() async {
    if (_uid == null) throw const BackendError('auth/no-current-user');
    _accounts.remove(_email);
    _uid = null;
    _email = null;
  }
}

/// Storage as a map of path → bytes.
class FakeBlobs implements BlobApi {
  final files = <String, Uint8List>{};

  /// Uploads fail while it is set (no network).
  bool fail = false;

  @override
  Future<void> upload(String path, Uint8List jpeg) async {
    if (fail) throw const BackendError('storage/retry-limit-exceeded');
    files[path] = jpeg;
  }

  /// Listing a folder is refused while it is set (Storage rules without `list`).
  bool refuseList = false;

  /// Deleting a picture that isn't there fails, as Storage does.
  @override
  Future<void> delete(String path) async {
    if (files.remove(path) == null) throw const BackendError('storage/object-not-found');
  }

  @override
  Future<List<String>> list(String folder) async {
    if (refuseList) throw const BackendError('storage/unauthorized');
    return [for (final p in files.keys) if (p.startsWith('$folder/') && !p.substring(folder.length + 1).contains('/')) p];
  }
}

/// A backend on the fakes, with the vault made at 1000 rounds in this isolate. With [uid], that person is
/// signed in from an earlier visit, with the vault key on the phone (and an `owners/<uid>` doc when [owner]).
Backend fakeBackend(
  LocalStore store, {
  MemoryDb? db,
  FakeAuth? auth,
  FakeBlobs? blobs,
  String? uid,
  bool owner = false,
  String bucket = 'nafas-test.firebasestorage.app',
  String blobHost = 'https://firebasestorage.googleapis.com',
  int Function()? clock,
}) {
  final d = db ?? MemoryDb(), a = auth ?? FakeAuth();
  if (uid != null) {
    a.signedIn(uid);
    unawaited(store.setItem('nafas.vault.$uid', b64(randomBytes(32))));
    if (owner) d.put('owners/$uid', {'note': 'owner'});
  }
  return Backend(
    db: d,
    auth: a,
    blobs: blobs ?? FakeBlobs(),
    store: store,
    bucket: bucket,
    blobHost: blobHost,
    derive: syncDerive,
    vaultRounds: 1000,
    clock: clock,
  );
}
