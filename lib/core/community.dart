/// The community's rules, as the web app's core.js has them: what one person's public doc (`feed/<id>`),
/// the moderation doc (`mod/state`), a doctor's request (`apply/<id>`), a report (`reports/<id>`) and a
/// messages doc (`dm/<id>`) may hold, and how everyone's docs make the feed and the people. Anything read from other
/// people goes through these first: only well-formed fields are kept, cut to size.
library;

import 'dart:math' as math;

import 'core.dart' show kDay;
import 'model.dart' show isNum;

/// How long things may be (core.js LIM).
abstract final class Lim {
  static const nick = 24, post = 600, reply = 300, posts = 25, replies = 60, hearts = 300, bio = 150;
  static const stories = 15, story = 200, follow = 500, msg = 500, out = 200;
}

/// A story stays up for a day; a text story sits on one of [storyBgs] backgrounds.
const storyMs = kDay;
const storyBgs = 6;
const moods = ['proud', 'hard', 'tip', 'question'];

final _cuts = RegExp(r'[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f\u202a-\u202e\u2066-\u2069]');

/// JavaScript's whitespace (String.prototype.trim): Dart's trim also takes U+0085 away.
bool _jsSpace(int c) =>
    c == 0x20 ||
    (c >= 0x09 && c <= 0x0d) ||
    c == 0xa0 ||
    c == 0x1680 ||
    (c >= 0x2000 && c <= 0x200a) ||
    c == 0x2028 ||
    c == 0x2029 ||
    c == 0x202f ||
    c == 0x205f ||
    c == 0x3000 ||
    c == 0xfeff;

/// [s] without JavaScript's whitespace at its ends (String.prototype.trim).
String jsTrim(String s) {
  var a = 0, b = s.length;
  while (a < b && _jsSpace(s.codeUnitAt(a))) {
    a++;
  }
  while (b > a && _jsSpace(s.codeUnitAt(b - 1))) {
    b--;
  }
  return s.substring(a, b);
}

/// A text from someone, without control and direction characters, trimmed, at most [n] UTF-16 units
/// (core.js str); anything else is ''.
String cleanStr(Object? v, int n) {
  if (v is! String) return '';
  final s = jsTrim(v.replaceAll(_cuts, ''));
  return s.length > n ? s.substring(0, n) : s;
}

final _asset = RegExp(r'^[A-Za-z0-9_.-]{1,200}$');
final _b64 = RegExp(r'^[A-Za-z0-9+/=_-]+$');
final _pid = RegExp(r'^[A-Za-z0-9_-]{1,40}$');
final _id = RegExp(r'^[A-Za-z0-9_.~:@+-]{1,200}$');

/// An uploaded picture's id.
bool assetOk(Object? v) => v is String && v != '.' && v != '..' && _asset.hasMatch(v);

bool b64Ok(Object? v, int n) => v is String && v.length <= n && _b64.hasMatch(v);

/// An item's id (a post, a reply, a story, a message).
bool pidOk(Object? v) => v is String && _pid.hasMatch(v);

/// An account's id: any path-safe text.
bool idOk(Object? v) => v is String && v != '.' && v != '..' && _id.hasMatch(v);

/// `<account id>:<item id>`; the item id never holds ':'.
bool keyOk(Object? v) {
  if (v is! String) return false;
  final i = v.lastIndexOf(':');
  return i > 0 && idOk(v.substring(0, i)) && pidOk(v.substring(i + 1));
}

/// The pictures [uid]'s feed doc names (its raw JSON): the profile picture and those of all its posts and
/// stories, the doc as stored, not cut to what is shown. Ids of someone else's pictures are left out.
Set<String> picturesIn(Object? rawFeed, String uid) {
  if (rawFeed is! Map) return {};
  bool mine(Object? id) => assetOk(id) && (id as String).startsWith('${uid}_');
  return {
    if (mine(rawFeed['av'])) rawFeed['av'] as String,
    for (final k in ['posts', 'stories'])
      if (rawFeed[k] case final List<Object?> l)
        for (final x in l)
          if (x is Map && mine(x['img'])) x['img'] as String,
  };
}

