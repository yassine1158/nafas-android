// Health (js/features/health.js, css/health.css) and the withdrawal symptoms page (#symptoms). Places and
// sizes come from the web app at 360 x 800 with the same state and clock (shots11.py). Flutter rounds each
// line of text to a whole pixel, so boxes further down a page are compared with their own card's top.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/core/core.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/health.dart';
import 'package:nafas/ui/icons.dart';
import 'package:nafas/ui/scope.dart';
import 'package:nafas/ui/shell.dart';
import 'package:nafas/ui/theme.dart';

import '../test_screens/fonts.dart';
import '../test_screens/temp_dir.dart';
import '../test_screens/today_states.dart';

late I18n i18n;
late Formats formats;

String en(String key, [Map<String, Object?>? vars]) => i18n.t('en', key, vars);

const firstYear = ['m20', 'h12', 'h48', 'h72', 'w2', 'mo3', 'mo9', 'y1'];
const symptoms = ['irritable', 'sleep', 'hunger', 'cough', 'focus', 'mood'];

void main() {
  late Directory dir;
  setUpAll(() async {
    WidgetController.hitTestWarningShouldBeFatal = true;
    await loadAppFonts();
    i18n = await I18n.load();
    formats = await Formats.load();
  });
  setUp(() => dir = Directory.systemTemp.createTempSync('nafas_health'));
  tearDown(() => deleteTestDir(dir));

  Finder key(String k) => find.byKey(Key(k));

  /// The app on a phone [width] dp wide with the web screenshots' system bars, in [kind]'s state, on Health.
  /// The time is [clock] when given (it may move on), else [now].
  Future<void> start(WidgetTester t, String kind, {String lang = 'en', int Function()? clock, double width = 360}) async {
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = Size(width * 2, 1600);
    t.view.padding = const FakeViewPadding(top: 56, bottom: 48);
    t.view.viewPadding = const FakeViewPadding(top: 56, bottom: 48);
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(() {
      t.view.reset();
      t.platformDispatcher.clearAccessibilityFeaturesTestValue();
    });
    final (store, photos) = (await t.runAsync(() async {
      final s = await LocalStore.open(dir);
      await s.setItem('nafas.v1', state(kind, lang: lang));
      return (s, await PhotoStore.open(dir, s));
    }))!;
    await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, clock: clock ?? () => now));
    await t.pump();
    await t.tap(key('tab-health'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
  }

  String textOf(WidgetTester t, String k) => t
      .renderObject<RenderParagraph>(find.descendant(of: key(k), matching: find.byType(RichText)).first)
      .text
      .toPlainText();
  Rect rect(WidgetTester t, String k) => t.getRect(key(k));
  Rect textRect(WidgetTester t, String s) => t.getRect(find.text(s));
  ScrollPosition scroll(WidgetTester t) => t.state<ScrollableState>(find.byType(Scrollable).first).position;

  /// Where [k] is on the whole page (as the web app's measures, scroll added).
  Rect onPage(WidgetTester t, String k) => rect(t, k).translate(0, scroll(t).pixels);

  /// Where [k] is from the top left of [of].
  Rect within(WidgetTester t, String k, String of) => rect(t, k).shift(-rect(t, of).topLeft);

  /// [r] is the web app's box (x, y, w, h) to within [tol] px.
  void near(Rect r, List<double> web, {double tol = 1, String? reason}) {
    expect([r.left, r.top, r.width, r.height], [for (final v in web) closeTo(v, tol)], reason: reason);
  }

  /// Scrolls [k] into view; the page builds what is far below only when it comes near.
  Future<void> scrollTo(WidgetTester t, String k) async {
    if (key(k).evaluate().isEmpty) {
      scroll(t).jumpTo(0);
      await t.pump();
    }
    if (key(k).evaluate().isEmpty) await t.scrollUntilVisible(key(k), 300, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(key(k));
    await t.pump();
  }

  double ringShown(WidgetTester t) => (t.widget<CustomPaint>(key('ring')).painter! as MilestoneRingPainter).shown;

  test("the health note says it isn't a doctor's advice", () {
    expect(en('health.note'), "General information from WHO and NHS. It doesn't replace a doctor's advice.");
  });

  group('health', () {
    testWidgets('shows how much of the first year is behind you, how many milestones are reached and the next '
        'step (renderHealth)', (t) async {
      await start(t, 'started');
      final r = recovery(now - quit);
      expect([r.done, r.total], [4, 8]);
      expect(find.text(en('health.title')), findsOneWidget);
      expect(find.text(en('health.sub')), findsOneWidget);
      expect(textOf(t, 'recN'), '50%');
      expect(textOf(t, 'recL'), '${en('health.recovery')} · ${en('prog.earned', {'n': 4, 'total': 8})}');
      expect(textOf(t, 'recNext'), en('home.next', {'time': '10 d 18 h'}));
      expect(rect(t, 'recFill').width / rect(t, 'recBar').width, closeTo(r.fraction, 1e-9));
      expect((t.widget<CustomPaint>(key('lungs')).painter! as LungsPainter).fraction, r.fraction);
    });

    test('the air in the lungs rises from the bottom of the lobes (178) to their top (44) with the share', () {
      expect([LungsPainter.level(0), LungsPainter.level(1), LungsPainter.level(.502465)], [178, 44, 110.7]);
      void Function(Canvas) lungs(double f) => (c) => LungsPainter(fraction: f).paint(c, const Size(200, 190));
      expect(
        lungs(.502465),
        paints
          ..path(color: const Color.fromRGBO(255, 255, 255, .07))
          ..path(color: const Color.fromRGBO(255, 255, 255, .28), style: PaintingStyle.stroke)
          ..clipPath()
          ..path(includes: [const Offset(60, 113), const Offset(140, 185)], excludes: [const Offset(60, 107)])
          ..path(color: const Color.fromRGBO(4, 40, 36, .45), strokeWidth: 3)
          ..path(color: const Color(0xFFEAFAF6), strokeWidth: 7),
      );
    });

    test('the air is lightest at the crest of its wave and darker down to the bottom (gLung over the air\'s own '
        'box, from 190 up to the level less 2.5)', () async {
      final rec = ui.PictureRecorder();
      const LungsPainter(fraction: .502465).paint(Canvas(rec), const Size(200, 190));
      final image = await rec.endRecording().toImage(200, 190);
      final px = (await image.toByteData())!;
      image.dispose();
      int red(int x, int y) => px.getUint8((y * 200 + x) * 4);
      // From #3aa0ff at 190 to #c4f1ff at 108.2: red 58 to 196, sampled at the pixels' middles.
      double expected(int y) => 58 + 138 * (190 - (y + .5)) / (190 - 108.2);
      expect(red(85, 115), closeTo(expected(115), 4));
      expect(red(35, 150), closeTo(expected(150), 4));
    });

    testWidgets('each milestone says when, what changes and the source: a tick once reached, a ring and the '
        'share for the next one, a bar for the ones to come', (t) async {
      await start(t, 'started');
      for (final id in ['m20', 'h12', 'h48', 'h72']) {
        await scrollTo(t, 'ms-$id');
        expect((t.widget<DecoratedBox>(key('card-$id')).decoration as BoxDecoration).border,
            Border.all(color: NafasColors.light.line));
        expect(textOf(t, 'title-$id'), en('ms.$id'));
        expect(textOf(t, 'text-$id'), en('ms.$id.t'));
        expect(textOf(t, 'st-$id'), en('health.done'));
        expect(key('tick-$id'), findsOneWidget);
        expect(key('bar-$id'), findsNothing);
      }
      expect(textOf(t, 'src-h48'), en('health.src', {'src': 'NHS'}));
      await scrollTo(t, 'ms-w2');
      expect(textOf(t, 'st-w2'), en('health.in', {'time': '10 d 18 h'}));
      expect(textOf(t, 'src-w2'), en('health.src', {'src': 'WHO'}));
      expect(textOf(t, 'nodePct'), '1%', reason: 'floor of 1.97 %: 5 h 12 min 30 s of the 264 h from 72 h to 2 weeks');
      expect(ringShown(t), .02, reason: 'at least 2 % of the ring');
      expect(rect(t, 'barFill-w2').width / rect(t, 'bar-w2').width, closeTo((now - quit) / (20160 * kMin), 1e-9));
      Border? border(String id) => (t.widget<DecoratedBox>(key('card-$id')).decoration as BoxDecoration).border as Border?;
      final c = NafasColors.light;
      expect(border('w2'), Border.all(color: c.teal2, width: 2), reason: 'a 1 px teal2 border and 1 px teal2 ring');
      for (final (id, time) in [
        ('mo3', '2 months'), ('mo9', '8 months'), ('y1', '11 months'), ('y5', '4 years'), ('y10', '9 years'), //
        ('y15', '14 years'),
      ]) {
        await scrollTo(t, 'ms-$id');
        expect(textOf(t, 'st-$id'), en('health.in', {'time': time}));
        expect(key('tick-$id'), findsNothing);
        expect(key('bar-$id'), findsOneWidget);
      }
      expect(key('ring'), findsOneWidget);
      await scrollTo(t, 'healthNote');
      expect(textOf(t, 'healthNote'), en('health.note'));
    });

    testWidgets('before the start every time counts from the quit date, and the first milestone is next', (t) async {
      await start(t, 'soon');
      expect(textOf(t, 'recN'), '0%');
      expect(textOf(t, 'recL'), '${en('health.recovery')} · ${en('prog.earned', {'n': 0, 'total': 8})}');
      expect(textOf(t, 'recNext'), en('home.next', {'time': '2 d 3 h'}));
      expect(rect(t, 'recFill').width, 0);
      await scrollTo(t, 'ms-m20');
      expect(textOf(t, 'st-m20'), en('health.in', {'time': '2 d 3 h'}));
      expect(textOf(t, 'nodePct'), '0%');
      expect(ringShown(t), .02);
      for (final (id, time) in [
        ('h12', '2 d 15 h'), ('h48', '4 d 3 h'), ('h72', '5 d 3 h'), ('w2', '16 d 3 h'), ('mo3', '3 months'), //
        ('y1', '12 months'), ('y5', '5 years'), ('y10', '9 years'),
      ]) {
        await scrollTo(t, 'ms-$id');
        expect(textOf(t, 'st-$id'), en('health.in', {'time': time}));
        expect(rect(t, 'barFill-$id').width, 0);
      }
    });

    testWidgets('after 15 years every milestone is reached', (t) async {
      await start(t, 'long');
      expect(textOf(t, 'recN'), '100%');
      expect(textOf(t, 'recL'), '${en('health.recovery')} · ${en('prog.earned', {'n': 8, 'total': 8})}');
      expect(textOf(t, 'recNext'), en('home.allDone'));
      expect(rect(t, 'recFill').width, rect(t, 'recBar').width);
      for (final m in milestoneDefs) {
        await scrollTo(t, 'ms-${m.id}');
        expect(textOf(t, 'st-${m.id}'), en('health.done'));
        expect(key('tick-${m.id}'), findsOneWidget);
        expect(key('bar-${m.id}'), findsNothing);
      }
      expect(key('ring'), findsNothing);
    });

    testWidgets('counts again every 15 s while it is on screen', (t) async {
      var clock = now;
      await start(t, 'started', clock: () => clock);
      clock += 2 * hour;
      await t.pump(const Duration(seconds: 14));
      expect(textOf(t, 'recNext'), en('home.next', {'time': '10 d 18 h'}));
      await t.pump(const Duration(seconds: 1));
      expect(textOf(t, 'recNext'), en('home.next', {'time': '10 d 16 h'}));
    });

    testWidgets('the card "What you may feel" opens the symptoms, and Back returns to Health', (t) async {
      await start(t, 'started');
      expect(textOf(t, 'symLink'), contains(en('sym.title')));
      await t.tap(key('symLink'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      final nav = NafasScope.read(t.element(find.byType(Shell))).nav;
      expect(nav.current, 'symptoms');
      expect(find.byType(SymptomsPage), findsOneWidget);
      expect(textOf(t, 'symSub'), en('sym.sub'));
      for (final s in symptoms) {
        await scrollTo(t, 'sym-$s');
        expect(find.descendant(of: key('sym-$s'), matching: find.text(en('sym.$s'))), findsOneWidget);
        expect(find.descendant(of: key('sym-$s'), matching: find.text(en('sym.$s.t'))), findsOneWidget);
      }
      await scrollTo(t, 'symNote');
      expect(textOf(t, 'symNote'), '${en('sym.note')} · NHS');
      await t.tap(key('back'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      expect(nav.current, 'health');
    });

    testWidgets('lays out as the web page at 360 dp', (t) async {
      await start(t, 'started');
      near(textRect(t, en('health.title')), [18, 84, 324, 31.5], tol: .6);
      near(textRect(t, en('health.sub')), [18, 123.5, 324, 24.8], tol: .8);
      near(rect(t, 'lungs'), [46.8, 166.3, 266.4, 253.1], tol: 1);
      near(rect(t, 'recN'), [18, 437.4, 324, 48], tol: 1);
      near(rect(t, 'recL'), [18, 493.4, 324, 24.8], tol: 1.2);
      near(rect(t, 'recBar'), [18, 526.2, 324, 10], tol: 1.2);
      near(rect(t, 'recNext'), [18, 544.2, 324, 21.7], tol: 1.5);
      expect(t.widget<Text>(key('recN')).style!.color, const Color(0xFF9FE4FF));

      await scrollTo(t, 'symLink');
      near(onPage(t, 'symLink'), [18, 643.8, 324, 112.9], tol: 1.5);
      Rect part(String k) =>
          t.getRect(find.descendant(of: key('symLink'), matching: key(k))).shift(-rect(t, 'symLink').topLeft);
      near(part('linkIcon'), [17, 36.5, 40, 40], tol: 1);
      near(part('linkGo'), [287, 46.5, 20, 20], tol: 1);
      expect(t.widget<Svg>(find.descendant(of: key('symLink'), matching: key('linkGo'))).mirror, isTrue);

      await scrollTo(t, 'ms-m20');
      final list = onPage(t, 'msList').top;
      expect(list, closeTo(770.7, 2.5));
      near(onPage(t, 'ms-m20'), [18, list, 324, 143.4], tol: 1);
      near(within(t, 'node-m20', 'ms-m20'), [0, 13, 44, 44], tol: .01);
      near(within(t, 'tick-m20', 'node-m20'), [2, 2, 44, 44], tol: .01);
      near(within(t, 'card-m20', 'ms-m20'), [58, 7, 266, 129.4], tol: 1);
      near(within(t, 'title-m20', 'card-m20'), [17, 15, 100.6, 18.9], tol: 1);
      near(within(t, 'st-m20', 'card-m20'), [193.5, 15, 55.5, 21.7], tol: 1);
      near(within(t, 'text-m20', 'card-m20'), [17, 40.7, 232, 49.6], tol: 1);
      near(within(t, 'src-m20', 'card-m20'), [17, 94.3, 232, 20.1], tol: 1.5);

      await scrollTo(t, 'ms-w2');
      near(within(t, 'node-w2', 'ms-w2'), [0, 13, 44, 44], tol: .01);
      near(within(t, 'nodePct', 'node-w2'), [14.1, 14.5, 15.8, 15], tol: .6);
      near(within(t, 'card-w2', 'ms-w2'), [58, 7, 266, 145.4], tol: 1.5);
      near(within(t, 'st-w2', 'card-w2'), [179, 15, 70, 21.7], tol: 1);
      near(within(t, 'bar-w2', 'card-w2'), [17, 100.3, 232, 6], tol: 1.2);
      near(within(t, 'src-w2', 'card-w2'), [17, 110.3, 232, 20.1], tol: 1.5);
      // The line through the nodes: 2 px at 21 px from the start, from 22 px below the list's top.
      near(within(t, 'tlLine', 'msList'), [21, 22, 2, rect(t, 'msList').height - 44], tol: .01);

      await scrollTo(t, 'healthNote');
      final note = onPage(t, 'healthNote');
      expect(note.top - onPage(t, 'msList').bottom, closeTo(14, .01));
      near(note, [18, note.top, 324, 44], tol: .5); // two lines
    });

    testWidgets('lays out right to left in Arabic: the nodes on the right, the tick 2 px left of its node as '
        'the web draws it', (t) async {
      await start(t, 'started', lang: 'ar');
      expect(textOf(t, 'recN'), '50\u200e%\u200e');
      expect(rect(t, 'recFill').right, rect(t, 'recBar').right, reason: 'the bar fills from the right');
      await scrollTo(t, 'ms-m20');
      expect([rect(t, 'node-m20').left, rect(t, 'node-m20').width], [298, 44]);
      near(within(t, 'tick-m20', 'node-m20'), [-2, 2, 44, 44], tol: .01);
      expect(rect(t, 'card-m20').left, 18);
      expect(within(t, 'st-m20', 'card-m20').left, closeTo(17, .5));
      expect(within(t, 'title-m20', 'card-m20').right, closeTo(249, .5));
      near(within(t, 'tlLine', 'msList'), [301, 22, 2, rect(t, 'msList').height - 44], tol: .01);
      await scrollTo(t, 'ms-w2');
      near(within(t, 'nodePct', 'node-w2'), [14.1, 14.5, 15.8, 15], tol: .6);
    });

    testWidgets('in German the line under the share wraps, as on the web', (t) async {
      await start(t, 'started', lang: 'de');
      expect(rect(t, 'recL').height, closeTo(49.6, 1));
      expect(rect(t, 'recN').top, closeTo(462.2, 1.5));
    });
  });

  group('symptoms', () {
    Future<void> openSymptoms(WidgetTester t) async {
      await scrollTo(t, 'symLink');
      await t.tap(key('symLink'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
    }

    testWidgets('lays out as the web page at 360 dp', (t) async {
      await start(t, 'started');
      await openSymptoms(t);
      final panel = rect(t, 'symPanel');
      expect([panel.left, panel.top, panel.width], [18, 98, 324]);
      near(rect(t, 'symSub'), [37, 117, 286, 74.4], tol: 1.5);
      near(rect(t, 'sym-irritable'), [37, 205.4, 286, 113.1], tol: 2);
      near(within(t, 'symI-irritable', 'sym-irritable'), [15, 13, 44, 44], tol: .01);
      near(within(t, 'symH-irritable', 'sym-irritable'), [71, 13, 200, 17.8], tol: .6);
      near(within(t, 'symP-irritable', 'sym-irritable'), [71, 34.8, 200, 65.3], tol: 1.5);
      expect(rect(t, 'sym-sleep').top - rect(t, 'sym-irritable').bottom, 10);
      await scrollTo(t, 'sym-mood');
      near(rect(t, 'sym-mood'), [37, rect(t, 'sym-mood').top, 286, 91.3], tol: 1.5);
      await scrollTo(t, 'symNote');
      expect(rect(t, 'symNote').top - rect(t, 'sym-mood').bottom, 14);
      expect(rect(t, 'symPanel').bottom - rect(t, 'symNote').bottom, 19);
    });

    testWidgets('on a wide screen the cards fill rows of equal height, each at least 250 px wide', (t) async {
      await start(t, 'started', width: 800);
      await openSymptoms(t);
      // 800 - 2 x 40 margin - 2 x 19 panel = 682: two columns of 336.
      final a = rect(t, 'sym-irritable'), b = rect(t, 'sym-sleep'), c = rect(t, 'sym-hunger');
      expect([a.width, b.width], [336, 336]);
      expect(b.left - a.right, 10);
      expect([a.top, a.height], [b.top, b.height]);
      expect(c.top - a.bottom, 10);
      expect(c.left, a.left);
    });
  });
}
