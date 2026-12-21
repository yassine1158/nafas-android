// The states of Today and the money page that the tests and screenshots use, as the web screenshots'
// (shots9.py): the same saved data and clock.
import 'dart:convert';

import 'package:nafas/core/core.dart';

const day = 86400000, hour = 3600000, minute = 60000;
const now = 1797690620000; // 19 Dec 2026, 15:30:20 in Paris
const quit = now - (3 * day + 5 * hour + 12 * minute + 30000); // 16 Dec 2026, 10:17:50

/// Every milestone and badge: what the web screenshots' states have already celebrated (shots9.py ALL).
final allIds = [for (final m in milestoneDefs) m.id, for (final b in badgeDefs) b.id];

/// The goal of every state but 'soon'.
const bikeGoal = {'name': 'New bike', 'price': 300};

/// The quit time of the 'rich' state: 40 days and 5 hours ago, when the counter was restarted.
const richQuit = now - 40 * day - 5 * hour;

/// The 'rich' state's events (shots12.py rich_events): a restart at [richQuit] and a slip of 5 before it;
/// over the last 14 days, cravings beaten (2, 1, 3, 0, 4... from today back) at 8:30, 13:30, 18:30, 21:30
/// and 10:30, most with what set them off, and slips 4, 9 and 12 days ago (two that day); an older slip
/// 25 days ago; two workouts; and a promise on each of the last 5 days.
List<Map<String, Object?>> richEvents() {
  const counts = [2, 1, 3, 0, 4, 2, 1, 5, 0, 2, 3, 1, 0, 2];
  const offsets = [-7, -2, 3, 6, -5];
  const sets = ['coffee', 'stress', 'coffee', 'meal', null, 'alcohol', 'stress', 'coffee', 'bored', 'friends',
      'morning', 'driving'];
  final out = <Map<String, Object?>>[
    {'id': 'r0', 'type': 'restart', 'at': richQuit},
    {'id': 's0', 'type': 'slip', 'at': richQuit - 3 * day, 'count': 5},
  ];
  var n = 0;
  for (var i = 0; i < counts.length; i++) {
    for (var j = 0; j < counts[i]; j++, n++) {
      final set = sets[n % sets.length];
      out.add({'id': 'c$n', 'type': 'craving', 'at': now - i * day + offsets[j] * hour, 'trigger': ?set});
    }
  }
  return out
    ..addAll([
      {'id': 's1', 'type': 'slip', 'at': now - 4 * day + 3 * hour, 'count': 1, 'trigger': 'stress'},
      {'id': 's2', 'type': 'slip', 'at': now - 9 * day + 6 * hour, 'count': 3, 'trigger': 'alcohol'},
      {'id': 's3', 'type': 'slip', 'at': now - 12 * day + 3 * hour, 'count': 1, 'trigger': 'friends'},
      {'id': 's4', 'type': 'slip', 'at': now - 12 * day - 7 * hour, 'count': 2},
      {'id': 's5', 'type': 'slip', 'at': now - 25 * day - 7 * hour, 'count': 1, 'trigger': 'coffee'},
      {'id': 'm1', 'type': 'move', 'at': now - day - 5 * hour, 'kind': 'lungs'},
      {'id': 'm2', 'type': 'move', 'at': now - 6 * day - 7 * hour, 'kind': 'morning'},
      for (var i = 0; i < 5; i++) {'id': 'p$i', 'type': 'pledge', 'at': now - i * day - 6 * hour},
    ]);
}

/// The web screenshots' states (shots9.py, shots12.py): 'started' 3 d 5 h 12 min 30 s ago, with 4 cravings, a
/// slip of 2 and promises yesterday and the day before; 'pledged' also promised today; 'soon' starts in
/// 2 d 3 h 10 min; 'long' started 16 years ago; 'rich' is [richEvents]. Everything is already celebrated
/// unless [seen] says otherwise; [events] false leaves out the events, and [eventList] stands in for them;
/// [quitAt] moves the quit time.
String state(String kind,
    {String lang = 'en', List<String>? reasons, Object? goal = bikeGoal, List<String>? seen, bool events = true,
    int? quitAt, List<Map<String, Object?>>? eventList}) {
  final q = quitAt ??
      switch (kind) {
        'soon' => now + 2 * day + 3 * hour + 10 * minute,
        'long' => now - 16 * 365 * day,
        'rich' => richQuit,
        _ => quit,
      };
  final list = eventList ??
      switch (kind) {
        'soon' => <Map<String, Object?>>[],
        _ when !events => <Map<String, Object?>>[],
        'rich' => richEvents(),
        _ => [
            for (var i = 0; i < 4; i++)
              {'id': 'c$i', 'type': 'craving', 'at': q + (i + 1) * 7 * hour, 'trigger': 'coffee'},
            {'id': 's1', 'type': 'slip', 'at': q + day + 2 * hour, 'count': 2, 'trigger': 'stress'},
            for (final i in [1, 2]) {'id': 'p$i', 'type': 'pledge', 'at': now - i * day - 2 * hour},
            if (kind == 'pledged') {'id': 'p0', 'type': 'pledge', 'at': now - 3 * hour},
          ],
      };
  return jsonEncode({
    'profile': {
      'quitAt': q, 'perDay': 20, 'perPack': 20, 'packPrice': 10, 'currency': 'EUR', 'lang': lang,
      'reasons': reasons ?? ['@health', '@money', 'For my kids'], 'updatedAt': now, 'seen': seen ?? allIds,
      'goal': kind == 'soon' ? null : goal,
    },
    'events': list,
  });
}
