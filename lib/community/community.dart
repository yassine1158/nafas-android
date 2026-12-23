/// The community, as the web app's js/community/data.js, messages.js and activity.js: one public doc per person
/// (`feed/<id>`), one messages doc per person (`dm/<id>`), the shared moderation (`mod/state`), a doctor's request
/// (`apply/<id>`) and the reports (`reports/<id>`). Everything read from other people is cleaned first
/// (lib/core/community.dart) and shown as plain text. The pages in lib/ui/community/ read it through NafasScope.
///
/// Private messages are end-to-end encrypted: each person keeps a P-256 key pair, the private half in their
/// private storage (`data/users/<id>/dmkey`, sealed with the vault key), the public half in `dm/<id>`. Two people
/// derive the same secret (ECDH) and seal every message with AES-GCM; `dm/<id>` holds only the messages that
/// person sent, unreadable to anyone but the two of them, the app's owner included.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/community.dart';
import '../core/core.dart';
import '../core/model.dart';
import '../data/local_store.dart';
import 'backend.dart';
import 'crypto.dart';
import 'pictures.dart';

/// Where the community stands: `off` (no Firebase in this build), `signin` (the account card), `loading`,
/// `ready`, or `error` (the first copy never came).
enum ComState { idle, off, loading, signin, ready, error }

/// A private message, as a conversation shows it.
class ConvoMsg {
  const ConvoMsg({
    required this.id,
    required this.from,
    required this.to,
    required this.at,
    required this.iv,
    required this.ct,
  });

  final String id, from, to;
  final num at;

  /// The sealed text (base64).
  final String iv, ct;
}

/// The messages between me and one person, oldest first.
class Convo {
  Convo(this.uid, this.msgs);

  final String uid;
  final List<ConvoMsg> msgs;

  ConvoMsg get last => msgs.last;
}

/// What someone did for me: cheered a post or a story (`like`), commented on a post (`reply`), followed me
/// (`follow`).
class ActItem {
  const ActItem({required this.kind, required this.uid, this.key, required this.at, this.text});

  final String kind, uid;

  /// The post or story it is about; null for a follow.
  final String? key;
  final num at;

  /// A comment's words.
  final String? text;
}

// A Firebase error code → what the account card says (account.js ACC_ERR).
const _accErr = {
  'auth/invalid-credential': 'acc.badLogin',
  'auth/invalid-login-credentials': 'acc.badLogin',
  'auth/wrong-password': 'acc.badLogin',
  'auth/user-not-found': 'acc.badLogin',
  'auth/email-already-in-use': 'acc.taken',
  'auth/weak-password': 'acc.weak',
  'auth/password-does-not-meet-requirements': 'acc.weak',
  'auth/invalid-email': 'acc.badEmail',
  'auth/missing-email': 'acc.badEmail',
  'auth/too-many-requests': 'acc.many',
};

// … and what the window that deletes the account says.
const _delErr = {
  'auth/invalid-credential': 'del.badPass',
  'auth/invalid-login-credentials': 'del.badPass',
  'auth/wrong-password': 'del.badPass',
  'auth/user-mismatch': 'del.badPass',
  'auth/too-many-requests': 'acc.many',
};

// The reset email comes in the app's language (Derja: Arabic or French).
const _mailLang = {'aeb': 'ar', 'aeb-latn': 'fr'};

final _emailRe = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

/// Sorted, keeping the order of equal items, as JavaScript's sort (Dart's List.sort may not).
List<T> _stableSort<T>(Iterable<T> items, int Function(T a, T b) compare) {
  final l = items.indexed.toList()
    ..sort((a, b) {
      final c = compare(a.$2, b.$2);
      return c != 0 ? c : a.$1.compareTo(b.$1);
    });
  return [for (final (_, x) in l) x];
}

/// JavaScript's falsy values (messages.js `!v.priv`).
bool _falsy(Object? v) => v == null || v == false || v == 0 || v == '' || (v is double && v.isNaN);

bool _refused(Object e) => e is BackendError && (e.code == 'invalid_argument' || e.code == 'not_granted');

/// A bug rather than the network or the rules: reported, and the app goes on as the web app's does.
void _bug(Object e, StackTrace s) {
  if (e is! Exception) {
    FlutterError.reportError(FlutterErrorDetails(exception: e, stack: s, library: 'nafas community'));
  }
}

/// What the create page is making (create.js newPost): a post or a story, its words, a post's mood, a story's
/// colour and a picture.
class NewPost {
  /// `post` or `story`.
  String kind = 'post';
  String text = '';
  String? mood;

  /// A story's colour, below [storyBgs].
  int bg = 0;

  /// The picture picked, as the phone gave it; it becomes a JPEG when it is shared.
  Uint8List? pic;

  /// Shared (crReset): the words, mood and picture go; the kind and the colour stay.
  void clear() {
    text = '';
    mood = null;
    pic = null;
  }
}

class Community extends ChangeNotifier {
  Community({required this._connect, required this._store, required this._clock}) {
    _seenK.addAll(_lsSet('nafas.seen'));
    _savedK.addAll(_lsSet('nafas.saved'));
    _blocked.addAll(cleanBlocked(_lsGet('nafas.blocked')));
  }

  final Future<Backend?> Function() _connect;
  final LocalStore _store;
  final int Function() _clock;
  Profile? Function() _profile = _noProfile;
  String Function() _lang = _noLang;

  static Profile? _noProfile() => null;
  static String _noLang() => '';

  /// Shows a short message (a toast): a string key and its values.
  void Function(String key, [Map<String, Object?>? vars])? say;

