// The Move tab (section[data-view=move], js/features/move.js renderMove, css/move.css): the photo hero
// with the count of workouts, the four routine cards and the big link to the games; and the Games page
// (section[data-view=games]) with a card for each game.
import 'dart:io';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/core/core.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/data/app_store.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/game.dart';
import 'package:nafas/ui/move.dart';
import 'package:nafas/ui/scope.dart';
import 'package:nafas/ui/shell.dart';
import 'package:nafas/ui/workout.dart';

import '../test_screens/fonts.dart';
import '../test_screens/temp_dir.dart';
import '../test_screens/today_states.dart';

late I18n i18n;
late Formats formats;

String en(String key, [Map<String, Object?>? vars]) => i18n.t('en', key, vars);

void main() {
  late Directory dir;
  setUpAll(() async {
    WidgetController.hitTestWarningShouldBeFatal = true;
    await loadAppFonts();
    i18n = await I18n.load();
    formats = await Formats.load();
  });
  setUp(() => dir = Directory.systemTemp.createTempSync('nafas_move'));
  tearDown(() => deleteTestDir(dir));

  Finder key(String k) => find.byKey(Key(k));

  /// Two workouts done and a craving beaten.
  final events = [
    {'id': 'm1', 'type': 'move', 'at': now - day - 5 * hour, 'kind': 'lungs'},
    {'id': 'm2', 'type': 'move', 'at': now - 6 * day - 7 * hour, 'kind': 'morning'},
    {'id': 'c1', 'type': 'craving', 'at': now - 2 * hour},
  ];

  /// The app on a 360 x 800 phone, on the Move tab, with the best scores [games] saved.
  Future<AppStore> start(WidgetTester t, {String? games}) async {
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(720, 1600);
    t.view.padding = const FakeViewPadding(top: 56, bottom: 48);
    t.view.viewPadding = const FakeViewPadding(top: 56, bottom: 48);
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(() {
      t.view.reset();
      t.platformDispatcher.clearAccessibilityFeaturesTestValue();
    });
    final (store, photos) = (await t.runAsync(() async {
      final s = await LocalStore.open(dir);
      await s.setItem('nafas.v1', state('started', eventList: events));
      if (games != null) await s.setItem(AppStore.gamesKey, games);
      return (s, await PhotoStore.open(dir, s));
    }))!;
    await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, clock: () => now));
    await t.pump();
    await t.tap(key('tab-move'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    return NafasScope.of(t.element(find.byType(Shell))).store;
  }

  String textOf(WidgetTester t, String k) => t
      .renderObject<RenderParagraph>(find.descendant(of: key(k), matching: find.byType(RichText)).first)
      .text
      .toPlainText();

  /// The page's list builds only what is near the screen: scroll to [f] as a person would.
  Future<void> reveal(WidgetTester t, Finder f, {double by = 300}) => t.scrollUntilVisible(f, by,
      scrollable: find.descendant(of: find.byType(MovePage), matching: find.byType(Scrollable)).first);

  Future<void> tapCard(WidgetTester t, String k) async {
    await reveal(t, key(k));
    await t.pump();
    await t.tap(key(k));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
  }

  testWidgets('shows the four routines with their minutes', (t) async {
    await start(t);
    expect(find.byType(MovePage), findsOneWidget);
    expect(find.text(en('move.title')), findsOneWidget);
    expect(find.text(en('move.sport')), findsOneWidget);
    final ids = routines.keys.toList();
    expect(ids, ['craving', 'lungs', 'anywhere', 'morning']);
    final tops = [for (final id in ids) t.getRect(key('routine-$id')).top];
    expect(tops, orderedEquals([...tops]..sort()), reason: 'one under the other, in order');
    for (final (id, minutes) in [('craving', 3), ('lungs', 4), ('anywhere', 2), ('morning', 5)]) {
      final card = key('routine-$id');
      expect(find.descendant(of: card, matching: find.text(en('r.$id'))), findsOneWidget);
      expect(find.descendant(of: card, matching: find.text(en('r.$id.d'))), findsOneWidget);
      expect(find.descendant(of: card, matching: find.text(en('dur.m', {'n': '$minutes'}))), findsOneWidget);
      expect(find.descendant(of: card, matching: find.text(en('w.start'))), findsOneWidget);
    }
    await reveal(t, find.text(en('move.games')));
    expect(find.text(en('w.safety')), findsOneWidget);
    expect(find.text(en('move.games')), findsOneWidget);
  });

  testWidgets('two routines to a row on a wide screen', (t) async {
    await start(t);
    t.view.physicalSize = const Size(2048, 1536);
    await t.pump();
    double top(String id) => t.getRect(key('routine-$id')).top;
    expect(top('lungs'), top('craving'));
    expect(top('morning'), top('anywhere'));
    expect(top('anywhere'), greaterThan(top('craving')));
    expect(t.getSize(key('routine-craving')).width, t.getSize(key('routine-lungs')).width);
  });

  testWidgets('counts the workouts done', (t) async {
    await start(t);
    expect(textOf(t, 'mvCount'), en('move.count', {'n': '2'}));
  });

  testWidgets('a routine card opens its workout', (t) async {
    await start(t);
    await tapCard(t, 'routine-lungs');
    expect(t.widget<WorkoutScreen>(find.byType(WorkoutScreen)).routine, 'lungs');
  });

  testWidgets('the games card opens the games page', (t) async {
    final store = await start(t);
    await tapCard(t, 'gamesLink');
    expect(NafasScope.read(t.element(find.byType(Shell))).nav.current, 'games');
    expect(store.events.where((e) => e.type == 'move'), hasLength(2));
  });

  testWidgets('the count goes up after a workout', (t) async {
    await start(t);
    await tapCard(t, 'routine-anywhere');
    for (var i = 0; i < 6; i++) {
      await t.tap(key('wkSkip'));
      await t.pump();
    }
    await t.tap(key('wkFinish'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(WorkoutScreen), findsNothing);
    await reveal(t, key('mvCount'), by: -300);
    expect(textOf(t, 'mvCount'), en('move.count', {'n': '3'}));
  });

  group('Games page', () {
    /// The Games page, from the Move tab's big link.
    Future<AppStore> gamesPage(WidgetTester t, {String? saved}) async {
      final store = await start(t, games: saved);
      await tapCard(t, 'gamesLink');
      await t.pump(const Duration(milliseconds: 600));
      expect(find.byType(GamesPage), findsOneWidget);
      return store;
    }

    Future<void> open(WidgetTester t, String k) async {
      await t.scrollUntilVisible(key(k), 300,
          scrollable: find.descendant(of: find.byType(GamesPage), matching: find.byType(Scrollable)).first);
      await t.pump();
      await t.tap(key(k));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
    }

    Future<void> close(WidgetTester t, String k) async {
      await t.tap(key(k));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byType(GameScreen), findsNothing);
    }

    Finder chipOn(String game) => find.descendant(of: key('game-$game'), matching: key('cvChip'));

    testWidgets('shows the three games, with a best only where there is one', (t) async {
      await gamesPage(t, saved: '{"crush":12}');
      expect(find.text(en('move.gamesSub')), findsOneWidget);
      final tops = [for (final g in games) t.getRect(key('game-$g')).top];
      expect(games, ['crush', 'chem', 'tf']);
      expect(tops, orderedEquals([...tops]..sort()), reason: 'one under the other, in order');
      for (final g in games) {
        final card = key('game-$g');
        expect(find.descendant(of: card, matching: find.text(en('g.$g'))), findsOneWidget);
        expect(find.descendant(of: card, matching: find.text(en('g.$g.d'))), findsOneWidget);
        expect(find.descendant(of: card, matching: find.text(en('g.play'))), findsOneWidget);
      }
      expect(find.descendant(of: chipOn('crush'), matching: find.text(en('g.best', {'n': '12'}))), findsOneWidget);
      expect(chipOn('chem'), findsNothing);
      expect(chipOn('tf'), findsNothing);
    });

    testWidgets('a game card opens its game', (t) async {
      await gamesPage(t);
      for (final g in games) {
        await open(t, 'game-$g');
        expect(t.widget<GameScreen>(find.byType(GameScreen)).game, g);
        await close(t, 'gmClose');
      }
    });

    testWidgets('a new best shows on its card after the game', (t) async {
      final store = await gamesPage(t);
      expect(chipOn('chem'), findsNothing);
      await open(t, 'game-chem');
      bool isOption(Widget w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('opt-');
      final option = find.byWidgetPredicate(isOption);
      for (var i = 0; i < quizLen; i++) {
        await t.tap(option.first);
        await t.pump();
        await t.ensureVisible(key('gmNext'));
        await t.pump();
        await t.tap(key('gmNext'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 300));
      }
      await t.ensureVisible(key('gmEndClose'));
      await t.pump();
      await close(t, 'gmEndClose');
      final best = store.bests['chem'];
      expect(best, isNotNull, reason: 'a finished round always leaves a best');
      expect(find.descendant(of: chipOn('chem'), matching: find.text(en('g.best', {'n': '$best'}))), findsOneWidget);
      expect(chipOn('crush'), findsNothing);
    });
  });
}
