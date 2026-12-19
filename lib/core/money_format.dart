/// Money written exactly as the web app wrote it (the browser's Intl, narrow currency symbols).
/// The marks and symbols of each language come from assets/money/formats.json
/// (tools/gen_money_formats.cjs); test/core_test.dart checks the result against the web app.
library;

import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import 'currency_names.dart';

class _Marks {
  _Marks.fromJson(Map<dynamic, dynamic> j)
      : grp = j['grp'] as String,
        dec = j['dec'] as String,
        minGroup = j['minGroup'] as int,
        neg = j['neg'] as String;

  /// Thousands mark, decimal mark.
  final String grp, dec;

  /// 1: group from 4 digits on (1,234); 2: from 5 digits on (1234 but 12.345).
  final int minGroup;

  /// What comes before a negative number: "-", or in Arabic a left-to-right mark and "-".
  final String neg;
}

typedef _Around = (String before, String after);

_Around _around(Object? v) => ((v as List)[0] as String, v[1] as String);

class MoneyFormats {
  MoneyFormats.fromJson(Map<String, dynamic> j, [CurrencyNames? names])
      : names = names ?? CurrencyNames.none(),
        _marks = {for (final e in (j['langs'] as Map).entries) e.key as String: _Marks.fromJson(e.value as Map)},
        _frac = {for (final e in (j['frac'] as Map).entries) e.key as String: e.value as int},
        _fmt = {
          for (final l in (j['fmt'] as Map).entries)
            l.key as String: {for (final c in (l.value as Map).entries) c.key as String: _around(c.value)}
        },
        _unknown = {for (final e in (j['unknown'] as Map).entries) e.key as String: _around(e.value)};

  static const asset = 'assets/money/formats.json';

  /// Loads the formats and the currencies' names.
  static Future<MoneyFormats> load([AssetBundle? bundle]) async {
    final (text, names) = await ((bundle ?? rootBundle).loadString(asset), CurrencyNames.load(bundle)).wait;
    return MoneyFormats.fromJson(jsonDecode(text) as Map<String, dynamic>, names);
  }

  /// Each currency's name and symbol in the app's languages, for the currency picker.
  final CurrencyNames names;

  final Map<String, _Marks> _marks;
  final Map<String, int> _frac;
  final Map<String, Map<String, _Around>> _fmt;
  final Map<String, _Around> _unknown;

  /// Money to show in a page (base.js money): in right-to-left text, an amount without Arabic
  /// letters ("US$ 12.50") is kept in one left-to-right piece, so its parts stay in order.
  String money(double amount, String currency, String lang) {
    final s = format(amount, currency, lang);
    final rtl = lang == 'aeb' || lang == 'ar';
    if (!rtl || RegExp('[\u0600-\u06FF]').hasMatch(s)) return s;
    return '\u2066${s.replaceAll(RegExp('[\u200e\u200f]'), '')}\u2069';
  }

  /// [amount] in [currency] (an ISO 4217 code) for the app language [lang].
  String format(double amount, String currency, String lang) {
    final l = _marks.containsKey(lang) ? lang : 'en';
    final marks = _marks[l]!;
    if (amount < 0) {
      // The minus goes first, or right after a leading right-to-left mark.
      final s = format(-amount, currency, l);
      return s.startsWith('\u200f') ? '\u200f${marks.neg}${s.substring(1)}' : '${marks.neg}$s';
    }
    if (!RegExp(r'^[A-Za-z]{3}$').hasMatch(currency)) {
      // Not a currency code: the number with at most 2 decimals, then the text.
      return '${_number(amount, 2, marks, trim: true)} $currency';
    }
    final code = currency.toUpperCase();
    final known = _fmt[l]![code];
    if (known != null) return '${known.$1}${_number(amount, _frac[code] ?? 2, marks)}${known.$2}';
    // A well-formed code the browser did not know: written as the code itself, with 2 decimals.
    final u = _unknown[l]!;
    return '${u.$1.replaceAll('¤', code)}${_number(amount, 2, marks)}${u.$2.replaceAll('¤', code)}';
  }
}

String _number(double v, int frac, _Marks m, {bool trim = false}) {
  if (v.isNaN) return 'NaN';
  if (v.isInfinite) return '∞';
  final (whole, part) = _round(v, frac);
  final f = trim ? part.replaceFirst(RegExp(r'0+$'), '') : part;
  final w = whole.length >= 3 + m.minGroup ? _group(whole, m.grp) : whole;
  return f.isEmpty ? w : '$w${m.dec}$f';
}

String _group(String digits, String mark) {
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(mark);
    out.write(digits[i]);
  }
  return out.toString();
}

/// [v] (finite, not negative) rounded half up to [frac] decimals, as (whole digits, decimals).
/// Rounds the shortest decimal form of the number, as the browser did: 1.005 gives 1.01
/// although the double closest to 1.005 is a little under it.
(String, String) _round(double v, int frac) {
  final s = v.toString(); // shortest form: "12.5", "1.45e-7", "1e+21"
  final e = s.indexOf('e');
  final mant = e < 0 ? s : s.substring(0, e);
  final exp = e < 0 ? 0 : int.parse(s.substring(e + 1));
  final dot = mant.indexOf('.');
  var digits = dot < 0 ? mant : mant.substring(0, dot) + mant.substring(dot + 1);
  var point = (dot < 0 ? mant.length : dot) + exp; // digits before the decimal point
  if (point < 0) {
    digits = '0' * -point + digits;
    point = 0;
  }
  final keep = point + frac;
  if (digits.length <= keep) digits = digits.padRight(keep + 1, '0');
  var kept = digits.substring(0, keep);
  if (digits.codeUnitAt(keep) >= 0x35) kept = _plusOne(kept); // next digit 5 or more
  final wholeLen = kept.length - frac;
  final whole = kept.substring(0, wholeLen).replaceFirst(RegExp(r'^0+(?=\d)'), '');
  return (whole.isEmpty ? '0' : whole, kept.substring(wholeLen));
}

String _plusOne(String d) {
  final c = d.codeUnits.toList();
  var i = c.length - 1;
  while (i >= 0 && c[i] == 0x39) {
    c[i] = 0x30;
    i--;
  }
  if (i < 0) return '1${String.fromCharCodes(c)}';
  c[i]++;
  return String.fromCharCodes(c);
}