  /// Writing needs a nickname first: the app shows the feed and its nickname box.
  VoidCallback? onJoinFirst;

  /// The profile gives `since`, a post's day number; the language, the reset email's.
  void attach({required Profile? Function() profile, required String Function() lang}) {
    _profile = profile;
    _lang = lang;
  }

  ComState st = ComState.idle;
  String? me;
  bool owner = false, ro = false, slow = false, mineReady = false;
  FeedDoc? mine;
  ModState mod = cleanMod(null);
  Map<String, DmDoc> dms = {};
  DmDoc? myDm;
  Apply? myApp;
  Map<String, Apply> apps = {};
  Map<String, List<String>> reps = {};
  List<FeedItem> feed = [];
  Map<String, Person> people = {};
  Map<String, FeedItem> items = {};

  /// For the moderator only (else empty): every post and reply by key, and every person, with the people blocked
  /// on this phone.
  Map<String, FeedItem> modItems = const {};
  Map<String, Person> modPeople = const {};

  /// A new post or story is going up.
  bool posting = false;

  /// What the activity page shows as new: the time it was opened before.
  num actPrev = 0;

  /// The person, post or chat to open.
  String? viewUser, viewPost, viewChat;

  /// What a reply box holds while the feed redraws.
  String replyText = '';

  /// What the create page is making: kept while the app runs, so it waits there when you leave the page.
  NewPost newPost = NewPost();

  /// The person, post or chat to open next; what shows it redraws.
  void setView({String? user, String? post, String? chat}) {
    if (user != null) viewUser = user;
    if (post != null) viewPost = post;
    if (chat != null) viewChat = chat;
    _notify();
  }

  String _filter = 'all';
  String? _reply, _menu;

  /// The feed shows `all`, `follow` (people I follow, and me), `dr` (doctors) or `saved`.
  String get filter => _filter;
  set filter(String v) {
    _filter = v;
    _notify();
  }

  /// The post whose reply box is open.
  String? get reply => _reply;
  set reply(String? v) {
    _reply = v;
    _notify();
  }

  /// The post whose menu is open.
  String? get menu => _menu;
  set menu(String? v) {
    _menu = v;
    _notify();
  }

  Backend? _b;
  Map<String, Map<String, Object?>> _docs = {};
  Object? _modRaw;
  var _modReady = false, _myDmReady = false;
  var _lastPost = 0, _lastReply = 0;
  Future<bool> _mineQ = Future.value(true), _modQ = Future.value(true), _dmQ = Future.value(true);
  final _subs = <StreamSubscription<void>>[];
  Timer? _slowTimer;
  Future<void>? _starting, _out;
  var _disposed = false;

  /// Each sign-out (and the end) starts a new one: what was under way for the account before is dropped.
  var _gen = 0;

  // messages: my key pair, the secrets with each person, and the texts opened (null: does not open)
  Map<String, Object?>? _priv;
  Map<String, String>? _pubJ;
  var _dmReady = false, _dmSetting = false, _dmBusy = false, _dmAgain = false;
  final _keys = <String, Uint8List>{};
  final _plain = <String, String?>{};

  final _seenK = <String>{}, _savedK = <String>{};

  /// Who this phone blocked (nafas.blocked): their posts, replies, cheers, stories, profile and messages are not
  /// shown. Kept on the phone, whoever signs in; they are not told.
  final _blocked = <String, BlockedPerson>{};

  bool get hasBlobs => _b?.hasBlobs ?? false;

  /// The account's email, once signed in.
  String get email => _b?.email ?? '';

  bool get joined => mine?.nick.isNotEmpty ?? false;

  /// Where a picture can be downloaded, or ''.
  String blobUrl(String id) => _b?.blobUrl(id) ?? '';

  /// What a community page says while it can't show anything yet (data.js comWait).
  String get waitKey => st == ComState.off
      ? 'com.offApp'
      : st == ComState.signin
          ? 'acc.first'
          : 'com.loading';

  static bool emailOk(String v) => v.length <= 254 && _emailRe.hasMatch(v);

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _say(String key, [Map<String, Object?>? vars]) => say?.call(key, vars);

  // ---------- what is kept on the phone (data.js lsGet: a broken or wrong-kind value reads as the default) ----------

  Object? _lsGet(String k) {
    final s = _store.getItem(k);
    if (s == null) return null;
    try {
      return jsonDecode(s);
    } on FormatException {
      return null;
    }
  }

  Set<String> _lsSet(String k) {
    final v = _lsGet(k);
    return {
      if (v is List)
        for (final x in v)
          if (x is String) x,
    };
  }

  void _lsSetv(String k, Object? v) {
    unawaited(_store.setItem(k, jsonEncode(v)).catchError((Object _) {
      // the phone's storage is full: kept in memory for now
    }));
  }

  void _lsPut(String k, Set<String> s) {
    final l = s.toList();
    _lsSetv(k, l.length > 600 ? l.sublist(l.length - 600) : l);
  }

  Map<String, Object?> _readAt() {
    final v = _lsGet('nafas.dmRead');
    return v is Map ? {for (final e in v.entries) '${e.key}': e.value} : {};
  }

  num _lsNum(String k) {
    final v = _lsGet(k);
    return v is num ? v : 0;
  }

  bool seen(String key) => _seenK.contains(key);

  void markSeen(String key) {
    if (!_seenK.add(key)) return;
    _lsPut('nafas.seen', _seenK);
    _notify();
  }

  bool isSaved(String key) => _savedK.contains(key);

