// What Nafas reminds a person of, and when. Run with TZ=Europe/Paris (tools/test.sh): the days cross the
// change to summer time on 28 March 2027, so a reminder at 09:00 must stay at 09:00 local.
import 'package:flutter_test/flutter_test.dart';
import 'package:nafas/core/core.dart';
import 'package:nafas/core/model.dart';
import 'package:nafas/core/reminders.dart';

int at(int y, int m, int d, [int h = 0, int min = 0]) => DateTime(y, m, d, h, min).millisecondsSinceEpoch;

Profile prof({required int q, Map<String, Object?>? goal}) =>
    cleanProfile({'quitAt': q, 'perDay': 20, 'perPack': 20, 'packPrice': 10, 'currency': 'EUR', 'goal': ?goal}, now: q);

Event ev(String type, int t) => Event(id: '$type$t', type: type, at: t);

const on = ReminderPrefs(on: true);

List<Reminder> pledges(List<Reminder> r) => [
  for (final x in r)
    if (x.kind == ReminderKind.pledge) x,
];
List<Reminder> steps(List<Reminder> r) => [
  for (final x in r)
    if (x.kind == ReminderKind.step) x,
];
List<Reminder> goals(List<Reminder> r) => [
  for (final x in r)
    if (x.kind == ReminderKind.goal) x,
];

String local(int t) {
  final d = DateTime.fromMillisecondsSinceEpoch(t);
  return '${d.month}/${d.day} ${d.hour}:${d.minute.toString().padLeft(2, '0')}';
}

