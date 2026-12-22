// The app shell: tabs, sub-pages, Back (js/app/nav.js), layers, direction, dark mode, system bars.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/router.dart';
import 'package:nafas/ui/scope.dart';
import 'package:nafas/ui/shell.dart';
import 'package:nafas/ui/sub_page.dart';
import 'package:nafas/ui/theme.dart';

import '../test_screens/fonts.dart';
import '../test_screens/temp_dir.dart';
import '../test_screens/today_states.dart' show allIds;

late I18n i18n;
late Formats formats;
const now = 1780000000000; // 2026-05-28

String profile({String? lang}) => jsonEncode({
      'profile': {
        'quitAt': now - 3 * 86400000, 'perDay': 12, 'perPack': 20, 'packPrice': 10, 'currency': 'EUR',
        'lang': ?lang, 'reasons': ['Breathe'], 'updatedAt': now, 'seen': allIds, 'goal': null,
      },
      'events': [],
    });

/// Every page as a tall list, so it can scroll.
Widget tallPage(String id) => NafasPage(id: id, children: [
      for (var i = 0; i < 40; i++) SizedBox(height: 100, child: Text('$id row $i')),
    ]);

void main() {
  late Directory dir;
  setUpAll(() async {
    WidgetController.hitTestWarningShouldBeFatal = true; // a tap that misses its target fails the test
    await loadAppFonts();
    i18n = await I18n.load();
    formats = await Formats.load();
  });
  setUp(() => dir = Directory.systemTemp.createTempSync('nafas_nav'));
  tearDown(() => deleteTestDir(dir));

  /// The app on Today, with a profile (in [lang] if given) and every page from [pageBuilder].
  Future<NavModel> start(WidgetTester t, {String? lang, Widget Function(String)? pageBuilder}) async {
    final (store, photos) = (await t.runAsync(() async {
      final s = await LocalStore.open(dir);
      await s.setItem('nafas.v1', profile(lang: lang));
      return (s, await PhotoStore.open(dir, s));
    }))!;
    await t.pumpWidget(NafasApp(
      store: store,
      photos: photos,
      i18n: i18n,
      formats: formats,
      clock: () => now,
      pageBuilder: pageBuilder ?? buildPage,
    ));
    await t.pumpAndSettle();
    return NafasScope.of(t.element(find.byType(Shell))).nav;
  }

  Finder page(String id) => find.byKey(ValueKey('page-$id'));
  Finder tab(String id) => find.byKey(Key('tab-$id'));
  ScrollPosition scroll(WidgetTester t, String id) =>
      t.state<ScrollableState>(find.descendant(of: page(id), matching: find.byType(Scrollable)).first).position;
  bool selected(WidgetTester t, String id) =>
      t.getSemantics(tab(id)).getSemanticsData().flagsCollection.isSelected == Tristate.isTrue;

  Future<void> back(WidgetTester t) async {
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
  }

  /// Records the calls the app makes to the platform (leaving the app, system bar styles).
  List<MethodCall> platformCalls(WidgetTester t) {
    final calls = <MethodCall>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      calls.add(c);
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    return calls;
  }

  testWidgets('opens on Today with the five tabs, Today marked', (t) async {
    await start(t);
    expect(page('home'), findsOneWidget);
    for (final (id, key) in [('home', 'nav.home'), ('health', 'nav.health'), ('community', 'nav.community'),
      ('move', 'nav.move'), ('me', 'nav.me')]) {
      expect(find.descendant(of: tab(id), matching: find.text(i18n.t('en', key))), findsOneWidget);
    }
    expect(selected(t, 'home'), isTrue);
    expect(selected(t, 'me'), isFalse);
    // At the bottom of the 800 x 600 screen, five equal tabs 62 px high under a 1 px line.
    expect(t.getRect(tab('home')), const Rect.fromLTWH(0, 538, 160, 62));
    expect(t.getRect(tab('me')), const Rect.fromLTWH(640, 538, 160, 62));
  });

  testWidgets("tabs switch, and each tab's page is where it was left", (t) async {
    final nav = await start(t, pageBuilder: tallPage);
    await t.tap(tab('health'));
    await t.pumpAndSettle();
    expect(page('health'), findsOneWidget);
    expect(page('home'), findsNothing);
    expect(selected(t, 'health'), isTrue);
    expect(nav.stack, ['home', 'health']);
    scroll(t, 'health').jumpTo(700);
    await t.tap(tab('me'));
    await t.pumpAndSettle();
    expect(page('me'), findsOneWidget);
    expect(nav.stack, ['home', 'me']);
    await t.tap(tab('health'));
    await t.pumpAndSettle();
    expect(scroll(t, 'health').pixels, 700);
    await t.tap(tab('home'));
    await t.pumpAndSettle();
    expect(nav.stack, ['home']);
    expect(page('health'), findsNothing);
  });

  testWidgets('a sub-page lights its tab, shows its title and goes back where it came from', (t) async {
    final nav = await start(t);
    nav.go('progress'); // from Today's shortcut
    await t.pumpAndSettle();
    expect(page('progress'), findsOneWidget);
    expect(find.text(i18n.t('en', 'prog.title')), findsOneWidget);
    expect(selected(t, 'me'), isTrue);
    expect(nav.stack, ['home', 'progress']);
    await back(t);
    expect(page('home'), findsOneWidget);
    expect(nav.stack, ['home']);

    await t.tap(tab('me'));
    await t.pumpAndSettle();
    nav.go('progress'); // from Me
    await t.pumpAndSettle();
    expect(nav.stack, ['home', 'me', 'progress']);
    await t.tap(find.byKey(const Key('back'))); // the bar's arrow
    await t.pumpAndSettle();
    expect(page('me'), findsOneWidget);
    expect(nav.stack, ['home', 'me']);
  });

  testWidgets('Back walks back through sub-pages opened from sub-pages', (t) async {
    final nav = await start(t);
    await t.tap(tab('me'));
    await t.pumpAndSettle();
    nav.go('progress');
    nav.go('badges'); // the progress page links to the badges
    await t.pumpAndSettle();
    expect(nav.stack, ['home', 'me', 'progress', 'badges']);
    await back(t);
    expect(nav.stack, ['home', 'me', 'progress']);
    expect(page('progress'), findsOneWidget);
    await back(t);
    expect(nav.stack, ['home', 'me']);
    expect(page('me'), findsOneWidget);
  });

  testWidgets('a page you go back to is where you left it; one opened anew starts at the top', (t) async {
    final nav = await start(t, pageBuilder: tallPage);
    await t.tap(tab('me'));
    await t.pumpAndSettle();
    scroll(t, 'me').jumpTo(500);
    nav.go('progress');
    await t.pumpAndSettle();
    scroll(t, 'progress').jumpTo(300);
    await back(t);
    expect(scroll(t, 'me').pixels, 500);
    nav.go('progress');
    await t.pumpAndSettle();
    expect(scroll(t, 'progress').pixels, 0);
  });

  testWidgets('Back on a tab goes to Today, and on Today leaves the app', (t) async {
    final calls = platformCalls(t);
    await start(t);
    await t.tap(tab('health'));
    await t.pumpAndSettle();
    await back(t);
    expect(page('home'), findsOneWidget);
    expect(calls.where((c) => c.method == 'SystemNavigator.pop'), isEmpty);
    await back(t);
    expect(calls.where((c) => c.method == 'SystemNavigator.pop'), hasLength(1));
    expect(page('home'), findsOneWidget);
  });

  testWidgets('Back with a layer open closes only the layer', (t) async {
    final nav = await start(t);
    await t.tap(tab('me'));
    await t.pumpAndSettle();
    nav.go('progress');
    await t.pumpAndSettle();
    openLayer(t.element(page('progress')), const ColoredBox(key: Key('layer'), color: Color(0xFF0B1D55)));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('layer')), findsOneWidget);
    await back(t);
    expect(find.byKey(const Key('layer')), findsNothing);
    expect(page('progress'), findsOneWidget);
    expect(nav.stack, ['home', 'me', 'progress']);
  });

  testWidgets('tapping the tab you are on brings its page back to the top', (t) async {
    final nav = await start(t, pageBuilder: tallPage);
    await t.tap(tab('health'));
    await t.pumpAndSettle();
    scroll(t, 'health').jumpTo(900);
    await t.tap(tab('health'));
    await t.pumpAndSettle();
    expect(scroll(t, 'health').pixels, 0);
    // On a sub-page its tab opens the tab's own page.
    nav.go('symptoms');
    await t.pumpAndSettle();
    await t.tap(tab('health'));
    await t.pumpAndSettle();
    expect(nav.stack, ['home', 'health']);
  });

  testWidgets('the brand goes to Today', (t) async {
    final nav = await start(t);
    await t.tap(tab('health'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('brand')));
    await t.pumpAndSettle();
    expect(nav.stack, ['home']);
  });

  testWidgets("a community page opened from elsewhere sits on the community tab: Back goes there (navRoot)",
      (t) async {
    final nav = await start(t);
    nav.go('me');
    await t.pumpAndSettle();
    nav.go('inbox');
    await t.pumpAndSettle();
    expect(nav.stack, ['home', 'community', 'inbox']);
    expect(selected(t, 'community'), isTrue);
    await back(t);
    expect(nav.current, 'community');
    await back(t);
    expect(nav.current, 'home');
  });

  testWidgets('pages not ported yet show their title', (t) async {
    final nav = await start(t);
    nav.go('badges');
    await t.pumpAndSettle();
    expect(find.text(i18n.t('en', 'prog.badges')), findsOneWidget);
    await t.tap(tab('community'));
    await t.pumpAndSettle();
    expect(find.descendant(of: page('community'), matching: find.text(i18n.t('en', 'nav.community'))), findsOneWidget);
  });

  testWidgets('Arabic runs right to left', (t) async {
    await start(t, lang: 'ar');
    expect(Directionality.of(t.element(page('home'))), TextDirection.rtl);
    expect(find.descendant(of: tab('home'), matching: find.text(i18n.t('ar', 'nav.home'))), findsOneWidget);
    expect(t.getCenter(tab('home')).dx, greaterThan(t.getCenter(tab('me')).dx));
  });

  testWidgets("dark mode follows the phone's", (t) async {
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    await start(t);
    expect(NafasColors.of(t.element(page('home'))), NafasColors.dark);
    expect(Theme.of(t.element(page('home'))).scaffoldBackgroundColor, NafasColors.dark.bg);
  });

  testWidgets('system bars: light over the band and on dark layers, dark navigation icons on a light page',
      (t) async {
    platformCalls(t);
    await start(t);
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.light);
    expect(SystemChrome.latestStyle?.systemNavigationBarIconBrightness, Brightness.dark);
    openLayer(t.element(page('home')), const ColoredBox(key: Key('layer'), color: Color(0xFF0B1D55)));
    await t.pumpAndSettle();
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.light);
    expect(SystemChrome.latestStyle?.systemNavigationBarIconBrightness, Brightness.light);
    await back(t);
    expect(SystemChrome.latestStyle?.systemNavigationBarIconBrightness, Brightness.dark);
  });

  testWidgets('in dark mode the navigation icons are light', (t) async {
    platformCalls(t);
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    await start(t);
    expect(SystemChrome.latestStyle?.systemNavigationBarIconBrightness, Brightness.light);
  });

  testWidgets('a scrolled page puts dark status icons on its light background', (t) async {
    platformCalls(t);
    await start(t, pageBuilder: tallPage);
    scroll(t, 'home').jumpTo(1500);
    await t.pumpAndSettle();
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.dark);
    scroll(t, 'home').jumpTo(0);
    await t.pumpAndSettle();
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.light);
  });

  // Long tab names (German, Turkish, Portuguese...) on a small phone: on two lines if they must,
  // never cut inside a word.
  for (final width in [360.0, 320.0]) {
    for (final (:code, label: _) in I18n.langs) {
      testWidgets('at $width px in $code no tab name is cut inside a word', (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = Size(width, 800);
        addTearDown(t.view.reset);
        await start(t, lang: code);
        for (final id in tabs) {
          final p = t.renderObject<RenderParagraph>(find.descendant(of: tab(id), matching: find.byType(RichText)));
          for (final word in p.text.toPlainText().split(RegExp(r'\s+'))) {
            final m = TextPainter(
              text: TextSpan(text: word, style: p.text.style),
              textDirection: p.textDirection,
              textScaler: p.textScaler,
            )..layout();
            expect(m.width, lessThanOrEqualTo(p.constraints.maxWidth), reason: '$code, $id: "$word"');
            m.dispose();
          }
        }
      });
    }
  }

  testWidgets('the tab bar steps aside while the keyboard is open', (t) async {
    await start(t);
    expect(tab('home').hitTestable(), findsOneWidget);
    t.view.viewInsets = const FakeViewPadding(bottom: 900);
    addTearDown(t.view.resetViewInsets);
    await t.pumpAndSettle();
    expect(tab('home').hitTestable(), findsNothing);
  });
}