/// A report about a person rather than one of their posts: `<account id>:_person` (item ids never hold '_').
String personKey(String uid) => '$uid:_person';

/// Whose [key] is, when it is a [personKey]; else null.
String? personOfKey(String key) {
  if (!key.endsWith(':_person') || !keyOk(key)) return null;
  return key.substring(0, key.length - ':_person'.length);
}

/// A whole number, as JavaScript's Number.isInteger.
bool _isInteger(Object? v) => v is int || (v is double && v.isFinite && v == v.truncateToDouble());

/// [items] by their time, newest or oldest first; equal times keep their order (JavaScript's sort is stable).
List<T> _byTime<T>(Iterable<T> items, num Function(T) at, {required bool newest}) {
  final l = items.indexed.toList()
    ..sort((a, b) {
      final d = newest ? at(b.$2) - at(a.$2) : at(a.$2) - at(b.$2);
      return d != 0 ? (d > 0 ? 1 : -1) : a.$1 - b.$1;
    });
  return [for (final e in l) e.$2];
}

int? _day(Object? v) => v is num && v.isFinite && v >= 0 && v < 1e5 ? v.floor() : null;

int _bg(Object? v) => v is num && _isInteger(v) && v >= 0 && v < storyBgs ? v.toInt() : 0;

List<Object?> _list(Object? a, int n) => a is List ? a.take(n).toList() : const [];

List<T> _last<T>(List<T> l, int n) => l.length > n ? l.sublist(l.length - n) : List.of(l);

Map<Object?, Object?> _map(Object? v) => v is Map ? v : const {};

class Post {
  Post({required this.id, required this.at, required this.text, this.img, this.mood, this.day});

  final String id;
  final num at;
  final String text;
  final String? img, mood;

  /// The smoke-free day it was written on.
  final int? day;

  Map<String, Object?> toJson() => {'id': id, 'at': at, 'text': text, 'img': img, 'mood': mood, 'day': day};
}

class Story {
  Story({required this.id, required this.at, required this.text, this.img, this.bg = 0});

  final String id;
  final num at;
  final String text;
  final String? img;

  /// Which background a text story sits on, 0 to [storyBgs] - 1.
  final int bg;

  Map<String, Object?> toJson() => {'id': id, 'at': at, 'text': text, 'img': img, 'bg': bg};
}

class Reply {
  Reply({required this.id, required this.to, required this.at, required this.text});

  final String id;

  /// The key of the post it answers.
  final String to;
  final num at;
  final String text;

  Map<String, Object?> toJson() => {'id': id, 'to': to, 'at': at, 'text': text};
}

class Follow {
  Follow(this.u, this.at);

  final String u;
  final num at;

  Map<String, Object?> toJson() => {'u': u, 'at': at};
}

/// One person's public doc, `feed/<id>`: only they write it.
class FeedDoc {
  FeedDoc({
    required this.nick,
    required this.last,
    required this.bio,
    required this.av,
    required this.since,
    required this.posts,
    required this.stories,
    required this.follow,
    required this.replies,
    required this.hearts,
  });

  FeedDoc.empty()
      : this(nick: '', last: 0, bio: '', av: '', since: 0, posts: [], stories: [], follow: [], replies: [], hearts: []);

  String nick;

  /// When they last wrote (ms).
  num last;
  String bio;

  /// Their picture's asset id, or ''.
  String av;

  /// Their smoke-free date (ms) when they show it, else 0.
  num since;
  List<Post> posts;
  List<Story> stories;
  List<Follow> follow;
  List<Reply> replies;

  /// The keys of the posts and stories they cheered.
  List<String> hearts;

  FeedDoc copy() => FeedDoc(
        nick: nick,
        last: last,
        bio: bio,
        av: av,
        since: since,
        posts: List.of(posts),
        stories: List.of(stories),
        follow: List.of(follow),
        replies: List.of(replies),
        hearts: List.of(hearts),
      );

