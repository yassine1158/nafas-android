// The privacy policy (Me → Privacy policy, and the join card's link): every section in each language, with
// how to reach us and the deletion page filled in, and the community's rules one a line.
import 'dart:io';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/app.dart';
import 'package:nafas/app_info.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/data/local_store.dart';
import 'package:nafas/data/photo_store.dart';
import 'package:nafas/i18n/i18n.dart';
import 'package:nafas/ui/privacy.dart';
import 'package:nafas/ui/scope.dart';

import '../test_screens/fonts.dart';
import '../test_screens/temp_dir.dart';
import '../test_screens/today_states.dart';

late I18n i18n;
late Formats formats;

void main() {
  late Directory dir;
  setUpAll(() async {
    WidgetController.hitTestWarningShouldBeFatal = true;
    await loadAppFonts();
    i18n = await I18n.load();
    formats = await Formats.load();
  });
  setUp(() => dir = Directory.systemTemp.createTempSync('nafas_privacy'));
  tearDown(() => deleteTestDir(dir));

  Finder key(String k) => find.byKey(Key(k));
  String textOf(WidgetTester t, String k) => t
      .renderObject<RenderParagraph>(find.descendant(of: key(k), matching: find.byType(RichText)).first)
      .text
      .toPlainText();

  /// The app in [lang] on a phone tall enough to build the whole page, on [page].
  Future<NafasScope> open(WidgetTester t, String page, {String lang = 'en'}) async {
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(720, 24000);
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(() {
      t.view.reset();
      t.platformDispatcher.clearAccessibilityFeaturesTestValue();
    });
    await t.pumpWidget(const SizedBox()); // a fresh app each time, on Today
    final (store, photos) = (await t.runAsync(() async {
      final s = await LocalStore.open(dir);
      await s.setItem('nafas.v1', state('rich', lang: lang));
      return (s, await PhotoStore.open(dir, s));
    }))!;
    await t.pumpWidget(NafasApp(store: store, photos: photos, i18n: i18n, formats: formats, clock: () => now));
    await t.pump();
    final scope = NafasScope.read(t.element(key('page-home')));
    scope.nav.go(page);
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    return scope;
  }

  test('the sections: who we are first, the rules last; the website reads the same list', () {
    expect(privacySections.first, 'who');
    expect(privacySections.last, 'rules');
    expect(privacySections.toSet(), hasLength(privacySections.length));
  });

  test('how to reach us and the deletion page are the website\'s', () {
    expect(siteUrl, 'https://yassine1158.github.io/nafas-android/');
    expect(deleteUrl, '${siteUrl}delete.html');
    expect(privacyUrl, '${siteUrl}privacy.html');
    expect(issuesUrl, 'https://github.com/yassine1158/nafas-android/issues');
    expect(privacyContact, contactEmail.isEmpty ? issuesUrl : contactEmail,
        reason: 'no public email yet: people write on the issues page');
    expect(DateTime.tryParse(privacyDate), isNotNull, reason: 'an ISO date');
  });

  test('the phone section tells about the reminders and the widget in every language, before deleting it all', () {
    // The widget's name as the Settings panel gives it (hw.t).
    const widget = {
      'en': 'widget', 'fr': 'widget', 'es': 'widget', 'it': 'widget', 'pt': 'widget', 'tr': 'widget', //
      'aeb-latn': 'widget', 'de': 'Widget', 'ar': 'أداة الشاشة الرئيسية', 'aeb': 'ويدجت',
    };
    expect(widget.keys.toSet(), {for (final l in I18n.langs) l.code});
    for (final MapEntry(key: lang, value: word) in widget.entries) {
      final phone = i18n.t(lang, 'priv.phone');
      expect(phone, contains(word), reason: lang);
      expect(phone.toLowerCase(), contains(i18n.t(lang, 'rem.t').toLowerCase()), reason: '$lang: the reminders');
      expect(phone.indexOf(word), lessThan(phone.indexOf(i18n.t(lang, 'pf.reset'))), reason: '$lang: then deleting');
    }
  });

  testWidgets('privacy page shows every section in each language, placeholders filled', (t) async {
    for (final lang in [for (final l in I18n.langs) l.code]) {
      String tr(String k, [Map<String, Object?>? v]) => i18n.t(lang, k, v);
      await open(t, 'privacy', lang: lang);
      final date = formats.date(DateTime.parse('${privacyDate}T12:00:00').millisecondsSinceEpoch, lang);
      expect(textOf(t, 'privDate'), tr('priv.updated', {'date': date}), reason: lang);
      for (final s in privacySections) {
        // A long heading is balanced over two lines: a line break where a space was.
        expect(textOf(t, 'privT-$s').replaceAll('\n', ' '), tr('priv.$s.t'), reason: '$lang $s');
        if (s == 'rules') continue;
        final body = textOf(t, 'privB-$s');
        expect(body, tr('priv.$s', {'contact': privacyContact, 'deleteUrl': deleteUrl}), reason: '$lang $s');
        expect(body, isNot(contains('{')), reason: '$lang $s: every placeholder filled');
      }
      for (final s in ['who', 'age']) {
        expect(textOf(t, 'privB-$s'), contains(privacyContact), reason: '$lang $s');
      }
      expect(textOf(t, 'privB-keep'), contains(deleteUrl), reason: lang);
      final rules = tr('com.rules').split('\n');
      expect(rules, hasLength(8), reason: lang);
      expect([for (var i = 0; i < rules.length; i++) textOf(t, 'rule-$i')], rules, reason: lang);
      expect(key('rule-${rules.length}'), findsNothing);
    }
  });

  testWidgets('the words can be selected and copied', (t) async {
    await open(t, 'privacy');
    expect(find.ancestor(of: key('privB-who'), matching: find.byType(SelectionArea)), findsOneWidget);
  });

  testWidgets('opened from the community it keeps the community tab lit, from Me the Me tab', (t) async {
    final nav = (await open(t, 'community')).nav;
    nav.go('privacy');
    expect(nav.tab, 'community');
    nav.back();
    expect(nav.current, 'community');
    nav.go('me');
    nav.go('privacy');
    expect(nav.tab, 'me');
    nav.go('home');
    expect(nav.tab, 'home');
  });
}
