// The Dart logic must give what the web app's core.js gave, for the same inputs.
// The expected values come from tools/gen_core_vectors.cjs (run on the old core.js).
// Run with TZ=Europe/Paris (tools/test.sh): the calendar and day cases depend on local time.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nafas/core/core.dart';
import 'package:nafas/core/model.dart';
import 'package:nafas/core/formats.dart';

final Map<String, dynamic> vectors =
    jsonDecode(File('test/fixtures/core_vectors.json').readAsStringSync()) as Map<String, dynamic>;
List<dynamic> cases(String name) => vectors['cases'][name] as List<dynamic>;

bool close(num a, num b) => (a - b).abs() <= 1e-9 * (b.abs() > 1 ? b.abs() : 1);

void same(Object? dart, Object? js, String where) {
  if (js == 'NaN') {
    expect(dart is double && dart.isNaN, isTrue, reason: '$where: expected NaN, got $dart');
  } else if (js is num) {
    expect(dart, isA<num>(), reason: '$where: expected a number $js, got $dart');
    expect(close(dart as num, js), isTrue, reason: '$where: expected $js, got $dart');
  } else if (js is List) {
    expect(dart, isA<List>(), reason: '$where: expected a list, got $dart');
    final d = dart as List;
    expect(d.length, js.length, reason: '$where: length');
    for (var i = 0; i < js.length; i++) {
      same(d[i], js[i], '$where[$i]');
    }
  } else if (js is Map) {
    expect(dart, isA<Map>(), reason: '$where: expected an object, got $dart');
    final d = dart as Map;
    expect(d.keys.toSet(), js.keys.toSet(), reason: '$where: keys');
    for (final k in js.keys) {
      same(d[k], js[k], '$where.$k');
    }
  } else {
    expect(dart, js, reason: where);
  }
}

Profile prof(Object? j) => Profile.fromJson((j as Map).cast<String, Object?>());
List<Event> evs(Object? j) => [
      for (final e in j as List)
        Event(
          id: e['id'] as String,
          type: e['type'] as String,
          at: (e['at'] as num).toInt(),
          count: (e['count'] as num?)?.toInt(),
          trigger: e['trigger'] as String?,
          kind: e['kind'] as String?,
        )
    ];
Stats stats(Object? j) {
  final s = j as Map;
  return Stats(
    started: s['started'] as bool,
    msToStart: (s['msToStart'] as num).toInt(),
    elapsedMs: (s['elapsedMs'] as num).toInt(),
    d: s['d'] as int,
    h: s['h'] as int,
    m: s['m'] as int,
    s: s['s'] as int,
    cigsAvoided: (s['cigsAvoided'] as num).toDouble(),
    money: (s['money'] as num).toDouble(),
    slips: s['slips'] as int,
    slipCigs: s['slipCigs'] as int,
    resisted: s['resisted'] as int,
    cleanMs: (s['cleanMs'] as num).toInt(),
  );
}

Goal goal(Object? j) => Goal(name: (j as Map)['name'] as String, price: (j['price'] as num).toDouble());
List<String> strs(Object? j) => [for (final x in j as List) x as String];

void check(String name, Object? Function(List<dynamic> a) run) {
  test('$name gives what the web app gave', () {
    final list = cases(name);
    expect(list, isNotEmpty);
    for (var i = 0; i < list.length; i++) {
      final c = list[i] as Map;
      same(run(c['args'] as List), c['out'], '$name #$i');
    }
  });
}

