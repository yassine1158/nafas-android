// The data move's second half: what assets/migrate/export.js sent (test/fixtures/legacy_export.json,
// recorded by tools/test_export.cjs from the old app's own saving) goes into the new app's storage.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nafas/data/app_store.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/migration.dart';
import 'package:nafas/data/photo_store.dart';

final Map<String, dynamic> fixture =
    jsonDecode(File('test/fixtures/legacy_export.json').readAsStringSync()) as Map<String, dynamic>;
List<String> messages(String name) => [for (final m in fixture[name] as List) m as String];

LegacyExport collect(List<String> msgs) {
  final c = ExportCollector();
  for (final m in msgs) {
    c.add(m);
  }
  expect(c.finished, isTrue);
  expect(c.error, isNull);
  return c.result!;
}

void main() {
  late Directory dir;
  late LocalStore store;
  late PhotoStore photos;
  setUp(() async {
    dir = Directory.systemTemp.createTempSync('nafas_move');
    store = await LocalStore.open(dir);
    photos = await PhotoStore.open(dir, store);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  final v1 = fixture['expect']['v1'] as String;
  Uint8List bytesOf(String id) => base64Decode(fixture['expect']['photos'][id]['b64'] as String);

  test('the messages read back into what the old app saved', () {
    final x = collect(messages('messages'));
    expect(x.local['nafas.v1'], v1);
    expect(x.local['nafas.games'], '{"quiz":8,"chem":12}');
    expect([for (final p in x.photos) p.id], ['p1', 'p2']);
    expect(x.photos.first.bytes, bytesOf('p1'));
    expect(x.photos.first.at, fixture['expect']['photos']['p1']['at']);
  });

  test('moved into empty stores: the app shows the same profile and events, photos keep their bytes', () async {
    final r = await importLegacy(collect(messages('messages')), store, photos);
    expect(r.photos, 2);
    expect(r.fresh, isFalse);
    final app = AppStore(store, deviceLangs: const ['en']);
    expect(app.profile?.currency, 'TND');
    expect(app.events, hasLength(6));
    await app.save();
    expect(store.getItem('nafas.v1'), v1, reason: 'the old JSON, unchanged');
    expect([for (final p in photos.all()) p.id], ['p1', 'p2']);
    expect(photos.file('p1').readAsBytesSync(), bytesOf('p1'));
    expect(photos.file('p2').readAsBytesSync(), bytesOf('p2'));
    expect((await PhotoStore.open(dir, await LocalStore.open(dir))).all().map((p) => p.id), ['p1', 'p2'],
        reason: 'still there after a restart');
  });

  test('moving twice adds nothing twice', () async {
    final x = collect(messages('messages'));
    await importLegacy(x, store, photos);
    final again = await importLegacy(x, store, photos);
    expect((again.keys, again.photos), (0, 0));
    expect(photos.all(), hasLength(2));
  });

  test('data already in the new app stays; only what is missing is added', () async {
    await store.setItem('nafas.v1', '{"profile":null,"events":[]}');
    await store.setItem('nafas.games', '{"quiz":1}');
    final r = await importLegacy(collect(messages('messages')), store, photos);
    expect(store.getItem('nafas.v1'), '{"profile":null,"events":[]}');
    expect(store.getItem('nafas.games'), '{"quiz":1}');
    expect(store.getItem('nafas.seen'), '["a:1","b:2"]');
    expect(r.keys, collect(messages('messages')).local.length - 2, reason: 'all but the two already there');
  });

  test('a phone without the old app: nothing moved, marked done, not read again', () async {
    var reads = 0;
    Future<LegacyExport?> read() async {
      reads++;
      return collect(messages('fresh'));
    }

    expect(await migrateOnce(store, photos, read: read), MigrationStatus.fresh);
    expect(store.getItem(migratedKey), isNotNull);
    expect(await migrateOnce(store, photos, read: read), MigrationStatus.alreadyDone);
    expect(reads, 1);
    expect(needsMigration(store), isFalse);
  });

  test('a move that fails is not marked done and is tried again at every start, until it works or the person '
      'starts without the old data', () async {
    var reads = 0;
    Future<LegacyExport?> fail() async {
      reads++;
      return null;
    }

    expect(needsMigration(store), isTrue);
    for (var i = 0; i < 4; i++) {
      expect(await migrateOnce(store, photos, read: fail), MigrationStatus.failed);
    }
    expect(await migrateOnce(store, photos, read: () async => throw StateError('no WebView')), MigrationStatus.failed);
    expect(store.getItem(migratedKey), isNull);
    expect(needsMigration(store), isTrue);
    expect(reads, 4);

    await skipMigration(store, clock: () => 1768030200000);
    expect(needsMigration(store), isFalse);
    expect(jsonDecode(store.getItem(skippedKey)!), {'at': 1768030200000});
    expect(await migrateOnce(store, photos, read: fail), MigrationStatus.skipped);
    expect(reads, 4);
    // Not marked moved: a later version can still read the old data.
    expect(store.getItem(migratedKey), isNull);
  });

  test("the new app's own keys are never taken from the old storage", () async {
    final x = LegacyExport(local: {skippedKey: '{"at":1}', migratedKey: '{"at":1}', 'nafas.games': '{}'}, photos: []);
    await importLegacy(x, store, photos);
    expect(store.getItem(skippedKey), isNull);
    expect(store.getItem(migratedKey), isNull);
    expect(store.getItem('nafas.games'), '{}');
  });

  group('before the first read', () {
    late Directory support;
    setUp(() => support = Directory('${dir.path}/files')..createSync());

    test("a phone where the old app never ran (no WebView folder next to the app's files): done at once, "
        'nothing to read', () async {
      expect(await prepareMigration(store, support, clock: () => 1768030200000), isFalse);
      expect(jsonDecode(store.getItem(migratedKey)!), {'at': 1768030200000, 'keys': 0, 'photos': 0});
      expect(needsMigration(store), isFalse);
    });

    test('a phone where the old app ran (its WebView folder app_webview is there): to be read', () async {
      Directory('${dir.path}/app_webview/Default').createSync(recursive: true);
      expect(await prepareMigration(store, support), isTrue);
      expect(store.getItem(migratedKey), isNull);
      expect(needsMigration(store), isTrue);
    });

    test('after a move, or once the person started without it: nothing to read', () async {
      Directory('${dir.path}/app_webview').createSync();
      await skipMigration(store);
      expect(await prepareMigration(store, support), isFalse);
      expect(store.getItem(migratedKey), isNull);
    });
  });

  test('a good move after a failed one is marked done', () async {
    expect(await migrateOnce(store, photos, read: () async => null), MigrationStatus.failed);
    expect(await migrateOnce(store, photos, read: () async => collect(messages('messages'))), MigrationStatus.moved);
    expect(store.getItem('nafas.v1'), v1);
    expect(needsMigration(store), isFalse);
  });

  test('an error from the export, or messages that do not add up, give no export', () {
    final e = ExportCollector();
    expect(e.add(messages('error').single), isTrue);
    expect((e.result, e.error), (null, 'broken'));

    final all = messages('messages');
    for (final bad in [
      [all[0], all[2]], // the end counts two photos, one came
      ['{"t":"done","local":{"nafas.v1":5},"photos":0}'], // a text that is not text
      ['not json'],
      ['{"t":"later"}'],
    ]) {
      final c = ExportCollector();
      for (final m in bad) {
        c.add(m);
      }
      expect(c.finished, isTrue, reason: '$bad');
      expect(c.result, isNull, reason: '$bad');
    }
  });

  test('an odd photo record is left out without stopping the move', () {
    final c = ExportCollector();
    c.add(jsonEncode({'t': 'photo', 'id': '../../x', 'at': 1, 'type': 'image/jpeg', 'b64': 'AAAA'}));
    c.add(jsonEncode({'t': 'photo', 'id': 'ok', 'at': 2, 'type': 'image/jpeg', 'b64': 'not base64!'}));
    c.add(jsonEncode({'t': 'photo', 'id': 'good', 'at': 3, 'type': 'image/png', 'b64': 'AAEC'}));
    c.add(jsonEncode({'t': 'done', 'local': {'nafas.v1': '{}', 'other': 'x'}, 'photos': 3}));
    expect([for (final p in c.result!.photos) p.id], ['good']);
    expect(c.result!.local, {'nafas.v1': '{}'});
  });

  test('photo store: newest last, delete removes the file and the entry', () async {
    await photos.put(const PhotoRec(id: 'b', at: 20, type: 'image/jpeg'), Uint8List.fromList([1, 2, 3]));
    await photos.put(const PhotoRec(id: 'a', at: 10, type: 'image/png'), Uint8List.fromList([4]));
    expect([for (final p in photos.all()) p.id], ['a', 'b']);
    final f = photos.file('b');
    await photos.delete('b');
    expect(f.existsSync(), isFalse);
    expect([for (final p in photos.all()) p.id], ['a']);
    expect(jsonDecode(store.getItem('nafas.photos')!), [
      {'id': 'a', 'at': 10, 'type': 'image/png'}
    ]);
  });

  test('photo store: tells its listeners when the photos change, as soon as the list does', () async {
    var told = 0;
    photos.addListener(() => told++);
    final put = photos.put(const PhotoRec(id: 'a', at: 10, type: 'image/jpeg'), Uint8List.fromList([1]));
    await put;
    expect(told, 1);
    final gone = photos.delete('a');
    expect(told, 2, reason: 'the photo leaves the list at once');
    expect(photos.all(), isEmpty);
    await gone;
    await photos.put(const PhotoRec(id: 'b', at: 20, type: 'image/jpeg'), Uint8List.fromList([2]));
    final cleared = photos.clear();
    expect(told, 4);
    await cleared;
    expect(photos.all(), isEmpty);
  });

  test('photo store: a listed photo whose file is gone is left out (a phone restored without its photos)',
      () async {
    await photos.put(const PhotoRec(id: 'a', at: 10, type: 'image/jpeg'), Uint8List.fromList([1]));
    await photos.put(const PhotoRec(id: 'b', at: 20, type: 'image/jpeg'), Uint8List.fromList([2]));
    photos.file('a').deleteSync();
    final again = await PhotoStore.open(dir, store);
    expect([for (final p in again.all()) p.id], ['b']);
  });

  test('the export page holds the script as it is', () {
    expect(exportPage('let a = 1;'), contains('<script>let a = 1;</script>'));
    expect(() => exportPage('x = "</script>"'), throwsArgumentError);
    expect(oldAppBase, 'https://appassets.androidplatform.net/assets/www/');
  });
}
