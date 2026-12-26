// Today and the money page (js/features/today.js, js/features/money.js, css/today.css) and the slip window
// (js/features/sos.js). Places and sizes come from the web app at 360 x 800 with the same state and clock.
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart' show RenderParagraph, TextSelection;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/core/core.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/data/app_store.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/icons.dart' show Svg;
import 'package:nafas/ui/money.dart';
import 'package:nafas/ui/pickers.dart' show NDialog;
import 'package:nafas/ui/router.dart';
import 'package:nafas/ui/scope.dart';
import 'package:nafas/ui/shell.dart';
import 'package:nafas/ui/sub_page.dart';
import 'package:nafas/ui/theme.dart';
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
  setUpAll(() async {
    WidgetController.hitTestWarningShouldBeFatal = true;
    await loadAppFonts();
    i18n = await I18n.load();
    formats = await Formats.load();
  });
  setUp(() => dir = Directory.systemTemp.createTempSync('nafas_today'));
  tearDown(() => deleteTestDir(dir));

  /// The app on a 360 x 800 phone with the web screenshots' system bars, on Today, in [kind]'s state.
  /// The time is [clock] when given (it may move on), else [now].
  Future<AppStore> start(WidgetTester t, String kind,
      {String lang = 'en',
      List<String>? reasons,
      int Function()? clock,
      Object? goal = bikeGoal,
      int? quitAt,
      bool events = true}) async {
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
      await s.setItem(
          'nafas.v1', state(kind, lang: lang, reasons: reasons, goal: goal, quitAt: quitAt, events: events));
      return (s, await PhotoStore.open(dir, s));
    }))!;
    await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, clock: clock ?? () => now));
    await t.pump();
    return NafasScope.of(t.element(find.byType(Shell))).store;
  }

  Finder key(String k) => find.byKey(Key(k));
  String textOf(WidgetTester t, String k) => t
      .renderObject<RenderParagraph>(find.descendant(of: key(k), matching: find.byType(RichText)).first)
      .text
      .toPlainText();
  Rect rect(WidgetTester t, String k) => t.getRect(key(k));

  /// The keys of the seven days on the progress tile, in their order: "wk-<day>-<state>".
  List<String> weekKeys() => [
        for (final e in find
            .byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('wk-'))
            .evaluate())
          (e.widget.key! as ValueKey<String>).value,
      ];
  List<String> week() => [for (final k in weekKeys()) k.split('-').last];

  /// How far the page is scrolled.
  double scrolled(WidgetTester t) => t.state<ScrollableState>(find.byType(Scrollable).first).position.pixels;

  /// Where [k] is on the whole page (as the web app's measures, scroll added).
  Rect onPage(WidgetTester t, String k) => rect(t, k).translate(0, scrolled(t));

  /// The pressable box inside [k] (a link centres its box in the whole row).
  Rect box(WidgetTester t, String k) => t.getRect(find.descendant(of: key(k), matching: find.byType(Pressable)).first);

  /// [r] is the web app's box (x, y, w, h) to within [tol] px.
  void near(Rect r, List<double> web, {double tol = 1, String? reason}) {
    expect([r.left, r.top, r.width, r.height], [for (final v in web) closeTo(v, tol)], reason: reason);
  }

  /// Scrolls [k] into view; the page builds what is far below only when it comes near.
  Future<void> scrollTo(WidgetTester t, String k) async {
    if (key(k).evaluate().isEmpty) {
      t.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
      await t.pump();
    }
    if (key(k).evaluate().isEmpty) await t.scrollUntilVisible(key(k), 300, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(key(k));
    await t.pump();
  }

  group('Today', () {
    testWidgets('shows the counter, the next step and the numbers for a fixed clock (renderHome)', (t) async {
      await start(t, 'started');
      expect(textOf(t, 'ringDays'), '3');
      expect(textOf(t, 'ringUnit'), 'days ${en('home.ringOnWay')}', reason: 'a slip since the quit time');
      expect([textOf(t, 'hh'), textOf(t, 'mm'), textOf(t, 'ss')], ['5', '12', '30']);
      expect(find.text(en('home.next', {'time': '10 d 18 h'})), findsOneWidget);
      expect(find.text(en('ms.w2.t')), findsOneWidget);
      expect([textOf(t, 'avoided'), textOf(t, 'resisted'), textOf(t, 'streak')], ['62', '4', '2 days']);
      expect(find.text(en('home.since', {'date': '16 Dec 2026, 10:17'})), findsOneWidget);
      expect(find.text(en('motiv.4')), findsOneWidget, reason: 'the word of day 3: (3 % 20) + 1');
      expect(find.text(en('pledge.streak', {'n': '2'})), findsOneWidget);
      await scrollTo(t, 'tiles');
      expect([textOf(t, 'tMoney'), textOf(t, 'tPerDay'), textOf(t, 'tRec'), textOf(t, 'tBadges')],
          ['€31.17', en('home.perDay', {'money': '€10.00'}), '50%', '1 d 21 h'],
          reason: 'the next badge: 100 cigarettes not smoked, 5.1 days after the quit time');
      expect(find.text(en('home.nextBadge')), findsOneWidget);
      expect(find.text(en('prog.calendar')), findsOneWidget);
      expect(week(), ['before', 'before', 'before', 'clean', 'slip', 'clean', 'clean']);
      expect(weekKeys().first, 'wk-2026-12-13-before');
      expect(weekKeys().last, 'wk-2026-12-19-clean', reason: 'today last');
      final tile = t.getSemantics(key('tile-progress')).label;
      expect(tile, allOf(contains(en('prog.calendar')), contains(en('prog.earned', {'n': '3', 'total': '4'}))));
      await scrollTo(t, 'slip');
      for (final r in ['My health', 'Save money', 'For my kids']) {
        expect(find.text(r), findsOneWidget);
      }
      expect(find.text(en('home.slip')), findsOneWidget);
      expect(key('countdown'), findsNothing);
    });

    testWidgets('no slip since the quit time: the days are smoke-free', (t) async {
      await start(t, 'started', events: false);
      expect(textOf(t, 'ringUnit'), 'days ${en('home.ringLabel')}');
      await scrollTo(t, 'tiles');
      expect(week(), ['before', 'before', 'before', 'clean', 'clean', 'clean', 'clean']);
      expect(t.getSemantics(key('tile-progress')).label, contains(en('prog.earned', {'n': '4', 'total': '4'})));
    });

    testWidgets('in every language: the words after a slip stay on one line, and the tiles fit', (t) async {
      for (final (:code, label: _) in I18n.langs) {
        final lang = code;
        final heights = <double>[];
        for (final events in [false, true]) {
          await start(t, 'started', lang: lang, events: events);
          heights.add(rect(t, 'ringUnit').height);
          await scrollTo(t, 'tiles');
          expect(weekKeys(), hasLength(7), reason: lang);
          await t.pumpWidget(const SizedBox());
        }
        expect(heights.last, heights.first, reason: '$lang: as high as "smoke-free", which is one line');
      }
    });

    testWidgets('lays out as the web page at 360 dp', (t) async {
      await start(t, 'started');
      near(rect(t, 'dial'), [50.4, 82, 259.2, 259.2], tol: .5);
      expect(rect(t, 'ringDays').top, closeTo(137.7, 1.5));
      expect(rect(t, 'ringDays').height, closeTo(62.9, .5));
      expect(rect(t, 'ringUnit').top, closeTo(204.6, 1.5));
      near(rect(t, 'hh'), [100.1, 237.6, 32.5, 23.1], tol: 1.5);
      near(rect(t, 'ss'), [211.2, 237.6, 48.7, 23.1], tol: 1.5);
      // Each number sits in the middle of its column (the words under it make "5" a 32.5 px wide block).
      final hh = t.renderObject<RenderParagraph>(find.descendant(of: key('hh'), matching: find.byType(RichText)));
      final glyphs = hh.getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 1)).single.toRect();
      expect(glyphs.center.dx, closeTo(hh.size.width / 2, .5));
      near(rect(t, 'next'), [18, 357.2, 324, 52.2]);
      near(rect(t, 'bead-w2'), [141.5, 425.4, 18, 18], tol: .5);
      near(rect(t, 'bead-m20'), [26.7, 428.4, 12, 12], tol: .5);
      near(rect(t, 'bead-y15'), [321.3, 428.4, 12, 12], tol: .5);
      near(rect(t, 'avoided'), [18, 524.5, 98, 21.4]);
      near(rect(t, 'resisted'), [137, 524.5, 87, 21.4]);
      near(rect(t, 'streak'), [245, 524.5, 87, 21.4]);
      near(rect(t, 'since'), [18, 595.7, 324, 21.7]);
      // The web hero ends 40 px into the craving button, which overlaps it: here the band is painted on
      // under the button, and the hero's box ends where the button starts.
      expect(rect(t, 'hero').bottom + 40, closeTo(675.4, 1));
      expect(t.widget<BandBackground>(find.descendant(of: key('hero'), matching: find.byType(BandBackground))).overhang,
          40);
      near(rect(t, 'sos'), [18, 635.4, 324, 80]);
      await scrollTo(t, 'motiv');
      Rect at(String k) => onPage(t, k);
      near(at('motiv'), [18, 729.4, 324, 234.9], tol: 1.5);
      near(at('pledge'), [37, 863.6, 257.1, 52], tol: 2);
      near(at('pledgeS'), [37, 923.6, 123.8, 21.7], tol: 2);
      near(at('tile-money'), [18, 978.3, 156, 174.2], tol: 2);
      near(at('tile-health'), [186, 978.3, 156, 174.2], tol: 2);
      near(at('tile-progress'), [18, 1164.5, 156, 130.9], tol: 2);
      near(at('tile-badges'), [186, 1164.5, 156, 130.9], tol: 2);
      near(at('tMoney'), [35, 1069, 122, 23.2], tol: 2);
      await scrollTo(t, 'slip');
      near(at('reasons'), [18, 1309.4, 324, 167.9], tol: 2.5);
      // No photo yet: the face photo panel (photos_test.dart), then the link, 14 px apart.
      near(at('photoRem'), [18, 1491.3, 324, 184], tol: 2.5);
      near(box(t, 'slip').translate(0, scrolled(t)), [135.6, 1689.3, 88.7, 44], tol: 2.5);
    });

    testWidgets('the dial: the arc goes round as far as the next step; 11 beads, 4 reached and the next one ringed',
        (t) async {
      await start(t, 'started');
      final dial = t.widget<CustomPaint>(find.descendant(of: key('dial'), matching: find.byType(CustomPaint)).first);
      final paint = dial.painter! as DialPainter;
      expect(paint.progress, closeTo((4632.5 - 4320) / (20160 - 4320), 1e-6));
      expect(paint.tip, isFalse, reason: 'an arc this short with a tip looks like an on/off switch');
      final c = NafasColors.light;
      for (final m in milestoneDefs) {
        final bead = t.widget<Container>(key('bead-${m.id}'));
        final box = bead.decoration! as BoxDecoration;
        final done = ['m20', 'h12', 'h48', 'h72'].contains(m.id);
        expect(box.color, m.id == 'w2' ? c.band : done ? c.mint : const Color(0x38FFFFFF), reason: m.id);
        expect(t.getSemantics(key('bead-${m.id}')).label, en('ms.${m.id}'), reason: 'the web title');
      }
      expect(find.text(en('ms.m20')), findsOneWidget);
      expect(find.text(en('ms.y15')), findsOneWidget);
    });

    testWidgets('the tip shows once the arc is long enough (5%), and up to the step', (t) async {
      DialPainter paint() => t.widget<CustomPaint>(find.descendant(of: key('dial'), matching: find.byType(CustomPaint)))
          .painter! as DialPainter;
      await start(t, 'started', quitAt: now - 17 * day ~/ 2);
      expect(paint().progress, closeTo(.5, 1e-9), reason: '8.5 days: half way from 3 days to 14');
      expect(paint().tip, isTrue);
      await t.pumpWidget(const SizedBox());
      await start(t, 'started', quitAt: now - (3 * day + 11 * day * 49 ~/ 1000));
      expect(paint().progress, closeTo(.049, 1e-6));
      expect(paint().tip, isFalse);
    });

    testWidgets('before the quit time: a countdown and the first step, nothing counted yet', (t) async {
      await start(t, 'soon');
      expect(key('countdown'), findsOneWidget);
      expect(key('ringDays'), findsNothing);
      expect(find.text(en('home.starts')), findsOneWidget);
      expect(textOf(t, 'cdV'), '2 d 3 h');
      expect(find.text(en('ms.m20.t')), findsOneWidget);
      expect(find.textContaining('Next step'), findsNothing);
      final paint = t.widget<CustomPaint>(find.descendant(of: key('dial'), matching: find.byType(CustomPaint)).first)
          .painter! as DialPainter;
      expect((paint.progress, paint.tip), (0, false));
      expect((t.widget<Container>(key('bead-m20')).decoration! as BoxDecoration).color, const Color(0x38FFFFFF),
          reason: 'no bead is the next one before the start');
      expect(find.text(en('motiv.1')), findsOneWidget);
      await scrollTo(t, 'tiles');
      expect([textOf(t, 'tMoney'), textOf(t, 'tRec'), textOf(t, 'tBadges')], ['€0.00', '0%', '3 d 3 h'],
          reason: 'the first badge a day after the start');
      expect(week(), List.filled(7, 'before'));
    });

    testWidgets('after every step: well done, the ring full and no tip', (t) async {
      await start(t, 'long');
      expect(find.text(en('home.allDone')), findsOneWidget);
      final paint = t.widget<CustomPaint>(find.descendant(of: key('dial'), matching: find.byType(CustomPaint)).first)
          .painter! as DialPainter;
      expect((paint.progress, paint.tip), (1, false));
      expect(textOf(t, 'ringDays'), '5,840');
      await scrollTo(t, 'tiles');
      expect(find.text(en('prog.badges')), findsOneWidget, reason: 'no badge left that time brings');
      expect(textOf(t, 'tBadges'), '13 / 15', reason: 'how many are earned, as before');
    });

    testWidgets('counts every second while Today is on screen', (t) async {
      var time = now;
      await start(t, 'started', clock: () => time);
      time += 1000;
      await t.pump(const Duration(seconds: 1));
      expect(textOf(t, 'ss'), '31');
      time += 29 * 1000 + 47 * minute + 18 * hour; // the next day, 0:00:00 past the start
      await t.pump(const Duration(seconds: 1));
      expect([textOf(t, 'ringDays'), textOf(t, 'hh'), textOf(t, 'mm'), textOf(t, 'ss')], ['4', '0', '00', '00']);
      // On another page Today does not count; back on it, it shows the time at once.
      NafasScope.read(t.element(find.byType(Shell))).nav.go('money');
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
      time += 5000;
      NafasScope.read(t.element(find.byType(Shell))).nav.back();
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
      expect(textOf(t, 'ss'), '05');
    });

    testWidgets('the promise: hold 1.2 s to make it; let go before and nothing is saved', (t) async {
      final store = await start(t, 'started');
      await scrollTo(t, 'pledge');
      final g = await t.startGesture(t.getCenter(key('pledge')));
      await t.pump(const Duration(milliseconds: 600));
      await g.up();
      await t.pump();
      expect(store.events.where((e) => e.type == 'pledge'), hasLength(2));
      final g2 = await t.startGesture(t.getCenter(key('pledge')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 1250));
      await g2.up();
      await t.pump();
      final pledges = store.events.where((e) => e.type == 'pledge').toList();
      expect((pledges.length, pledges.last.at), (3, now));
      expect(key('pledge'), findsNothing);
      expect(find.text(en('pledge.done')), findsOneWidget);
      expect(find.text(en('pledge.streak', {'n': '3'})), findsOneWidget);
    });

    testWidgets('the promise is back the next day, the app left open', (t) async {
      var time = now;
      await start(t, 'pledged', clock: () => time);
      await scrollTo(t, 'pledgeOk');
      time += 24 * 3600000; // past midnight, as a reminder comes
      await t.pump(const Duration(seconds: 1));
      await t.pump();
      expect(key('pledgeOk'), findsNothing);
      expect(key('pledge'), findsOneWidget);
    });

    testWidgets('promised today: the check and the count, no button', (t) async {
      await start(t, 'pledged');
      expect(key('pledge'), findsNothing);
      expect(find.text(en('pledge.done')), findsOneWidget);
      expect(find.text(en('pledge.streak', {'n': '3'})), findsOneWidget);
      // .motiv p, more specific than .pledgeOk, sets its words: 18 px, weight 500, lines 1.4 high (two here,
      // 50.4 px as on the web); .motiv svg makes the check's circle teal2.
      final ok = t.widget<Text>(find.descendant(of: key('pledgeOk'), matching: find.byType(Text)));
      expect((ok.style!.fontSize, ok.style!.fontWeight, ok.style!.height, ok.style!.color),
          (18, FontWeight.w500, 1.4, NafasColors.light.teal));
      expect(rect(t, 'pledgeOk').height, closeTo(50.4, 1));
      expect(t.widget<Svg>(find.descendant(of: key('pledgeOk'), matching: find.byType(Svg))).color,
          NafasColors.light.teal2);
    });

    testWidgets('a promise yesterday alone still shows a row of 1 (counted up to yesterday)', (t) async {
      final store = await start(t, 'started');
      await t.runAsync(() => store.removeEvent('p2'));
      await t.pump();
      expect(find.text(en('pledge.streak', {'n': '1'})), findsOneWidget, reason: 'streak 1 > 0 when not today');
    });

    testWidgets('the tiles open the money, health, progress and badges pages', (t) async {
      await start(t, 'started');
      final nav = NafasScope.read(t.element(find.byType(Shell))).nav;
      for (final (tile, page) in [('tile-money', 'money'), ('tile-health', 'health'), ('tile-progress', 'progress'),
        ('tile-badges', 'badges')]) {
        nav.go('home');
        await t.pump();
        await t.pump(const Duration(milliseconds: 200));
        await scrollTo(t, tile);
        await t.tap(key(tile));
        await t.pump();
        await t.pump(const Duration(milliseconds: 200));
        expect(nav.current, page);
      }
    });

    testWidgets('no reasons: no reasons panel', (t) async {
      await start(t, 'started', reasons: []);
      await scrollTo(t, 'slip');
      expect(key('reasons'), findsNothing);
    });

    testWidgets('right to left: the numbers in Latin digits, the hold fills from the right', (t) async {
      await start(t, 'started', lang: 'ar');
      expect(textOf(t, 'ringDays'), '3');
      expect(textOf(t, 'avoided'), '62');
      expect(Directionality.of(t.element(key('dial'))), TextDirection.rtl);
      await scrollTo(t, 'tiles');
      expect(textOf(t, 'tRec'), '50\u200e%\u200e');
      expect(rect(t, weekKeys().last).left, lessThan(rect(t, weekKeys().first).left), reason: 'today at the left');
      expect(textOf(t, 'tPerDay'), allOf(contains('في اليوم'), contains('\u2066'), contains('\u2069')),
          reason: 'the money in one piece');
    });
  });

  group('slip', () {
    Future<void> open(WidgetTester t) async {
      await scrollTo(t, 'slip');
      await t.tap(key('slip'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
    }

    Future<void> tap(WidgetTester t, String k) async {
      await t.ensureVisible(key(k));
      await t.tap(key(k));
      await t.pump();
    }

    testWidgets('lays out as the web window at 360 dp', (t) async {
      await start(t, 'started');
      await open(t);
      // The web window is in the middle of the whole screen (68 down); this one is between the bars (70 down).
      final dy = t.getRect(find.text(en('slip.title'))).top - 90;
      expect(dy, closeTo(2, .5));
      Rect at(Rect r) => r.translate(0, -dy);
      near(at(rect(t, 'slipMinus')), [81.8, 187.5, 52, 52]);
      near(at(rect(t, 'slipCount')), [149.8, 188, 60.5, 51]);
      near(at(rect(t, 'slipPlus')), [226.2, 187.5, 52, 52]);
      near(at(rect(t, 'trig-coffee')), [41, 328, 103.2, 44]);
      near(at(rect(t, 'trig-meal')), [152.2, 328, 138.4, 44]);
      near(at(rect(t, 'trig-stress')), [41, 380, 98.4, 44]);
      near(at(rect(t, 'trig-morning')), [153, 484, 127, 44]);
      near(at(rect(t, 'slipSave')), [41, 542, 278, 48]);
      near(at(rect(t, 'slipRestart')), [41, 604, 278, 48]);
      near(at(box(t, 'slipCancel')), [143.1, 666, 73.9, 44]);
      expect(t.getSemantics(key('slipMinus')).label, '−');
      expect(t.getSemantics(key('slipPlus')).label, '+');
    });

    testWidgets('in German the window (740 high on the web) fits between the bars without scrolling', (t) async {
      await start(t, 'started', lang: 'de');
      await open(t);
      final scroll = find.descendant(of: find.byType(NDialog), matching: find.byType(Scrollable));
      expect(t.state<ScrollableState>(scroll).position.maxScrollExtent, 0);
    });

    testWidgets('"I smoked" asks how many (1 to 200) and what set it off, saves the slip and says so', (t) async {
      final store = await start(t, 'started');
      await open(t);
      expect(find.text(en('slip.title')), findsOneWidget);
      expect(textOf(t, 'slipCount'), '1');
      await tap(t, 'slipMinus');
      expect(textOf(t, 'slipCount'), '1', reason: 'not under 1');
      await tap(t, 'slipPlus');
      await tap(t, 'slipPlus');
      expect(textOf(t, 'slipCount'), '3');
      for (final id in triggers) {
        expect(find.text(en('trig.$id')), findsOneWidget);
      }
      await tap(t, 'trig-coffee');
      await tap(t, 'trig-stress');
      expect(t.getSemantics(key('trig-stress')).getSemanticsData().flagsCollection.isToggled, Tristate.isTrue);
      expect(t.getSemantics(key('trig-coffee')).getSemanticsData().flagsCollection.isToggled, Tristate.isFalse);
      await tap(t, 'slipSave');
      await t.pump(const Duration(milliseconds: 200));
      final e = store.events.last;
      expect((e.type, e.count, e.trigger, e.at), ('slip', 3, 'stress', now));
      expect(find.text(en('slip.title')), findsNothing);
      expect(find.text(en('toast.slip')), findsOneWidget);
      await scrollTo(t, 'avoided');
      expect(textOf(t, 'avoided'), '59', reason: 'Today counts the new slip');
    });

    testWidgets('a trigger tapped twice is none; the count stops at 200', (t) async {
      final store = await start(t, 'started');
      await open(t);
      await tap(t, 'trig-meal');
      await tap(t, 'trig-meal');
      for (var i = 0; i < 205; i++) {
        await t.tap(key('slipPlus'));
      }
      await t.pump();
      expect(textOf(t, 'slipCount'), '200');
      await tap(t, 'slipSave');
      final e = store.events.last;
      expect((e.count, e.trigger), (200, null));
      expect(e.toJson().containsKey('trigger'), isFalse, reason: 'no trigger key, as the web app saves it');
    });

    testWidgets('restart: the slip, then the counter from now, with a toast', (t) async {
      final store = await start(t, 'started');
      await open(t);
      await tap(t, 'slipRestart');
      await t.pump(const Duration(milliseconds: 200));
      final types = [for (final e in store.events.skip(7)) e.type];
      expect(types, ['slip', 'restart']);
      expect(store.profile!.quitAt, now);
      expect(store.profile!.seen, isEmpty);
      expect(find.text(en('toast.restart')), findsOneWidget);
      await scrollTo(t, 'ringDays');
      expect([textOf(t, 'ringDays'), textOf(t, 'hh'), textOf(t, 'mm'), textOf(t, 'ss')], ['0', '0', '00', '00']);
    });

    testWidgets('Cancel and Back close the window without saving', (t) async {
      final store = await start(t, 'started');
      await open(t);
      await tap(t, 'slipPlus');
      await tap(t, 'slipCancel');
      await t.pump(const Duration(milliseconds: 200));
      expect(find.text(en('slip.title')), findsNothing);
      await open(t);
      expect(textOf(t, 'slipCount'), '1', reason: 'it opens anew');
      await t.binding.handlePopRoute();
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
      expect(find.text(en('slip.title')), findsNothing);
      expect(NafasScope.read(t.element(find.byType(Shell))).nav.current, 'home');
      expect(store.events, hasLength(7));
    });
  });

  group('money', () {
    Future<AppStore> money(WidgetTester t, String kind, {int Function()? clock, Object? goal = bikeGoal}) async {
      final store = await start(t, kind, clock: clock, goal: goal);
      NafasScope.read(t.element(find.byType(Shell))).nav.go('money');
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
      return store;
    }

    testWidgets('shows what is saved, a year, the goal, the packs and the life won back (renderMoney)', (t) async {
      await money(t, 'started');
      expect(textOf(t, 'saved'), '€31.17');
      expect(find.text(en('home.year', {'money': '€3,649.00'})), findsOneWidget);
      expect(textOf(t, 'gName'), 'New bike');
      expect([textOf(t, 'gPct'), textOf(t, 'gAmt')], ['10%', '€31.17 / €300.00']);
      expect(find.text(en('goal.eta', {'date': '15 Jan 2027'})), findsOneWidget);
      await scrollTo(t, 'lifeV');
      expect(textOf(t, 'packN'), '3.1');
      expect(find.byKey(const Key('pack')), findsNWidgets(4));
      expect(find.text(en('home.packHint', {'n': '20'})), findsOneWidget);
      expect(textOf(t, 'lifeV'), '20 h 47 min');
    });

    testWidgets('lays out as the web page at 360 dp', (t) async {
      await money(t, 'started');
      near(rect(t, 'saved'), [18, 111.7, 324, 46.8], tol: 1);
      near(rect(t, 'year'), [18, 164.5, 324, 23.3], tol: 1);
      near(rect(t, 'moneyChart'), [37, 308.4, 286, 180], tol: 1);
      near(rect(t, 'gBar'), [37, 647.2, 286, 12], tol: 1.5);
      expect(t.getSize(find.descendant(of: key('gBar'), matching: find.byKey(const Key('gFill')))).width,
          closeTo(286 * 31.1701 / 300, .2));
      await scrollTo(t, 'lifeV');
      near(onPage(t, 'packN'), [37, 839.6, 286, 36], tol: 2);
      near(t.getRect(find.byKey(const Key('pack')).first).translate(0, scrolled(t)), [37, 889.6, 18, 26], tol: 2);
      near(onPage(t, 'lifeV'), [37, 1039.3, 286, 36], tol: 2.5);
    });

    testWidgets('the chart: where the line, today and the year end are (drawMoney at 286 x 180)', (t) async {
      final store = await money(t, 'started');
      final p = store.profile!;
      final c = moneyChart(p, store.events, computeStats(p, store.events, now), 286, 180);
      String f(double v) => v.toStringAsFixed(1);
      expect([for (final o in c.past) '${f(o.dx)} ${f(o.dy)}'].join('L'),
          '4.0 150.0L4.3 149.9L4.7 149.7L5.0 149.6L5.4 149.5L5.7 149.3L6.1 149.2L6.4 149.1');
      expect('${f(c.end.dx)} ${f(c.end.dy)}', '280.0 38.9');
      expect(f(c.base), '150.0');
      expect([for (final m in c.marks) '${f(m.x)} ${m.key} ${m.anchor}'],
          ['26.7 bd.d30 start', '141.6 bd.d180 middle', '280.0 bd.d365 end']);
      expect((c.summit, f(c.endValue)), (true, '3649.0'));
      expect(t.getSemantics(key('moneyChart')).label, en('home.year', {'money': '€3,649.00'}));
    });

    testWidgets('counts every 5 s', (t) async {
      var time = now;
      await money(t, 'started', clock: () => time);
      time += day;
      await t.pump(const Duration(seconds: 1));
      expect(textOf(t, 'saved'), '€31.17');
      await t.pump(const Duration(seconds: 4));
      expect(textOf(t, 'saved'), '€41.17');
    });

    testWidgets('more than 48 packs: 47 and "+n more"', (t) async {
      await money(t, 'long');
      await scrollTo(t, 'lifeV');
      expect(find.byKey(const Key('pack')), findsNWidgets(47));
      expect(find.text(en('home.more', {'n': '5,792'})), findsOneWidget, reason: '5,839 full packs, 47 drawn');
    });

    testWidgets('a goal: set it in its window, which checks the name and the price, then change and remove it',
        (t) async {
      final store = await money(t, 'started', goal: null);
      expect(find.text(en('goal.empty')), findsOneWidget);
      await scrollTo(t, 'goalSet');
      await t.tap(key('goalSet'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
      expect(find.text('${en('goal.price')} (EUR)'), findsOneWidget);
      expect(key('goalRemove'), findsNothing, reason: 'nothing to remove yet');
      await t.tap(key('goalSave'));
      await t.pump();
      expect(find.text(en('err.goal')), findsOneWidget);
      await t.enterText(key('goalName'), '  A new phone  ');
      await t.enterText(key('goalPrice'), '0');
      await t.tap(key('goalSave'));
      await t.pump();
      expect(find.text(en('err.goal')), findsOneWidget);
      await t.enterText(key('goalPrice'), '1 299,50');
      await t.tap(key('goalSave'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
      expect((store.profile!.goal!.name, store.profile!.goal!.price), ('A new phone', 1299.5));
      expect(find.text(en('toast.saved')), findsOneWidget);
      expect(textOf(t, 'gName'), 'A new phone');
      await scrollTo(t, 'goalEdit');
      await t.tap(key('goalEdit'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
      expect(t.widget<TextField>(key('goalName')).controller!.text, 'A new phone');
      expect(t.widget<TextField>(key('goalPrice')).controller!.text, '1299.5');
      await t.tap(key('goalRemove'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
      expect(store.profile!.goal, isNull);
      expect(find.text(en('goal.empty')), findsOneWidget);
    });

    testWidgets('the goal window lays out as the web one at 360 dp', (t) async {
      await money(t, 'started');
      await scrollTo(t, 'goalEdit');
      await t.tap(key('goalEdit'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
      // The web window is in the middle of the whole screen; this one is between the bars (2 px lower).
      final dy = t.getRect(find.text(en('goal.title')).last).top - 209.3;
      expect(dy, closeTo(2, .5));
      Rect at(Rect r) => r.translate(0, -dy);
      near(at(rect(t, 'goalName')), [41, 271, 278, 48]);
      near(at(rect(t, 'goalPrice')), [41, 360.7, 278, 48]);
      near(at(rect(t, 'goalSave')), [41, 422.7, 278, 48], reason: 'no gap for an error that is not there');
      near(at(rect(t, 'goalRemove')), [41, 484.7, 278, 48]);
      near(at(box(t, 'goalCancel')), [143.1, 546.7, 73.9, 44]);
    });

    testWidgets('a goal reached says so', (t) async {
      await money(t, 'started', goal: {'name': 'Book', 'price': 20});
      expect(find.text(en('goal.done')), findsOneWidget);
      expect(textOf(t, 'gAmt'), '€20.00 / €20.00');
      expect(textOf(t, 'gPct'), '100%');
    });

    testWidgets('a name is at most 60 characters, and Back closes the window first', (t) async {
      final store = await money(t, 'started');
      await scrollTo(t, 'goalEdit');
      await t.tap(key('goalEdit'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
      await t.enterText(key('goalName'), 'x' * 70);
      await t.pump();
      expect(t.widget<TextField>(key('goalName')).controller!.text, 'x' * 60);
      await t.binding.handlePopRoute();
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
      expect(key('goalName'), findsNothing);
      expect(NafasScope.read(t.element(find.byType(Shell))).nav.current, 'money');
      expect(store.profile!.goal!.name, 'New bike');
    });
  });

  test('the router builds Today and the money page', () {
    expect(buildPage('home'), isA<TodayPage>());
    expect(buildPage('money'), isA<MoneyPage>());
  });
}
