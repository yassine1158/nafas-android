/// Online services behind one small door, as the web app's js/app/backend.js: accounts (email + password),
/// docs and lists that keep in step with the server, and pictures. Firebase sits under three small
/// interfaces ([RawDb], [AuthApi], [BlobApi]; lib/community/firebase.dart), so the tests run on fakes.
///
/// Everything under `data/users/<id>/` is private: sealed on the phone with the account's vault key
/// (lib/community/vault.dart), which is kept in `vault/<id>` sealed under the password, and on the phone as
/// `nafas.vault.<id>`. Nobody else, the Firebase project's owner included, can open it.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import '../core/community.dart' show picturesIn;
import '../data/local_store.dart';
import 'crypto.dart';
import 'vault.dart';

/// A failed call, with the code the web app's code uses: `not_granted` (refused by the rules, or not signed
/// in), `invalid_argument`, the account codes as the JS SDK names them (`auth/invalid-credential`, …),
/// else the code as it came (`error` when there is none).
class BackendError implements Exception {
  const BackendError(this.code);

  final String code;

  @override
  String toString() => 'BackendError($code)';
}

const _errorCodes = {
  'permission-denied': 'not_granted',
  'unauthenticated': 'not_granted',
  'invalid-argument': 'invalid_argument',
  'storage/unauthorized': 'not_granted',
  'storage/unauthenticated': 'not_granted',
};

/// [e] with the app's code (backend.js wrapErr).
BackendError backendError(Object e) {
  final code = e is BackendError ? e.code : 'error';
  return BackendError(_errorCodes[code] ?? code);
}

// ---------- the raw layer: Firebase, or the tests' fakes ----------

class RawDoc {
  const RawDoc(this.id, this.data, {this.fromCache = false});

  final String id;

  /// null: there is no such doc.
  final Map<String, Object?>? data;
  final bool fromCache;
}

class RawList {
  const RawList(this.docs, {this.fromCache = false, this.changes = 0});

  final List<RawDoc> docs;
  final bool fromCache;

  /// How many docs changed their data since the last copy (metadata changes not counted).
  final int changes;
}

class RawQuery {
  const RawQuery(this.collection, {this.orderBy, this.descending = false, this.limit});

  final String collection;
  final String? orderBy;
  final bool descending;
  final int? limit;
}

/// Firestore. Errors are [BackendError]s with Firestore's codes (`permission-denied`, …). Listens include
/// metadata changes, so a copy confirmed by the server is heard of.
abstract interface class RawDb {
  Future<RawDoc> get(String path);
  Future<void> set(String path, Map<String, Object?> v);
  Future<void> delete(String path);
  StreamSubscription<void> listenDoc(String path, void Function(RawDoc) onData, void Function(Object) onError);
  Future<RawList> query(RawQuery q);
  StreamSubscription<void> listenQuery(RawQuery q, void Function(RawList) onData, void Function(Object) onError);
}

/// Firebase Auth, email + password. Errors are [BackendError]s with the JS SDK's codes (`auth/…`).
abstract interface class AuthApi {
  /// Resolves once the session of an earlier visit is known.
  Future<void> ready();
  String? get uid;
  String? get email;
  Future<String> signUp(String email, String pass);
  Future<String> signIn(String email, String pass);
  Future<void> sendReset(String email, String? lang);
  Future<void> signOut();

  /// Signs in again with the password of the account signed in (Firebase wants a recent sign-in before
  /// deleting it).
  Future<void> reauthenticate(String pass);

  /// Deletes the account signed in, and signs out.
  Future<void> deleteUser();
}

/// Firebase Storage. Errors are [BackendError]s with the JS SDK's codes (`storage/…`).
abstract interface class BlobApi {
  /// Stores a JPEG at [path] as `image/jpeg`, cached for a year (`public, max-age=31536000, immutable`).
  Future<void> upload(String path, Uint8List jpeg);
  Future<void> delete(String path);

  /// The paths of the files right in [folder] (Storage's listAll).
  Future<List<String>> list(String folder);
}

// ---------- what the app sees ----------

class DocSnap {
  const DocSnap(this.id, this.data, {required this.fromCache});

  final String id;

  /// null when there is no such doc, or a private one that does not open.
  final Map<String, Object?>? data;