  Map<String, Object?> toJson() => {
        'nick': nick,
        'last': last,
        'bio': bio,
        'av': av,
        'since': since,
        'posts': [for (final p in posts) p.toJson()],
        'stories': [for (final s in stories) s.toJson()],
        'follow': [for (final f in follow) f.toJson()],
        'replies': [for (final r in replies) r.toJson()],
        'hearts': List.of(hearts),
      };
}

/// Someone's doc as it may be shown.
FeedDoc cleanFeed(Object? raw) {
  final d = _map(raw);
  final since = d['since'];
  final seen = <String>{};
  return FeedDoc(
    nick: cleanStr(d['nick'], Lim.nick),
    last: isNum(d['last']) ? d['last']! as num : 0,
    bio: cleanStr(d['bio'], Lim.bio),
    av: assetOk(d['av']) ? d['av']! as String : '',
    since: since is num && since.isFinite && since > 0 && since < 4e12 ? since : 0,
    posts: [
      for (final x in _list(d['posts'], Lim.posts))
        if (x is Map &&
            pidOk(x['id']) &&
            isNum(x['at']) &&
            (cleanStr(x['text'], Lim.post).isNotEmpty || assetOk(x['img'])))
          Post(
            id: x['id'] as String,
            at: x['at'] as num,
            text: cleanStr(x['text'], Lim.post),
            img: assetOk(x['img']) ? x['img'] as String : null,
            mood: moods.contains(x['mood']) ? x['mood'] as String : null,
            day: _day(x['day']),
          ),
    ],
    stories: [
      for (final x in _list(d['stories'], Lim.stories))
        if (x is Map &&
            pidOk(x['id']) &&
            isNum(x['at']) &&
            (cleanStr(x['text'], Lim.story).isNotEmpty || assetOk(x['img'])))
          Story(
            id: x['id'] as String,
            at: x['at'] as num,
            text: cleanStr(x['text'], Lim.story),
            img: assetOk(x['img']) ? x['img'] as String : null,
            bg: _bg(x['bg']),
          ),
    ],
    follow: [
      for (final x in _list(d['follow'], Lim.follow))
        if (x is Map && idOk(x['u']) && isNum(x['at']) && seen.add(x['u'] as String))
          Follow(x['u'] as String, x['at'] as num),
    ],
    replies: [
      for (final x in _list(d['replies'], Lim.replies))
        if (x is Map &&
            pidOk(x['id']) &&
            keyOk(x['to']) &&
            isNum(x['at']) &&
            cleanStr(x['text'], Lim.reply).isNotEmpty)
          Reply(id: x['id'] as String, to: x['to'] as String, at: x['at'] as num, text: cleanStr(x['text'], Lim.reply)),
    ],
    hearts: {for (final h in _list(d['hearts'], Lim.hearts)) if (keyOk(h)) h as String}.toList(),
  );
}

/// The doc to write after a change: newest first and capped, so one person's doc never grows without end;
/// stories two days older than [FeedDoc.last] go.
FeedDoc trimFeed(FeedDoc d) {
  final last = d.last.isNaN ? 0 : d.last;
  return FeedDoc(
    nick: cleanStr(d.nick, Lim.nick),
    last: last,
    bio: cleanStr(d.bio, Lim.bio),
    av: assetOk(d.av) ? d.av : '',
    since: isNum(d.since) ? d.since : 0,
    posts: _byTime(d.posts, (p) => p.at, newest: true).take(Lim.posts).toList(),
    stories: _byTime(d.stories.where((x) => last - x.at < storyMs * 2), (s) => s.at, newest: true)
        .take(Lim.stories)
        .toList(),
    follow: _last(d.follow, Lim.follow),
    replies: _byTime(d.replies, (r) => r.at, newest: true).take(Lim.replies).toList(),
    hearts: _last(d.hearts, Lim.hearts),
  );
}

