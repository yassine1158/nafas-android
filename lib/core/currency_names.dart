/// What the currency picker shows and searches (js/features/currency.js): each currency's name in
/// the app's languages, its narrow symbol, and its English name, as the web app got them from the
/// browser's Intl. They come from assets/money/names.json (tools/gen_currency_names.cjs).
library;

import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import 'core.dart';

class CurrencyNames {
  CurrencyNames.fromJson(Map<String, dynamic> j)
      : _names = {for (final e in (j['names'] as Map).entries) e.key as String: _strings(e.value)},
        _sym = {for (final e in (j['sym'] as Map).entries) e.key as String: _strings(e.value)},
        _en = _strings(j['en']),
        _fold = {for (final e in (j['fold'] as Map).entries) int.parse(e.key as String): e.value as String};

  /// No names at all (tests that do not show currencies).
  CurrencyNames.none() : _names = const {}, _sym = const {}, _en = const {}, _fold = const {};

  static const asset = 'assets/money/names.json';

  static Future<CurrencyNames> load([AssetBundle? bundle]) async =>
      CurrencyNames.fromJson(jsonDecode(await (bundle ?? rootBundle).loadString(asset)) as Map<String, dynamic>);

  static Map<String, String> _strings(Object? m) => Map<String, String>.from(m as Map);

  final Map<String, Map<String, String>> _names, _sym;
  final Map<String, String> _en;
  final Map<int, String> _fold;

  /// The usual ones, after the chosen one and the phone's region's (currency.js SUGGEST).
  static const _suggest = ['TND', 'EUR', 'USD', 'DZD', 'MAD', 'LYD', 'EGP', 'SAR', 'AED', 'QAR', 'GBP', 'CAD', 'TRY'];

  static final _marks = RegExp('[\u0300-\u036f\u064b-\u0652\u0640]');

  /// The name of [code] in [lang] (English for an unknown language), or '' when the browser had none.
  String name(String code, String lang) => (_names[lang] ?? _en)[code] ?? '';

  /// The narrow symbol of [code] in [lang] ("$", "DT"), or '' when it is the code itself.
  String symbol(String code, String lang) => _sym[lang]?[code] ?? '';

  /// [s] in lower case without accents, Arabic vowel marks or tatweel, as currency.js folded it.
  String fold(String s) {
    final out = StringBuffer();
    for (final r in s.runes) {
      out.write(_fold[r] ?? String.fromCharCode(r).toLowerCase());
    }
    return out.toString().replaceAll(_marks, '');
  }

  /// Every currency, and [chosen] at the end when it is a saved code that is not among them.
  List<String> all(String? chosen) =>
      chosen == null || chosen.isEmpty || currencies.contains(chosen) ? currencies : [...currencies, chosen];

  /// The currencies whose code, name in [lang] or English name holds [query], folded.
  List<String> search(String query, String lang, {String? chosen}) {
    final q = fold(query.trim());
    return [
      for (final c in all(chosen))
        if (fold(c).contains(q) || fold(name(c, lang)).contains(q) || fold(_en[c] ?? '').contains(q)) c,
    ];
  }

  /// What the picker offers first: [chosen], the currency of the phone's region, then the usual ones.
  List<String> suggested(String? chosen, List<String> deviceLangs) => {
        if (chosen != null && chosen.isNotEmpty) chosen,
        guessCurrency(deviceLangs),
        ..._suggest,
      }.toList();
}
