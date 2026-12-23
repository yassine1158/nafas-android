// The people of the web app's tools/mock.js, for the community's tests: Sami (u2), Dr Leila (u3) and you,
// Yassine (me1), with their times counted from a given moment; and the messages of the web shots.
import 'dart:convert';
import 'dart:typed_data';

import 'package:nafas/community/crypto.dart';

import 'fake_firebase.dart';

const _minute = 60000, _hour = 3600000, _day = 86400000;

/// Sami (u2): two posts, a reply to Yassine, a story, follows Yassine.
Map<String, Object?> mockSami(int t0) => {
      'nick': 'Sami',
      'last': t0 - _hour,
      'bio': 'Day by day. Running again!',
      'since': t0 - 40 * _day,
      'posts': [
        {
          'id': 'p1',
          'at': t0 - 2 * _hour,
          'text': 'Day 12 without smoking. The mornings are the hardest, but coffee tastes better now.',
          'mood': 'proud',
          'day': 12,
        },
        {'id': 'p2', 'at': t0 - 30 * _hour, 'text': 'Any tips for the evening cravings?', 'mood': 'question'},
      ],
      'replies': [
        {'id': 'r1', 'to': 'me1:m1', 'at': t0 - _hour, 'text': 'Bravo, keep going!'},
      ],
      'hearts': ['me1:m1', 'u3:d1'],
      'stories': [
        {'id': 's1', 'at': t0 - 3 * _hour, 'text': 'First run in 5 years 🏃', 'bg': 2},
      ],
      'follow': [
        {'u': 'me1', 'at': t0 - 5 * _hour},
      ],
    };

/// Dr Leila (u3), a doctor: a tip and three replies to Sami.
Map<String, Object?> mockLeila(int t0) => {
      'nick': 'drleila',
      'last': t0 - 3 * _hour,
      'bio': 'Pulmonologist',
      'posts': [
        {
          'id': 'd1',
          'at': t0 - 5 * _hour,
          'text': 'Nicotine cravings peak in the first 3 days and fade after 2 to 4 weeks. Drink water and move.',
          'mood': 'tip',
        },
      ],
      'replies': [
        {'id': 'r2', 'to': 'u2:p2', 'at': t0 - 20 * _hour, 'text': 'Try a short walk after dinner.'},
        {'id': 'r3', 'to': 'u2:p2', 'at': t0 - 19 * _hour, 'text': 'And brush your teeth early.'},
        {'id': 'r4', 'to': 'u2:p2', 'at': t0 - 18 * _hour, 'text': 'Chewing gum helps too.'},
      ],
      'hearts': ['u2:p1'],
      'stories': <Object?>[],
      'follow': <Object?>[],
    };

/// You, Yassine (me1): one post, follow Sami.
Map<String, Object?> mockYassine(int t0) => {
      'nick': 'Yassine',
      'last': t0 - 4 * _hour,
      'bio': '',
      'posts': [
        {'id': 'm1', 'at': t0 - 4 * _hour, 'text': 'Starting today. Wish me luck!'},
      ],
      'replies': <Object?>[],
      'hearts': ['u2:p1'],
      'stories': <Object?>[],
      'follow': [
        {'u': 'u2', 'at': t0 - 6 * _hour},
      ],
    };

/// The moderation: Dr Leila is a doctor.
Map<String, Object?> mockMod({List<String> hidden = const [], List<String> banned = const []}) => {
      'hidden': hidden,
      'banned': banned,
      'doctors': {
        'u3': {'name': 'Dr Leila', 'spec': 'Pulmonology'},
      },
    };

/// tools/mock.js's seed, at [t0].
MemoryDb seedMock(int t0, [MemoryDb? into]) => (into ?? MemoryDb())
  ..put('feed/u2', mockSami(t0))
  ..put('feed/u3', mockLeila(t0))
  ..put('feed/me1', mockYassine(t0))
  ..put('mod/state', mockMod());

