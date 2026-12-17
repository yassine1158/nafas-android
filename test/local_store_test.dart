// The Flutter app's storage: like the web app's localStorage, text under a key, kept in one file.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nafas/data/local_store.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('nafas_store'));
  tearDown(() => dir.deleteSync(recursive: true));
  File file(String name) => File('${dir.path}/$name');

  test('what is set stays after reopening, what is removed is gone', () async {
    final s = await LocalStore.open(dir);
    await s.setItem('nafas.v1', '{"a":1}');
    await s.setItem('nafas.games', 'صحة 🚭 "quoted"\n');
    await s.setItem('gone', 'x');
    await s.removeItem('gone');
    await s.removeItem('never there');
    final again = await LocalStore.open(dir);
    expect(again.getItem('nafas.v1'), '{"a":1}');
    expect(again.getItem('nafas.games'), 'صحة 🚭 "quoted"\n');
    expect(again.getItem('gone'), isNull);
    expect(again.keys.toSet(), {'nafas.v1', 'nafas.games'});
  });

  test('a new folder starts empty and writes nothing until asked', () async {
    final s = await LocalStore.open(dir);
    expect(s.keys, isEmpty);
    expect(dir.listSync(), isEmpty);
  });

  test('an unreadable file is kept aside and the store starts empty', () async {
    for (final bad in ['not json', '[1,2]', '{"a": 1}', '']) {
      file('nafas_storage.json').writeAsStringSync(bad);
      final s = await LocalStore.open(dir);
      expect(s.keys, isEmpty, reason: bad);
      expect(file('nafas_storage.bad.json').readAsStringSync(), bad, reason: bad);
      await s.setItem('k', 'v');
      expect(jsonDecode(file('nafas_storage.json').readAsStringSync()), {'k': 'v'}, reason: bad);
      file('nafas_storage.bad.json').deleteSync();
    }
  });

  test('quick writes in a row all land, the last one wins, no temporary file stays', () async {
    final s = await LocalStore.open(dir);
    await Future.wait([for (var i = 0; i < 50; i++) s.setItem('n', '$i')]);
    expect(s.getItem('n'), '49');
    expect((await LocalStore.open(dir)).getItem('n'), '49');
    expect([for (final f in dir.listSync()) f.uri.pathSegments.last], ['nafas_storage.json']);
  });

  test('a write that fails leaves the saved file as it was', () async {
    final s = await LocalStore.open(dir);
    await s.setItem('k', 'old');
    Directory('${dir.path}/nafas_storage.json.tmp').createSync(); // the new file cannot be written
    await expectLater(s.setItem('k', 'new'), throwsA(isA<FileSystemException>()));
    expect(jsonDecode(file('nafas_storage.json').readAsStringSync()), {'k': 'old'});
  });
}
