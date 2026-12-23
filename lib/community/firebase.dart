/// FlutterFire under the backend (lib/community/backend.dart): Firestore with no copy kept on the phone (as
/// the web app's memory cache), email + password accounts, Storage. Firebase's errors become
/// [BackendError]s with the codes the JS SDK gives (`permission-denied`, `auth/…`, `storage/…`).
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../data/local_store.dart';
import 'backend.dart';
import 'firebase_config.dart';

/// The computer that runs the Firebase emulators (tools/firebase-test), for a build made with
/// `--dart-define=NAFAS_EMU=<host>` (10.0.2.2 from the Android emulator): auth 9099, firestore 8080,
/// storage 9199.
const _emulatorHost = String.fromEnvironment('NAFAS_EMU');

BackendError _firebaseError(Object e) {
  if (e is FirebaseAuthException) return BackendError('auth/${e.code}');
  if (e is FirebaseException) return BackendError(e.plugin == 'firebase_storage' ? 'storage/${e.code}' : e.code);
  return e is BackendError ? e : const BackendError('error');
}

Future<T> _guard<T>(Future<T> Function() f) async {
  try {
    return await f();
  } on FirebaseException catch (e) {
    throw _firebaseError(e);
  }
}

/// A value as JSON has it. Firestore's own kinds (time stamps, places, bytes, references) are never
/// written by the app, so they read as null, and so do NaN and the infinities (as JSON.stringify).
Object? _jsonValue(Object? v) => switch (v) {
      null || String() || bool() || int() => v,
      double() => v.isFinite ? v : null,
      Map() => {for (final e in v.entries) '${e.key}': _jsonValue(e.value)},
      List() => [for (final x in v) _jsonValue(x)],
      _ => null,
    };

class FirestoreDb implements RawDb {
  FirestoreDb(this._fs);

  final FirebaseFirestore _fs;

  RawDoc _doc(DocumentSnapshot<Map<String, dynamic>> s) =>
      RawDoc(s.id, s.exists ? _jsonValue(s.data()) as Map<String, Object?>? : null, fromCache: s.metadata.isFromCache);

  RawList _list(QuerySnapshot<Map<String, dynamic>> s) =>
      RawList([for (final d in s.docs) _doc(d)], fromCache: s.metadata.isFromCache, changes: s.docChanges.length);

  Query<Map<String, dynamic>> _query(RawQuery q) {
    Query<Map<String, dynamic>> r = _fs.collection(q.collection);
    final field = q.orderBy, n = q.limit;
    if (field != null) r = r.orderBy(field, descending: q.descending);
    if (n != null) r = r.limit(n);
    return r;
  }

  @override
  Future<RawDoc> get(String path) => _guard(() async => _doc(await _fs.doc(path).get()));

  @override
  Future<void> set(String path, Map<String, Object?> v) => _guard(() => _fs.doc(path).set(v));

  @override
  Future<void> delete(String path) => _guard(() => _fs.doc(path).delete());

  @override
  StreamSubscription<void> listenDoc(String path, void Function(RawDoc) onData, void Function(Object) onError) =>
      _fs.doc(path).snapshots(includeMetadataChanges: true).listen((s) => onData(_doc(s)),
          onError: (Object e) => onError(_firebaseError(e)));

  @override
  Future<RawList> query(RawQuery q) => _guard(() async => _list(await _query(q).get()));

  @override
  StreamSubscription<void> listenQuery(RawQuery q, void Function(RawList) onData, void Function(Object) onError) =>
      _query(q).snapshots(includeMetadataChanges: true).listen((s) => onData(_list(s)),
          onError: (Object e) => onError(_firebaseError(e)));
}

class FirebaseAuthApi implements AuthApi {
  FirebaseAuthApi(this._auth);

  final FirebaseAuth _auth;

  @override
  Future<void> ready() async {
    await _auth.authStateChanges().first;
  }

  @override
  String? get uid => _auth.currentUser?.uid;

  @override
  String? get email => _auth.currentUser?.email;

  @override
  Future<String> signUp(String email, String pass) =>
      _guard(() async => (await _auth.createUserWithEmailAndPassword(email: email, password: pass)).user!.uid);

  @override
  Future<String> signIn(String email, String pass) =>
      _guard(() async => (await _auth.signInWithEmailAndPassword(email: email, password: pass)).user!.uid);

  @override
  Future<void> sendReset(String email, String? lang) => _guard(() async {
        await _auth.setLanguageCode(lang);
        await _auth.sendPasswordResetEmail(email: email);
      });

  @override
  Future<void> signOut() => _guard(_auth.signOut);

  @override
  Future<void> reauthenticate(String pass) => _guard(() async {
        final u = _auth.currentUser;
        if (u == null || u.email == null) throw const BackendError('auth/no-current-user');
        await u.reauthenticateWithCredential(EmailAuthProvider.credential(email: u.email!, password: pass));
      });

  @override
  Future<void> deleteUser() => _guard(() async {
        final u = _auth.currentUser;
        if (u == null) throw const BackendError('auth/no-current-user');
        await u.delete();
      });
}

class FirebaseBlobs implements BlobApi {
  FirebaseBlobs(this._st);

  final FirebaseStorage _st;

  @override
  Future<void> upload(String path, Uint8List jpeg) => _guard(() async {
        await _st.ref(path).putData(
            jpeg, SettableMetadata(contentType: 'image/jpeg', cacheControl: 'public, max-age=31536000, immutable'));
      });

  @override
  Future<void> delete(String path) => _guard(() => _st.ref(path).delete());

  @override
  Future<List<String>> list(String folder) =>
      _guard(() async => [for (final r in (await _st.ref(folder).listAll()).items) r.fullPath]);
}

/// The backend on Firebase (the emulators for a `NAFAS_EMU` build), or null when the config has no API key.
Future<Backend?> startFirebase(LocalStore store) async {
  const emu = _emulatorHost;
  const c = emu == '' ? firebaseConfig : emulatorConfig;
  if (c.apiKey.isEmpty) return null;
  final app = await Firebase.initializeApp(
    options: FirebaseOptions(
      apiKey: c.apiKey,
      appId: c.appId,
      messagingSenderId: c.messagingSenderId,
      projectId: c.projectId,
      authDomain: c.authDomain.isEmpty ? null : c.authDomain,
      storageBucket: c.storageBucket.isEmpty ? null : c.storageBucket,
    ),
  );
  final fs = FirebaseFirestore.instanceFor(app: app)..settings = const Settings(persistenceEnabled: false);
  final auth = FirebaseAuth.instanceFor(app: app);
  final st = c.storageBucket.isEmpty ? null : FirebaseStorage.instanceFor(app: app, bucket: 'gs://${c.storageBucket}');
  if (emu.isNotEmpty) {
    fs.useFirestoreEmulator(emu, 8080, automaticHostMapping: false);
    await auth.useAuthEmulator(emu, 9099, automaticHostMapping: false);
    await st?.useStorageEmulator(emu, 9199, automaticHostMapping: false);
  }
  return Backend(
    db: FirestoreDb(fs),
    auth: FirebaseAuthApi(auth),
    blobs: st == null ? null : FirebaseBlobs(st),
    store: store,
    bucket: c.storageBucket,
    blobHost: emu.isEmpty ? 'https://firebasestorage.googleapis.com' : 'http://$emu:9199',
  );
}