  /// A copy not yet confirmed by the server.
  final bool fromCache;

  bool get exists => data != null;
}

class ListSnap {
  const ListSnap(this.docs, {required this.fromCache});

  final List<DocSnap> docs;
  final bool fromCache;
}

final _privatePath = RegExp(r'^data/users/');

String _vaultKey(String uid) => 'nafas.vault.$uid';

/// A doc's data as one text with sorted keys, to tell whether a copy changed.
String _sameText(Map<String, Object?> data) {
  final b = StringBuffer();
  void write(Object? v) {
    if (v is Map) {
      final keys = [for (final k in v.keys) '$k']..sort();
      b.write('{');
      for (final (i, k) in keys.indexed) {
        if (i > 0) b.write(',');
        b
          ..write(jsonEncode(k))
          ..write(':');
        write(v[k]);
      }
      b.write('}');
    } else if (v is List) {
      b.write('[');
      for (final (i, x) in v.indexed) {
        if (i > 0) b.write(',');
        write(x);
      }
      b.write(']');
    } else {
      b.write(v is double && !v.isFinite ? '$v' : jsonEncode(v));
    }
  }

  write(data);
  return b.toString();
}

/// The doc a picture is stored at: `<uid>_<name>` → `u/<uid>/<name>`.
String? _blobPath(String id) {
  final i = id.lastIndexOf('_');
  return i > 0 && i < id.length - 1 ? 'u/${id.substring(0, i)}/${id.substring(i + 1)}' : null;
}

class Backend {
  Backend({
    required this._db,
    required this._auth,
    this._blobs,
    required this._store,
    this._bucket = '',
    this._blobHost = 'https://firebasestorage.googleapis.com',
    this._derive = deriveInIsolate,
    int vaultRounds = 600000,
    this._random,
    int Function()? clock,
  })  : _rounds = vaultRounds,
        _clock = clock ?? (() => DateTime.now().millisecondsSinceEpoch);

  final RawDb _db;
  final AuthApi _auth;
  final BlobApi? _blobs;
  final LocalStore _store;
  final String _bucket, _blobHost;
  final Derive _derive;
  final int _rounds;
  final Random? _random;
  final int Function() _clock;

  /// The key that opens `data/users/<me>/...`; null when signed out.
  Uint8List? _vault;
  Future<void>? _starting;
  var _started = false;

  /// Waits for the session of an earlier visit. Signed in, but without the vault key on this phone (moved
  /// from the WebView app, or a cleared phone): signed out, to sign in again.
  Future<void> start() => _starting ??= () async {
        try {
          await _start();
        } catch (_) {
          _starting = null;
          rethrow;
        }
      }();

  Future<void> _start() async {
    try {
      await _auth.ready();
      final u = _auth.uid;
      if (u != null && !_vaultFromPhone(u)) await _auth.signOut();
    } on Exception catch (e) {
      throw backendError(e);
    }
    _started = true;
  }

  bool _vaultFromPhone(String uid) {
    final s = _store.getItem(_vaultKey(uid));
    if (s == null) return false;
    try {
      final k = unb64(s);
      if (k.length != 16 && k.length != 32) return false;
      _vault = k;
      return true;
    } on FormatException {
      return false;
    }
  }

  /// The account signed in, once [start] is done.
  String? get uid => _started ? _auth.uid : null;

  String get email => (_started ? _auth.email : null) ?? '';

  bool get canWrite => uid != null;

  /// The app's owner (the moderator) has a doc `owners/<uid>`, made by hand in the Firebase console.
  Future<bool> isOwner() async {
    final u = uid;
    if (u == null) return false;
    try {
      return (await _db.get('owners/$u')).data != null;
    } on Exception {
      return false;
    }
  }

  DbDoc doc(String path) => DbDoc._(this, path);

  DbQuery collection(String path) => DbQuery._(this, RawQuery(path));

  DocSnap _snap(RawDoc s, String path) {
    var data = s.data;
    if (data != null && _privatePath.hasMatch(path)) {
      final v = unsealDoc(_vault, path, data);
      data = v is Map ? v.cast<String, Object?>() : null;
    }
    return DocSnap(s.id, data, fromCache: s.fromCache);
  }