  void toggleSaved(String key) {
    if (!_savedK.remove(key)) _savedK.add(key);
    _lsPut('nafas.saved', _savedK);
    _notify();
  }

  // ---------- people ----------

  String nameOf(String uid) {
    final p = people[uid];
    if (p != null) return p.name.isNotEmpty ? p.name : (p.nick.isNotEmpty ? p.nick : '…');
    final m = mine;
    if (uid == me && m != null) return m.nick;
    final b = _blocked[uid];
    return b != null && b.name.isNotEmpty ? b.name : '…';
  }

  Map<String, BlockedPerson> get blocked => Map.unmodifiable(_blocked);

  bool isBlocked(String uid) => _blocked.containsKey(uid);

  /// The people blocked, the latest first.
  List<BlockedPerson> blockedList() => _stableSort(_blocked.values.toList(), (a, b) => b.at.compareTo(a.at));

  /// Hides [uid] from this phone, and stops following them.
  Future<void> block(String uid) async {
    if (uid == me || !idOk(uid) || _blocked.containsKey(uid)) return;
    final name = nameOf(uid), follows = following(uid);
    _blocked[uid] = BlockedPerson(uid, name == '…' ? '' : name, _clock());
    _keepBlocked();
    _changed();
    _say('blk.done', {'name': name});
    if (follows && !ro && mineReady) await writeMine((d) => d..follow.removeWhere((f) => f.u == uid));
  }

  void unblock(String uid) {
    final b = _blocked.remove(uid);
    if (b == null) return;
    _keepBlocked();
    _changed();
    _say('blk.undone', {'name': nameOf(uid)});
  }

  void _keepBlocked() => _lsSetv('nafas.blocked', {for (final b in _blocked.values) b.uid: b.toJson()});

  bool following(String uid) => mine?.follow.any((f) => f.u == uid) ?? false;

  /// The feed for [filter], newest first.
  List<FeedItem> shown() => switch (_filter) {
        'dr' => [for (final p in feed) if (p.doctor != null) p],
        'saved' => [for (final p in feed) if (_savedK.contains(p.key)) p],
        'follow' => [for (final p in feed) if (p.uid == me || following(p.uid)) p],
        _ => feed,
      };

  // ---------- starting, and keeping up to date ----------

  /// Connects (Firebase), waits for the session of an earlier visit, then hears the feed, my docs, the
  /// moderation and the messages (data.js startCommunity).
  Future<void> start() => _starting ??= _start().whenComplete(() => _starting = null);

  Future<void> _start() async {
    if (_subs.isNotEmpty || _disposed) return;
    final gen = _gen;
    st = ComState.loading;
    _notify();
    var b = _b;
    if (b == null) {
      try {
        b = await _connect();
      } on Object catch (e, s) {
        _bug(e, s);
        if (gen == _gen) _setState(ComState.error);
        return;
      }
      if (gen != _gen) return;
      if (b == null) {
        _setState(ComState.off);
        return;
      }
      _b = b;
    }
    try {
      await b.start();
    } on Object catch (e, s) {
      _bug(e, s);
      if (gen == _gen) _setState(ComState.error);
      return;
    }
    if (gen != _gen) return;
    final me = b.uid;
    if (me == null) {
      _setState(ComState.signin); // the account card, on the feed
      return;
    }
    this.me = me;
    final isOwner = await b.isOwner();
    if (gen != _gen) return;
    owner = isOwner;
    ro = !b.canWrite;
    _slowTimer = Timer(const Duration(seconds: 10), () {
      slow = true;
      _notify();
    });
    _listen(b, me, gen);
    _notify();
    unawaited(_dmSetup());
  }

  void _setState(ComState s) {
    st = s;
    _notify();
  }

  void _listen(Backend b, String me, int gen) {
    bool live() => gen == _gen;
    _subs
      ..add(b.collection('feed').orderBy('last', descending: true).limit(120).listen((s) {
        if (!live()) return;
        _docs = {
          for (final d in s.docs)
            if (d.data != null) d.id: d.data!,
        };
        if (!s.fromCache) {
          _slowTimer?.cancel();
          slow = false;
          if (!_dmReady) unawaited(_dmSetup()); // the messages key: tried again once online
        }
        st = ComState.ready;
        _changed();
      }, (_) {
        if (!live()) return;
        _slowTimer?.cancel();
        slow = true;
        if (st == ComState.loading) st = ComState.error;
        _changed();
      }))
      ..add(b.doc('feed/$me').listen((s) {
        if (!live()) return;
        mine = s.exists ? cleanFeed(s.data) : null;
        if (!s.fromCache) mineReady = true;
        _changed();
      }))
      ..add(b.doc('mod/state').listen((s) {
        if (!live()) return;
        _modRaw = s.data;
        mod = cleanMod(_modRaw);
        if (!s.fromCache) _modReady = true;
        _changed();
      }))
      ..add(b.collection('dm').listen((s) {
        if (!live()) return;
        dms = {
          for (final d in s.docs)
            if (d.exists && idOk(d.id)) d.id: cleanDm(d.data),
        };
        _dmChanged();
      }))
      ..add(b.doc('dm/$me').listen((s) {
        if (!live()) return;
        myDm = s.exists ? cleanDm(s.data) : null;
        if (!s.fromCache) _myDmReady = true;
        _dmChanged();
      }))
      ..add(b.doc('apply/$me').listen((s) {
        if (!live()) return;
        myApp = s.exists ? cleanApply(s.data) : null;
        _changed();
      }));
    if (!owner) return;
    _subs
      ..add(b.collection('apply').listen((s) {
        if (!live()) return;
        apps = {
          for (final d in s.docs)
            if (d.exists && idOk(d.id)) d.id: ?cleanApply(d.data),
        };
        _changed();
      }))
      ..add(b.collection('reports').listen((s) {
        if (!live()) return;
        reps = {
          for (final d in s.docs)
            if (d.exists) d.id: cleanReport(d.data),
        };
        _changed();
      }));
  }