void main() {
  final q = at(2027, 3, 20, 10);
  final now = at(2027, 3, 25, 12);

  test('off, or no profile, plans nothing', () {
    expect(planReminders(prof(q: q), [], now, const ReminderPrefs()), isEmpty);
    expect(planReminders(null, [], now, on), isEmpty);
  });

  test("a promise each day at 09:00 from tomorrow once today's time has passed, through the March change", () {
    final r = pledges(planReminders(prof(q: q), [], now, on));
    expect(r.map((x) => x.at), [
      for (final d in [26, 27, 28, 29, 30, 31]) at(2027, 3, d, 9),
      at(2027, 4, 1, 9),
    ]);
    expect(r.map((x) => x.id), [2, 3, 4, 5, 6, 7, 8]);
  });

  test('today is planned before its time, unless the promise is made', () {
    final early = at(2027, 3, 25, 7);
    final r = pledges(planReminders(prof(q: q), [], early, on));
    expect((r.first.id, r.first.at), (1, at(2027, 3, 25, 9)));
    expect(
      r.map((x) => local(x.at)).last,
      '3/31 9:00',
      reason: 'the window ends 168 hours on, at 08:00 on 1 April after the change',
    );
    final made = pledges(planReminders(prof(q: q), [ev('pledge', at(2027, 3, 25, 6, 50))], early, on));
    expect((made.first.id, made.first.at), (2, at(2027, 3, 26, 9)));
  });

  test('no promise before the quit time', () {
    final r = pledges(planReminders(prof(q: at(2027, 3, 27, 10)), [], now, on));
    expect((r.first.id, r.first.at), (4, at(2027, 3, 28, 9)));
  });

  test('the next promise counts the days, the others do not', () {
    final r = pledges(planReminders(prof(q: q), [], now, on));
    expect((r.first.key, r.first.days), ('days', 5));
    final rest = r.skip(1).toList();
    expect(rest.map((x) => x.key), everyElement(isIn(['0', '1', '2'])));
    expect(rest.every((x) => x.days == null), isTrue);
    for (var i = 1; i < rest.length; i++) {
      expect(rest[i].key, isNot(rest[i - 1].key), reason: 'the words change from one day to the next');
    }
  });

  test('after a slip or a restart, kind words', () {
    for (final type in ['slip', 'restart']) {
      final r = pledges(planReminders(prof(q: q), [ev(type, at(2027, 3, 25, 8))], now, on));
      expect(r.first.key, 'slip', reason: '$type 25 hours before');
      expect(r[1].key, isIn(['0', '1', '2']), reason: '$type 49 hours before');
    }
    final old = pledges(planReminders(prof(q: q), [ev('slip', at(2027, 3, 22, 10))], now, on));
    expect(old.first.key, 'days');
  });

  test('health steps in the window, never at night', () {
    final q2 = at(2027, 3, 25, 11);
    final r = steps(planReminders(prof(q: q2), [], at(2027, 3, 25, 11, 5), on));
    expect(
      [for (final x in r) (x.id, x.key, x.at)],
      [
        (100, 'm20', q2 + 20 * kMin),
        (101, 'h12', at(2027, 3, 26, 8)),
        (102, 'h48', q2 + 2880 * kMin),
        (103, 'h72', q2 + 4320 * kMin),
      ],
    );
  });

  test('a step due in the hour before the night waits for the morning: a phone may show it an hour late', () {
    // A last cigarette at 21:30: each step from 48 hours on falls at 21:30, which Android 12 and later may show
    // at 22:30. One at 20:59 keeps its time.
    final late = at(2027, 3, 23, 21, 30), early = at(2027, 3, 23, 20, 59);
    expect(
      [for (final x in steps(planReminders(prof(q: late), [], now, on))) (x.key, local(x.at))],
      [('h48', '3/26 8:00'), ('h72', '3/27 8:00')],
    );
    expect(
      [for (final x in steps(planReminders(prof(q: early), [], now, on))) (x.key, local(x.at))],
      [('h48', '3/25 20:59'), ('h72', '3/26 20:59')],
    );
  });

  test('one health step or goal a day', () {
    final q2 = at(2027, 3, 25, 6);
    final r = steps(planReminders(prof(q: q2), [], at(2027, 3, 25, 6, 5), on));
    expect([for (final x in r) local(x.at)], ['3/25 8:00', '3/26 8:00', '3/27 8:00', '3/28 8:00']);
    expect(r.map((x) => x.key), ['m20', 'h12', 'h48', 'h72']);
  });

  test('the goal on its expected day', () {
    final p = prof(q: q, goal: {'name': 'Bike', 'price': 100});
    final g = goalStatus(p.goal!, computeStats(p, [], now), p, now);
    expect(
      [for (final x in goals(planReminders(p, [], now, on))) (x.id, x.key, x.at)],
      [(200, 'goal', g.etaAt!.ceil())],
    );
    expect(goals(planReminders(prof(q: q, goal: {'name': 'Car', 'price': 1000}), [], now, on)), isEmpty);
    expect(goals(planReminders(prof(q: q, goal: {'name': 'Book', 'price': 30}), [], now, on)), isEmpty);
  });

  test('a new time keeps one promise a day', () {
    final r = pledges(planReminders(prof(q: q), [], now, const ReminderPrefs(on: true, at: 630)));
    expect(r, hasLength(7));
    for (final x in r) {
      final d = DateTime.fromMillisecondsSinceEpoch(x.at);
      expect((d.hour, d.minute), (10, 30), reason: local(x.at));
    }
    expect({for (final x in r) dayKey(x.at)}, hasLength(r.length));
  });

  test('ids are unique and every time is after now', () {
    final cases = [
      (prof(q: q, goal: {'name': 'Bike', 'price': 100}), now),
      (prof(q: at(2027, 3, 25, 6)), at(2027, 3, 25, 6, 5)),
      (prof(q: at(2027, 3, 25, 11)), at(2027, 3, 25, 11, 5)),
    ];
    for (final (p, t) in cases) {
      final r = planReminders(p, [], t, on);
      expect({for (final x in r) x.id}, hasLength(r.length));
      expect(r.every((x) => x.at > t && x.at <= t + reminderWindow), isTrue);
      expect([for (final x in r) x.at], [for (final x in r) x.at]..sort());
    }
  });

  test('settings read back what they wrote; a bad field is its default', () {
    const x = ReminderPrefs(on: true, at: 615, asked: true);
    expect(ReminderPrefs.fromJson(x.toJson()), x);
    expect(x.toJson(), {'on': true, 'at': 615, 'asked': true});
    expect(ReminderPrefs.fromJson('x'), const ReminderPrefs());
    expect(ReminderPrefs.fromJson(null), const ReminderPrefs());
    expect(ReminderPrefs.fromJson({'on': 'yes', 'at': 5000, 'asked': true}), const ReminderPrefs(asked: true));
    expect(const ReminderPrefs().copyWith(at: 600), const ReminderPrefs(at: 600));
  });
}