  ListSnap _list(RawList s, String path) =>
      ListSnap([for (final d in s.docs) _snap(d, '$path/${d.id}')], fromCache: s.fromCache);

  Future<void> _set(String path, Map<String, Object?> v) async {
    // A JSON copy, as the web app's: only JSON values go to Firestore.
    final plain = (jsonDecode(jsonEncode(v)) as Map).cast<String, Object?>();
    if (_privatePath.hasMatch(path)) {
      final k = _vault;
      if (k == null) throw const BackendError('not_granted');
      await _db.set(path, sealDoc(k, path, plain, _random));
    } else {
      await _db.set(path, plain);
    }
  }

  // ---------- pictures: an id is "<uid>_<name>", stored at u/<uid>/<name> ----------

  bool get hasBlobs => _blobs != null && _bucket.isNotEmpty;

  /// Stores a JPEG and gives its id: `<uid>_<time in base 36><8 random base-36 characters>`.
  Future<String> upload(Uint8List jpeg) async {
    final u = uid, blobs = _blobs;
    if (u == null || blobs == null) throw const BackendError('not_granted');
    final tail = randomBytes(8, _random).map((b) => (b % 36).toRadixString(36)).join();
    final id = '${u}_${_clock().toRadixString(36)}$tail';
    try {
      await blobs.upload(_blobPath(id)!, jpeg);
    } on Exception catch (e) {
      throw backendError(e);
    }
    return id;
  }

  Future<void> drop(String id) async {
    final p = _blobPath(id), blobs = _blobs;
    if (p == null || blobs == null) return;
    try {
      await blobs.delete(p);
    } on Exception catch (e) {
      throw backendError(e);
    }
  }

  /// Where anyone can download a picture (Storage's public link), or '' without Storage or a good id.
  String blobUrl(String id) {
    final p = _blobPath(id);
    if (p == null || _bucket.isEmpty) return '';
    return '$_blobHost/v0/b/${Uri.encodeComponent(_bucket)}/o/${Uri.encodeComponent(p)}?alt=media';
  }

  // ---------- accounts ----------

  Future<void> signUp(String email, String pass) async {
    await start();
    final String u;
    try {
      u = await _auth.signUp(email, pass);
    } on Exception catch (e) {
      throw backendError(e);
    }
    try {
      await _newVault(u, pass);
    } on Exception catch (e) {
      await _quietSignOut();
      throw backendError(e);
    }
  }

  Future<void> signIn(String email, String pass) async {
    await start();
    final String u;
    try {
      u = await _auth.signIn(email, pass);
    } on Exception catch (e) {
      throw backendError(e);
    }
    try {
      final doc = await _db.get('vault/$u');
      final key = await openVault(u, pass, doc.data, derive: _derive);
      // made with an older password (a reset): start a new vault
      await (key != null ? _keepVault(u, key) : _newVault(u, pass));
    } on Exception catch (e) {
      _vault = null;
      await _quietSignOut();
      throw backendError(e);
    }
  }

  Future<void> _newVault(String uid, String pass) async {
    final v = await makeVault(uid, pass, derive: _derive, rounds: _rounds, random: _random);
    await _db.set('vault/$uid', v.doc);
    await _keepVault(uid, v.key);
  }

  Future<void> _keepVault(String uid, Uint8List key) async {
    _vault = key;
    try {
      await _store.setItem(_vaultKey(uid), b64(key));
    } on Exception {
      // the phone's storage is full: this session still works, the next one signs in again
    }
  }

  Future<void> _quietSignOut() async {
    try {
      await _auth.signOut();
    } on Exception {
      // already gone
    }
  }

  /// Sends the reset email, in [mailLang] (Firebase's own language codes) or the project's language.
  Future<void> reset(String email, String? mailLang) async {
    await start();
    try {
      await _auth.sendReset(email, mailLang);
    } on Exception catch (e) {
      throw backendError(e);
    }
  }