  /// The feed and the people again, from every doc, mine included (data.js rebuild).
  void _rebuild() {
    final every = <String, Object?>{..._docs};
    final m = mine, me = this.me;
    if (m != null && me != null) every[me] = m.toJson();
    final all = _blocked.isEmpty ? every : ({...every}..removeWhere((uid, _) => _blocked.containsKey(uid)));
    final modJson = mod.toJson();
    feed = buildFeed(all, modJson);
    people = buildPeople(all, modJson, _clock());
    items = {for (final p in feed) p.key: p};
    for (final p in people.values) {
      for (final f in p.follow) {
        people[f.u]?.followers.add(Follow(p.uid, f.at));
      }
    }
    // The moderator's page: everything reported, also about people blocked on this phone.
    if (!owner) {
      modItems = const {};
      modPeople = const {};
    } else {
      final modFeed = identical(all, every) ? feed : buildFeed(every, modJson);
      modPeople = identical(all, every) ? people : buildPeople(every, modJson, _clock());
      modItems = {
        for (final p in modFeed) ...{p.key: p, for (final r in p.replies) r.key: r},
      };
    }
  }

  void _changed() {
    _rebuild();
    _notify();
  }

  // ---------- writing: one write at a time per doc, built from the latest confirmed copy ----------

  /// Changes my public doc. Nothing is written before the server's copy of it has come (`com.loading`).
  Future<bool> writeMine(FeedDoc Function(FeedDoc) change) {
    final b = _b, me = this.me, gen = _gen;
    if (!mineReady || b == null || me == null) {
      _say('com.loading');
      return Future.value(false);
    }
    final p = _mineQ.then((_) async {
      if (gen != _gen) return false;
      final before = picturesIn(mine?.toJson(), me);
      final next = trimFeed(change(mine?.copy() ?? FeedDoc.empty())).toJson();
      await b.doc('feed/$me').set(next);
      if (gen != _gen) return false;
      mine = cleanFeed(next);
      // The pictures it no longer names (a deleted post's or story's, an old profile picture, a story older
      // than two days, a post past the 25 kept) go from Storage too.
      before.difference(picturesIn(next, me)).forEach(_drop);
      _changed();
      return true;
    }).catchError((Object e, StackTrace s) {
      if (gen != _gen) return false;
      _failed(e, s);
      _changed();
      return false;
    });
    _mineQ = p;
    return p;
  }

  /// Changes mod/state (the owner only).
  Future<bool> writeMod(ModState Function(ModState) change) {
    final b = _b, gen = _gen;
    if (!_modReady || b == null) {
      _say('com.loading');
      return Future.value(false);
    }
    final p = _modQ.then((_) async {
      if (gen != _gen) return false;
      final next = change(cleanMod(_modRaw)).toJson();
      await b.doc('mod/state').set(next);
      if (gen != _gen) return false;
      _modRaw = next;
      mod = cleanMod(next);
      _changed();
      return true;
    }).catchError((Object e, StackTrace s) {
      _bug(e, s);
      if (gen == _gen) _say('com.err'); // as data.js: refused or not
      return false;
    });
    _modQ = p;
    return p;
  }

  /// Changes my messages doc.
  Future<bool> writeDm(DmDoc Function(DmDoc) change) {
    final b = _b, me = this.me, gen = _gen;
    if (!_myDmReady || b == null || me == null) {
      _say('com.loading');
      return Future.value(false);
    }
    final p = _dmQ.then((_) async {
      if (gen != _gen) return false;
      final next = trimDm(change(myDm?.copy() ?? DmDoc(out: []))).toJson();
      await b.doc('dm/$me').set(next);
      if (gen != _gen) return false;
      myDm = cleanDm(next);
      _changed();
      return true;
    }).catchError((Object e, StackTrace s) {
      if (gen != _gen) return false;
      _failed(e, s);
      _notify();
      return false;
    });
    _dmQ = p;
    return p;
  }

  void _failed(Object e, StackTrace s) {
    _bug(e, s);
    if (_refused(e)) {
      ro = true;
      _say('com.readOnly');
    } else {
      _say('com.err');
    }
  }

  /// Writing needs a nickname first: the person is sent to the join box.
  bool needJoin() {
    if (joined) return false;
    _say('c.joinFirst');
    onJoinFirst?.call();
    return true;
  }

  Future<bool> join(String nick) async {
    final n = cleanStr(nick, Lim.nick);
    if (n.isEmpty) return false;
    final ok = await writeMine((d) => d
      ..nick = n
      ..last = d.last != 0 ? d.last : _clock());
    if (ok) _say('toast.saved');
    return ok;
  }

  Future<bool> toggleFollow(String uid) {
    if (ro || uid == me || needJoin()) return Future.value(false);
    return writeMine((d) {
      final i = d.follow.indexWhere((f) => f.u == uid);
      if (i >= 0) {
        d.follow.removeAt(i);
      } else {
        d.follow.add(Follow(uid, _clock()));
      }
      d.last = _clock();
      return d;
    });
  }

