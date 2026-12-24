// The app's texts: the same 10 languages, texts, fallbacks and plural forms as the web app's i18n.js.
// assets/i18n/*.json and test/fixtures/i18n_vectors.json come from tools/gen_i18n.cjs.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show TextDirection;

import 'package:flutter_test/flutter_test.dart';
import 'package:nafas/i18n/i18n.dart';

Map<String, String> file(String lang) =>
    Map<String, String>.from(jsonDecode(File('assets/i18n/$lang.json').readAsStringSync()) as Map);

void main() {
  final codes = [for (final l in I18n.langs) l.code];
  final all = I18n({for (final c in codes) c: file(c)});

  test("the 10 languages are the web app's, in its order", () {
    expect(codes, ['aeb', 'ar', 'en', 'fr', 'es', 'de', 'it', 'tr', 'pt', 'aeb-latn']);
    expect(I18n.langs.first.label, 'تونسي');
    expect(I18n.langs.last.label, 'Derja (latin)');
  });

  test('every language has every text, none empty', () {
    final en = file('en').keys.toSet();
    expect(en.length, greaterThan(500));
    for (final c in codes) {
      final f = file(c);
      expect(f.keys.toSet(), en, reason: c);
      expect(f.values.where((v) => v.trim().isEmpty), isEmpty, reason: c);
    }
  });

  test('the reminder and widget words exist in every language with their slots', () {
    const slots = {
      'rem.t': <String>[],
      'rem.switch': <String>[],
      'rem.note': <String>[],
      'rem.at': <String>[],
      'rem.blocked': <String>[],
      'rem.open': <String>[],
      'rem.on': <String>[],
      'rem.denied': <String>[],
      'rem.ask.t': <String>[],
      'rem.ask.b': <String>[],
      'rem.ask.yes': <String>[],
      'rem.ask.no': <String>[],
      'rem.ch': <String>[],
      'rem.p.days': ['{days}'],
      'rem.p.slip': <String>[],
      'rem.p.0': <String>[],
      'rem.p.1': <String>[],
      'rem.p.2': <String>[],
      'rem.step': ['{time}'],
      'rem.goal': ['{name}'],
      'rem.goal.b': <String>[],
      'hw.t': <String>[],
      'hw.note': <String>[],
      'hw.add': <String>[],
      'hw.saved': ['{money}'],
      'hw.starts': ['{date}'],
      'hw.empty': <String>[],
    };
    for (final c in codes) {
      final f = file(c);
      for (final MapEntry(:key, value: want) in slots.entries) {
        final text = f[key];
        expect(text?.trim(), isNotEmpty, reason: '$c $key');
        expect({for (final m in RegExp(r'\{\w+\}').allMatches(text!)) m[0]}, want.toSet(), reason: '$c $key');
      }
    }
  });

  test('t fills {name} with the values given, as the web app', () {
    expect(all.t('en', 'home.since', {'date': 'x'}), 'Since x');
    expect(all.t('en', 'c.nFollowers', {'x': 1}), '{n} followers', reason: 'a value not given stays as it is');
    expect(all.t('en', 'c.nFollowers'), '{n} followers');
    expect(all.t('en', 'c.nFollowers', {'n': 2.0}), '2 followers', reason: 'a whole number is written without ".0"');
  });

  test('a missing text falls back to English, then to its key', () {
    final s = I18n({
      'en': {'a': 'A', 'b': 'B'},
      'fr': {'b': ''},
    });
    expect(s.t('fr', 'a'), 'A');
    expect(s.t('fr', 'b'), 'B', reason: 'an empty text counts as missing');
    expect(s.t('fr', 'zzz'), 'zzz');
    expect(s.t('xx', 'a'), 'A');
  });

  test('dayWord picks the plural form of each language', () {
    final s = I18n({
      'en': {'d.one': 'one', 'd.two': 'two', 'd.few': 'few', 'd.other': 'other'},
    });
    List<String> forms(String l, List<int> ns) => [for (final n in ns) s.dayWord(l, n)];
    for (final l in ['aeb', 'ar', 'aeb-latn']) {
      expect(forms(l, [0, 1, 2, 3, 10, 11, 100]), ['other', 'one', 'two', 'few', 'few', 'other', 'other'], reason: l);
    }
    expect(forms('fr', [0, 1, 2]), ['one', 'one', 'other']);
    for (final l in ['en', 'es', 'de', 'it', 'tr', 'pt']) {
      expect(forms(l, [0, 1, 2]), ['other', 'one', 'other'], reason: l);
    }
  });

  test('direction and locale of each language', () {
    for (final c in codes) {
      expect(I18n.dir(c), c == 'aeb' || c == 'ar' ? TextDirection.rtl : TextDirection.ltr, reason: c);
    }
    expect(I18n.dir('xx'), TextDirection.ltr);
    expect(
      {for (final c in codes) c: I18n.locale(c)},
      {
        'aeb': 'ar-TN',
        'ar': 'ar-u-nu-latn',
        'en': 'en-GB',
        'fr': 'fr-FR',
        'es': 'es',
        'de': 'de-DE',
        'it': 'it-IT',
        'tr': 'tr-TR',
        'pt': 'pt-BR',
        'aeb-latn': 'fr-TN',
      },
    );
    expect(I18n.locale('xx'), 'en-GB');
  });

  test('every text with values reads as in the web app', () {
    final v = jsonDecode(File('test/fixtures/i18n_vectors.json').readAsStringSync()) as Map<String, dynamic>;
    final ts = v['t'] as List, days = v['dayWord'] as List;
    expect(ts.length, greaterThan(100));
    for (final c in ts) {
      expect(
        all.t(c['lang'] as String, c['key'] as String, (c['vars'] as Map).cast<String, Object?>()),
        c['out'],
        reason: '${c['lang']} ${c['key']}',
      );
    }
    for (final c in days) {
      expect(all.dayWord(c['lang'] as String, c['n'] as int), c['out'], reason: '${c['lang']} ${c['n']}');
    }
  });

  test('load reads the 10 files from the app assets', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final i = await I18n.load();
    for (final c in codes) {
      expect(i.t(c, 'home.since', {'date': 'x'}), all.t(c, 'home.since', {'date': 'x'}), reason: c);
    }
  });
}