class Doctor {
  const Doctor({required this.name, required this.spec});

  final String name, spec;

  Map<String, Object?> toJson() => {'name': name, 'spec': spec};
}

/// mod/state: hidden posts, banned people, verified doctors. Only the app's owner writes it.
class ModState {
  ModState({required this.hidden, required this.banned, required this.doctors});

  List<String> hidden, banned;
  Map<String, Doctor> doctors;

  ModState copy() => ModState(hidden: List.of(hidden), banned: List.of(banned), doctors: Map.of(doctors));

  Map<String, Object?> toJson() => {
        'hidden': List.of(hidden),
        'banned': List.of(banned),
        'doctors': {for (final e in doctors.entries) e.key: e.value.toJson()},
      };
}

ModState cleanMod(Object? raw) {
  final m = _map(raw);
  final doctors = <String, Doctor>{};
  final ds = m['doctors'];
  final Iterable<MapEntry<Object?, Object?>> entries =
      ds is Map ? ds.entries : (ds is List ? ds.asMap().entries : const []);
  for (final e in entries) {
    final id = e.key is int ? '${e.key}' : e.key, v = e.value;
    if (idOk(id) && v is Map && cleanStr(v['name'], 80).isNotEmpty) {
      doctors[id as String] = Doctor(name: cleanStr(v['name'], 80), spec: cleanStr(v['spec'], 60));
    }
  }
  final hidden = m['hidden'], banned = m['banned'];
  return ModState(
    hidden: hidden is List ? hidden.where(keyOk).take(2000).cast<String>().toList() : [],
    banned: banned is List ? banned.where(idOk).take(2000).cast<String>().toList() : [],
    doctors: doctors,
  );
}

/// `apply/<id>`: a doctor's request to be verified.
class Apply {
  const Apply({required this.name, required this.spec, required this.country, required this.reg, required this.at});

  final String name, spec, country, reg;
  final num at;

  Map<String, Object?> toJson() => {'name': name, 'spec': spec, 'country': country, 'reg': reg, 'at': at};
}

/// A request with a name and a registration number, else null.
Apply? cleanApply(Object? raw) {
  final d = _map(raw);
  final a = Apply(
    name: cleanStr(d['name'], 80),
    spec: cleanStr(d['spec'], 60),
    country: cleanStr(d['country'], 60),
    reg: cleanStr(d['reg'], 40),
    at: isNum(d['at']) ? d['at']! as num : 0,
  );
  return a.name.isNotEmpty && a.reg.isNotEmpty ? a : null;
}

/// `reports/<id>`: the keys one person reported, the last 50.
List<String> cleanReport(Object? raw) {
  final keys = raw is Map ? raw['keys'] : null;
  return keys is List ? _last({for (final k in keys) if (keyOk(k)) k as String}.toList(), 50) : [];
}

/// Someone this phone blocked: their name then, kept for the list in Settings, and when.
class BlockedPerson {
  const BlockedPerson(this.uid, this.name, this.at);

  final String uid, name;
  final num at;

  Map<String, Object?> toJson() => {'n': name, 'at': at};
}

/// The phone's `nafas.blocked` (`{<id>: {n, at}}`): good ids only, the newest 1000; a broken name or time reads
/// as nothing.
Map<String, BlockedPerson> cleanBlocked(Object? raw) {
  if (raw is! Map) return {};
  final l = [
    for (final MapEntry(:key, :value) in raw.entries)
      if (idOk(key) && value is Map)
        BlockedPerson(key as String, cleanStr(value['n'], 60), isNum(value['at']) ? value['at'] as num : 0),
  ]..sort((a, b) => a.at.compareTo(b.at));
  return {for (final b in _last(l, 1000)) b.uid: b};
}

class DmMsg {
  DmMsg({required this.id, required this.to, required this.at, required this.iv, required this.ct});

  final String id, to;
  final num at;

  /// The AES-GCM iv and ciphertext, base64.
  final String iv, ct;

