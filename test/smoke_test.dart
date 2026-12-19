// The app starts; on the first start of a phone that had the old app, its data moves first.
import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nafas/app.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/migration.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';
import '../test_screens/temp_dir.dart';

/// Stands in for the WebView: answers when told to.
class FakeSource implements LegacySource {
  final answer = Completer<LegacyExport?>();
  var reads = 0;

  @override
  Widget view() => const SizedBox(key: Key('legacy'), width: 1, height: 1);

  @override
  Future<LegacyExport?> read() {
    reads++;
    return answer.future;
  }
}

void main() {
  late Directory dir;
  late I18n i18n;
  late Formats formats;
  setUpAll(() async {
    i18n = await I18n.load();
    formats = await Formats.load();
  });
  setUp(() => dir = Directory.systemTemp.createTempSync('nafas_start'));
  tearDown(() => deleteTestDir(dir));

  Future<(LocalStore, PhotoStore)> open(WidgetTester t) async => (await t.runAsync(() async {
        final s = await LocalStore.open(dir);
        return (s, await PhotoStore.open(dir, s));
      }))!;

  // Lets the real file writes finish (they run outside the test's fake clock).
  Future<void> settle(WidgetTester t, Finder until) async {
    for (var i = 0; i < 50 && until.evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump();
    }
  }

  testWidgets('the app starts and shows its name', (t) async {
    final (store, photos) = await open(t);
    await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats));
    expect(find.text('Nafas'), findsOneWidget);
  });

  testWidgets('on its first start the old data moves before the app shows', (t) async {
    final (store, photos) = await open(t);
    final src = FakeSource();
    await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, legacy: src));
    expect(find.byKey(const Key('legacy')), findsOneWidget);
    expect(find.text('Nafas'), findsNothing);
    src.answer.complete(const LegacyExport(local: {'nafas.games': '{"quiz":1}'}, photos: []));
    await settle(t, find.text('Nafas'));
    expect(find.text('Nafas'), findsOneWidget);
    expect(find.byKey(const Key('legacy')), findsNothing);
    expect(store.getItem('nafas.games'), '{"quiz":1}');
    expect(store.getItem(migratedKey), isNotNull);
    expect(src.reads, 1);
  });

  testWidgets('when the old data cannot be read the app still starts, and tries again next time', (t) async {
    final (store, photos) = await open(t);
    final src = FakeSource();
    await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, legacy: src));
    src.answer.complete(null);
    await settle(t, find.text('Nafas'));
    expect(find.text('Nafas'), findsOneWidget);
    expect(store.getItem(migratedKey), isNull);
    expect(needsMigration(store), isTrue);
  });
}
