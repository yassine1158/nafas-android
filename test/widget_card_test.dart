// What the home screen widget gets from the app: a card it can draw from by itself, hour after hour, and
// money written by the same pattern as the app. test/fixtures/widget_vectors.json holds cards and what the
// widget must show for them; the Android unit test (WidgetTextTest.kt) reads the same file.
// Write it again after a change: NAFAS_WRITE_VECTORS=1 TZ=Europe/Paris flutter test test/widget_card_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nafas/core/core.dart';
import 'package:nafas/core/formats.dart';
import 'package:nafas/core/model.dart';
import 'package:nafas/data/widget_card.dart';
import 'package:nafas/i18n/i18n.dart';

Map<String, String> file(String lang) =>
    Map<String, String>.from(jsonDecode(File('assets/i18n/$lang.json').readAsStringSync()) as Map);

const vectorsPath = 'test/fixtures/widget_vectors.json';

/// Amounts where writing money goes wrong first: half-way cases (1.005 is a little under it as a double), a carry
/// into a new digit (999.995), groups.
const amounts = [0.0, .004, .005, 1.0, 1.005, 12.5, 999.995, 1234.5, 98765.432, 1234567.891];

void main() {
  final i18n = I18n({for (final l in I18n.langs) l.code: file(l.code)});
  final f = Formats.fromJson(jsonDecode(File('assets/i18n/formats.json').readAsStringSync()) as Map<String, dynamic>);
  final langs = [for (final l in I18n.langs) l.code];
  final quit = DateTime(2027, 1, 10, 21, 30).millisecondsSinceEpoch;

  Profile prof(String currency, {int? q, double perDay = 20, double perPack = 20, double packPrice = 9.5}) => Profile(
    quitAt: q ?? quit,
    perDay: perDay,
    perPack: perPack,
    packPrice: packPrice,
    currency: currency,
    updatedAt: 0,
  );

  List<Event> slips(int q) => [
    Event(id: 'a', type: 'slip', at: q + 3 * kDay, count: 2),
    Event(id: 'b', type: 'slip', at: q + 40 * kDay),
    Event(id: 'c', type: 'craving', at: q + 41 * kDay),
  ];

  test('the money pattern writes money exactly as the app', () {
    var n = 0;
    for (final cur in [...f.currencyCodes, 'XYZ', 'dinars', 'دينار']) {
      for (final lang in [...langs, 'xx']) {
        final p = f.moneyPattern(cur, lang);
        for (final a in amounts) {
          expect(p.format(a), f.money(a, cur, lang), reason: '$cur $lang $a');
          n++;
        }
      }
    }
    expect(n, greaterThan(15000));
    expect(f.currencyCodes, containsAll(['EUR', 'TND', 'USD', 'JPY', 'BHD']));
  });

  test('the pattern says what the widget needs to write money by itself', () {
    expect(f.moneyPattern('EUR', 'fr').toJson(), {
      'pre': '',
      'suf': '\u00a0€',
      'grp': '\u202f',
      'dec': ',',
      'frac': 2,
      'minGroup': 1,
      'trim': false,
      'iso': false,
    });
    expect(f.moneyPattern('USD', 'ar').toJson()['iso'], isTrue, reason: 'no Arabic letters: kept in one piece');
    expect(f.moneyPattern('TND', 'ar').toJson()['iso'], isFalse);
    expect(f.moneyPattern('dinars', 'en').toJson(), containsPair('trim', true));
  });

  test('the card holds what the widget shows', () {
    final now = quit + 5 * kDay + 3 * kHour;
    for (final (lang, cur) in [('en', 'EUR'), ('ar', 'TND')]) {
      final p = prof(cur);
      final c = widgetCard(profile: p, events: slips(quit), now: now, i18n: i18n, formats: f, lang: lang);
      expect(c['v'], 1);
      expect(c['start'], quit);
      expect(c['perDay'], 20);
      expect(c['slipCigs'], 3, reason: 'each slip from the quit time on counts, as in the app; one with no count is 1');
      expect(c['perCig'], 9.5 / 20);
      expect(c['words'], [for (var n = 0; n < 12; n++) '${i18n.dayWord(lang, n)} ${i18n.t(lang, 'home.ringOnWay')}'],
          reason: 'slips since the quit time: the words Today shows then');
      final clean = widgetCard(profile: p, events: const [], now: now, i18n: i18n, formats: f, lang: lang);
      expect(clean['words'],
          [for (var n = 0; n < 12; n++) '${i18n.dayWord(lang, n)} ${i18n.t(lang, 'home.ringLabel')}']);
      expect(c['money'], f.moneyPattern(cur, lang).toJson());
      expect(c['saved'], i18n.t(lang, 'hw.saved'));
      expect(c['saved'], contains('{money}'));
      expect(c['sos'], i18n.t(lang, 'home.sos'));
      expect(c['starts'], i18n.t(lang, 'hw.starts', {'date': f.dateTime(quit, lang)}));
      expect(jsonDecode(jsonEncode(c)), c, reason: 'it goes to the phone as JSON');
    }
  });

  test('with no profile the card only invites', () {
    expect(widgetCard(profile: null, events: const [], now: quit, i18n: i18n, formats: f, lang: 'fr'), {
      'v': 1,
      'empty': i18n.t('fr', 'hw.empty'),
    });
  });

  test('the vectors match the app and the file', () {
    final cases = <Map<String, Object?>>[];
    void add(Map<String, Object?> card, int at, Map<String, Object?> shown) =>
        cases.add({'card': card, 'now': at, ...shown});
    final combos = [
      ('en', 'EUR'),
      ('fr', 'EUR'),
      ('es', 'EUR'),
      ('de', 'EUR'),
      ('it', 'EUR'),
      ('pt', 'BRL'),
      ('tr', 'TRY'),
      ('ar', 'TND'),
      ('aeb', 'TND'),
      ('aeb-latn', 'TND'),
      ('en', 'JPY'),
      ('en', 'dinars'),
      ('ar', 'USD'),
      ('aeb', 'BHD'),
      ('en', 'XYZ'),
    ];
    const elapsed = [
      0,
      5 * kHour,
      kDay,
      2 * kDay,
      3 * kDay,
      10 * kDay,
      11 * kDay,
      12 * kDay,
      100 * kDay,
      1234 * kDay,
      1234 * kDay + 7 * kHour + 33 * kMin,
    ];
    for (final (lang, cur) in combos) {
      final p = prof(cur, perDay: 17, perPack: 19, packPrice: 31.7);
      final events = slips(p.quitAt);
      for (final e in elapsed) {
        final built = p.quitAt + e;
        final card = widgetCard(profile: p, events: events, now: built, i18n: i18n, formats: f, lang: lang);
        for (final at in [built, built + 26 * kHour + 7 * kMin]) {
          final s = computeStats(p, events, at);
          add(card, at, {
            'number': f.fmtInt(s.d, lang),
            'label': '${i18n.dayWord(lang, s.d)} ${i18n.t(lang, daysLabelKey(s))}',
            'money': i18n.t(lang, 'hw.saved', {'money': f.money(s.money, cur, lang)}),
            'starts': null,
            'empty': null,
          });
        }
      }
      final card = widgetCard(profile: p, events: events, now: p.quitAt - kDay, i18n: i18n, formats: f, lang: lang);
      add(card, p.quitAt - 3 * kHour, {
        'number': null,
        'label': null,
        'money': null,
        'starts': card['starts'],
        'empty': null,
      });
    }
    for (final lang in langs) {
      final card = widgetCard(profile: null, events: const [], now: quit, i18n: i18n, formats: f, lang: lang);
      add(card, quit, {'number': null, 'label': null, 'money': null, 'starts': null, 'empty': card['empty']});
    }
    // Money alone, where no card lands: the widget writes these as the app does too.
    final money = [
      for (final (lang, cur) in combos)
        for (final a in amounts)
          {'pattern': f.moneyPattern(cur, lang).toJson(), 'amount': a, 'text': f.money(a, cur, lang)},
    ];
    final text = '${const JsonEncoder.withIndent(' ').convert({'cards': cases, 'money': money})}\n';
    if (Platform.environment['NAFAS_WRITE_VECTORS'] == '1') File(vectorsPath).writeAsStringSync(text);
    expect(
      File(vectorsPath).readAsStringSync(),
      text,
      reason: 'run NAFAS_WRITE_VECTORS=1 TZ=Europe/Paris flutter test test/widget_card_test.dart',
    );
    expect(cases.length, greaterThan(300));
    expect(money.length, 150);
  });
}