/// What the doctors' and moderators' pages of the web shots have (webshots/shots26.py): a doctor's request,
/// two reports (my post twice, one of Sami's once), and me as the app's owner unless [owner] is false.
MemoryDb seedModeration(MemoryDb db, int t0, {bool owner = true}) {
  db
    ..put('apply/u5', {
      'name': 'Dr Karim Mansour',
      'spec': 'Cardiology',
      'country': 'Tunisia',
      'reg': 'CNOM 4521',
      'at': t0 - 2 * _hour,
    })
    ..put('reports/u2', {
      'keys': ['me1:m1'],
      'at': t0 - _hour,
    })
    ..put('reports/u3', {
      'keys': ['me1:m1', 'u2:p2'],
      'at': t0 - 2 * _hour,
    });
  if (owner) db.put('owners/me1', {'note': 'owner'});
  return db;
}

/// The messages of the web shots (webshots/shots25.py): id, from, to, time from the moment, words (null: sealed
/// for no one, so it does not open).
const chatMessages = <(String, String, String, int, String?)>[
  ('s1', 'u2', 'me1', -26 * _hour, 'Hey Yassine! How are the first days going?'),
  ('y1', 'me1', 'u2', -26 * _hour + 4 * _minute, "Hard, but I'm holding on. Coffee is the worst."),
  ('s2', 'u2', 'me1', -26 * _hour + 9 * _minute, 'نفس الشي ليا في الأول. جرب التاي جمعة.'),
  ('y2', 'me1', 'u2', -2 * _hour, 'Day 3 now, and not one cigarette!'),
  ('s3', 'u2', 'me1', -50 * _minute, 'Bravo! Keep going.'),
  ('s4', 'u2', 'me1', -45 * _minute, 'A walk tomorrow after work?'),
  ('l1', 'u3', 'me1', -30 * _hour, 'Welcome to Nafas. Write to me if you have a question.'),
  ('lb', 'u3', 'me1', -29 * _hour, null),
  ('y3', 'me1', 'u3', -20 * _hour, 'Thank you, doctor!'),
];

/// When the shots last opened each chat (nafas.dmRead): Sami's last two messages are unread.
String chatReadAt(int t0) => jsonEncode({'u2': t0 - 90 * _minute, 'u3': t0 - 19 * _hour});

/// Public keys as dm/`<uid>` holds them.
Map<String, Object?> pubOf(P256Keys k) => {'kty': 'EC', 'crv': 'P-256', 'x': k.pub['x'], 'y': k.pub['y']};

/// A message from [from] to [to], sealed under [key] as messages.js seals it ([words] null: bytes that open
/// under no key).
Map<String, Object?> sealedMsg(Uint8List key, String id, String from, String to, int at, String? words) {
  final iv = randomBytes(12);
  final ct = words == null ? randomBytes(40) : aesGcmSeal(key, iv, utf8.encode(words), utf8.encode('$from>$to'));
  return {'id': id, 'to': to, 'at': at, 'iv': b64(iv), 'ct': b64(ct)};
}

/// Puts [msgs] (the shots' by default) in [db] at [t0], sealed under keys made now for Sami and Dr Leila and
/// mine as the community published it in dm/me1. Without [leilaKey] Dr Leila has no key: hers never open.
/// Returns Sami's and Dr Leila's keys.
Map<String, P256Keys> seedChats(MemoryDb db, int t0,
    {List<(String, String, String, int, String?)> msgs = chatMessages, bool leilaKey = true}) {
  final mine = (db.raw('dm/me1')?['pub'] as Map?)?.cast<String, Object?>();
  if (mine == null) throw StateError('my messages key is not in dm/me1 yet');
  final keys = {'u2': p256Generate(), 'u3': p256Generate()};
  final out = <String, List<Object?>>{'me1': [], 'u2': [], 'u3': []};
  for (final (id, from, to, off, words) in msgs) {
    final k = p256Shared(keys[from == 'me1' ? to : from]!.priv, mine)!;
    out[from]!.add(sealedMsg(k, id, from, to, t0 + off, words));
  }
  db
    ..put('dm/u2', {'pub': pubOf(keys['u2']!), 'out': out['u2']})
    ..put('dm/u3', {if (leilaKey) 'pub': pubOf(keys['u3']!), 'out': out['u3']})
    ..put('dm/me1', {'pub': mine, 'out': out['me1']});
  return keys;
}
