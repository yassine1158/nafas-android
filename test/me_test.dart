// Me, Settings and Reasons (js/features/me.js, index.html #me #prefs #reasons, css/pages.css, css/base.css).
// Places and sizes come from the web app at 360 x 800 with the same state and clock (shots13.py). Flutter
// rounds each line of text to a whole pixel, so places further down a page are compared within 1.5 px.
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
import 'package:nafas/ui/intro.dart';
import 'package:nafas/ui/me.dart';
import 'package:nafas/ui/scope.dart';

import '../test_screens/fonts.dart';
import '../test_screens/temp_dir.dart';
import '../test_screens/today_states.dart';

late I18n i18n;
late Formats formats;

String en(String key, [Map<String, Object?>? vars]) => i18n.t('en', key, vars);

void main() {
  late Directory dir;
  late LocalStore store;
  late PhotoStore photos;
  setUpAll(() async {
    WidgetController.hitTestWarningShouldBeFatal = true;
    await loadAppFonts();
    i18n = await I18n.load();
    formats = await Formats.load();
  });
  setUp(() => dir = Directory.systemTemp.createTempSync('nafas_me'));
  tearDown(() => deleteTestDir(dir));

  Finder key(String k) => find.byKey(Key(k));

  /// The app on a 360 dp phone with the web screenshots' system bars, in [kind]'s state, on Today and then
  /// on [page]. [extra] is more that was saved (other keys, photos).
  Future<void> open(WidgetTester t, String page,
      {String kind = 'rich', String lang = 'en', List<String>? reasons, Map<String, String> extra = const {}}) async {
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(720, 1600);
    t.view.padding = const FakeViewPadding(top: 56, bottom: 48);
    t.view.viewPadding = const FakeViewPadding(top: 56, bottom: 48);
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(() {
      t.view.reset();
      t.platformDispatcher.clearAccessibilityFeaturesTestValue();
    });
    (store, photos) = (await t.runAsync(() async {
      final s = await LocalStore.open(dir);
      await s.setItem('nafas.v1', state(kind, lang: lang, reasons: reasons));
      for (final e in extra.entries) {
        await s.setItem(e.key, e.value);
      }
      final p = await PhotoStore.open(dir, s);
      await p.put(const PhotoRec(id: 'ph1', at: now - day, type: 'image/jpeg'), Uint8List.fromList([1, 2, 3]));
      return (s, p);
    }))!;
    await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, clock: () => now));
    await t.pump();
    NafasScope.read(t.element(key('page-home'))).nav.go(page);
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
  }

  NafasScope scope(WidgetTester t) => NafasScope.read(t.element(find.byType(Scaffold).first));
  Map<String, Object?> saved() => jsonDecode(store.getItem('nafas.v1')!) as Map<String, Object?>;
  Map<String, Object?> savedProfile() => saved()['profile']! as Map<String, Object?>;
  String textOf(WidgetTester t, String k) => t
      .renderObject<RenderParagraph>(find.descendant(of: key(k), matching: find.byType(RichText)).first)
      .text
      .toPlainText();
  Rect rect(WidgetTester t, String k) => t.getRect(key(k));
  String input(WidgetTester t, String k) => t.widget<TextField>(key(k)).controller!.text;

  /// [r] is the web app's box (x, y, w, h) to within [tol] px; a null leaves that side out.
  void near(Rect r, List<double?> web, {double tol = 1, String? reason}) {
    final got = [r.left, r.top, r.width, r.height];
    for (var i = 0; i < 4; i++) {
      if (web[i] != null) expect(got[i], closeTo(web[i]!, tol), reason: '${reason ?? ''} [$i] of $got');
    }
  }

  Future<void> scrollTo(WidgetTester t, String k) async {
    await t.ensureVisible(key(k));
    await t.pump();
  }

  /// Text shown as [s], also when balancing broke it into lines (BalancedText).
  Finder shown(String s) =>
      find.byWidgetPredicate((w) => w is Text && (w.data == s || w.semanticsLabel == s), description: 'text "$s"');

  /// Taps [k] once it is in view (after a scroll under way, such as the caret brought into view, ends: a
  /// scrolling list lets no tap through).
  Future<void> tap(WidgetTester t, String k) async {
    await t.pump(const Duration(milliseconds: 400));
    await scrollTo(t, k);
    await t.tap(key(k));
    await t.pump();
  }

  group('me', () {
    testWidgets('the hub: a face, "Me" and the time smoke-free on the band; days, money saved and cravings '
        'beaten; the badges earned (renderMe)', (t) async {
      await open(t, 'me');
      expect(textOf(t, 'meName'), en('nav.me'));
      // The time since the last slip (4 days ago less 3 hours): fmtSpan(cleanMs).
      expect(textOf(t, 'meSub'), en('c.daysFree', {'n': '3 ${i18n.dayWord('en', 3)}'}));
      expect([for (var i = 0; i < 3; i++) (textOf(t, 'statV-$i'), textOf(t, 'statL-$i'))], [
        ('40', i18n.dayWord('en', 40)),
        ('€398.08', en('home.saved')),
        ('26', en('home.resisted')),
      ]);
      expect(textOf(t, 'meBadges'), '9 / 15');

      near(rect(t, 'meAv'), [18, 88, 76, 76]);
      near(rect(t, 'meName'), [110, 93.8, null, 31.5]);
      near(rect(t, 'meSub'), [110, 133.3, null, 24.8]);
      expect(rect(t, 'meHero').bottom, closeTo(194, 1));
      // Three cards as tall as the tallest; in a shorter one each row takes half the room left (a grid's
      // rows stretch), so its words start lower.
      for (final (i, x) in [(0, 18.0), (1, 129.3), (2, 240.7)]) {
        near(rect(t, 'stat-$i'), [x, 212, 101.3, 88.1]);
        near(rect(t, 'statV-$i'), [x + 9, 225, 83.3, null]);
      }
      expect(rect(t, 'statL-0').top, closeTo(256.9, 1));
      expect(rect(t, 'statL-2').top, closeTo(246.8, 1));
    });

    testWidgets('three groups of rows, each with its icon, name and arrow; the help card under them', (t) async {
      await open(t, 'me');
      expect(textOf(t, 'grp-track'), en('me.track'));
      expect(textOf(t, 'grp-community'), en('me.community'));
      expect(textOf(t, 'grp-account'), en('me.account'));
      final rows = {
        'progress': 'prog.title',
        'badges': 'prog.badges',
        'triggers': 'prog.triggers',
        'photos': 'photo.section',
        'journal': 'prog.journal',
        'user': 'c.myProfile',
        'inbox': 'c.messages',
        'doctors': 'dr.ask',
        'reasons': 'pf.reasons',
        'prefs': 'me.settings',
        'privacy': 'priv.title',
      };
      for (final MapEntry(key: id, value: k) in rows.entries) {
        expect(textOf(t, 'mT-$id'), en(k), reason: id);
      }

      near(rect(t, 'grp-track'), [18, 322.1, null, 15.8]);
      near(rect(t, 'menu-track'), [18, 349.8, 324, 312]);
      near(rect(t, 'row-progress'), [19, 350.8, 322, 62]);
      near(rect(t, 'mI-progress'), [35, 361.8, 40, 40]);
      near(rect(t, 'mT-progress'), [89, 369.4, 202, 24.8]);
      near(rect(t, 'mC-progress'), [305, 371.8, 20, 20]);
      // Rows after the first have a line at their top, inside their 62 px.
      near(rect(t, 'row-badges'), [19, 412.8, 322, 62]);
      near(rect(t, 'mI-badges'), [35, 424.3, 40, 40]);
      near(rect(t, 'meBadges'), [249.7, 432.7, 41.3, 23.3]);
      near(rect(t, 'row-journal'), [19, 598.8, 322, 62]);
      await scrollTo(t, 'helpPanel');
      final y = rect(t, 'menu-track').top - 349.8;
      near(rect(t, 'grp-community').shift(Offset(0, -y)), [18, 683.8, null, 15.8], tol: 1.5);
      near(rect(t, 'menu-community').shift(Offset(0, -y)), [18, 711.6, 324, 188], tol: 1.5);
      near(rect(t, 'menu-account').shift(Offset(0, -y)), [18, 949.3, 324, 188], tol: 1.5);
      near(rect(t, 'helpPanel').shift(Offset(0, -y)), [18, 1149.3, 324, 195.9], tol: 2);
      expect(find.text(en('pf.help')), findsOneWidget);
      expect(find.text(en('pf.helpText')), findsOneWidget);
    });

    testWidgets('each row opens its page; the face opens your profile, as My profile does', (t) async {
      await open(t, 'me');
      final nav = scope(t).nav;
      for (final id in ['progress', 'badges', 'triggers', 'photos', 'journal', 'user', 'inbox', 'doctors', 'reasons',
          'prefs', 'privacy']) {
        await tap(t, 'row-$id');
        await t.pump(const Duration(milliseconds: 600));
        expect(nav.current, id);
        nav.go('me');
        await t.pump(const Duration(milliseconds: 600));
      }
      nav.toTop(animate: false); // the band is built only near the top of the list
      await t.pump();
      await tap(t, 'meAv');
      expect(nav.current, 'user');
    });

    testWidgets('Me lists Privacy policy and opens it; Back returns', (t) async {
      await open(t, 'me');
      final nav = scope(t).nav;
      expect(textOf(t, 'mT-privacy'), en('priv.title'));
      await scrollTo(t, 'row-privacy');
      await tap(t, 'row-privacy');
      await t.pump(const Duration(milliseconds: 600));
      expect(nav.current, 'privacy');
      expect(find.byKey(const Key('priv-who')), findsOneWidget);
      expect(nav.tab, 'me', reason: 'the Me tab stays lit');
      await t.binding.handlePopRoute();
      await t.pump(const Duration(milliseconds: 600));
      expect(nav.current, 'me');
      expect(find.byKey(const Key('row-privacy')), findsOneWidget);
    });

    testWidgets('a big sum gets a smaller font to fit its card (fitText)', (t) async {
      await open(t, 'me', kind: 'long');
      expect(textOf(t, 'statV-0'), '5,840');
      expect(textOf(t, 'statV-1'), '€58,399.00');
      final money = t.renderObject<RenderParagraph>(
          find.descendant(of: key('statV-1'), matching: find.byType(RichText)));
      expect(money.text.style!.fontSize, closeTo(13.5, .3));
      expect(money.size.width, lessThanOrEqualTo(83.3 + 1));
      expect(rect(t, 'statL-1').top, closeTo(254.4, 1));
    });

    testWidgets('right to left: the face at the start (right), the rows mirrored', (t) async {
      await open(t, 'me', lang: 'ar');
      near(rect(t, 'meAv'), [266, 90.4, 76, 76]);
      expect(rect(t, 'meName').right, closeTo(250, 1));
      expect(rect(t, 'meName').height, closeTo(48, 1));
      near(rect(t, 'stat-0'), [240.7, 216.8, 101.3, 88.1], tol: 1.5);
      near(rect(t, 'mI-progress'), [285, 374.9, 40, 40], tol: 1.5);
      near(rect(t, 'mC-progress'), [35, 384.9, 20, 20], tol: 1.5);
    });
  });

  group('settings', () {
    testWidgets('the ten languages, yours pressed; another one is saved in the profile and turns the app '
        'right to left when it is written so', (t) async {
      await open(t, 'prefs');
      expect(find.text(en('me.settings')), findsOneWidget);
      near(rect(t, 'langPanel'), [18, 92, 324, 363.9]);
      near(rect(t, 'lang-aeb'), [37, 144.9, 139, 52]);
      near(rect(t, 'lang-ar'), [184, 144.9, 139, 52]);
      near(rect(t, 'lang-aeb-latn'), [184, 384.9, 139, 52]);
      bool pressed(String code) =>
          t.getSemantics(key('lang-$code')).getSemanticsData().flagsCollection.isToggled == Tristate.isTrue;
      expect([for (final l in I18n.langs) pressed(l.code)], [for (final l in I18n.langs) l.code == 'en']);

      await tap(t, 'lang-ar');
      expect(scope(t).store.lang, 'ar');
      expect(savedProfile()['lang'], 'ar');
      expect(savedProfile()['updatedAt'], now);
      expect(Directionality.of(t.element(key('langPanel'))), TextDirection.rtl);
      expect(find.text(i18n.t('ar', 'me.settings')), findsOneWidget);
      expect(pressed('ar'), isTrue);
    });

    testWidgets('your habits as saved: the quit time, the numbers and the currency', (t) async {
      await open(t, 'prefs');
      expect([input(t, 'pfPerDay'), input(t, 'pfPerPack'), input(t, 'pfPackPrice')], ['20', '20', '10']);
      expect(textOf(t, 'curCode'), 'EUR');
      expect(textOf(t, 'curName'), formats.names.name('EUR', 'en'));
      // 9 Nov 2026, 10:30 in Paris (the 'rich' state's restart).
      expect(textOf(t, 'pfQuitAt'), contains('10:30'));

      near(rect(t, 'pfForm'), [18, 469.9, 324, 445.8], tol: 1.5);
      near(rect(t, 'f-pfQuitAt'), [37, 522.9, 286, 76.5], tol: 1.5);
      near(rect(t, 'f-pfPerDay'), [37, 613.4, 137, 75.7], tol: 1.5);
      near(rect(t, 'f-pfPerPack'), [186, 613.4, 137, 75.7], tol: 1.5);
      near(rect(t, 'f-pfPackPrice'), [37, 701, 137, 75.7], tol: 1.5);
      near(rect(t, 'f-pfCurrency'), [186, 701, 137, 75.7], tol: 1.5);
      near(rect(t, 'pfSave'), [37, 790.7, 77.2, 48], tol: 1.5);
      near(rect(t, 'restartBtn'), [37, 848.7, 256.1, 48], tol: 1.5);
    });

    testWidgets('Save keeps the numbers as written (blurred, toast "Saved") and shows them as numbers', (t) async {
      await open(t, 'prefs');
      await scrollTo(t, 'pfPerDay');
      await t.enterText(key('pfPerDay'), '015');
      await t.enterText(key('pfPackPrice'), '12,5');
      await tap(t, 'pfSave');
      final p = savedProfile();
      expect([p['perDay'], p['perPack'], p['packPrice'], p['currency']], [15, 20, 12.5, 'EUR']);
      expect(p['quitAt'], richQuit, reason: 'the quit time stays to the second when it is not picked again');
      expect(p['updatedAt'], now);
      expect(find.text(en('toast.saved')), findsOneWidget);
      expect(FocusManager.instance.primaryFocus?.context?.widget is EditableText, isFalse);
      expect([input(t, 'pfPerDay'), input(t, 'pfPackPrice')], ['15', '12.5']);
    });

    testWidgets('numbers out of range: each says why, the first takes the cursor, nothing is saved; the next '
        'field in the row sits at the bottom of it', (t) async {
      await open(t, 'prefs');
      final before = store.getItem('nafas.v1');
      await scrollTo(t, 'pfPerDay');
      await t.enterText(key('pfPerDay'), '0');
      await t.enterText(key('pfPackPrice'), 'abc');
      await tap(t, 'pfSave');
      expect(store.getItem('nafas.v1'), before);
      expect(find.text(en('err.perDay')), findsOneWidget);
      expect(find.text(en('err.packPrice')), findsOneWidget);
      expect(find.text(en('toast.saved')), findsNothing);
      expect(t.widget<TextField>(key('pfPerDay')).focusNode!.hasFocus, isTrue);
      // align-items: end: the field beside an error moves down with it (prefs-errors in shots13.py).
      final y = rect(t, 'pfForm').top - 469.9;
      near(rect(t, 'f-pfPerPack').shift(Offset(0, -y)), [186, 641, 137, 75.7], tol: 1.5);
      near(rect(t, 'f-pfCurrency').shift(Offset(0, -y)), [186, 778.1, 137, 75.7], tol: 1.5);
    });

    testWidgets('a quit time picked anew is saved with Save', (t) async {
      await open(t, 'prefs');
      await tap(t, 'pfQuitAt');
      await t.pumpAndSettle();
      await t.tap(find.text('1').first);
      await t.tap(find.text('OK'));
      await t.pumpAndSettle(); // then the time, kept as it was
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      await tap(t, 'pfSave');
      expect(savedProfile()['quitAt'], DateTime(2026, 11, 1, 10, 30).millisecondsSinceEpoch);
    });

    testWidgets('Restart my counter: a restart now, the counter from now (restart)', (t) async {
      await open(t, 'prefs');
      await tap(t, 'restartBtn');
      expect(savedProfile()['quitAt'], now);
      final events = saved()['events']! as List;
      expect((events.last as Map)['type'], 'restart');
      expect((events.last as Map)['at'], now);
      expect(find.text(en('toast.restart')), findsOneWidget);
    });

    testWidgets('Copy my data: the profile and events as JSON on the clipboard, toast "Copied"', (t) async {
      String? copied;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
        return null;
      });
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await open(t, 'prefs');
      await tap(t, 'exportBtn');
      final j = jsonDecode(copied!) as Map<String, Object?>;
      expect([j['app'], j['version']], ['nafas', 1]);
      expect(j['profile'], savedProfile());
      expect(j['events'], saved()['events']);
      expect(find.text(en('toast.copied')), findsOneWidget);
      expect(find.byKey(const Key('exportText')), findsNothing);
    });

    testWidgets('when the clipboard fails, the data shows in a box, all selected, to copy by hand', (t) async {
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') throw PlatformException(code: 'no');
        return null;
      });
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await open(t, 'prefs');
      await tap(t, 'exportBtn');
      await t.pump();
      expect(find.text(en('toast.copyFail')), findsOneWidget);
      final box = t.widget<TextField>(key('exportText'));
      expect(box.readOnly, isTrue);
      expect((jsonDecode(box.controller!.text) as Map)['app'], 'nafas');
      expect(box.controller!.selection, TextSelection(baseOffset: 0, extentOffset: box.controller!.text.length));
    });

    testWidgets('Restore: a backup takes the place of everything, in its own language or else the app\'s; '
        'the box empties, toast "Data restored" (parseImport)', (t) async {
      await open(t, 'prefs');
      final backup = jsonEncode({
        'app': 'nafas',
        'version': 1,
        'profile': {
          'quitAt': now - 2 * day, 'perDay': 12, 'perPack': 25, 'packPrice': 8.5, 'currency': 'TND',
          'reasons': ['@free'], 'updatedAt': 5, 'seen': ['m20'],
        },
        'events': [
          {'id': 'x1', 'type': 'craving', 'at': now - day},
          {'id': 'bad', 'type': 'nope', 'at': now},
        ],
      });
      await scrollTo(t, 'importText');
      await t.enterText(key('importText'), backup);
      await tap(t, 'importBtn');
      final p = savedProfile();
      expect([p['quitAt'], p['perDay'], p['perPack'], p['packPrice'], p['currency'], p['lang'], p['reasons']],
          [now - 2 * day, 12, 25, 8.5, 'TND', 'en', ['@free']]);
      expect(p['updatedAt'], now);
      expect(saved()['events'], [
        {'id': 'x1', 'type': 'craving', 'at': now - day},
      ]);
      expect(input(t, 'importText'), '');
      expect(find.text(en('toast.imported')), findsOneWidget);
      expect([input(t, 'pfPerDay'), input(t, 'pfPerPack'), input(t, 'pfPackPrice')], ['12', '25', '8.5']);
    });

    testWidgets('a backup in another language turns the app to it', (t) async {
      await open(t, 'prefs');
      final j = jsonDecode(state('rich', lang: 'de')) as Map<String, Object?>;
      await scrollTo(t, 'importText');
      await t.enterText(key('importText'), jsonEncode(j));
      await tap(t, 'importBtn');
      expect(scope(t).store.lang, 'de');
      expect(find.text(i18n.t('de', 'me.settings')), findsOneWidget);
    });

    testWidgets('what is not a backup changes nothing and says so', (t) async {
      await open(t, 'prefs');
      final before = store.getItem('nafas.v1');
      await scrollTo(t, 'importText');
      await t.enterText(key('importText'), 'nope');
      await tap(t, 'importBtn');
      expect(store.getItem('nafas.v1'), before);
      expect(find.text(en('err.import')), findsOneWidget);
      expect(input(t, 'importText'), 'nope');
      await t.enterText(key('importText'), '{"profile":{"quitAt":1},"events":[]}');
      await tap(t, 'importBtn');
      expect(store.getItem('nafas.v1'), before);
      expect(find.text(en('err.import')), findsOneWidget);
    });

    testWidgets('Choose a file puts the file\'s text in the box', (t) async {
      final saved = readBackupFile;
      addTearDown(() => readBackupFile = saved);
      readBackupFile = () async => '{"app":"nafas"}';
      await open(t, 'prefs');
      await tap(t, 'importFile');
      await t.pump();
      expect(input(t, 'importText'), '{"app":"nafas"}');
      readBackupFile = () async => null; // cancelled: the box keeps what it had
      await tap(t, 'importFile');
      await t.pump();
      expect(input(t, 'importText'), '{"app":"nafas"}');
    });

    testWidgets('the data card as on the web', (t) async {
      await open(t, 'prefs');
      expect(textOf(t, 'syncNote'), en('pf.local'));
      await scrollTo(t, 'resetBtn');
      final y = rect(t, 'langPanel').top - 92;
      Rect at(String k) => rect(t, k).shift(Offset(0, -y));
      near(at('dataPanel'), [18, 929.7, 324, 448.1], tol: 2);
      near(at('syncNote'), [37, 982.7, 286, 24.8], tol: 2);
      near(at('exportBtn'), [37, 1021.5, 143.7, 48], tol: 2);
      near(at('f-import'), [37, 1083.5, 286, 151.4], tol: 2);
      near(at('importText'), [37, 1138.8, 286, 96], tol: 2);
      near(at('importFile'), [37, 1248.8, 128.3, 48], tol: 2);
      near(at('importBtn'), [175.3, 1248.8, 98.6, 48], tol: 2);
      near(at('resetBtn'), [37, 1310.8, 172, 48], tol: 2);
    });

    testWidgets('Delete all my data asks first; Cancel keeps everything', (t) async {
      await open(t, 'prefs');
      final before = store.getItem('nafas.v1');
      await tap(t, 'resetBtn');
      await t.pump(const Duration(milliseconds: 300));
      expect(shown(en('pf.resetConfirm')), findsOneWidget);
      near(rect(t, 'confirmNo'), [41, null, 134, 48]);
      near(rect(t, 'confirmYes'), [185, null, 134, 48]);
      await t.tap(key('confirmNo'));
      await t.pump(const Duration(milliseconds: 300));
      expect(shown(en('pf.resetConfirm')), findsNothing);
      expect(store.getItem('nafas.v1'), before);
      expect(photos.all(), hasLength(1));
    });

    testWidgets('Yes, delete: the profile, the events and the face photos go; the intro shows with toast '
        '"Everything was deleted"; other saved things stay', (t) async {
      await open(t, 'prefs', extra: {'nafas.games': '{"best":3}'});
      await tap(t, 'resetBtn');
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(key('confirmYes'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      expect(store.getItem('nafas.v1'), isNull);
      expect(store.getItem('nafas.games'), '{"best":3}');
      expect(photos.all(), isEmpty);
      expect(find.byType(Intro), findsOneWidget);
      expect(find.text(en('toast.reset')), findsOneWidget);
      // The files go after the list is written (real IO, one step a turn). A disk that is slow to sync (a CI
      // machine) takes seconds, so wait for the file by the clock, not by a count of turns.
      final waited = Stopwatch()..start();
      while (photos.file('ph1').existsSync() && waited.elapsed < const Duration(seconds: 10)) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump();
      }
      expect(photos.file('ph1').existsSync(), isFalse);
    });
  });

  group('reasons', () {
    testWidgets('the reasons offered, yours pressed, then your own words with a ×', (t) async {
      await open(t, 'reasons');
      expect(find.text(en('pf.reasons')), findsOneWidget);
      bool pressed(String k) =>
          t.getSemantics(key(k)).getSemanticsData().flagsCollection.isToggled == Tristate.isTrue;
      expect([for (final k in ['health', 'family', 'money']) pressed('reason-$k')], [true, false, true]);
      expect(find.text('For my kids'), findsOneWidget);
      near(rect(t, 'reasonsPanel'), [18, 92, 324, 406]);
      near(rect(t, 'reason-health'), [37, 111, 96.5, 44]);
      near(rect(t, 'reason-breath'), [157.5, 163, 128.4, 44]);
      near(rect(t, 'reason-kids'), [37, 319, 211.3, 44]);
      near(rect(t, 'own-For my kids'), [37, 371, 141.1, 46]);
      near(rect(t, 'pfOwn'), [37, 431, 206, 48]);
      near(rect(t, 'pfOwnAdd'), [251, 431, 72, 48]);
    });

    testWidgets('a tap picks or drops a reason, × drops your own; each change is saved', (t) async {
      await open(t, 'reasons');
      await tap(t, 'reason-family');
      expect(savedProfile()['reasons'], ['@health', '@money', 'For my kids', '@family']);
      await tap(t, 'reason-health');
      expect(savedProfile()['reasons'], ['@money', 'For my kids', '@family']);
      await t.tap(find.descendant(of: key('own-For my kids'), matching: find.text('×')));
      await t.pump();
      expect(savedProfile()['reasons'], ['@money', '@family']);
      expect(savedProfile()['updatedAt'], now);
    });

    testWidgets('your own words, trimmed, once; Enter adds too; at most 200 characters', (t) async {
      await open(t, 'reasons');
      await t.enterText(key('pfOwn'), '  To run again  ');
      await tap(t, 'pfOwnAdd');
      expect(savedProfile()['reasons'], ['@health', '@money', 'For my kids', 'To run again']);
      expect(input(t, 'pfOwn'), '');
      await t.enterText(key('pfOwn'), 'For my kids');
      await tap(t, 'pfOwnAdd');
      expect(savedProfile()['reasons'], hasLength(4));
      expect(input(t, 'pfOwn'), '');
      await t.enterText(key('pfOwn'), 'Sleep well');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pump();
      expect((savedProfile()['reasons']! as List).last, 'Sleep well');
      await t.enterText(key('pfOwn'), 'x' * 250);
      expect(input(t, 'pfOwn'), hasLength(200));
    });

    testWidgets('with 20 reasons no more can be added (the most a profile keeps)', (t) async {
      await open(t, 'reasons', reasons: [for (var i = 0; i < 20; i++) 'r$i']);
      await t.enterText(key('pfOwn'), 'one more');
      await tap(t, 'pfOwnAdd');
      await tap(t, 'reason-health');
      expect(savedProfile()['reasons'], [for (var i = 0; i < 20; i++) 'r$i']);
      await t.tap(find.descendant(of: key('own-r0'), matching: find.text('×')));
      await t.pump();
      await tap(t, 'reason-health');
      expect((savedProfile()['reasons']! as List).last, '@health');
    });
  });
}