void main() {
  test('runs in the time zone the expected values were made in', () {
    final offsets = [for (final m in [1, 7]) DateTime(2026, m, 15, 12).timeZoneOffset.inMinutes];
    expect(offsets, vectors['offsets'], reason: 'Run the tests with TZ=${vectors['tz']} (tools/test.sh)');
  });

  check('computeStats', (a) => computeStats(prof(a[0]), evs(a[1]), (a[2] as num).toInt()).toJson());
  check('badges', (a) => [for (final b in badges(stats(a[0]))) b.toJson()]);
  check('unlocked', (a) => unlocked(stats(a[0])));
  check('lifeMin', (a) => lifeMin(stats(a[0])));
  check('goalStatus', (a) => goalStatus(goal(a[0]), stats(a[1]), prof(a[2]), (a[3] as num).toInt()).toJson());
  check('calendar', (a) => [
        for (final w in calendar(prof(a[0]), evs(a[1]), (a[2] as num).toInt(), weeks: a[3] as int)) [for (final d in w) d.toJson()]
      ]);
  check('recovery', (a) => recovery((a[0] as num).toInt()).toJson());
  check('milestones', (a) => [for (final m in milestones((a[0] as num).toInt())) m.toJson()]);
  check('nextMilestone', (a) => nextMilestone((a[0] as num).toInt())?.toJson());
  check('dailySeries', (a) => [for (final r in dailySeries(evs(a[0]), (a[1] as num).toInt(), days: a[2] as int)) r.toJson()]);
  check('pledgeStreak', (a) => pledgeStreak(evs(a[0]), (a[1] as num).toInt()).toJson());
  check('triggerStats', (a) => [for (final t in triggerStats(evs(a[0]), (a[1] as num).toInt())) t.toJson()]);
  check('hourStats', (a) => hourStats(evs(a[0]), (a[1] as num).toInt()));
  check('lifeLostDays', (a) => lifeLostDays((a[0] as num).toDouble()));
  check('routineSec', (a) => routineSec(a[0] as String));
  check('dayKey', (a) => dayKey((a[0] as num).toInt()));
  check('detectLang', (a) => detectLang(strs(a[0])));
  check('guessCurrency', (a) => guessCurrency(strs(a[0])));
  check('parseNum', (a) => parseNum(a[0]));
  check('validateProfile', (a) => validateProfile(a[0]));
  check('cleanProfile', (a) => cleanProfile((a[0] as Map).cast<String, Object?>(), now: 0).toJson());
  check('cleanEvent', (a) => cleanEvent(a[0])?.toJson());
  check('parseImport', (a) => parseImport(a[0] as String, now: 0).toJson());

  test('formatMoney writes money as the web app did, in every language', () {
    final formats = Formats.fromJson(
        jsonDecode(File('assets/i18n/formats.json').readAsStringSync()) as Map<String, dynamic>);
    final list = cases('formatMoney');
    expect(list.length, greaterThan(1000));
    for (final c in list) {
      final a = c['args'] as List;
      expect(formats.format((a[0] as num).toDouble(), a[1] as String, a[2] as String), c['out'], reason: jsonEncode(a));
    }
  });

  test('money: JPY has no decimals, TND has 3, Arabic keeps Latin digits, a bad code goes after the number', () {
    final f = Formats.fromJson(
        jsonDecode(File('assets/i18n/formats.json').readAsStringSync()) as Map<String, dynamic>);
    expect(f.format(1234.5, 'JPY', 'en'), '¥1,235');
    expect(f.format(12.5, 'TND', 'fr'), '12,500\u00a0TND');
    expect(f.format(1234.5, 'TND', 'aeb'), '\u200f1.234,500\u00a0د.ت.\u200f');
    expect(f.format(12.5, 'EURO', 'en'), '12.5 EURO');
    expect(f.format(-12.5, 'EURO', 'ar'), '\u200e-12.5 EURO');
    expect(f.format(12.5, 'EUR', 'xx'), '€12.50', reason: 'an unknown language is written as English');
  });

  test('money in right-to-left text keeps a Latin amount in one left-to-right piece (base.js iso)', () {
    final f = Formats.fromJson(
        jsonDecode(File('assets/i18n/formats.json').readAsStringSync()) as Map<String, dynamic>);
    expect(f.money(12.5, 'EUR', 'en'), f.format(12.5, 'EUR', 'en'));
    final usd = f.format(1234.5, 'USD', 'ar');
    expect(usd, contains('\u200f'));
    expect(f.money(1234.5, 'USD', 'ar'), '\u2066${usd.replaceAll(RegExp('[\u200e\u200f]'), '')}\u2069');
    expect(f.money(1234.5, 'TND', 'aeb'), f.format(1234.5, 'TND', 'aeb'), reason: 'it has Arabic letters');
  });

  test('cleanProfile dates a profile that has no date with now', () {
    final p = cleanProfile({'quitAt': 5, 'perDay': 10, 'perPack': 20, 'packPrice': 7, 'currency': 'EUR'}, now: 1234);
    expect(p.updatedAt, 1234);
    expect(p.reasons, isEmpty);
    expect(p.goal, isNull);
  });

  // The web app accepted any finite time and then showed "NaN" dates; a Dart date stops at
  // ±8.64e15 ms and throws beyond it, so such times are refused where data comes in.
  test('a quit date no calendar can show is refused', () {
    const p = {'quitAt': 0, 'perDay': 10, 'perPack': 20, 'packPrice': 7, 'currency': 'EUR'};
    for (final t in [9e15, -9e15, 1e300]) {
      expect(validateProfile({...p, 'quitAt': t}), ['quitAt'], reason: '$t');
    }
    expect(validateProfile({...p, 'quitAt': -2208988800000}), isEmpty, reason: 'quit in 1900');
  });

  test('an event at a time no calendar can show is dropped', () {
    for (final t in [9e15, -9e15, 1e300]) {
      expect(cleanEvent({'id': 'a', 'type': 'craving', 'at': t}), isNull, reason: '$t');
    }
    expect(cleanEvent({'id': 'a', 'type': 'craving', 'at': 8e15})?.at, 8000000000000000);
  });

  test('a backup with a broken date imports the rest and the calendar still works', () {
    final r = parseImport(jsonEncode({
      'profile': {'quitAt': 1767990600000, 'perDay': 20, 'perPack': 20, 'packPrice': 12.5, 'currency': 'EUR'},
      'events': [
        {'id': 'a', 'type': 'slip', 'at': 9e15},
        {'id': 'b', 'type': 'slip', 'at': 1768000000000},
      ],
    }), now: 0);
    expect(r.ok, isTrue);
    expect([for (final e in r.events) e.id], ['b']);
    final now = DateTime(2026, 2, 1).millisecondsSinceEpoch;
    expect(calendar(r.profile!, r.events, now, weeks: 4).expand((w) => w).where((d) => d.state == 'slip'), hasLength(1));
    expect(dailySeries(r.events, now, days: 30).map((d) => d.slips).reduce((a, b) => a + b), 1);
  });

  test('uid makes different ids of safe characters', () {
    final ids = {for (var i = 0; i < 200; i++) uid()};
    expect(ids.length, 200);
    expect(ids.every((s) => RegExp(r'^[0-9a-z]{8,40}$').hasMatch(s)), isTrue);
  });

  test('cutUnits counts as JavaScript does and never cuts a character in two', () {
    expect(cutUnits('abc', 5), 'abc');
    expect(cutUnits('abcdef', 3), 'abc');
    expect(cutUnits('a😀b', 3), 'a😀', reason: 'an emoji is two units');
    expect(cutUnits('ab😀', 3), 'ab', reason: 'not half of it');
  });

  group('Today', () {
    const day = 86400000, hour = 3600000;
    // 19 Dec 2026, 15:30:20 in Paris; the quit time 3 d 5 h 12 min 30 s before (16 Dec, 10:17:50), as on Today.
    const now = 1797690620000, quit = now - (3 * day + 5 * hour + 12 * 60000 + 30000);
    Profile at(int quitAt, {double perDay = 20}) =>
        Profile(quitAt: quitAt, perDay: perDay, perPack: 20, packPrice: 10, currency: 'EUR', updatedAt: now);
    final slip = Event(id: 's', type: 'slip', at: quit + day + 2 * hour, count: 2);
    final craving = Event(id: 'c', type: 'craving', at: quit + 7 * hour);

    test('the words under the days: smoke-free until a slip, then on your way', () {
      expect(daysLabelKey(computeStats(at(quit), [craving], now)), 'home.ringLabel');
      expect(daysLabelKey(computeStats(at(quit), [craving, slip], now)), 'home.ringOnWay');
      expect(daysLabelKey(computeStats(at(slip.at + hour), [craving, slip], now)), 'home.ringLabel',
          reason: 'a slip before the counter was restarted no longer counts');
    });

    test('the last 7 days: before quitting, smoke-free or with a slip, oldest first and today last', () {
      final days = lastDays(at(quit), [craving, slip], now);
      expect([for (final d in days) d.key],
          ['2026-12-13', '2026-12-14', '2026-12-15', '2026-12-16', '2026-12-17', '2026-12-18', '2026-12-19']);
      expect([for (final d in days) d.state], ['before', 'before', 'before', 'clean', 'slip', 'clean', 'clean']);
      expect([for (final d in days) d.today], [false, false, false, false, false, false, true]);
      expect([for (final d in lastDays(at(now + 2 * day), const [], now, days: 3)) d.state],
          ['before', 'before', 'before'], reason: 'before the quit time');
      final spring = DateTime(2026, 3, 31, 0, 30).millisecondsSinceEpoch;
      expect([for (final d in lastDays(at(quit), const [], spring)) d.key],
          ['2026-03-25', '2026-03-26', '2026-03-27', '2026-03-28', '2026-03-29', '2026-03-30', '2026-03-31'],
          reason: 'one day each, over the change to summer time');
    });

    test('the next badge: the soonest that time brings, counted from the quit time; none when all are earned',
        () {
      final p = at(quit);
      final next = nextBadgeAt(p, computeStats(p, [craving, slip], now))!;
      expect((next.badge.id, next.at), ('c100', quit + 440640000),
          reason: '100 not smoked and the 2 smoked, at 20 a day: 5.1 days, before the 7-day badge');
      final slow = at(quit, perDay: 2);
      expect(nextBadgeAt(slow, computeStats(slow, [craving], now))!.badge.id, 'd7', reason: '100 at 2 a day: 50 days');
      final soon = at(now + 2 * day);
      final first = nextBadgeAt(soon, computeStats(soon, const [], now))!;
      expect((first.badge.id, first.at), ('d1', now + 3 * day), reason: 'before the start: a day after it');
      final old = at(now - 16 * 365 * day);
      expect(nextBadgeAt(old, computeStats(old, [craving, slip], now)), isNull,
          reason: 'every day and cigarette badge earned; cravings beaten never come by time');
    });
  });
}
