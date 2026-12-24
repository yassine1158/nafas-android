// The app's state: loaded and saved under 'nafas.v1' exactly as the web app did (store.js), so
// data moved from the old app keeps working. The stored texts and what the web app would write
// back come from tools/gen_state_vectors.cjs.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nafas/core/model.dart';
import 'package:nafas/core/reminders.dart';
import 'package:nafas/data/app_store.dart';
import 'package:nafas/data/local_store.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('nafas_app'));
  tearDown(() => dir.deleteSync(recursive: true));

  final vectors = [
    for (final v in jsonDecode(File('test/fixtures/state_vectors.json').readAsStringSync()) as List)
      v as Map<String, dynamic>,
  ];
  String text(String name) => vectors.firstWhere((v) => v['name'] == name)['text'] as String;

  Future<LocalStore> storeWith(String? v1) async {
    final s = await LocalStore.open(dir);
    if (v1 != null) await s.setItem('nafas.v1', v1);
    return s;
  }

  test('loads and saves every stored state exactly as the web app did', () async {
    expect(vectors.length, greaterThanOrEqualTo(7));
    for (final v in vectors) {
      final s = await storeWith(v['text'] as String);
      final app = AppStore(s, deviceLangs: const ['fr-FR'], clock: () => 0);
      expect(s.getItem('nafas.v1'), v['text'], reason: '${v['name']}: loading writes nothing');
      await app.save();
      expect(s.getItem('nafas.v1'), v['next'], reason: v['name'] as String);
      await s.removeItem('nafas.v1');
    }
  });

  test('an invalid profile is ignored but its events are kept', () async {
    final app = AppStore(await storeWith(text('badProfile')), deviceLangs: const []);
    expect(app.profile, isNull);
    expect([for (final e in app.events) e.id], ['e1', 'e2', 'e3', 'e4', 'e5', 'e6']);
  });

  test('nothing stored: no profile, no events, nothing written', () async {
    final s = await storeWith(null);
    final app = AppStore(s, deviceLangs: const []);
    expect(app.profile, isNull);
    expect(app.events, isEmpty);
    expect(s.keys, isEmpty);
  });

  test("the language: the one chosen in the profile, else the phone's", () async {
    final s = await storeWith(null);
    expect(AppStore(s, deviceLangs: const ['ar-TN', 'fr']).lang, 'aeb');
    expect(AppStore(s, deviceLangs: const ['de-AT']).lang, 'de');
    expect(AppStore(s, deviceLangs: const []).lang, 'en');
    await s.setItem('nafas.v1', text('saved')); // lang 'aeb'
    expect(AppStore(s, deviceLangs: const ['fr-FR']).lang, 'aeb');
  });

  test('a language picked before onboarding is used, and nothing is saved', () async {
    final s = await storeWith(null);
    final app = AppStore(s, deviceLangs: const ['fr-TN']);
    expect(app.deviceLangs, ['fr-TN']);
    var told = 0;
    app.addListener(() => told++);
    await app.pickLang('ar');
    expect(app.lang, 'ar');
    expect(told, 1);
    expect(s.keys, isEmpty);
    await app.pickLang('xx'); // not one of the app's languages
    expect(app.lang, 'ar');
    expect(told, 1);
  });

  test('a language picked with a profile is saved in it', () async {
    final s = await storeWith(text('saved')); // lang 'aeb'
    final app = AppStore(s, deviceLangs: const [], clock: () => 7000);
    await app.pickLang('de');
    expect(app.lang, 'de');
    expect(app.profile!.lang, 'de');
    expect((jsonDecode(s.getItem('nafas.v1')!) as Map)['profile']['lang'], 'de');
  });

  test('after a reset the app keeps the language it had', () async {
    final s = await storeWith(text('saved')); // lang 'aeb'
    final app = AppStore(s, deviceLangs: const ['en-US']);
    await app.reset();
    expect(app.lang, 'aeb');
  });

  test('setProfile dates the profile, saves it and tells listeners', () async {
    final s = await storeWith(null);
    final app = AppStore(s, deviceLangs: const [], clock: () => 5000);
    var told = 0;
    app.addListener(() => told++);
    await app.setProfile(
      const Profile(quitAt: 1, perDay: 10, perPack: 20, packPrice: 7, currency: 'EUR', updatedAt: 0),
    );
    expect(app.profile!.updatedAt, 5000);
    expect(told, 1);
    expect(jsonDecode(s.getItem('nafas.v1')!), {
      'profile': {
        'quitAt': 1,
        'perDay': 10,
        'perPack': 20,
        'packPrice': 7,
        'currency': 'EUR',
        'reasons': [],
        'updatedAt': 5000,
        'seen': [],
        'goal': null,
      },
      'events': [],
    });
  });

  test('events are added at the end, removed by id, and saved', () async {
    final s = await storeWith(null);
    final app = AppStore(s, deviceLangs: const []);
    var told = 0;
    app.addListener(() => told++);
    await app.addEvent(const Event(id: 'a', type: 'craving', at: 1));
    await app.addEvent(const Event(id: 'b', type: 'pledge', at: 2));
    expect((await app.removeEvent('a'))?.id, 'a');
    expect(await app.removeEvent('zz'), isNull);
    expect([for (final e in app.events) e.id], ['b']);
    expect(told, 3);
    expect(jsonDecode(s.getItem('nafas.v1')!)['events'], [
      {'id': 'b', 'type': 'pledge', 'at': 2},
    ]);
    expect(() => app.events.add(const Event(id: 'c', type: 'craving', at: 3)), throwsUnsupportedError);
  });

  test('putBack returns a deleted event and puts all events in time order, equal times keeping their order '
      '(progress.js undo)', () async {
    final s = await storeWith(null);
    final app = AppStore(s, deviceLangs: const []);
    var told = 0;
    for (final (id, at) in [('a', 5), ('b', 1), ('c', 3), ('d', 3), ('e', 9)]) {
      await app.addEvent(Event(id: id, type: 'craving', at: at));
    }
    app.addListener(() => told++);
    final e = (await app.removeEvent('c'))!;
    await app.putBack(e);
    // As the web app: pushed at the end, then a stable sort by time ('d' stays before 'c').
    expect([for (final e in app.events) e.id], ['b', 'd', 'c', 'a', 'e']);
    expect(told, 2);
    expect([for (final e in jsonDecode(s.getItem('nafas.v1')!)['events'] as List) e['id']], ['b', 'd', 'c', 'a', 'e']);
  });

  test('record adds what happens now, with a new id each time (base.js addEvent)', () async {
    final s = await storeWith(null);
    final app = AppStore(s, deviceLangs: const [], clock: () => 7000);
    var told = 0;
    app.addListener(() => told++);
    // At once, as the web app's addEvent: what follows (the trigger window) has the event in hand.
    final slip = app.record('slip', count: 2, trigger: 'stress');
    final pledge = app.record('pledge');
    expect([slip.type, slip.at, slip.count, slip.trigger], ['slip', 7000, 2, 'stress']);
    expect(pledge.id, isNot(slip.id));
    expect(told, 2);
    expect(jsonDecode(s.getItem('nafas.v1')!)['events'], [
      {'id': slip.id, 'type': 'slip', 'at': 7000, 'count': 2, 'trigger': 'stress'},
      {'id': pledge.id, 'type': 'pledge', 'at': 7000},
    ]);
    await app.save(); // the write on its way
  });

  test('setTrigger notes what set an event off, keeps the rest of it and saves (sos.js #trigList)', () async {
    final s = await storeWith(null);
    final app = AppStore(s, deviceLangs: const [], clock: () => 7000);
    final craving = app.record('craving');
    final pledge = app.record('pledge');
    var told = 0;
    app.addListener(() => told++);
    await app.setTrigger(craving.id, 'stress');
    expect(
      [
        for (final e in app.events) [e.id, e.type, e.at, e.trigger],
      ],
      [
        [craving.id, 'craving', 7000, 'stress'],
        [pledge.id, 'pledge', 7000, null],
      ],
    );
    expect(told, 1);
    expect(jsonDecode(s.getItem('nafas.v1')!)['events'][0], {
      'id': craving.id,
      'type': 'craving',
      'at': 7000,
      'trigger': 'stress',
    });
    await app.setTrigger('gone', 'meal');
    expect(told, 1, reason: 'an event removed meanwhile is left alone');
    expect(app.events, hasLength(2));
  });

  test(
    'restart counts again from now: a restart event, quitAt now, the celebrations to come again (base.js)',
    () async {
      final s = await storeWith(text('saved')); // seen: m20, h12, d1
      const now = 1770000000000;
      final app = AppStore(s, deviceLangs: const [], clock: () => now);
      final before = app.events.length;
      await app.restart();
      expect(app.events, hasLength(before + 1));
      expect([app.events.last.type, app.events.last.at], ['restart', now]);
      expect(app.profile!.quitAt, now);
      expect(app.profile!.updatedAt, now);
      expect(app.profile!.seen, isEmpty, reason: 'nothing is reached at the very start');
      final saved = jsonDecode(s.getItem('nafas.v1')!) as Map;
      expect(saved['profile']['quitAt'], now);
      expect((saved['events'] as List).last['type'], 'restart');
    },
  );

  test('reset forgets the profile and events but not the other saved things', () async {
    final s = await storeWith(text('saved'));
    await s.setItem('nafas.games', '{"best":3}');
    final app = AppStore(s, deviceLangs: const []);
    expect(app.profile, isNotNull);
    await app.reset();
    expect(app.profile, isNull);
    expect(app.events, isEmpty);
    expect(s.getItem('nafas.v1'), isNull);
    expect(s.getItem('nafas.games'), '{"best":3}');
  });

  group('reminder settings (nafas.reminders)', () {
    test('reminder settings live under their own key', () async {
      final s = await storeWith(text('saved'));
      final app = AppStore(s, deviceLangs: const []);
      final v1 = s.getItem('nafas.v1');
      expect(AppStore.remindersKey, 'nafas.reminders');
      expect(app.reminders, const ReminderPrefs());
      var told = 0;
      app.addListener(() => told++);
      await app.setReminders(const ReminderPrefs(on: true, at: 600, asked: true));
      expect(told, 1);
      expect(jsonDecode(s.getItem('nafas.reminders')!), {'on': true, 'at': 600, 'asked': true});
      expect(s.getItem('nafas.v1'), v1, reason: 'the profile and events are not touched');
      expect(AppStore(s, deviceLangs: const []).reminders, const ReminderPrefs(on: true, at: 600, asked: true));
    });

    test('settings that cannot be read are the defaults', () async {
      for (final odd in ['{bad', '[1]', '"on"', '{"on":1,"at":-5}']) {
        final s = await storeWith(null);
        await s.setItem(AppStore.remindersKey, odd);
        expect(AppStore(s, deviceLangs: const []).reminders, const ReminderPrefs(), reason: odd);
      }
    });

    test('Delete all my data forgets the reminder settings', () async {
      final s = await storeWith(text('saved'));
      final app = AppStore(s, deviceLangs: const []);
      await app.setReminders(const ReminderPrefs(on: true, asked: true));
      await app.reset();
      expect(s.getItem(AppStore.remindersKey), isNull);
      expect(app.reminders, const ReminderPrefs());
    });
  });

  test('a save that cannot be written keeps the app going with its data in memory', () async {
    final s = await storeWith(null);
    final app = AppStore(s, deviceLangs: const []);
    Directory('${dir.path}/nafas_storage.json.tmp').createSync(); // the file cannot be written
    await app.addEvent(const Event(id: 'a', type: 'craving', at: 1));
    expect([for (final e in app.events) e.id], ['a']);
  });
  group('best scores (nafas.games, move.js bests and setBest)', () {
    Future<(LocalStore, AppStore)> withGames(String? games) async {
      final s = await storeWith(null);
      if (games != null) await s.setItem(AppStore.gamesKey, games);
      return (s, AppStore(s, deviceLangs: const []));
    }

    test('reads best scores like the web app', () async {
      expect(AppStore.gamesKey, 'nafas.games');
      expect((await withGames('{"crush":12,"chem":-1,"tf":"7","x":5}')).$2.bests, {'crush': 12});
      for (final odd in ['[1,2]', '{bad', 'null', '{"crush":1e400}', '"12"', '12', 'true', '{"chem":true,"tf":null}']) {
        expect((await withGames(odd)).$2.bests, isEmpty, reason: odd);
      }
      expect((await withGames(null)).$2.bests, isEmpty);
      final all = (await withGames('{"tf":3.5,"chem":0,"crush":2}')).$2.bests;
      expect(all, {'crush': 2, 'chem': 0, 'tf': 3.5});
      expect(all.keys, ['crush', 'chem', 'tf'], reason: 'in the games\' order');
    });

    test('setBest only raises, and keeps the others', () async {
      final (s, app) = await withGames('{"crush":12}');
      await app.setBest('chem', 7);
      expect(s.getItem(AppStore.gamesKey), '{"crush":12,"chem":7}');
      for (final low in [5, 12]) {
        await app.setBest('crush', low);
        expect(s.getItem(AppStore.gamesKey), '{"crush":12,"chem":7}');
      }
      await app.setBest('crush', 13);
      expect(s.getItem(AppStore.gamesKey), '{"crush":13,"chem":7}');
      expect(app.bests, {'crush': 13, 'chem': 7});

      // What the old app left that is not a count goes when a best is written (setBest writes bests()).
      final (s2, app2) = await withGames('{"x":1,"chem":"9","tf":4}');
      await app2.setBest('chem', 2);
      expect(s2.getItem(AppStore.gamesKey), '{"tf":4,"chem":2}');
      final (s3, app3) = await withGames('{bad');
      await app3.setBest('tf', 0);
      expect(s3.getItem(AppStore.gamesKey), '{"tf":0}');
      expect(s3.getItem('nafas.v1'), isNull, reason: 'the state is not touched');
    });

    test('setBest notifies', () async {
      final (_, app) = await withGames(null);
      var n = 0;
      app.addListener(() => n++);
      await app.setBest('crush', 3);
      expect(n, 1);
      await app.setBest('crush', 2);
      expect(n, 1, reason: 'nothing written, nothing to tell');
    });
  });
}
