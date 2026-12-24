/// What Nafas reminds a person of, and when: the daily promise, each health step and the money goal, for
/// the next week. Pure: the phone only shows what this plans.
library;

import 'core.dart';
import 'model.dart';

/// How far ahead reminders are planned. Each open of the app plans again, so a week without it is quiet.
const reminderWindow = 7 * kDay;

/// Health steps and the goal wait out the night, from 22:00 to 08:00 (minutes after local midnight).
const quietFrom = 22 * 60, quietUntil = 8 * 60;

/// How late a phone may show a notification (minutes): Android 12 and later show it within the hour after its
/// time, as Nafas asks for no exact alarms (lib/data/android_phone.dart).
const showLate = 60;

/// What the person chose: reminders on or off, the time of the daily promise, and whether Nafas asked.
class ReminderPrefs {
  const ReminderPrefs({this.on = false, this.at = 540, this.asked = false});

  /// Each field as saved, or its default when it cannot be read.
  factory ReminderPrefs.fromJson(Object? j) {
    const d = ReminderPrefs();
    if (j is! Map) return d;
    final on = j['on'], at = j['at'], asked = j['asked'];
    return ReminderPrefs(
      on: on is bool ? on : d.on,
      at: at is int && at >= 0 && at < 24 * 60 ? at : d.at,
      asked: asked is bool ? asked : d.asked,
    );
  }

  final bool on;

  /// The daily promise's time, in minutes after local midnight.
  final int at;

  /// Nafas asked once (after a promise) or the person used the switch: it does not ask again.
  final bool asked;

  Map<String, Object?> toJson() => {'on': on, 'at': at, 'asked': asked};

  ReminderPrefs copyWith({bool? on, int? at, bool? asked}) =>
      ReminderPrefs(on: on ?? this.on, at: at ?? this.at, asked: asked ?? this.asked);

  @override
  bool operator ==(Object other) => other is ReminderPrefs && other.on == on && other.at == at && other.asked == asked;

  @override
  int get hashCode => Object.hash(on, at, asked);

  @override
  String toString() => 'ReminderPrefs(on: $on, at: $at, asked: $asked)';
}

enum ReminderKind { pledge, step, goal }

/// One notification to come.
class Reminder {
  const Reminder({required this.id, required this.at, required this.kind, required this.key, this.days});

  /// The daily promise: 1 + the day in the window (1 to 8); a health step: 100 + its place in
  /// [milestoneDefs]; the goal: 200.
  final int id;

  /// When, in ms.
  final int at;

  final ReminderKind kind;

  /// The daily promise's words: 'days' (with the count), 'slip', or '0' to '2' in turn; a step's id; 'goal'.
  final String key;

  /// The whole days smoke-free at [at], for 'days' only.
  final int? days;

  @override
  bool operator ==(Object other) =>
      other is Reminder &&
      other.id == id &&
      other.at == at &&
      other.kind == kind &&
      other.key == key &&
      other.days == days;

  @override
  int get hashCode => Object.hash(id, at, kind, key, days);

  @override
  String toString() => 'Reminder($id, ${DateTime.fromMillisecondsSinceEpoch(at)}, ${kind.name}, $key, $days)';
}

/// The notifications of the next [reminderWindow] from [now], in time order: none when reminders are off or
/// there is no profile.
///
/// The daily promise comes at the chosen local time from the quit day on, not today once it is made. Only
/// the next one counts the days (later ones cannot know that nothing happened in between); after a slip or
/// a restart in the 48 hours before, the words are kind ones. Health steps and the goal's expected day come
/// out of the night and the hour before it (to 08:00), one a day at most (the next free day at 08:00).
List<Reminder> planReminders(Profile? p, List<Event> events, int now, ReminderPrefs prefs) {
  if (p == null || !prefs.on) return const [];
  final end = now + reminderWindow;
  final out = <Reminder>[];

  final today = DateTime.fromMillisecondsSinceEpoch(now);
  final pledged = pledgeStreak(events, now).today;
  var first = true;
  for (var i = 0; i <= 7; i++) {
    final t = DateTime(today.year, today.month, today.day + i, prefs.at ~/ 60, prefs.at % 60).millisecondsSinceEpoch;
    if (t <= now || t > end || t < p.quitAt || (i == 0 && pledged)) continue;
    final slip = events.any((e) => (e.type == 'slip' || e.type == 'restart') && e.at > t - 2 * kDay && e.at <= t);
    final days = (t - p.quitAt) ~/ kDay;
    final turn = '${(DateTime.utc(today.year, today.month, today.day + i).millisecondsSinceEpoch ~/ kDay) % 3}';
    final key = slip ? 'slip' : (first && days >= 1 ? 'days' : turn);
    out.add(Reminder(id: 1 + i, at: t, kind: ReminderKind.pledge, key: key, days: key == 'days' ? days : null));
    first = false;
  }

  final news = <(int, int, ReminderKind, String)>[];
  for (var i = 0; i < milestoneDefs.length; i++) {
    final due = p.quitAt + milestoneDefs[i].min * kMin;
    if (due > now && due <= end) news.add((100 + i, due, ReminderKind.step, milestoneDefs[i].id));
  }
  if (p.goal case final goal?) {
    final g = goalStatus(goal, computeStats(p, events, now), p, now);
    final eta = g.etaAt;
    if (!g.reached && eta != null && eta > now && eta <= end) news.add((200, eta.ceil(), ReminderKind.goal, 'goal'));
  }
  news.sort((a, b) => a.$2.compareTo(b.$2));
  final taken = <String>{};
  for (final (id, due, kind, key) in news) {
    var t = _outOfNight(due);
    while (taken.contains(dayKey(t))) {
      t = _eightNextDay(t);
    }
    if (t > end) continue;
    taken.add(dayKey(t));
    out.add(Reminder(id: id, at: t, kind: kind, key: key));
  }

  out.sort((a, b) => a.at.compareTo(b.at));
  return out;
}

/// [t], or 08:00 when it could show in the night: the same morning before 08:00, the next one from 21:00 (an
/// hour before the night, as the phone may show it [showLate]).
int _outOfNight(int t) {
  final d = DateTime.fromMillisecondsSinceEpoch(t);
  final min = d.hour * 60 + d.minute;
  if (min >= quietFrom - showLate) return _eightNextDay(t);
  if (min < quietUntil) return DateTime(d.year, d.month, d.day, quietUntil ~/ 60).millisecondsSinceEpoch;
  return t;
}

int _eightNextDay(int t) {
  final d = DateTime.fromMillisecondsSinceEpoch(t);
  return DateTime(d.year, d.month, d.day + 1, quietUntil ~/ 60).millisecondsSinceEpoch;
}
