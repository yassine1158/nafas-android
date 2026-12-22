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

/// Stands in for the WebView: each read answers when told to.
class FakeSource implements LegacySource {
  final _answers = <Completer<LegacyExport?>>[];
  int get reads => _answers.length;

  /// Answers the last read.
  void reply(LegacyExport? x) => _answers.last.complete(x);

  @override
  Widget view() => const SizedBox(key: Key('legacy'), width: 1, height: 1);

  @override
  Future<LegacyExport?> read() {
    _answers.add(Completer<LegacyExport?>());
    return _answers.last.future;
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
    expect(find.byKey(const Key('updBusy')), findsNothing);
    expect(find.text('Nafas'), findsNothing);
    src.reply(const LegacyExport(local: {'nafas.games': '{"quiz":1}'}, photos: []));
    await settle(t, find.text('Nafas'));
    expect(find.text('Nafas'), findsOneWidget);
    expect(find.byKey(const Key('legacy')), findsNothing);
    expect(store.getItem('nafas.games'), '{"quiz":1}');
    expect(store.getItem(migratedKey), isNotNull);
    expect(src.reads, 1);
  });

  Finder text(String s) => find.byWidgetPredicate((w) => w is Text && (w.data == s || w.semanticsLabel == s));

  testWidgets("when the old data cannot be read, the person is told it is still on the phone; Try again reads it "
      'again', (t) async {
    final (store, photos) = await open(t);
    final src = FakeSource();
    await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, legacy: src));
    src.reply(null);
    await settle(t, find.byKey(const Key('updRetry')));
    for (final k in ['upd.title', 'upd.text', 'upd.retry', 'upd.skip']) {
      expect(text(i18n.t('en', k)), findsOneWidget, reason: k);
    }
    final title = find.ancestor(of: text(i18n.t('en', 'upd.title')), matching: find.byType(Semantics)).first;
    expect(t.widget<Semantics>(title).properties.header, isTrue);
    // The WebView stays, warm for the next read; the app has not started.
    expect(find.byKey(const Key('legacy')), findsOneWidget);
    expect(find.text('Nafas'), findsNothing);
    expect(store.getItem(migratedKey), isNull);

    await t.tap(find.byKey(const Key('updRetry')));
    await t.pump();
    expect(src.reads, 2);
    expect(find.byKey(const Key('updRetry')), findsNothing);
    expect(find.byKey(const Key('legacy')), findsOneWidget);
    // This time the person is waiting: it shows that something is going on.
    expect(find.byKey(const Key('updBusy')), findsOneWidget);
    src.reply(const LegacyExport(local: {'nafas.games': '{"quiz":1}'}, photos: []));
    await settle(t, find.text('Nafas'));
    expect(find.text('Nafas'), findsOneWidget);
    expect(store.getItem('nafas.games'), '{"quiz":1}');
    expect(store.getItem(migratedKey), isNotNull);
  });

  testWidgets('Start without it: the app starts as new and the old data is not read again', (t) async {
    final (store, photos) = await open(t);
    final src = FakeSource();
    await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, legacy: src));
    src.reply(null);
    await settle(t, find.byKey(const Key('updSkip')));
    await t.tap(find.byKey(const Key('updSkip')));
    await settle(t, find.text('Nafas'));
    expect(find.text('Nafas'), findsOneWidget);
    expect(find.byKey(const Key('legacy')), findsNothing);
    expect(store.getItem(skippedKey), isNotNull);
    expect(store.getItem(migratedKey), isNull);
    expect(needsMigration(store), isFalse);
    expect(src.reads, 1);
  });

  testWidgets("the screen speaks the phone's language, right to left in Arabic", (t) async {
    t.platformDispatcher.localesTestValue = const [Locale('ar')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    final (store, photos) = await open(t);
    final src = FakeSource();
    await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, legacy: src));
    src.reply(null);
    await settle(t, find.byKey(const Key('updRetry')));
    expect(text(i18n.t('ar', 'upd.title')), findsOneWidget);
    expect(text(i18n.t('ar', 'upd.retry')), findsOneWidget);
    expect(Directionality.of(t.element(find.byKey(const Key('updRetry')))), TextDirection.rtl);
  });
}