  /// Cheers a post or a story, or takes the cheer back; [onlyOn] (a double tap) never takes it back.
  Future<bool> toggleHeart(String key, {bool onlyOn = false}) {
    if (ro || needJoin()) return Future.value(false);
    if (onlyOn && (mine?.hearts.contains(key) ?? false)) return Future.value(false);
    return writeMine((d) {
      final i = d.hearts.indexOf(key);
      if (i < 0) {
        d.hearts.add(key);
      } else if (!onlyOn) {
        d.hearts.removeAt(i);
      }
      return d;
    });
  }

  /// A comment on the post [to], at least 5 s after the last one.
  Future<bool> addReply(String to, String text) async {
    final t = cleanStr(text, Lim.reply);
    if (t.isEmpty || !keyOk(to) || needJoin()) return false;
    if (_clock() - _lastReply < 5000) {
      _say('com.wait');
      return false;
    }
    final ok = await writeMine((d) {
      final at = _clock();
      d
        ..replies.insert(0, Reply(id: newItemId(at), to: to, at: at, text: t))
        ..last = at;
      return d;
    });
    if (!ok) return false;
    _lastReply = _clock();
    _reply = null;
    replyText = '';
    _notify();
    return true;
  }

  Future<bool> deletePost(String id) async {
    final ok = await writeMine((d) => d..posts = [for (final p in d.posts) if (p.id != id) p]);
    if (!ok) return false;
    _say('toast.deleted');
    return true;
  }

  Future<bool> deleteReply(String id) =>
      writeMine((d) => d..replies = [for (final r in d.replies) if (r.id != id) r]);

  /// Reports a post or a reply to the owner: `reports/<me>` keeps the last 50.
  /// Reports [uid] themselves (their name, picture or what they write in messages).
  Future<bool> reportPerson(String uid) =>
      uid == me || !idOk(uid) ? Future.value(false) : report(personKey(uid));

  Future<bool> report(String key) async {
    final b = _b, me = this.me;
    if (b == null || me == null) return false;
    try {
      final ref = b.doc('reports/$me');
      final snap = await ref.get();
      final keys = [...cleanReport(snap.data)];
      if (!keys.contains(key)) keys.add(key);
      await ref.set({'keys': keys.length > 50 ? keys.sublist(keys.length - 50) : keys, 'at': _clock()});
      _say('com.reported');
      return true;
    } on Object catch (e, s) {
      _bug(e, s);
      _say(_refused(e) ? 'com.readOnly' : 'com.err');
      return false;
    }
  }

  // ---------- pictures: shrunk by the page, then uploaded ----------

  Future<String> _upload(Uint8List jpeg) async {
    final b = _b;
    if (b == null || !b.hasBlobs) throw const BackendError('off');
    final id = await b.upload(jpeg);
    if (!assetOk(id)) throw const BackendError('upload');
    return id;
  }

  void _drop(String id) {
    final b = _b;
    if (b == null || id.isEmpty) return;
    unawaited(b.drop(id).catchError((Object _) {
      // stays on Storage: nothing shows it
    }));
  }

  /// Shares what the create page made ([newPost], create.js crSubmit): a picture goes up as a JPEG of
  /// 1080 px for a post, 1280 for a story (data.js uploadPic). Once shared, its words, mood and picture go
  /// (crReset), wherever the page is by then.
  Future<bool> shareNew() async {
    final d = newPost, story = d.kind == 'story', pic = d.pic;
    final ok = await share(
      story: story,
      text: d.text,
      picture: pic == null ? null : () => jpegOf(pic, story ? 1280 : 1080),
      mood: d.mood,
      bg: d.bg,
    );
    if (ok) {
      d.clear();
      _notify();
    }
    return ok;
  }

  /// A new post (at least 20 s after the last one) or story (create.js crSubmit). Once the checks pass,
  /// [picture] makes the picture's JPEG and it goes up (data.js uploadPic); it is dropped when the doc can't be
  /// written.
  Future<bool> share({
    required bool story,
    required String text,
    Future<Uint8List> Function()? picture,
    String? mood,
    int bg = 0,
  }) async {
    if (posting || needJoin()) return false;
    final t = cleanStr(text, story ? Lim.story : Lim.post);
    if (t.isEmpty && picture == null) return false;
    if (!story && _clock() - _lastPost < 20000) {
      _say('com.wait');
      return false;
    }
    posting = true;
    _notify();
    String? img;
    if (picture != null) {
      try {
        if (!hasBlobs) throw const BackendError('off');
        img = await _upload(await picture());
      } on Object catch (e, s) {
        _bug(e, s);
        posting = false;
        _say('c.photoErr');
        _notify();
        return false;
      }
    }
    final at = _clock(), p = _profile();
    final s = p == null ? null : computeStats(p, const [], at);
    final ok = await writeMine((d) {
      if (story) {
        d.stories = [
          for (final x in d.stories)
            if (at - x.at < storyMs) x,
          Story(id: newItemId(at), at: at, text: t, img: img, bg: bg >= 0 && bg < storyBgs ? bg : 0),
        ];
      } else {
        final day = s != null && s.started ? s.d + 1 : null;
        d.posts.insert(
            0, Post(id: newItemId(at), at: at, text: t, img: img, mood: moods.contains(mood) ? mood : null, day: day));
      }
      d.last = at;
      return d;
    });
    posting = false;
    if (!ok) {
      if (img != null) _drop(img);
      _notify();
      return false;
    }
    if (!story) _lastPost = at;
    _say('com.posted');
    _notify();
    return true;
  }

  Future<bool> deleteStory(String key) async {
    final id = key.substring(key.lastIndexOf(':') + 1);
    final ok = await writeMine((d) => d..stories = [for (final x in d.stories) if (x.id != id) x]);
    if (!ok) return false;
    _say('toast.deleted');
    return true;
  }

