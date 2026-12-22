// The people of the web app's tools/mock.js, for the community's tests: Sami (u2), Dr Leila (u3) and you,
// Yassine (me1), with their times counted from a given moment.
import 'fake_firebase.dart';

const _hour = 3600000, _day = 86400000;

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