  /// Deletes the account and everything it shared, once [pass] is right (Firebase wants a recent sign-in):
  /// its pictures, then `feed`, `dm`, `apply`, `reports`, its private docs and its `vault` doc, then the
  /// account, then the vault key on the phone. [onPassOk] runs before anything is deleted. A failure before
  /// the account goes leaves it signed in, with what was not deleted yet: trying again finishes the job.
  Future<void> deleteAccount(String pass, {void Function()? onPassOk}) async {
    final u = uid;
    if (u == null) throw const BackendError('not_granted');
    try {
      await _auth.reauthenticate(pass);
      onPassOk?.call();
      await _deletePictures(u);
      for (final path in ['feed/$u', 'dm/$u', 'apply/$u', 'reports/$u', 'data/users/$u/dmkey', 'vault/$u']) {
        await _db.delete(path);
      }
      await _auth.deleteUser();
    } on Exception catch (e) {
      throw backendError(e);
    }
    _vault = null;
    try {
      await _store.removeItem(_vaultKey(u));
    } on Exception {
      // gone from memory; the file is written with the next change
    }
  }

  /// Everything in my picture folder; where the Storage rules don't let me list it, the pictures my feed doc
  /// names (expired stories' then stay).
  Future<void> _deletePictures(String u) async {
    final blobs = _blobs;
    if (blobs == null || !hasBlobs) return;
    List<String> paths;
    try {
      paths = await blobs.list('u/$u');
    } on Exception {
      paths = [
        for (final id in picturesIn((await _db.get('feed/$u')).data, u)) ?_blobPath(id),
      ];
    }
    for (final p in paths) {
      try {
        await blobs.delete(p);
      } on BackendError catch (e) {
        if (e.code != 'storage/object-not-found') rethrow;
      }
    }
  }

  /// Signs out and forgets the vault key, on the phone too.
  Future<void> signOut() async {
    final u = _auth.uid;
    _vault = null;
    if (u != null) {
      try {
        await _store.removeItem(_vaultKey(u));
      } on Exception {
        // gone from memory; the file is written with the next change
      }
    }
    try {
      await _auth.signOut();
    } on Exception catch (e) {
      throw backendError(e);
    }
  }
}

class DbDoc {
  DbDoc._(this._b, this.path);

  final Backend _b;
  final String path;

  String get id => path.substring(path.lastIndexOf('/') + 1);

  Future<DocSnap> get() async {
    try {
      return _b._snap(await _b._db.get(path), path);
    } on Exception catch (e) {
      throw backendError(e);
    }
  }

  /// Writes the doc (sealed with the vault key under `data/users/`).
  Future<void> set(Map<String, Object?> v) async {
    try {
      await _b._set(path, v);
    } on Exception catch (e) {
      throw backendError(e);
    }
  }

  Future<void> delete() async {
    try {
      await _b._db.delete(path);
    } on Exception catch (e) {
      throw backendError(e);
    }
  }

  /// Hears the doc and each change of its data or of fromCache (a copy confirmed by the server), not the
  /// other metadata changes.
  StreamSubscription<void> listen(void Function(DocSnap) onData, [void Function(BackendError)? onError]) {
    String? last;
    return _b._db.listenDoc(path, (s) {
      final now = '${s.fromCache}|${s.data == null ? '-' : _sameText(s.data!)}';
      if (now == last) return;
      last = now;
      onData(_b._snap(s, path));
    }, (e) => onError?.call(backendError(e)));
  }
}

class DbQuery {
  DbQuery._(this._b, this._q);

  final Backend _b;
  final RawQuery _q;

  String get path => _q.collection;

  DbQuery orderBy(String field, {bool descending = false}) =>
      DbQuery._(_b, RawQuery(_q.collection, orderBy: field, descending: descending, limit: _q.limit));

  DbQuery limit(int n) =>
      DbQuery._(_b, RawQuery(_q.collection, orderBy: _q.orderBy, descending: _q.descending, limit: n));

  DbDoc doc(String id) => DbDoc._(_b, '${_q.collection}/$id');

  Future<ListSnap> get() async {
    try {
      return _b._list(await _b._db.query(_q), _q.collection);
    } on Exception catch (e) {
      throw backendError(e);
    }
  }

  /// Hears the list and each change of a doc's data or of fromCache.
  StreamSubscription<void> listen(void Function(ListSnap) onData, [void Function(BackendError)? onError]) {
    bool? last;
    return _b._db.listenQuery(_q, (s) {
      if (last != null && s.changes == 0 && s.fromCache == last) return;
      last = s.fromCache;
      onData(_b._list(s, _q.collection));
    }, (e) => onError?.call(backendError(e)));
  }
}
