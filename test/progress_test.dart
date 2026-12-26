// Progress, Badges, Triggers and Journal (js/features/progress.js, css/progress.css). Places and sizes come
// from the web app at 360 x 800 with the same state and clock (shots12.py). Flutter rounds each line of text
// to a whole pixel, so rows further down a list are compared with their own top.
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Badge;
import 'package:nafas/app.dart';
import 'package:nafas/core/core.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/medal.dart';
import 'package:nafas/ui/scope.dart';
import 'package:nafas/ui/theme.dart';

import '../test_screens/fonts.dart';
import '../test_screens/temp_dir.dart';
import '../test_screens/today_states.dart';

late I18n i18n;
late Formats formats;

String en(String key, [Map<String, Object?>? vars]) => i18n.t('en', key, vars);

const light = NafasColors.light;
const mint = Color(0xFF9FE4FF), slipRed = Color(0xFFFF7A5F);
const before = Color.fromRGBO(255, 255, 255, .07);

/// The 14 days of the chart in the 'rich' state, as "2026-12-06"... "2026-12-19".
final chartDays = [for (var d = 6; d <= 19; d++) '2026-12-${d.toString().padLeft(2, '0')}'];

void main() {
  late Directory dir;
  setUpAll(() async {
    WidgetController.hitTestWarningShouldBeFatal = true;
    await loadAppFonts();
    i18n = await I18n.load();
    formats = await Formats.load();
  });
  setUp(() => dir = Directory.systemTemp.createTempSync('nafas_progress'));
  tearDown(() => deleteTestDir(dir));

  Finder key(String k) => find.byKey(Key(k));

  /// The app on a phone [width] dp wide with the web screenshots' system bars, in [kind]'s state (or with
  /// [events]), on Today and then on [page]. The time is [clock] when given, else [now].
  Future<void> open(WidgetTester t, String page, String kind,
      {String lang = 'en', int Function()? clock, double width = 360, List<Map<String, Object?>>? events}) async {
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
      await s.setItem('nafas.v1', state(kind, lang: lang, eventList: events));
      return (s, await PhotoStore.open(dir, s));
    }))!;
    await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, clock: clock ?? () => now));
    await t.pump();
    NafasScope.read(t.element(key('page-home'))).nav.go(page);
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
  }

  NafasScope scope(WidgetTester t) => NafasScope.read(t.element(find.byType(Scaffold).first));
  String textOf(WidgetTester t, String k) => t
      .renderObject<RenderParagraph>(find.descendant(of: key(k), matching: find.byType(RichText)).first)
      .text
      .toPlainText();
  TextStyle styleOf(WidgetTester t, String k) =>
      t.renderObject<RenderParagraph>(find.descendant(of: key(k), matching: find.byType(RichText)).first).text.style!;
  Rect rect(WidgetTester t, String k) => t.getRect(key(k));
  BoxDecoration box(WidgetTester t, String k) => t.widget<DecoratedBox>(key(k)).decoration as BoxDecoration;

  /// Where [k] is from the top left of [of].
  Rect within(WidgetTester t, String k, String of) => rect(t, k).shift(-rect(t, of).topLeft);

  /// [r] is the web app's box (x, y, w, h) to within [tol] px.
  void near(Rect r, List<double> web, {double tol = 1, String? reason}) {
    expect([r.left, r.top, r.width, r.height], [for (final v in web) closeTo(v, tol)], reason: reason);
  }

  ScrollPosition scroll(WidgetTester t) => t.state<ScrollableState>(find.byType(Scrollable).first).position;
  Future<void> scrollTo(WidgetTester t, String k) async {
    await t.ensureVisible(key(k));
    await t.pump();
  }

  group('progress', () {
    testWidgets('the days smoke-free, and 12 weeks from Monday, each day coloured: smoke-free, a slip, before '
        'quitting or still to come, today ringed (renderProgress, C.calendar)', (t) async {
      await open(t, 'progress', 'rich');
      expect(find.text(en('prog.title')), findsOneWidget);
      expect(textOf(t, 'pgDays'), '40');
      expect(textOf(t, 'pgUnit'), '${i18n.dayWord('en', 40)} ${en('home.ringOnWay')}',
          reason: 'slips since the counter was restarted: not "smoke-free", as on Today');
      expect([for (final k in ['clean', 'slip', 'before']) textOf(t, 'lg-$k')],
          [en('prog.legendClean'), en('prog.legendSlip'), en('prog.legendBefore')]);
      expect([for (final k in ['clean', 'slip', 'before']) box(t, 'sw-$k').color],
          [mint, slipRed, const Color.fromRGBO(255, 255, 255, .14)]);

      // 12 weeks of 7 days, Monday 28 September to Sunday 20 December.
      final weeks = calendar(scope(t).store.profile!, scope(t).store.events, now);
      expect(weeks.first.first.key, '2026-09-28');
      expect(weeks.last.last.key, '2026-12-20');
      for (final w in weeks) {
        for (final d in w) {
          expect(key('cell-${d.key}'), findsOneWidget);
        }
      }
      Color? cell(String day) => box(t, 'cell-$day').color;
      expect([cell('2026-09-28'), cell('2026-11-08'), cell('2026-11-09'), cell('2026-11-24'), cell('2026-12-07')],
          [before, before, mint, slipRed, slipRed]);
      expect([cell('2026-12-10'), cell('2026-12-15'), cell('2026-12-18'), cell('2026-12-19')],
          [slipRed, slipRed, mint, mint]);
      // Tomorrow is still to come: no colour, a faint line inside.
      expect(cell('2026-12-20'), isNull);
      expect(box(t, 'cell-2026-12-20').border,
          Border.all(color: const Color.fromRGBO(255, 255, 255, .1)));
      // Today: a white ring 2 px wide, 1 px out from the day.
      expect(find.descendant(of: key('day-2026-12-19'), matching: key('todayRing')), findsOneWidget);
      expect(key('todayRing'), findsOneWidget);
      expect(rect(t, 'todayRing'), rect(t, 'cell-2026-12-19').inflate(1));
      expect(box(t, 'todayRing').border,
          Border.all(color: const Color(0xFFFFFFFF), width: 2, strokeAlign: BorderSide.strokeAlignOutside));

      // A month's name over the week it starts in; Monday, Wednesday and Friday at the start of their rows.
      expect([textOf(t, 'mo-0'), textOf(t, 'mo-4'), textOf(t, 'mo-9')], ['Oct', 'Nov', 'Dec']);
      for (final i in [1, 2, 3, 5, 6, 7, 8, 10, 11]) {
        expect(key('mo-$i'), findsNothing, reason: 'column $i');
      }
      expect([textOf(t, 'wd-0'), textOf(t, 'wd-2'), textOf(t, 'wd-4')], ['Mon', 'Wed', 'Fri']);
      for (final r in [1, 3, 5, 6]) {
        expect(key('wd-$r'), findsNothing, reason: 'row $r');
      }
      // The calendar is one picture for screen readers.
      expect(find.bySemanticsLabel(en('prog.calendar')), findsOneWidget);
    });

    testWidgets('a month is named over the week it starts in, and the first week names its own month unless the '
        'second starts one', (t) async {
      // Wednesday 20 January 2027: the weeks start on 2 November; neither of the first two has a 1st.
      await open(t, 'progress', 'rich', clock: () => DateTime(2027, 1, 20, 12).millisecondsSinceEpoch);
      expect([textOf(t, 'mo-0'), textOf(t, 'mo-4'), textOf(t, 'mo-8')], ['Nov', 'Dec', 'Jan']);
      expect([for (final i in [1, 2, 3, 5, 6, 7, 9, 10, 11]) key('mo-$i').evaluate().length], everyElement(0));
    });

    testWidgets('the first week stays unnamed when the second starts a month', (t) async {
      // Tuesday 5 January 2027: the weeks start on 19 October; the second holds 1 November.
      await open(t, 'progress', 'rich', clock: () => DateTime(2027, 1, 5, 12).millisecondsSinceEpoch);
      expect(key('mo-0'), findsNothing);
      expect([textOf(t, 'mo-1'), textOf(t, 'mo-6'), textOf(t, 'mo-10')], ['Nov', 'Dec', 'Jan']);
    });

    testWidgets('the last 14 days: cravings beaten above the line, slips under it, each with its number; today\'s '
        'date in bold (C.dailySeries)', (t) async {
      await open(t, 'progress', 'rich');
      await scrollTo(t, 'chart');
      expect(find.text(en('prog.chart')), findsOneWidget);
      expect([textOf(t, 'lg-resisted'), textOf(t, 'lg-slips')], [en('prog.chartResisted'), en('prog.chartSlips')]);
      expect([box(t, 'sw-resisted').color, box(t, 'sw-slips').color], [light.teal, light.coral]);
      expect([for (final d in chartDays) textOf(t, 'dl-$d')], [for (var d = 6; d <= 19; d++) '$d']);

      const beaten = [2, 0, 1, 3, 2, 0, 5, 1, 2, 4, 0, 3, 1, 2];
      const slips = [0, 2, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0];
      // 150 px for the most cravings and slips in a day together (5 + 2): 150 / 7 px each.
      const unit = 150 / 7;
      for (var i = 0; i < 14; i++) {
        final d = chartDays[i];
        if (beaten[i] > 0) {
          expect(textOf(t, 'upN-$d'), '${beaten[i]}');
          expect(rect(t, 'upBar-$d').height, (beaten[i] * unit).roundToDouble(), reason: d);
          expect(box(t, 'upBar-$d').color, light.teal);
        } else {
          expect([key('upN-$d').evaluate(), key('upBar-$d').evaluate()], [isEmpty, isEmpty], reason: d);
        }
        if (slips[i] > 0) {
          expect(textOf(t, 'dnN-$d'), '${slips[i]}');
          expect(box(t, 'dnBar-$d').color, light.coral);
        } else {
          expect([key('dnN-$d').evaluate(), key('dnBar-$d').evaluate()], [isEmpty, isEmpty], reason: d);
        }
        // Room above the line for the most cravings (107 px) and their number; under it, for the most slips.
        expect([rect(t, 'up-$d').height, rect(t, 'dn-$d').height], [127, 47], reason: d);
      }
      expect(rect(t, 'dnBar-2026-12-10').height, 21);
      // The number of two slips needs its 16.9 px under the bar: the bar gives way (47 - 1 - 16.9).
      expect(rect(t, 'dnBar-2026-12-07').height, closeTo(29.1, .01));
      expect(within(t, 'dnN-2026-12-07', 'dnBar-2026-12-07').top, closeTo(29.1, .01));

      final today = styleOf(t, 'dl-2026-12-19'), other = styleOf(t, 'dl-2026-12-18');
      expect([today.fontWeight, today.color], [FontWeight.w700, light.ink]);
      expect([other.fontWeight, other.color], [FontWeight.w400, light.muted]);
    });

    testWidgets('with nothing in 14 days the chart keeps its line and dates, 40 px above and 4 under', (t) async {
      await open(t, 'progress', 'soon');
      await scrollTo(t, 'chart');
      expect(textOf(t, 'pgDays'), '0');
      for (final d in chartDays) {
        expect([rect(t, 'up-$d').height, rect(t, 'dn-$d').height], [40, 4], reason: d);
        expect(key('upN-$d'), findsNothing);
      }
      expect(rect(t, 'chart').height, closeTo(68.1, 1));
      expect(box(t, 'cell-2026-12-19').color, before, reason: 'the quit day is still to come');
    });

    testWidgets('no slip since the quit time: the days are smoke-free', (t) async {
      await open(t, 'progress', 'started', events: const []);
      expect(textOf(t, 'pgUnit'), '${i18n.dayWord('en', 3)} ${en('home.ringLabel')}');
    });

    testWidgets('layout: as the web page in English', (t) async {
      await open(t, 'progress', 'rich');
      near(rect(t, 'pgHero'), [0, 72, 360, 353.9]);
      near(rect(t, 'pgDays'), [18, 82, 64.2, 48]);
      near(rect(t, 'pgUnit'), [92.2, 105, 155.2, 22], reason: '"days on your way" (the web page said "smoke-free")');
      near(rect(t, 'pgLegend'), [18, 144, 324, 21.7]);
      near(rect(t, 'sw-clean'), [18, 148.8, 12, 12]);
      near(rect(t, 'lg-clean'), [36, 144, 73.9, 21.7]);
      near(rect(t, 'sw-slip'), [125.9, 148.8, 12, 12]);
      near(rect(t, 'sw-before'), [183.1, 148.8, 12, 12]);
      near(rect(t, 'cal'), [18, 183.7, 324, 184.2]);
      near(rect(t, 'mo-0'), [52.7, 183.7, 20.4, 13]);
      near(rect(t, 'mo-4'), [150.5, 183.7, 20.5, 13]);
      near(rect(t, 'mo-9'), [272.7, 183.7, 20.5, 13]);
      near(rect(t, 'wd-0'), [18, 204.4, 26.7, 13]);
      near(rect(t, 'wd-2'), [18, 253.3, 26.7, 13]);
      near(rect(t, 'wd-4'), [18, 302.2, 26.7, 13]);
      const cw = (324 - 30.7 - 48) / 12;
      near(rect(t, 'cell-2026-09-28'), [52.7, 200.7, cw, cw]);
      near(rect(t, 'cell-2026-09-29'), [52.7, 225.1, cw, cw]);
      near(rect(t, 'cell-2026-10-05'), [77.1, 200.7, cw, cw]);
      near(rect(t, 'cell-2026-12-19'), [321.6, 322.9, cw, cw]);
      near(rect(t, 'cell-2026-12-20'), [321.6, 347.4, cw, cw]);
      expect(box(t, 'cell-2026-09-28').borderRadius, BorderRadius.circular(5));

      await scrollTo(t, 'chart');
      final y = scroll(t).pixels;
      Rect at(String k) => rect(t, k).translate(0, y);
      near(at('chartPanel'), [18, 445.9, 324, 305.8]);
      near(at('chartTitle'), [37, 464.9, 286, 19.9]);
      near(at('sw-resisted'), [37, 503.6, 12, 12]);
      near(at('lg-resisted'), [55, 498.8, 102.1, 21.7]);
      near(at('sw-slips'), [173.1, 503.6, 12, 12]);
      near(at('chart'), [37, 534.5, 286, 198.1]);
      const col = (286 - 13 * 3) / 14;
      near(at('col-2026-12-06'), [37, 534.5, col, 198.1]);
      near(at('col-2026-12-07'), [37 + col + 3, 534.5, col, 198.1]);
      near(at('up-2026-12-06'), [37, 534.5, col, 127]);
      near(at('upBar-2026-12-06'), [39.6, 618.5, 12.3, 43]);
      near(at('upN-2026-12-06'), [42.1, 601.6, 7.4, 16.9]);
      near(at('dn-2026-12-06'), [37, 661.5, col, 47]);
      near(at('dnBar-2026-12-07'), [60.3, 662.5, 12.3, 29.1]);
      near(at('dnN-2026-12-07'), [62.7, 691.6, 7.4, 16.9]);
      near(at('upBar-2026-12-12'), [163.5, 554.5, 12.3, 107]);
      near(at('dl-2026-12-06'), [37, 712.5, col, 20.1]);
      expect(box(t, 'upBar-2026-12-06').borderRadius,
          const BorderRadius.vertical(top: Radius.circular(5), bottom: Radius.circular(2)));
      expect(box(t, 'dnBar-2026-12-07').borderRadius,
          const BorderRadius.vertical(top: Radius.circular(2), bottom: Radius.circular(5)));
      expect(box(t, 'dn-2026-12-06').border, Border(top: BorderSide(color: light.line)));
    });

    testWidgets('Arabic: the number and legend run right to left; the calendar and the chart stay left to right',
        (t) async {
      await open(t, 'progress', 'rich', lang: 'ar');
      String ar(String k) => i18n.t('ar', k);
      expect(textOf(t, 'pgUnit'), '${i18n.dayWord('ar', 40)} ${ar('home.ringOnWay')}');
      near(rect(t, 'pgDays'), [273.9, 82, 68.1, 48]);
      near(rect(t, 'pgUnit'), [141.5, 99, 122.5, 34], reason: 'the words after a slip');
      near(rect(t, 'pgLegend'), [18, 147, 324, 21.7]);
      near(rect(t, 'sw-clean'), [330, 151.8, 12, 12]);
      near(rect(t, 'cal'), [18, 186.7, 324, 179.7]);
      expect([textOf(t, 'wd-0'), textOf(t, 'mo-0')], ['الاثنين', 'أكتوبر']);
      near(rect(t, 'wd-0'), [18, 207.1, 34.3, 13]);
      const cw = (324 - 38.3 - 48) / 12;
      near(rect(t, 'cell-2026-09-28'), [60.3, 203.7, cw, cw]);
      expect(rect(t, 'mo-0').left, closeTo(60.3, 1));
      await scrollTo(t, 'chart');
      expect(rect(t, 'col-2026-12-06').left, closeTo(37, .5));
      expect(rect(t, 'col-2026-12-19').right, closeTo(323, .5));
    });

    testWidgets('German: its weekday and month names; the legend wraps 16 px under itself', (t) async {
      await open(t, 'progress', 'rich', lang: 'de');
      expect([textOf(t, 'wd-0'), textOf(t, 'wd-2'), textOf(t, 'wd-4')], ['Mo', 'Mi', 'Fr']);
      expect([textOf(t, 'mo-0'), textOf(t, 'mo-4'), textOf(t, 'mo-9')], ['Okt', 'Nov', 'Dez']);
      near(rect(t, 'pgLegend'), [18, 144, 324, 59.4]);
      near(rect(t, 'sw-before'), [18, 186.5, 12, 12]);
      near(rect(t, 'cal'), [18, 221.4, 324, 188.9]);
      near(rect(t, 'pgHero'), [0, 72, 360, 396.3]);
    });
  });

  group('badges', () {
    testWidgets('how many are earned; an earned badge has its medal, the others a ring as far round as they have '
        'got (renderBadges, medal)', (t) async {
      await open(t, 'badges', 'rich');
      final s = scope(t).store;
      final want = badges(computeStats(s.profile!, s.events, now));
      expect(textOf(t, 'earned'), en('prog.earned', {'n': 9, 'total': 15}));
      expect([for (final b in want) if (b.earned) b.id], ['d1', 'd3', 'd7', 'd14', 'd30', 'c100', 'c500', 'r1', 'r10']);
      for (final b in want) {
        expect(textOf(t, 'badgeL-${b.id}'), en('bd.${b.id}'));
        expect(styleOf(t, 'badgeL-${b.id}').color, b.earned ? light.ink : light.muted, reason: b.id);
        final p = t.widget<CustomPaint>(key('medal-${b.id}')).painter! as MedalPainter;
        expect([p.badge.id, p.badge.earned, p.badge.progress], [b.id, b.earned, b.progress]);
      }
      expect(find.descendant(of: key('badge-d90'), matching: find.byType(ExcludeSemantics)), findsOneWidget);
    });

    test('a medal not earned yet: a ring on the page colour, the blue arc from the top clockwise as far as the '
        'badge has got (from 3 %), and its number in grey', () {
      const c = NafasColors.light;
      BadgeState b(String id, double p) => BadgeState(badgeDefs.firstWhere((d) => d.id == id), earned: false, progress: p);
      void Function(Canvas) medal(BadgeState s) => (canvas) => MedalPainter(s, c).paint(canvas, const Size(64, 64));
      expect(
        medal(b('d90', .5)),
        paints
          ..circle(x: 32, y: 30, radius: 26, color: c.bg, style: PaintingStyle.fill)
          ..circle(x: 32, y: 30, radius: 26, color: c.line, style: PaintingStyle.stroke, strokeWidth: 4)
          ..arc(
              rect: Rect.fromCircle(center: const Offset(32, 30), radius: 26),
              startAngle: -math.pi / 2,
              sweepAngle: math.pi,
              color: c.teal2,
              strokeWidth: 4,
              strokeCap: StrokeCap.round)
          ..paragraph(),
      );
      expect(medal(b('d90', .02)), isNot(paints..arc()));
      expect(medal(b('d90', .03)), paints..arc(sweepAngle: 2 * math.pi * .03));
    });

    testWidgets('layout: 3 columns of 90 px 8 apart, rows 16 apart; a one-line label next to a two-line one '
        'sits half the difference lower (grid rows stretch)', (t) async {
      await open(t, 'badges', 'rich');
      near(rect(t, 'badgesPanel'), [18, 92, 324, 614.5], tol: 2);
      near(rect(t, 'earned'), [37, 111, 48, 24.8]);
      near(rect(t, 'badgeGrid'), [37, 149.8, 286, 537.8], tol: 2);
      near(rect(t, 'badge-d1'), [37, 149.8, 90, 88.3]);
      near(rect(t, 'medal-d1'), [50, 149.8, 64, 64]);
      near(rect(t, 'badgeL-d1'), [67.2, 221.8, 29.6, 16.3]);
      near(rect(t, 'badge-d3'), [135, 149.8, 90, 88.3]);
      near(rect(t, 'badge-d7'), [233, 149.8, 90, 88.3]);
      near(rect(t, 'badge-d14'), [37, 254, 90, 88.3]);
      final row4 = rect(t, 'badge-c500').top;
      near(rect(t, 'badge-c500'), [37, row4, 90, 104.5]);
      near(within(t, 'badgeL-c500', 'badge-c500'), [1.9, 80.2, 86.1, 16.3]);
      near(within(t, 'badgeL-c1000', 'badge-c1000'), [0, 72, 90, 32.5]);
      near(within(t, 'medal-c500', 'badge-c500'), [13, 0, 64, 64]);
    });
  });

  group('triggers', () {
    testWidgets('what sets off cravings, most first: beaten and smoked as two bars, the count, and the plan for '
        'the first (renderTriggers)', (t) async {
      await open(t, 'triggers', 'rich');
      expect(find.text(en('prog.triggers')), findsOneWidget);
      expect(key('trigEmpty'), findsNothing);
      const order = ['coffee', 'stress', 'alcohol', 'friends', 'meal', 'bored', 'driving', 'morning'];
      const totals = [8, 6, 3, 3, 2, 2, 2, 2], cravings = [7, 5, 2, 2, 2, 2, 2, 2];
      final rows = t.widgetList(find.byWidgetPredicate((w) => '${w.key}'.startsWith("[<'tb-"))).map((w) => '${w.key}');
      expect(rows, [for (final id in order) "[<'tb-$id'>]"]);
      for (var i = 0; i < order.length; i++) {
        final id = order[i];
        expect(textOf(t, 'tbN-$id'), en('trig.$id'));
        expect(textOf(t, 'tbT-$id'), '${totals[i]}');
        final bar = rect(t, 'tbB-$id').width;
        expect(rect(t, 'tbC-$id').width / bar, closeTo(cravings[i] / 8, 1e-6), reason: id);
        expect(rect(t, 'tbS-$id').width / bar, closeTo((totals[i] - cravings[i]) / 8, 1e-6), reason: id);
      }
      expect([box(t, 'tbC-coffee').color, box(t, 'tbS-coffee').color], [light.teal, light.coral]);
      expect(textOf(t, 'planL'), '${en('prog.plan')} · ${en('trig.coffee')}');
      expect(textOf(t, 'planT'), en('plan.coffee'));
    });

    testWidgets('with nothing noted: a line on what will show here, no plan and no hours', (t) async {
      await open(t, 'triggers', 'soon');
      expect(textOf(t, 'trigEmpty'), en('prog.trigEmpty'));
      expect([key('tb-coffee'), key('planBox'), key('hourPanel')], everyElement(findsNothing));
      // The empty list keeps its place: 14 px more under the line (101.6 px in all).
      near(rect(t, 'trigPanel'), [18, 92, 324, 101.6]);
    });

    testWidgets('when cravings hit: 24 hours, from 3 events on the busiest one stands out and is named',
        (t) async {
      await open(t, 'triggers', 'rich');
      await scrollTo(t, 'peak');
      final hours = hourStats(scope(t).store.events, richQuit);
      final top = hours.reduce(math.max);
      expect(hours.indexOf(top), 8);
      expect(find.text(en('prog.hours')), findsOneWidget);
      for (var h = 0; h < 24; h++) {
        expect(rect(t, 'hr-$h').height, closeTo(math.max(2, hours[h] / top * 95), .01), reason: '$h');
        expect(box(t, 'hr-$h').color, h == 8 ? light.teal2 : light.teal.withValues(alpha: .55), reason: '$h');
      }
      expect([for (var i = 0; i < 4; i++) textOf(t, 'hrL-$i')], ['00:00', '06:00', '12:00', '18:00']);
      expect(textOf(t, 'peak'), en('prog.peak', {'h': '08:00'}));
      expect(find.bySemanticsLabel(en('prog.hours')), findsWidgets);
    });

    testWidgets('fewer than 3 events: the hours show, nothing stands out', (t) async {
      await open(t, 'triggers', 'rich', events: [
        {'id': 'a', 'type': 'craving', 'at': now - 2 * hour, 'trigger': 'coffee'},
        {'id': 'b', 'type': 'craving', 'at': now - 26 * hour},
      ]);
      await scrollTo(t, 'hrs');
      expect(box(t, 'hr-13').color, light.teal.withValues(alpha: .55));
      expect(key('peak'), findsNothing);
      expect(textOf(t, 'tbT-coffee'), '1');
    });

    testWidgets('Arabic: the rows run right to left, the hours left to right; the peak hour is kept in one piece',
        (t) async {
      await open(t, 'triggers', 'rich', lang: 'ar');
      // The web app's box (m12-rich-ar): the icon at the start of the row, inside the panel's padding.
      near(rect(t, 'tbI-coffee'), [305, 113.6, 18, 18]);
      near(rect(t, 'tb-coffee'), [37, 111, 286, 23.3]);
      expect(rect(t, 'tbC-coffee').right, closeTo(rect(t, 'tbB-coffee').right, .01));
      expect(rect(t, 'tbS-coffee').right, closeTo(rect(t, 'tbC-coffee').left, .01));
      expect(rect(t, 'tbT-coffee').left, closeTo(37, .5));
      await scrollTo(t, 'peak');
      expect(textOf(t, 'peak'), i18n.t('ar', 'prog.peak', {'h': '\u206608:00\u2069'}));
      expect(rect(t, 'hr-0').left, closeTo(37, .5));
    });

    testWidgets('layout: as the web page in English (the busiest hour keeps its column)', (t) async {
      await open(t, 'triggers', 'rich');
      // 8 rows of 23.25 px text lines, each rounded to 23 px.
      near(rect(t, 'trigPanel'), [18, 92, 324, 431.3], tol: 3);
      near(rect(t, 'tbars'), [37, 111, 286, 256], tol: 2.5);
      near(rect(t, 'tb-coffee'), [37, 111, 286, 23.3]);
      near(rect(t, 'tbI-coffee'), [37, 113.6, 18, 18]);
      near(rect(t, 'tbN-coffee'), [61, 111, 47.2, 23.3]);
      near(rect(t, 'tbB-coffee'), [191, 115.6, 86.8, 14]);
      near(rect(t, 'tbC-coffee'), [191, 115.6, 76, 14], tol: .2);
      near(rect(t, 'tbS-coffee'), [267, 115.6, 10.8, 14], tol: .2);
      near(rect(t, 'tbT-coffee'), [287.8, 113.1, 35.2, 19]);
      near(within(t, 'tb-stress', 'tb-coffee'), [0, 33.3, 286, 23.3], tol: .5);
      final plan = rect(t, 'planBox');
      near(plan, [37, plan.top, 286, 123.3], tol: 1.5);
      expect(plan.top - rect(t, 'tbars').bottom, closeTo(14, .01));
      near(within(t, 'planL', 'planBox'), [16, 14, 254, 21.7]);
      near(within(t, 'planT', 'planBox'), [16, 39.7, 254, 69.6], tol: 1.5);
      expect(box(t, 'planBox').borderRadius, BorderRadius.circular(16));

      await scrollTo(t, 'peak');
      Rect inPanel(String k) => within(t, k, 'hourPanel');
      near(rect(t, 'hourPanel'), [18, rect(t, 'hourPanel').top, 324, 240.2], tol: 1.5);
      near(inPanel('hoursTitle'), [19, 19, 286, 19.9]);
      near(inPanel('hrs'), [19, 52.9, 286, 96]);
      near(inPanel('hr-8'), [19 + 8 * 12, 52.9, 10, 95]);
      near(inPanel('hr-10'), [19 + 10 * 12, 52.9 + 95 - 7.3, 10, 7.3], tol: .2);
      near(inPanel('hrsL'), [19, 166.9, 286, 18.6]);
      near(inPanel('hrL-1'), [90.5, 166.9, 71.5, 18.6]);
      near(inPanel('peak'), [19, 199.5, 286, 21.7]);
      expect(box(t, 'hrs').border, Border(bottom: BorderSide(color: light.line)));
      expect(box(t, 'hr-8').borderRadius, const BorderRadius.vertical(top: Radius.circular(3)));
    });
  });

  group('journal', () {
    testWidgets('every event but promises, newest first, with a dot of its kind, what it was and when '
        '(renderJournal)', (t) async {
      await open(t, 'journal', 'rich');
      expect(find.text(en('prog.journal')), findsOneWidget);
      expect(key('journalEmpty'), findsNothing);
      final s = scope(t).store;
      // Newest first; events at the same time keep their order (Array.prototype.sort is stable).
      final all = [...s.events.where((e) => e.type != 'pledge')];
      final shown = [
        for (final (i, _) in ([...all.indexed]
          ..sort((a, b) => a.$2.at != b.$2.at ? b.$2.at - a.$2.at : a.$1 - b.$1)))
          all[i],
      ];
      expect(shown, hasLength(35));
      final rows = t.widgetList(find.byWidgetPredicate((w) => '${w.key}'.startsWith("[<'ev-"))).map((w) => '${w.key}');
      expect(rows, [for (final e in shown) "[<'ev-${e.id}'>]"]);
      // c8 and s1, and c12 and m2, happened at the same time: each pair keeps the order it was saved in.
      final order = rows.toList();
      expect([order.indexOf("[<'ev-s1'>]") - order.indexOf("[<'ev-c8'>]"),
          order.indexOf("[<'ev-m2'>]") - order.indexOf("[<'ev-c12'>]")], [1, 1]);
      expect([for (final id in ['c1', 'c0', 'm1', 's1', 's2', 's4', 'r0', 's0', 'c4']) textOf(t, 'evT-$id')], [
        '${en('ev.craving')} · ${en('trig.stress')}',
        '${en('ev.craving')} · ${en('trig.coffee')}',
        en('ev.move', {'name': en('r.lungs')}),
        '${en('ev.slip', {'n': 1})} · ${en('trig.stress')}',
        '${en('ev.slip', {'n': 3})} · ${en('trig.alcohol')}',
        en('ev.slip', {'n': 2}),
        en('ev.restart'),
        en('ev.slip', {'n': 5}),
        en('ev.craving'),
      ]);
      expect([textOf(t, 'evD-c1'), textOf(t, 'evD-s0')], ['19 Dec 2026, 13:30', '6 Nov 2026, 10:30']);
      expect([box(t, 'k-c1').color, box(t, 'k-s1').color, box(t, 'k-r0').color, box(t, 'k-m1').color],
          [light.teal, light.coral, light.muted, const Color(0xFF6A5ACD)]);
      expect(find.bySemanticsLabel(en('prog.delete')), findsNWidgets(35));
    });

    testWidgets('delete takes an event out at once and everywhere; Undo puts it back in time order', (t) async {
      await open(t, 'journal', 'rich');
      final s = scope(t).store;
      final ids0 = [for (final e in s.events) e.id];
      await t.tap(key('del-c1'));
      await t.pump();
      expect(key('ev-c1'), findsNothing);
      expect(s.events.map((e) => e.id), isNot(contains('c1')));
      expect(find.text(en('toast.deleted')), findsOneWidget);
      await t.tap(find.text(en('toast.undo')));
      await t.pump();
      expect(key('ev-c1'), findsOneWidget);
      final ids = [for (final e in s.events) e.id];
      expect(ids.toSet(), ids0.toSet());
      final ats = [for (final e in s.events) e.at];
      expect(ats, [...ats]..sort(), reason: 'the events are put back in time order');
      expect(find.text(en('toast.deleted')), findsNothing);
    });

    testWidgets('at most the 80 newest events', (t) async {
      await open(t, 'journal', 'rich', events: [
        for (var i = 0; i < 100; i++) {'id': 'e$i', 'type': 'craving', 'at': now - i * hour},
      ]);
      final rows = find.byWidgetPredicate((w) => '${w.key}'.startsWith("[<'ev-"));
      expect(rows, findsNWidgets(80));
      expect([key('ev-e79'), key('ev-e80')], [findsOneWidget, findsNothing]);
    });

    testWidgets('with nothing yet, a line on how to start', (t) async {
      await open(t, 'journal', 'soon');
      expect(textOf(t, 'journalEmpty'), en('prog.empty'));
      near(rect(t, 'journalPanel'), [18, 92, 324, 101.6]);
    });

    testWidgets('layout: as the web page in English (each row on its own top)', (t) async {
      await open(t, 'journal', 'rich');
      expect([rect(t, 'journalPanel').topLeft, rect(t, 'journalPanel').width], [const Offset(18, 92), 324]);
      expect([rect(t, 'journalList').topLeft, rect(t, 'journalList').width], [const Offset(37, 111), 286]);
      near(rect(t, 'ev-c1'), [37, 111, 286, 59.5]);
      near(within(t, 'k-c1', 'ev-c1'), [0, 24.2, 10, 10]);
      near(within(t, 'evT-c1', 'ev-c1'), [22, 6, 208, 24.8]);
      near(within(t, 'evD-c1', 'ev-c1'), [22, 30.8, 208, 21.7]);
      near(within(t, 'del-c1', 'ev-c1'), [242, 7.2, 44, 44]);
      near(rect(t, 'ev-c3'), [37, rect(t, 'ev-c3').top, 286, 84.3]);
      near(rect(t, 'ev-s0'), [37, rect(t, 'ev-s0').top, 286, 58.5], reason: 'the last row has no line under it');
      expect(box(t, 'ev-c1').border, Border(bottom: BorderSide(color: light.line)));
      expect(box(t, 'ev-s0').border, isNull);
      expect(rect(t, 'ev-c0').top, rect(t, 'ev-c1').bottom);
    });
  });

  testWidgets('Back from each of them returns to the page you came from', (t) async {
    await open(t, 'journal', 'rich');
    for (final page in ['progress', 'badges', 'triggers', 'journal']) {
      final nav = scope(t).nav;
      nav.go('home');
      await t.pump();
      nav.go(page);
      await t.pump();
      expect(find.text(en(pagesTitle[page]!)), findsOneWidget, reason: page);
      await t.tap(key('back'));
      await t.pump();
      expect(nav.current, 'home', reason: page);
    }
  });
}

const pagesTitle = {'progress': 'prog.title', 'badges': 'prog.badges', 'triggers': 'prog.triggers', 'journal': 'prog.journal'};
