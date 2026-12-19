// The craving screen (#sos), the trigger window (#trigDlg) and the celebrations (#party): js/features/sos.js,
// js/features/celebrate.js, css/overlays.css. Places and sizes come from the web app at 360 x 800 with the same
// state and clock (shots10.py): Today's 'started' state, tips 3, 8 and 9.
import 'dart:convert';
import 'dart:io';
import 'dart:math' show Random;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/core/core.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/data/app_store.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/celebrate.dart';
import 'package:nafas/ui/medal.dart';
import 'package:nafas/ui/pickers.dart' show NDialog;
import 'package:nafas/ui/scope.dart';
import 'package:nafas/ui/shell.dart';
import 'package:nafas/ui/slip.dart';
import 'package:nafas/ui/sos.dart';
import 'package:nafas/ui/today.dart';
import 'package:nafas/ui/widgets.dart';

import '../test_screens/fonts.dart';
import '../test_screens/temp_dir.dart';
import '../test_screens/today_states.dart';

late I18n i18n;
late Formats formats;

String en(String key, [Map<String, Object?>? vars]) => i18n.t('en', key, vars);

void main() {
  late Directory dir;
  late LocalStore saved;

  /// The time the app sees (tests move it on).
  var clock = now;

  setUpAll(() async {
    WidgetController.hitTestWarningShouldBeFatal = true;
    await loadAppFonts();
    i18n = await I18n.load();
    formats = await Formats.load();
  });
  setUp(() => dir = Directory.systemTemp.createTempSync('nafas_sos'));
  tearDown(() => deleteTestDir(dir));

  /// The app on a 360 x 800 phone with the web screenshots' system bars, on Today in the 'started' state.
  /// [seen] is what was already celebrated (everything by default); [motion] false is the phone asking for
  /// less motion (as the web screenshots).
  Future<AppStore> start(WidgetTester t,
      {String lang = 'en',
      List<String>? reasons,
      List<String>? seen,
      bool events = true,
      int? quitAt,
      bool motion = false}) async {
    clock = now;
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(720, 1600);
    t.view.padding = const FakeViewPadding(top: 56, bottom: 48);
    t.view.viewPadding = const FakeViewPadding(top: 56, bottom: 48);
    t.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: !motion);
    addTearDown(() {
      t.view.reset();
      t.platformDispatcher.clearAccessibilityFeaturesTestValue();
    });
    final (store, photos) = (await t.runAsync(() async {
      final s = await LocalStore.open(dir);
      await s.setItem('nafas.v1',
          state('started', lang: lang, reasons: reasons, seen: seen, events: events, quitAt: quitAt));
      return (s, await PhotoStore.open(dir, s));
    }))!;
    saved = store;
    await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, clock: () => clock));
    await t.pump();
    return NafasScope.of(t.element(find.byType(Shell))).store;
  }

  Finder key(String k) => find.byKey(Key(k));
  String textOf(WidgetTester t, String k) => t
      .renderObject<RenderParagraph>(find.descendant(of: key(k), matching: find.byType(RichText)).first)
      .text
      .toPlainText();
  Rect rect(WidgetTester t, String k) => t.getRect(key(k));

  /// The pressable box inside [k] (a link centres its box in the whole row).
  Rect box(WidgetTester t, String k) => t.getRect(find.descendant(of: key(k), matching: find.byType(Pressable)).first);

  /// [r] is the web app's box (x, y, w, h) to within [tol] px. Flutter rounds each line of text to whole
  /// pixels (24.8 px lines are 25 px), so what comes after a few texts is up to 2 px lower.
  void near(Rect r, List<double> web, {double tol = 1, String? reason}) {
    expect([r.left, r.top, r.width, r.height], [for (final v in web) closeTo(v, tol)], reason: reason);
  }

  Future<void> tapKey(WidgetTester t, String k) async {
    await t.tap(key(k));
    await t.pump();
    await t.pump();
  }

  Future<void> back(WidgetTester t) async {
    await t.binding.handlePopRoute();
    await t.pump();
    await t.pump();
  }

  /// The craving screen with the web screenshots' tips (3, 8 and 9).
  Future<void> openFixed(WidgetTester t) async {
    openSos(t.element(find.byType(TodayPage)), tips: const [3, 8, 9]);
    await t.pump();
    await t.pump();
  }

  ScrollPosition sosScroll(WidgetTester t) =>
      t.state<ScrollableState>(find.descendant(of: key('sosScreen'), matching: find.byType(Scrollable)).first).position;

  /// How much of the countdown ring is drawn (1 at the start, 0 at the end).
  double ring(WidgetTester t) => (t.widget<CustomPaint>(key('cdRing')).painter! as SosRingPainter).shown;

  /// What was saved last.
  Map<String, Object?> savedState() => jsonDecode(saved.getItem('nafas.v1')!) as Map<String, Object?>;

  List<String> allBut(List<String> ids) => [for (final id in allIds) if (!ids.contains(id)) id];

  group('craving screen', () {
    testWidgets('the SOS button opens it: breathe in, 3:00 left, your reasons and three of the twelve tips (openSos)',
        (t) async {
      await start(t);
      await tapKey(t, 'sos');
      expect(find.text(en('sos.title')), findsOneWidget);
      expect(find.text(en('sos.sub')), findsOneWidget);
      expect(textOf(t, 'breathWord'), en('sos.in'));
      expect(textOf(t, 'sosLeft'), en('sos.left', {'time': '3:00'}));
      expect(ring(t), 1);
      expect(find.text(en('sos.reasons')), findsOneWidget);
      for (final r in ['My health', 'Save money', 'For my kids']) {
        expect(find.descendant(of: key('sosReasons'), matching: find.text(r)), findsOneWidget);
      }
      final tips = [for (var i = 1; i <= 12; i++) if (find.text(en('tip.$i')).evaluate().isNotEmpty) i];
      expect(tips, hasLength(3));
      expect(find.text(en('sos.tipsTitle')), findsOneWidget);
      expect(find.text(en('sos.done')), findsOneWidget);
      expect(find.text(en('sos.smoked')), findsOneWidget);
      expect(t.getSemantics(key('sosClose')), isSemantics(label: en('sos.close'), isButton: true));
    });

    testWidgets('the tips are three different ones of the twelve, in random order (pickTips)', (t) async {
      final seen = <int>{};
      for (var seed = 0; seed < 40; seed++) {
        final tips = pickTips(Random(seed));
        expect(tips, hasLength(3));
        expect(tips.toSet(), hasLength(3));
        expect(tips.every((i) => i >= 1 && i <= 12), isTrue);
        seen.addAll(tips);
      }
      expect(seen, hasLength(12), reason: 'every tip comes up');
    });

    testWidgets('without reasons there is no reasons box', (t) async {
      await start(t, reasons: []);
      await tapKey(t, 'sos');
      expect(key('sosReasonsBox'), findsNothing);
      expect(find.text(en('sos.reasons')), findsNothing);
      expect(key('sosTipsBox'), findsOneWidget);
    });

    testWidgets('breathes in 4 s, holds 4 s, breathes out 6 s; the ring and the time left count 3 minutes down '
        '(sosTick)', (t) async {
      await start(t);
      await tapKey(t, 'sos');
      Future<void> at(int ms) async {
        clock = now + ms;
        await t.pump(const Duration(milliseconds: 250));
      }

      const words = {
        3999: 'sos.in', 4000: 'sos.hold', 7999: 'sos.hold', 8000: 'sos.out', 13999: 'sos.out', 14000: 'sos.in',
        65500: 'sos.out', 70000: 'sos.in', //
      };
      for (final MapEntry(key: ms, value: word) in words.entries) {
        await at(ms);
        expect(textOf(t, 'breathWord'), en(word), reason: '$ms ms');
      }
      await at(65500);
      expect(textOf(t, 'sosLeft'), en('sos.left', {'time': '1:55'}));
      expect(ring(t), closeTo(115 / 180, 1e-9));
      await at(179999);
      expect(textOf(t, 'sosLeft'), en('sos.left', {'time': '0:01'}));
      await at(180000);
      expect(textOf(t, 'sosLeft'), en('sos.finished'));
      expect(ring(t), 0);
      await at(600000);
      expect(textOf(t, 'sosLeft'), en('sos.finished'));
    });

    test('the ring is drawn from the top, and at the end keeps the dot the web leaves there (a round cap on a dash '
        'of length 0)', () {
      const mint = Color(0xFF9FE4FF), track = Color.fromRGBO(159, 228, 255, .24);
      void Function(Canvas) ring(double shown) => (c) => SosRingPainter(shown: shown).paint(c, const Size(100, 100));
      expect(ring(.5), paints..circle(x: 50, y: 50, radius: 48, color: track)..arc(color: mint));
      expect(ring(0),
          paints..circle(x: 50, y: 50, radius: 48, color: track)..circle(x: 50, y: 2, radius: .8, color: mint));
      expect(ring(0), isNot(paints..arc()));
    });

    testWidgets('the ball grows in 4 s, stays 4 s and shrinks in 6 s (@keyframes br); with less motion it stays '
        'at .85', (t) async {
      await start(t, motion: true);
      await tapKey(t, 'sos');
      double scale() => rect(t, 'ball').width / (237.6 * .86);
      final ease = Curves.easeInOut.transform;
      expect(scale(), closeTo(.62, .002));
      await t.pump(const Duration(seconds: 1)); // eased: slow at first
      expect(scale(), closeTo(.62 + .38 * ease(1 / (14 * .286)), .002));
      await t.pump(const Duration(seconds: 4)); // 5 s
      expect(scale(), closeTo(1, .002));
      await t.pump(const Duration(seconds: 5)); // 10 s
      expect(scale(), closeTo(1 - .38 * ease((10 / 14 - .571) / (1 - .571)), .002));
      await t.pump(const Duration(seconds: 4)); // 14 s: again
      expect(scale(), closeTo(.62, .002));
      await tapKey(t, 'sosClose');
      await t.pumpAndSettle();

      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      await tapKey(t, 'sos');
      expect(scale(), closeTo(.85, .002));
      await t.pump(const Duration(seconds: 2));
      expect(scale(), closeTo(.85, .002));
    });

    testWidgets('"I held on" saves a craving beaten now and asks what set it off; a picked trigger is saved, with '
        'thanks (askTrigger)', (t) async {
      final store = await start(t);
      final before = store.events.length;
      await tapKey(t, 'sos');
      clock = now + 30000;
      await tapKey(t, 'sosDone');
      expect(find.text(en('sos.title')), findsNothing, reason: 'the craving screen closed');
      expect(store.events, hasLength(before + 1));
      final ev = store.events.last;
      expect([ev.type, ev.at, ev.trigger, ev.count], ['craving', now + 30000, null, null]);
      expect(find.text(en('trig.q')), findsOneWidget);
      expect(textOf(t, 'trigT').replaceAll('\n', ' '), en('sos.win'));
      for (final id in triggers) {
        expect(key('trig-$id'), findsOneWidget);
      }
      await tapKey(t, 'trig-stress');
      expect(key('trigDlg'), findsNothing);
      expect(store.events, hasLength(before + 1));
      expect([store.events.last.id, store.events.last.trigger], [ev.id, 'stress']);
      expect(find.text(en('trig.saved')), findsOneWidget);
      expect((savedState()['events']! as List).last,
          {'id': ev.id, 'type': 'craving', 'at': now + 30000, 'trigger': 'stress'});
      await t.pump(const Duration(seconds: 4));
    });

    testWidgets('Skip closes the trigger window and the craving stays without a trigger', (t) async {
      final store = await start(t);
      await tapKey(t, 'sos');
      await tapKey(t, 'sosDone');
      await tapKey(t, 'trigSkip');
      expect(key('trigDlg'), findsNothing);
      expect([store.events.last.type, store.events.last.trigger], ['craving', null]);
      expect(find.text(en('trig.saved')), findsNothing);
      expect((savedState()['events']! as List).last, {'id': store.events.last.id, 'type': 'craving', 'at': now});
    });

    testWidgets('"I smoked" closes the screen and opens the slip window', (t) async {
      final store = await start(t);
      final before = store.events.length;
      await tapKey(t, 'sos');
      await tapKey(t, 'sosSmoked');
      expect(find.text(en('sos.title')), findsNothing);
      expect(find.text(en('slip.title')), findsOneWidget);
      expect(store.events, hasLength(before), reason: 'nothing is saved before the slip window');
    });

    testWidgets('the × and Back close the screen, Back closes the trigger window; closing saves nothing',
        (t) async {
      final store = await start(t);
      final nav = NafasScope.of(t.element(find.byType(Shell))).nav;
      final before = store.events.length;
      await tapKey(t, 'sos');
      await tapKey(t, 'sosClose');
      expect(key('sosScreen'), findsNothing);
      await tapKey(t, 'sos');
      await back(t);
      expect(key('sosScreen'), findsNothing);
      expect(find.byType(TodayPage), findsOneWidget);
      expect(nav.stack, ['home']);
      expect(store.events, hasLength(before));
      await tapKey(t, 'sos');
      await tapKey(t, 'sosDone');
      await back(t);
      expect(key('trigDlg'), findsNothing);
      expect(store.events, hasLength(before + 1));
      expect(store.events.last.trigger, isNull);
    });

    testWidgets('lays out as the web screen at 360 dp; the buttons stay at the bottom until the end '
        '(position: sticky)', (t) async {
      await start(t);
      await openFixed(t);
      near(rect(t, 'sosT'), [18, 44, 268, 33.6]);
      near(rect(t, 'sosSub'), [18, 85.6, 268, 49.6]);
      near(rect(t, 'sosClose'), [298, 44, 44, 44]);
      near(rect(t, 'breath'), [61.2, 161.2, 237.6, 237.6]);
      expect(rect(t, 'breath').width, closeTo(237.6, 1e-9), reason: 'min(66vw, 290px)');
      near(rect(t, 'ball'), [93.2, 193.1, 173.7, 173.7]);
      expect(rect(t, 'ball').width, closeTo(173.7, .1), reason: 'inset 7 %, at .85 with less motion');
      near(rect(t, 'breathWord'), [111.9, 266.5, 136.2, 27]);
      near(rect(t, 'sosLeft'), [18, 416.8, 324, 22]);
      near(rect(t, 'sosReasonsBox'), [18, 456.8, 324, 157.8]);
      near(rect(t, 'reason-0'), [35, 501.6, 96.5, 44]);
      near(rect(t, 'reason-1'), [139.5, 501.6, 112.5, 44]);
      near(rect(t, 'reason-2'), [35, 553.6, 107.1, 44]);
      near(rect(t, 'sosTipsBox'), [18, 632.6, 324, 197.8], tol: 1.5);
      near(rect(t, 'tip-3'), [55, 677.5, 270, 24.8], tol: 1.5);
      near(rect(t, 'tip-8'), [55, 708.3, 270, 49.6], tol: 1.5);
      near(rect(t, 'tip-9'), [55, 763.9, 270, 49.6], tol: 2);
      expect(rect(t, 'tipDot-3').topLeft - rect(t, 'tip-3').topLeft, const Offset(-17, 9),
          reason: "Chromium's disc: 17 px before the words, level with the first line");
      expect(rect(t, 'tipDot-3').size, const Size.square(5));
      near(rect(t, 'sosAct'), [18, 648, 324, 152]);
      near(rect(t, 'sosDone'), [18, 658, 324, 56]);
      near(rect(t, 'sosSmoked'), [18, 724, 324, 48]);
      expect(sosScroll(t).maxScrollExtent, closeTo(224.5, 2.5));
      sosScroll(t).jumpTo(100);
      await t.pump();
      near(rect(t, 'sosAct'), [18, 648, 324, 152], reason: 'held at the bottom');
      near(rect(t, 'sosTipsBox'), [18, 532.6, 324, 197.8], tol: 1.5);
      sosScroll(t).jumpTo(sosScroll(t).maxScrollExtent);
      await t.pump();
      near(rect(t, 'sosAct'), [18, 624.5, 324, 152], tol: 1.5, reason: 'its own place at the end');
      expect(rect(t, 'sosT').top, 44 - sosScroll(t).maxScrollExtent);
      // A tap on the held buttons reaches them, not the tips under their place.
      sosScroll(t).jumpTo(0);
      await t.pump();
      await tapKey(t, 'sosSmoked');
      expect(find.text(en('slip.title')), findsOneWidget);
    });

    testWidgets('right to left in Arabic: the × on the left, the dots on the right', (t) async {
      await start(t, lang: 'ar');
      await openFixed(t);
      near(rect(t, 'sosClose'), [18, 44, 44, 44]);
      expect(rect(t, 'sosT').right, closeTo(342, .5));
      expect(rect(t, 'sosT').height, closeTo(51.2, .5));
      expect(rect(t, 'sosSub').top, closeTo(103.2, 1));
      near(rect(t, 'breath'), [61.2, 154, 237.6, 237.6], tol: 1);
      expect(rect(t, 'breathWord').height, closeTo(41, 1), reason: 'line-height normal with Noto Kufi Arabic');
      near(rect(t, 'sosLeft'), [18, 409.6, 324, 34]);
      near(rect(t, 'sosReasonsBox'), [18, 461.6, 324, 115.2]);
      near(rect(t, 'reason-0'), [257.9, 515.8, 67.1, 44], tol: 1.5);
      near(rect(t, 'sosTipsBox'), [18, 594.8, 324, 157.6], tol: 2);
      near(rect(t, 'tip-3'), [35, 649, 270, 24.8], tol: 2);
      expect(rect(t, 'tipDot-3').topLeft - rect(t, 'tip-3').topRight, const Offset(12, 9), reason: 'mirrored');
    });

    testWidgets('German at 360 dp: the long tips take two lines', (t) async {
      await start(t, lang: 'de');
      await openFixed(t);
      near(rect(t, 'breathWord'), [115.8, 266.5, 128.4, 27]);
      near(rect(t, 'sosTipsBox'), [18, 632.6, 324, 222.6], tol: 2);
      near(rect(t, 'tip-3'), [55, 677.5, 270, 49.6], tol: 1.5);
      near(rect(t, 'tip-9'), [55, 788.7, 270, 49.6], tol: 2.5);
      expect(sosScroll(t).maxScrollExtent, closeTo(1049.3 - 800, 3));
    });
  });

  group('trigger window', () {
    testWidgets('lays out as the web window (centred between the bars: 2 px lower)', (t) async {
      await start(t);
      await tapKey(t, 'sos');
      await tapKey(t, 'sosDone');
      final card = find.descendant(of: find.byType(NDialog), matching: find.byType(DecoratedBox)).first;
      near(t.getRect(card), [19, 169.7, 322, 464.7]);
      near(rect(t, 'winI'), [152, 191.7, 56, 56]);
      near(rect(t, 'trigT'), [41, 261.7, 278, 39.9]);
      expect(textOf(t, 'trigT'), 'Well done! One more\ncraving beaten.', reason: 'balanced, as text-wrap: balance');
      near(rect(t, 'trigQ'), [41, 315.5, 278, 24.8]);
      near(rect(t, 'trig-coffee'), [41, 354.3, 103.2, 44]);
      near(rect(t, 'trig-meal'), [152.2, 354.3, 138.4, 44]);
      near(rect(t, 'trig-stress'), [41, 406.3, 98.4, 44]);
      near(rect(t, 'trig-morning'), [153, 510.3, 127, 44]);
      near(box(t, 'trigSkip'), [152.4, 568.3, 55.1, 44]);
    });

    testWidgets('German and Arabic', (t) async {
      await start(t, lang: 'de');
      await openFixed(t);
      await tapKey(t, 'sosDone');
      var card = find.descendant(of: find.byType(NDialog), matching: find.byType(DecoratedBox)).first;
      near(t.getRect(card), [19, 143.7, 322, 516.7]);
      near(box(t, 'trigSkip'), [119.2, 594.3, 121.6, 44]);
      await back(t);

      await t.pumpWidget(const SizedBox());
      await start(t, lang: 'ar');
      await openFixed(t);
      await tapKey(t, 'sosDone');
      card = find.descendant(of: find.byType(NDialog), matching: find.byType(DecoratedBox)).first;
      near(t.getRect(card), [19, 174.4, 322, 455.2]);
      expect(rect(t, 'trigT').height, closeTo(30.4, 1));
    });
  });

  group('celebrations', () {
    testWidgets('what was reached since it was last seen is celebrated 900 ms after the app opens: the newest, and '
        'how many more (checkUnlocks)', (t) async {
      final store = await start(t, seen: allBut(['h48', 'h72']));
      await t.pump(const Duration(milliseconds: 880));
      expect(key('party'), findsNothing);
      await t.pump(const Duration(milliseconds: 20));
      await t.pump();
      expect(key('party'), findsOneWidget);
      expect(textOf(t, 'partyT'), en('party.title'));
      expect(textOf(t, 'partyBig'), en('ms.h72'));
      expect(textOf(t, 'partyS'), en('ms.h72.t'));
      expect(textOf(t, 'partyMore'), en('home.more', {'n': '1'}));
      expect(t.widget<PartyPicture>(find.byType(PartyPicture)).art.kind, PartyArtKind.ring);
      const reached = ['m20', 'h12', 'h48', 'h72', 'd1', 'd3', 'r1'];
      expect(store.profile!.seen, reached, reason: 'seen becomes all that is reached now');
      expect((savedState()['profile']! as Map)['seen'], reached);
    });

    testWidgets('a badge shows its medal, with nothing under its name', (t) async {
      await start(t, seen: allBut(['d3']));
      await t.pump(const Duration(milliseconds: 900));
      await t.pump();
      expect(textOf(t, 'partyBig'), en('bd.d3'));
      expect(key('partyS'), findsNothing);
      expect(key('partyMore'), findsNothing);
      final art = t.widget<PartyPicture>(find.byType(PartyPicture)).art;
      expect([art.kind, art.badge?.id], [PartyArtKind.medal, 'd3']);
    });

    test("a medal's number: days as they are, cigarettes in thousands from 1000, cravings with ×", () {
      String label(String id) => medalLabel(badgeDefs.firstWhere((b) => b.id == id));
      expect([label('d3'), label('d365'), label('c500'), label('c1000'), label('c5000'), label('r1'), label('r50')],
          ['3', '365', '500', '1k', '5k', '×1', '×50']);
    });

    testWidgets('"Keep going" and Back close it; it does not come again', (t) async {
      await start(t, seen: allBut(['h72']));
      await t.pump(const Duration(milliseconds: 900));
      await t.pump();
      expect(t.getSemantics(key('partyGo')), isSemantics(label: en('party.go'), isButton: true));
      await tapKey(t, 'partyGo');
      expect(key('party'), findsNothing);
      await t.pump(const Duration(seconds: 6));
      expect(key('party'), findsNothing);
      await t.pumpWidget(const SizedBox());

      await start(t, seen: allBut(['h72']));
      await t.pump(const Duration(milliseconds: 900));
      await t.pump();
      await back(t);
      expect(key('party'), findsNothing);
      expect(find.byType(TodayPage), findsOneWidget);
      await t.pump(const Duration(seconds: 6));
      expect(key('party'), findsNothing);
    });

    testWidgets('what is reached while the app is open comes at the next check, every 5 s', (t) async {
      // 20 minutes are reached 2 s after the app opens.
      final store = await start(t, seen: [], events: false, quitAt: now - 20 * minute + 2000);
      await t.pump(const Duration(milliseconds: 900));
      await t.pump();
      expect(key('party'), findsNothing, reason: 'nothing reached yet');
      clock = now + 3000;
      await t.pump(const Duration(milliseconds: 4000)); // 4.9 s
      expect(key('party'), findsNothing);
      await t.pump(const Duration(milliseconds: 100)); // 5 s
      await t.pump();
      expect(textOf(t, 'partyBig'), en('ms.m20'));
      expect(store.profile!.seen, ['m20']);
    });

    testWidgets('nothing is celebrated over the craving screen or a window; it comes at the next check after',
        (t) async {
      await start(t, seen: allBut(['h72']));
      await tapKey(t, 'sos');
      await t.pump(const Duration(milliseconds: 1000));
      expect(key('party'), findsNothing);
      await tapKey(t, 'sosClose');
      openSlip(t.element(find.byType(TodayPage)));
      await t.pump();
      await t.pump(const Duration(milliseconds: 4100)); // the 5 s check, with the slip window open
      expect(key('party'), findsNothing);
      await tapKey(t, 'slipCancel');
      await t.pump(const Duration(seconds: 5));
      await t.pump();
      expect(textOf(t, 'partyBig'), en('ms.h72'));
    });

    testWidgets('a badge the craving earned is celebrated 400 ms after the trigger window closes', (t) async {
      final store = await start(t, seen: allBut(['r1']), events: false);
      await tapKey(t, 'sos');
      await tapKey(t, 'sosDone');
      await tapKey(t, 'trigSkip');
      await t.pump(const Duration(milliseconds: 390));
      expect(key('party'), findsNothing);
      await t.pump(const Duration(milliseconds: 10));
      await t.pump();
      expect(textOf(t, 'partyBig'), en('bd.r1'));
      expect(store.profile!.seen, contains('r1'));
    });

    testWidgets('confetti: 64 pieces that fall once; a buzz; with less motion no confetti', (t) async {
      final calls = <MethodCall>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        calls.add(c);
        return null;
      });
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await start(t, seen: allBut(['h72']), motion: true);
      await t.pump(const Duration(milliseconds: 900));
      await t.pump();
      final pieces = (t.widget<CustomPaint>(key('confetti')).painter! as ConfettiPainter).pieces;
      expect(pieces, hasLength(64));
      const colours = [Color(0xFF9FE4FF), Color(0xFFFFFFFF), Color(0xFF5B8CFF), Color(0xFFFFD84D), Color(0xFFFF7262)];
      for (var i = 0; i < 64; i++) {
        final p = pieces[i];
        expect(p.color, colours[i % 5]);
        expect(p.left, inInclusiveRange(0, 1));
        expect(p.fall.inMilliseconds, inInclusiveRange(2400, 4600));
        expect(p.delay.inMilliseconds, inInclusiveRange(0, 700));
      }
      expect([for (final c in calls) if (c.method == 'HapticFeedback.vibrate') c.arguments],
          ['HapticFeedbackType.mediumImpact']);
      await t.pump(const Duration(milliseconds: 5400));
      await t.pumpAndSettle(); // nothing moves any more
      await tapKey(t, 'partyGo');
      await t.pumpAndSettle();
      await t.pumpWidget(const SizedBox());

      await start(t, seen: allBut(['h72']));
      await t.pump(const Duration(milliseconds: 900));
      await t.pump();
      expect(key('party'), findsOneWidget);
      expect(key('confetti'), findsNothing);
    });

    testWidgets('lays out as the web celebration: lower than the middle, as the web app placed it', (t) async {
      await start(t, seen: allBut(['h48', 'h72']));
      await t.pump(const Duration(milliseconds: 900));
      await t.pump();
      near(rect(t, 'partyIn'), [18, 250.9, 324, 453.5], tol: 1.5);
      near(rect(t, 'partyArt'), [114, 278.9, 132, 139.8]);
      expect(rect(t, 'partyArt').height, closeTo(139.8, .01), reason: 'the line under an inline SVG');
      near(rect(t, 'partyT'), [52.9, 430.7, 254.2, 31.5]);
      near(rect(t, 'partyBig'), [105, 474.2, 149.9, 37.8]);
      expect([rect(t, 'partyS').top, rect(t, 'partyS').height, rect(t, 'partyS').center.dx],
          [closeTo(524, 1), closeTo(49.6, .5), closeTo(180, .5)]);
      near(rect(t, 'partyMore'), [151.2, 585.6, 57.6, 24.8]);
      near(rect(t, 'partyGo'), [93.2, 628.4, 173.6, 54]);
      await tapKey(t, 'partyGo');
      await t.pumpWidget(const SizedBox());

      await start(t, seen: allBut(['d3']));
      await t.pump(const Duration(milliseconds: 900));
      await t.pump();
      near(rect(t, 'partyIn'), [18, 324.7, 324, 355.1], tol: 1.5);
      near(rect(t, 'partyBig'), [124.7, 548, 110.5, 37.8]);
      near(rect(t, 'partyGo'), [93.2, 603.8, 173.6, 54]);
      await tapKey(t, 'partyGo');
      await t.pumpWidget(const SizedBox());

      await start(t, lang: 'ar', seen: allBut(['h48', 'h72']));
      await t.pump(const Duration(milliseconds: 900));
      await t.pump();
      near(rect(t, 'partyIn'), [18, 242.3, 324, 465], tol: 1.5);
      expect([rect(t, 'partyT').top, rect(t, 'partyT').height], [closeTo(422, 1), closeTo(48, .5)]);
      expect([rect(t, 'partyBig').top, rect(t, 'partyBig').height], [closeTo(482, 1), closeTo(57.6, .5)]);
      near(rect(t, 'partyGo'), [93.2, 631.2, 173.6, 54], tol: 1.5);
    });

    testWidgets('the celebration after the promise: day one starts now (party.start, the sun)', (t) async {
      await start(t);
      openParty(t.element(find.byType(TodayPage)),
          title: en('party.start'), sub: en('party.startSub'), art: const PartyArt.sun());
      await t.pump();
      await t.pump();
      expect(key('partyBig'), findsNothing);
      expect(textOf(t, 'partyT'), 'Day one\nstarts now', reason: 'balanced, as text-wrap: balance');
      near(rect(t, 'partyIn'), [18, 292.2, 324, 398.4], tol: 1.5);
      expect([rect(t, 'partyT').top, rect(t, 'partyT').height], [closeTo(472, 1.5), closeTo(63, 1.01)]);
      expect([rect(t, 'partyS').top, rect(t, 'partyS').height], [closeTo(547, 1), closeTo(49.6, .5)]);
      near(rect(t, 'partyGo'), [93.2, 614.6, 173.6, 54], tol: 1.5);
    });
  });
}