  /// Nickname, bio, picture (a new one, or [dropAvatar]) and, with [showDays], the smoke-free date
  /// (profile.js saveEdit).
  Future<bool> saveProfile({
    required String nick,
    required String bio,
    Uint8List? avatar,
    bool dropAvatar = false,
    required bool showDays,
  }) async {
    final n = cleanStr(nick, Lim.nick);
    if (n.isEmpty) return false;
    final old = mine?.av ?? '';
    var av = dropAvatar ? '' : old;
    if (avatar != null) {
      try {
        av = await _upload(avatar);
      } on Object catch (e, s) {
        _bug(e, s);
        _say('c.photoErr');
        return false;
      }
    }
    final p = _profile(), about = cleanStr(bio, Lim.bio);
    final since = showDays && p != null ? p.quitAt : 0;
    final ok = await writeMine((d) => d
      ..nick = n
      ..bio = about
      ..av = av
      ..since = since
      ..last = _clock());
    if (!ok) {
      if (avatar != null && av.isNotEmpty) _drop(av);
      return false;
    }
    _say('toast.saved');
    return true;
  }

  // ---------- doctors and moderation (doctors.js) ----------

  /// A doctor's request for the verified badge: name, spec, country and reg, all four needed.
  Future<bool> applyDoctor(Map<String, String> fields) async {
    final b = _b, me = this.me;
    if (b == null || me == null) return false;
    const ids = ['name', 'spec', 'country', 'reg'];
    if (ids.any((k) => cleanStr(fields[k], 80).isEmpty)) return false;
    final a = cleanApply({for (final k in ids) k: fields[k], 'at': _clock()});
    if (a == null) return false;
    try {
      await b.doc('apply/$me').set(a.toJson());
      myApp = a;
      _say('dr.pending');
      _changed();
      return true;
    } on Object catch (e, s) {
      _bug(e, s);
      if (_refused(e)) {
        ro = true;
        _changed();
      }
      _say(_refused(e) ? 'com.readOnly' : 'com.err');
      return false;
    }
  }

  Future<bool> approve(String uid) async {
    final a = apps[uid], b = _b;
    if (a == null || b == null) return false;
    final ok = await writeMod((m) => m..doctors[uid] = Doctor(name: a.name, spec: a.spec));
    if (ok) unawaited(b.doc('apply/$uid').delete().catchError((Object _) {}));
    return ok;
  }

  Future<bool> reject(String uid) async {
    final b = _b;
    if (b == null) return false;
    try {
      await b.doc('apply/$uid').delete();
      return true;
    } on Object catch (e, s) {
      _bug(e, s);
      _say('com.err');
      return false;
    }
  }

  Future<bool> hide(String key) => writeMod((m) {
        if (!m.hidden.contains(key)) m.hidden.add(key);
        return m;
      });

  Future<bool> ban(String uid) => writeMod((m) {
        if (!m.banned.contains(uid)) m.banned.add(uid);
        return m;
      });

  Future<bool> revoke(String uid) => writeMod((m) => m..doctors.remove(uid));

  // ---------- private messages (messages.js) ----------

  /// My key pair: read from my private storage, or made once. A copy from the cache that has none is not
  /// trusted: a key that may exist is never replaced.
  Future<void> _dmSetup() async {
    final b = _b, me = this.me, gen = _gen;
    if (b == null || me == null || _dmReady || _dmSetting) return;
    _dmSetting = true; // one at a time: two runs could each make a different key
    try {
      final ref = b.doc('data/users/$me/dmkey');
      final snap = await ref.get();
      if (gen != _gen) return;
      final v = snap.data;
      Object? priv = v?['priv'], pub = v?['pub'];
      if (_falsy(priv) || _falsy(pub)) {
        if (snap.fromCache) return; // not sure yet
        final kp = p256Generate();
        await ref.set({'priv': kp.priv, 'pub': kp.pub});
        if (gen != _gen) return;
        priv = kp.priv;
        pub = kp.pub;
      }
      // as WebCrypto's importKey: a private key that can't be used is refused
      if (priv is! Map || pub is! Map) return;
      final privJ = priv.cast<String, Object?>(), x = pub['x'], y = pub['y'];
      if (x is! String || y is! String) return;
      if (p256Shared(privJ, {'kty': 'EC', 'crv': 'P-256', 'x': privJ['x'], 'y': privJ['y']}) == null) return;
      _priv = privJ;
      _pubJ = {'kty': 'EC', 'crv': 'P-256', 'x': x, 'y': y};
      _dmReady = true;
      _dmChanged();
    } on Object catch (e, s) {
      _bug(e, s);
    } finally {
      if (gen == _gen) _dmSetting = false;
    }
  }

  /// My public key in dm/`<me>`, so others can write to me.
  void _publishKey() {
    final pub = _pubJ, mineNow = myDm?.pub;
    if (!_dmReady || !_myDmReady || ro || pub == null) return;
    if (mineNow != null && mineNow['x'] == pub['x'] && mineNow['y'] == pub['y']) return;
    unawaited(writeDm((d) => d..pub = pub));
  }

  /// The AES key shared with [uid] (the raw ECDH secret), and whether it was worked out just now.
  (Uint8List?, bool) _sharedKey(String uid) {
    final pub = uid == me ? null : dms[uid]?.pub, priv = _priv;
    if (pub == null || priv == null) return (null, false);
    final id = '$uid|${pub['x']}';
    final k = _keys[id];
    if (k != null) return (k, false);
    final s = p256Shared(priv, pub);
    if (s != null) _keys[id] = s;
    return (s, true);
  }