  Map<String, Object?> toJson() => {'id': id, 'to': to, 'at': at, 'iv': iv, 'ct': ct};
}

/// `dm/<id>`: that person's public key (JWK kty, crv, x, y) and the messages they sent, encrypted.
class DmDoc {
  DmDoc({this.pub, required this.out});

  Map<String, String>? pub;
  List<DmMsg> out;

  DmDoc copy() => DmDoc(pub: pub, out: List.of(out));

  Map<String, Object?> toJson() => {'pub': pub, 'out': [for (final m in out) m.toJson()]};
}

DmDoc cleanDm(Object? raw) {
  final d = _map(raw);
  final k = d['pub'];
  final pub = k is Map && k['kty'] == 'EC' && k['crv'] == 'P-256' && b64Ok(k['x'], 64) && b64Ok(k['y'], 64)
      ? {'kty': 'EC', 'crv': 'P-256', 'x': k['x'] as String, 'y': k['y'] as String}
      : null;
  final out = d['out'];
  return DmDoc(pub: pub, out: [
    for (final x in out is List ? _last(out, Lim.out) : const [])
      if (x is Map &&
          pidOk(x['id']) &&
          idOk(x['to']) &&
          isNum(x['at']) &&
          b64Ok(x['iv'], 24) &&
          b64Ok(x['ct'], 1400))
        DmMsg(id: x['id'] as String, to: x['to'] as String, at: x['at'] as num, iv: x['iv'] as String,
            ct: x['ct'] as String),
  ]);
}

/// The messages doc to write: oldest first, the last [Lim.out].
DmDoc trimDm(DmDoc d) => DmDoc(pub: d.pub, out: _last(_byTime(d.out, (m) => m.at, newest: false), Lim.out));

/// A post or a reply in the feed, with who wrote it.
class FeedItem {
  FeedItem.post(Post p, {required this.key, required this.uid, required this.nick, required this.doctor})
      : id = p.id,
        at = p.at,
        text = p.text,
        img = p.img,
        mood = p.mood,
        day = p.day,
        to = null;

  FeedItem.reply(Reply r, {required this.key, required this.uid, required this.nick, required this.doctor})
      : id = r.id,
        at = r.at,
        text = r.text,
        to = r.to,
        img = null,
        mood = null,
        day = null;

  /// `<uid>:<id>`.
  final String key, uid, nick, id, text;
  final Doctor? doctor;
  final num at;
  final String? img, mood;
  final int? day;

  /// The post a reply answers; null for a post.
  final String? to;

  /// A post's replies, oldest first.
  List<FeedItem> replies = [];

  /// How many cheered a post.
  int hearts = 0;

  bool get isReply => to != null;

  Map<String, Object?> toJson() => isReply
      ? {'id': id, 'to': to, 'at': at, 'text': text, 'key': key, 'uid': uid, 'nick': nick, 'doctor': doctor?.toJson()}
      : {
          'id': id,
          'at': at,
          'text': text,
          'img': img,
          'mood': mood,
          'day': day,
          'key': key,
          'uid': uid,
          'nick': nick,
          'doctor': doctor?.toJson(),
          'replies': [for (final r in replies) r.toJson()],
          'hearts': hearts,
        };
}

