// The currency picker's data (js/features/currency.js): each currency's name and symbol in the app's
// languages and the search, as the web app got them from the browser. The expected values come
// from tools/gen_currency_names.cjs, which runs currency.js's code in Node.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nafas/core/core.dart';
import 'package:nafas/core/currency_names.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late CurrencyNames names;
  setUpAll(() async => names = await CurrencyNames.load());
  final vectors = jsonDecode(File('test/fixtures/currency_search.json').readAsStringSync()) as Map<String, dynamic>;

  test('names and symbols in the app language, as the browser gave them', () {
    expect(names.name('TND', 'fr'), 'dinar tunisien');
    expect(names.name('TND', 'aeb'), 'دينار تونسي');
    expect(names.name('USD', 'en'), 'US Dollar');
    expect(names.name('USD', 'xx'), 'US Dollar', reason: 'an unknown language falls back to English');
    expect(names.name('QQQ', 'en'), '', reason: 'a code the browser did not know has no name');
    expect(names.symbol('USD', 'ar'), r'US$');
    expect(names.symbol('TND', 'aeb-latn'), 'DT');
    expect(names.symbol('TND', 'en'), '', reason: 'the symbol is the code itself');
  });

  test('a search folds case, accents and Arabic vowel marks as currency.js did', () {
    final folds = vectors['folds'] as List;
    expect(folds.length, greaterThan(2000));
    for (final f in folds) {
      expect(names.fold(f[0] as String), f[1], reason: f[0] as String);
    }
  });

  test('a search finds a currency by its code, its name or its English name', () {
    final searches = vectors['searches'] as List;
    expect(searches.length, 120);
    for (final s in searches) {
      expect(names.search(s[1] as String, s[0] as String), s[2], reason: '${s[0]} "${s[1]}"');
    }
  });

  test('a saved code that is not in the list is still there to find and keep', () {
    expect(names.all('EUR'), currencies);
    expect(names.all('XYZ'), [...currencies, 'XYZ']);
    expect(names.search('xyz', 'en', chosen: 'XYZ'), ['XYZ']);
  });

  test("suggested: the chosen one, the phone's region's, then the usual ones, each once", () {
    expect(names.suggested('EUR', const ['fr-TN']),
        ['EUR', 'TND', 'USD', 'DZD', 'MAD', 'LYD', 'EGP', 'SAR', 'AED', 'QAR', 'GBP', 'CAD', 'TRY']);
    expect(names.suggested('TND', const ['en-US']).take(3), ['TND', 'USD', 'EUR']);
  });
}