  String? _open(Uint8List k, ConvoMsg m) {
    try {
      final pt = aesGcmOpen(k, unb64(m.iv), unb64(m.ct), utf8.encode('${m.from}>${m.to}'));
      if (pt == null) return null;
      final s = utf8.decode(pt, allowMalformed: true);
      return s.startsWith('\uFEFF') ? s.substring(1) : s; // as TextDecoder
    } on FormatException {
      return null;
    }
  }

  /// Opens whatever is new. Each new secret takes a moment, so the app gets a frame between two people.
  Future<void> _decryptAll() async {
    if (!_dmReady) return;
    if (_dmBusy) {
      _dmAgain = true;
      return;
    }
    _dmBusy = true;
    final gen = _gen;
    var changed = false;
    try {
      for (final c in convos()) {
        final (k, fresh) = _sharedKey(c.uid);
        if (k != null) {
          for (final m in c.msgs) {
            final id = '${m.from}:${m.id}';
            if (_plain.containsKey(id)) continue;
            _plain[id] = _open(k, m);
            changed = true;
          }
        }
        if (fresh) {
          await Future<void>.delayed(Duration.zero);
          if (gen != _gen) return;
        }
      }
    } finally {
      if (gen == _gen) _dmBusy = false;
    }
    if (changed) _notify();
    if (_dmAgain) {
      _dmAgain = false;
      await _decryptAll();
    }
  }

  void _dmChanged() {
    _publishKey();
    unawaited(_decryptAll());
    _changed();
  }

  /// My conversations, the latest first: my sent messages, and everyone's messages to me.
  List<Convo> convos() {
    final me = this.me;
    if (me == null) return const [];
    final banned = mod.banned.toSet(), map = <String, List<ConvoMsg>>{};
    void add(String peer, DmMsg m, String from) {
      if (banned.contains(peer) || _blocked.containsKey(peer)) return;
      (map[peer] ??= []).add(ConvoMsg(id: m.id, from: from, to: m.to, at: m.at, iv: m.iv, ct: m.ct));
    }

    for (final m in myDm?.out ?? const <DmMsg>[]) {
      if (m.to != me) add(m.to, m, me);
    }
    for (final MapEntry(key: uid, value: d) in dms.entries) {
      if (uid == me) continue;
      for (final m in d.out) {
        if (m.to == me) add(uid, m, uid);
      }
    }
    final out = [
      for (final MapEntry(key: uid, value: msgs) in map.entries)
        Convo(uid, _stableSort(msgs, (a, b) => a.at.compareTo(b.at))),
    ];
    return _stableSort(out, (a, b) => b.last.at.compareTo(a.last.at));
  }

  /// Messages to me in [c] since I last opened it.
  int unreadOf(Convo c) {
    final r = _readAt()[c.uid];
    final at = r is num ? r : 0;
    return c.msgs.where((m) => m.from != me && m.at > at).length;
  }

  int dmUnread() => convos().fold(0, (n, c) => n + unreadOf(c));

  /// A message's words; null while it is not open yet, or when it does not open ([triedToOpen]).
  String? textOf(ConvoMsg m) => _plain['${m.from}:${m.id}'];

  bool triedToOpen(ConvoMsg m) => _plain.containsKey('${m.from}:${m.id}');

  /// [uid] has published a key: messages can go to them.
  bool hasKey(String uid) => dms[uid]?.pub != null;

  Future<bool> sendDm(String uid, String text) async {
    if (ro || needJoin()) return false;
    final me = this.me;
    if (!_dmReady || me == null) {
      _say('com.loading');
      return false;
    }
    final (k, _) = _sharedKey(uid);
    if (k == null) {
      _say('c.noKey', {'name': nameOf(uid)});
      return false;
    }
    final id = newItemId(_clock()), iv = randomBytes(12);
    final ct = aesGcmSeal(k, iv, utf8.encode(text), utf8.encode('$me>$uid'));
    _plain['$me:$id'] = text;
    return writeDm((d) => d..out.add(DmMsg(id: id, to: uid, at: _clock(), iv: b64(iv), ct: b64(ct))));
  }

  /// A reply to [uid]'s story, as a message: `↩ <label>: text` ([label] is c.storyReply in my language).
  Future<bool> replyToStory(String uid, String label, String text) async {
    final t = cleanStr(text, Lim.msg - 40);
    if (t.isEmpty) return false;
    return sendDm(uid, '↩ $label: $t');
  }

  void markRead(String uid) {
    _lsSetv('nafas.dmRead', {..._readAt(), uid: _clock()});
    _notify();
  }

  // ---------- activity and stories ----------

  /// Who cheered my posts and stories, who commented on my posts, who started following me: newest first,
  /// the last 100 (activity.js).
  List<ActItem> activity() {
    final me = this.me;
    if (me == null || st != ComState.ready) return const [];
    final out = <ActItem>[], pre = '$me:';
    for (final MapEntry(key: uid, value: raw) in _docs.entries) {
      if (uid == me || !people.containsKey(uid)) continue;
      final d = cleanFeed(raw);
      for (final h in d.hearts) {
        if (h.startsWith(pre)) out.add(ActItem(kind: 'like', uid: uid, key: h, at: d.last));
      }
      for (final r in d.replies) {
        if (r.to.startsWith(pre)) out.add(ActItem(kind: 'reply', uid: uid, key: r.to, at: r.at, text: r.text));
      }
      for (final f in d.follow) {
        if (f.u == me) out.add(ActItem(kind: 'follow', uid: uid, at: f.at));
      }
    }
    return _stableSort(out, (a, b) => b.at.compareTo(a.at)).take(100).toList();
  }

