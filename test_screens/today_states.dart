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

/// The web screenshots' states (shots9.py): 'started' 3 d 5 h 12 min 30 s ago, with 4 cravings, a slip of
/// 2 and promises yesterday and the day before; 'pledged' also promised today; 'soon' starts in 2 d 3 h 10 min;
/// 'long' started 16 years ago. Everything is already celebrated unless [seen] says otherwise; [events]
/// false leaves out the cravings, slip and promises; [quitAt] moves the quit time.

String state(String kind,
    {String lang = 'en', List<String>? reasons, Object? goal = bikeGoal, List<String>? seen, bool events = true,
    int? quitAt}) {
  final q = quitAt ??
      switch (kind) {
        'soon' => now + 2 * day + 3 * hour + 10 * minute,
        'long' => now - 16 * 365 * day,
        _ => quit,
      };
  final list = kind == 'soon' || !events
      ? <Map<String, Object?>>[]
      : [
          for (var i = 0; i < 4; i++)
            {'id': 'c$i', 'type': 'craving', 'at': q + (i + 1) * 7 * hour, 'trigger': 'coffee'},
          {'id': 's1', 'type': 'slip', 'at': q + day + 2 * hour, 'count': 2, 'trigger': 'stress'},
          for (final i in [1, 2]) {'id': 'p$i', 'type': 'pledge', 'at': now - i * day - 2 * hour},
          if (kind == 'pledged') {'id': 'p0', 'type': 'pledge', 'at': now - 3 * hour},
        ];
  return jsonEncode({
    'profile': {
      'quitAt': q, 'perDay': 20, 'perPack': 20, 'packPrice': 10, 'currency': 'EUR', 'lang': lang,
      'reasons': reasons ?? ['@health', '@money', 'For my kids'], 'updatedAt': now, 'seen': seen ?? allIds,
      'goal': kind == 'soon' ? null : goal,
    },
    'events': list,
  });
}