/// Every person's doc → one list of posts, newest first, each with its replies and how many cheered it.
List<FeedItem> buildFeed(Map<String, Object?> docs, Object? mod) {
  final m = cleanMod(mod), hidden = m.hidden.toSet(), banned = m.banned.toSet();
  final posts = <FeedItem>[], replies = <String, List<FeedItem>>{}, hearts = <String, int>{};
  for (final MapEntry(key: uid, value: raw) in docs.entries) {
    if (!idOk(uid) || banned.contains(uid)) continue;
    final d = cleanFeed(raw), doctor = m.doctors[uid];
    for (final p in d.posts) {
      final key = '$uid:${p.id}';
      if (!hidden.contains(key)) posts.add(FeedItem.post(p, key: key, uid: uid, nick: d.nick, doctor: doctor));
    }
    for (final r in d.replies) {
      final key = '$uid:${r.id}';
      if (!hidden.contains(key)) {
        (replies[r.to] ??= []).add(FeedItem.reply(r, key: key, uid: uid, nick: d.nick, doctor: doctor));
      }
    }
    for (final h in d.hearts) {
      hearts[h] = (hearts[h] ?? 0) + 1;
    }
  }
  final out = _byTime(posts, (p) => p.at, newest: true);
  for (final p in out) {
    p.replies = _byTime(replies[p.key] ?? const <FeedItem>[], (r) => r.at, newest: false);
    p.hearts = hearts[p.key] ?? 0;
  }
  return out;
}

/// A story still up, with its key.
class PersonStory {
  PersonStory(this.story, this.key);

  final Story story;
  final String key;

  String get id => story.id;
  num get at => story.at;
  String get text => story.text;
  String? get img => story.img;
  int get bg => story.bg;

  Map<String, Object?> toJson() => {...story.toJson(), 'key': key};
}

/// Someone's public profile.
class Person {
  Person({
    required this.uid,
    required this.nick,
    required this.name,
    required this.bio,
    required this.av,
    required this.since,
    required this.doctor,
    required this.last,
    required this.follow,
    required this.posts,
    required this.stories,
  });

  final String uid, nick, bio, av;

  /// A doctor's verified name, else their nickname.
  final String name;
  final num since, last;
  final Doctor? doctor;

  /// Who they follow (banned people left out).
  final List<Follow> follow;

  /// How many posts they have.
  final int posts;

  /// Their stories still up, oldest first.
  final List<PersonStory> stories;

  /// Who follows them (filled in when everyone is known).
  List<Follow> followers = [];

  Map<String, Object?> toJson() => {
        'uid': uid,
        'nick': nick,
        'name': name,
        'bio': bio,
        'av': av,
        'since': since,
        'doctor': doctor?.toJson(),
        'last': last,
        'follow': [for (final f in follow) f.toJson()],
        'posts': posts,
        'stories': [for (final s in stories) s.toJson()],
      };
}

/// Everyone's public profile: name, bio, picture, smoke-free date, who they follow, stories still up.
Map<String, Person> buildPeople(Map<String, Object?> docs, Object? mod, int now) {
  final m = cleanMod(mod), banned = m.banned.toSet(), hidden = m.hidden.toSet();
  return {
    for (final MapEntry(key: uid, value: raw) in docs.entries)
      if (idOk(uid) && !banned.contains(uid))
        uid: () {
          final d = cleanFeed(raw), doctor = m.doctors[uid];
          return Person(
            uid: uid,
            nick: d.nick,
            name: doctor?.name ?? d.nick,
            bio: d.bio,
            av: d.av,
            since: d.since,
            doctor: doctor,
            last: d.last,
            follow: [for (final f in d.follow) if (!banned.contains(f.u)) f],
            posts: d.posts.length,
            stories: [
              for (final s in _byTime(
                  d.stories.where((x) => now - x.at < storyMs && !hidden.contains('$uid:${x.id}')), (s) => s.at,
                  newest: false))
                PersonStory(s, '$uid:${s.id}'),
            ],
          );
        }(),
  };
}

var _seq = 0;
final _random = math.Random();

/// A new item id (core.js uid): the time and a counter in base 36, and 6 random base-36 characters.
String newItemId(int now) {
  final r = StringBuffer();
  for (var i = 0; i < 6; i++) {
    r.write(_random.nextInt(36).toRadixString(36));
  }
  return '${now.toRadixString(36)}${(_seq++).toRadixString(36)}$r';
}

/// data.js hashN: picks a person's colour and a post's background.
int hashN(String s) {
  var h = 0;
  for (final c in s.runes) {
    h = (h * 31 + c) & 0xFFFFFFFF;
  }
  return h;
}