  /// What happened since the activity page was last opened.
  int actUnseen() {
    final s = _lsNum('nafas.actSeen');
    return activity().where((x) => x.at > s).length;
  }

  /// The activity page opens (activity.js enter): what was seen before marks what is new on it, and all of it is
  /// seen now. Called while the page is being built, so the bar's dot goes on the next frame.
  void enterActivity() {
    actPrev = _lsNum('nafas.actSeen');
    _lsSetv('nafas.actSeen', _clock());
    scheduleMicrotask(_notify);
  }

  bool hasUnseen(Person p) => p.stories.any((s) => !_seenK.contains(s.key));

  /// The people with stories up: mine first, then doctors, then the ones not seen yet, then the newest.
  List<Person> storyList() {
    final list = _stableSort([for (final p in people.values) if (p.stories.isNotEmpty) p], (a, b) {
      final dr = (b.doctor != null ? 1 : 0) - (a.doctor != null ? 1 : 0);
      if (dr != 0) return dr;
      final unseen = (hasUnseen(b) ? 1 : 0) - (hasUnseen(a) ? 1 : 0);
      return unseen != 0 ? unseen : b.stories.last.at.compareTo(a.stories.last.at);
    });
    final mine = list.where((p) => p.uid == me).firstOrNull;
    return mine == null ? list : [mine, ...list.where((p) => p.uid != me)];
  }

  // ---------- the account (account.js) ----------

  /// Creates an account: null when done, else what the account card says ('' for nothing, the password box
  /// to fill in).
  Future<String?> signUp(String email, String pass) => _account(email, pass, up: true);

  Future<String?> signIn(String email, String pass) => _account(email, pass, up: false);

  Future<String?> _account(String email, String pass, {required bool up}) async {
    await _out;
    final e = email.trim(), b = _b;
    if (!emailOk(e)) return 'acc.badEmail';
    if (pass.isEmpty || (up && pass.length < 8)) return up ? 'acc.weak' : '';
    if (b == null) return 'com.err';
    try {
      await (up ? b.signUp(e, pass) : b.signIn(e, pass));
    } on BackendError catch (err) {
      return _accErr[err.code] ?? 'com.err';
    } on Object catch (err, s) {
      _bug(err, s);
      return 'com.err';
    }
    await start();
    return null;
  }

  /// Sends the link to choose a new password; the answer is the same whether or not there is an account.
  Future<String> forgot(String email) async {
    final e = email.trim(), b = _b;
    if (!emailOk(e)) return 'acc.badEmail';
    if (b == null) return 'com.err';
    final lang = _lang();
    try {
      await b.reset(e, _mailLang[lang] ?? (lang.isEmpty ? null : lang));
      return 'acc.resetSent';
    } on BackendError catch (err) {
      return err.code == 'auth/user-not-found' ? 'acc.resetSent' : _accErr[err.code] ?? 'com.err';
    } on Object catch (err, s) {
      _bug(err, s);
      return 'com.err';
    }
  }

  /// Deletes the community account and everything it shared, once [pass] is its password: null when done (signed
  /// out, the sign-in card next), else what the window says ('' for nothing: the password box to fill in). The
  /// listeners stop once the password is right, so that nothing writes the account's docs back while they go;
  /// a failure after that starts them again, still signed in. The phone's progress, photos and settings stay.
  Future<String?> deleteAccount(String pass) async {
    final b = _b;
    if (pass.isEmpty) return '';
    if (b == null || me == null) return 'com.err';
    var stopped = false;
    try {
      await b.deleteAccount(pass, onPassOk: () {
        stopped = true;
        _stop();
        st = ComState.loading;
        _notify();
      });
    } on Object catch (err, s) {
      if (err is! BackendError) _bug(err, s);
      if (stopped) await start();
      return err is BackendError ? _delErr[err.code] ?? 'com.err' : 'com.err';
    }
    st = ComState.signin;
    _notify();
    _say('del.done');
    return null;
  }

  /// Signs out: the account's listeners stop, its data leaves memory and its vault key the phone.
  Future<void> signOut() async {
    final b = _b;
    _stop();
    st = b == null ? ComState.off : ComState.signin;
    _notify();
    if (b == null) return;
    final out = _out = () async {
      try {
        await b.signOut();
      } on Object catch (e, s) {
        _bug(e, s); // the phone forgets the account anyway
      }
    }();
    await out;
  }

  void _stop() {
    _gen++;
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    _subs.clear();
    _slowTimer?.cancel();
    _slowTimer = null;
    me = null;
    owner = ro = slow = mineReady = posting = false;
    mine = myDm = myApp = null;
    mod = cleanMod(null);
    _modRaw = null;
    _modReady = _myDmReady = false;
    dms = {};
    apps = {};
    reps = {};
    _docs = {};
    feed = [];
    people = {};
    items = {};
    modItems = const {};
    modPeople = const {};
    _filter = 'all';
    _reply = _menu = viewUser = viewPost = viewChat = null;
    replyText = '';
    newPost = NewPost();
    actPrev = 0;
    _lastPost = _lastReply = 0;
    _mineQ = _modQ = _dmQ = Future.value(true);
    _priv = null;
    _pubJ = null;
    _dmReady = _dmSetting = _dmBusy = _dmAgain = false;
    _keys.clear();
    _plain.clear();
  }

  @override
  void dispose() {
    _stop();
    _disposed = true;
    super.dispose();
  }
}
