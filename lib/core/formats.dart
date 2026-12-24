/// Money, numbers and dates written exactly as the web app wrote them (the browser's Intl: narrow
/// currency symbols, its marks, its date patterns). They come from assets/i18n/formats.json
/// (tools/gen_formats.cjs); test/core_test.dart and test/formats_test.dart check the result against
/// the web app.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import 'currency_names.dart';

class _Marks {
  _Marks.fromJson(Map<dynamic, dynamic> j)
      : grp = j['grp'] as String,
        dec = j['dec'] as String,
        minGroup = j['minGroup'] as int,
        neg = j['neg'] as String,
        pct = _around(j['pct']);

  /// Thousands mark, decimal mark.
  final String grp, dec;

  /// 1: group from 4 digits on (1,234); 2: from 5 digits on (1234 but 12.345).
  final int minGroup;

  /// What comes before a negative number: "-", or in Arabic a left-to-right mark and "-".
  final String neg;

  /// The text before and after a percent: "12%", "12 %", "%12", or in Arabic "12" and marks.
  final _Around pct;
}

typedef _Around = (String before, String after);

_Around _around(Object? v) => ((v as List)[0] as String, v[1] as String);

class Formats {
  Formats.fromJson(Map<String, dynamic> j, [CurrencyNames? names])
      : names = names ?? CurrencyNames.none(),
        _marks = {for (final e in (j['langs'] as Map).entries) e.key as String: _Marks.fromJson(e.value as Map)},
        _frac = {for (final e in (j['frac'] as Map).entries) e.key as String: e.value as int},
        _fmt = {
          for (final l in (j['fmt'] as Map).entries)
            l.key as String: {for (final c in (l.value as Map).entries) c.key as String: _around(c.value)}
        },
        _unknown = {for (final e in (j['unknown'] as Map).entries) e.key as String: _around(e.value)},
        _dates = {
          for (final l in (j['dates'] as Map).entries)
            l.key as String: {for (final d in (l.value as Map).entries) d.key as String: _DatePattern(d.value as Map)}
        },
        _rel = {for (final e in (j['rel'] as Map? ?? const {}).entries) e.key as String: _Rel(e.value as Map)};

  static const asset = 'assets/i18n/formats.json';

  /// Loads the formats and the currencies' names.
  static Future<Formats> load([AssetBundle? bundle]) async {
    final (text, names) = await ((bundle ?? rootBundle).loadString(asset), CurrencyNames.load(bundle)).wait;
    return Formats.fromJson(jsonDecode(text) as Map<String, dynamic>, names);
  }

  /// Each currency's name and symbol in the app's languages, for the currency picker.
  final CurrencyNames names;

  final Map<String, _Marks> _marks;
  final Map<String, int> _frac;
  final Map<String, Map<String, _Around>> _fmt;
  final Map<String, _Around> _unknown;
  final Map<String, Map<String, _DatePattern>> _dates;
  final Map<String, _Rel> _rel;

  _Marks _marksOf(String lang) => _marks[lang] ?? _marks['en']!;

  /// A count, rounded down, with the language's thousands mark (base.js fmtInt).
  String fmtInt(num n, String lang) => _signed(n.toDouble().floorToDouble(), 0, _marksOf(lang));

  /// A number rounded down to one decimal, written without a trailing zero (base.js fmt1).
  String fmt1(num n, String lang) => _signed((n * 10).floorToDouble() / 10, 1, _marksOf(lang));

  /// A share (0 to 1) as a whole percent, rounded half up (base.js pct).
  String pct(double f, String lang) {
    final m = _marksOf(lang);
    if (f < 0) return '${m.neg}${pct(-f, lang)}';
    return '${m.pct.$1}${_number(f, 0, m, shift: 2)}${m.pct.$2}';
  }

  /// The local date and time of [ms] (the browser's dateStyle medium, timeStyle short).
  String dateTime(int ms, String lang) => _dateIn(lang, 'dt').format(DateTime.fromMillisecondsSinceEpoch(ms));

  /// The local date of [ms] (the browser's dateStyle medium).
  String date(int ms, String lang) => _dateIn(lang, 'd').format(DateTime.fromMillisecondsSinceEpoch(ms));

  /// The short name of the local weekday of [ms] (the browser's weekday: short), such as "Mon".
  String weekday(int ms, String lang) => _dateIn(lang, 'wd').format(DateTime.fromMillisecondsSinceEpoch(ms));

  /// The short name of the local month of [ms] (the browser's month: short), such as "Oct".
  String month(int ms, String lang) => _dateIn(lang, 'mo').format(DateTime.fromMillisecondsSinceEpoch(ms));

  /// The local hour and minute of [ms] on a 24-hour clock (the browser's 2-digit hour and minute, h23),
  /// such as "08:00".
  String hourMinute(int ms, String lang) => _dateIn(lang, 'hm').format(DateTime.fromMillisecondsSinceEpoch(ms));

  /// The local day and month of [ms] (the browser's day: numeric, month: short), such as "12 Dec".
  String dayMonth(int ms, String lang) => _dateIn(lang, 'dm').format(DateTime.fromMillisecondsSinceEpoch(ms));

  /// How long before [now] [at] was (js/community/data.js ago): "now", "5 min ago", "3 hr ago", "yesterday",
  /// "3 days ago" (the browser's relative times, short), and from a week on the day and month. A time to come
  /// is "now". [at] may hold part of a ms, as a doc's time may.
  String ago(num at, int now, String lang) {
    final r = _rel[lang] ?? _rel['en']!;
    final s = math.max(0, (now - at) / 1000);
    if (s < 60) return r.now;
    if (s < 3600) return r.min[s ~/ 60 - 1];
    if (s < 86400) return r.hr[s ~/ 3600 - 1];
    if (s < 7 * 86400) return r.day[s ~/ 86400 - 1];
    // As new Date(at): the whole ms toward zero, and no date out of its range.
    if (at.abs() > 8.64e15) return 'Invalid Date';
    return dayMonth(at.truncate(), lang);
  }

  _DatePattern _dateIn(String lang, String kind) => (_dates[lang] ?? _dates['en']!)[kind]!;

  /// Money to show in a page (base.js money): in right-to-left text, an amount without Arabic
  /// letters ("US$ 12.50") is kept in one left-to-right piece, so its parts stay in order.
  String money(double amount, String currency, String lang) {
    final s = format(amount, currency, lang);
    final rtl = lang == 'aeb' || lang == 'ar';
    if (!rtl || RegExp('[\u0600-\u06FF]').hasMatch(s)) return s;
    return '\u2066${s.replaceAll(RegExp('[\u200e\u200f]'), '')}\u2069';
  }

  /// The currency codes the money table knows (each language knows the same).
  Iterable<String> get currencyCodes => _fmt['en']!.keys;

  /// How [money] writes an amount (not negative) in [currency] for [lang], for the home screen widget, which
  /// writes the money saved by itself between the app's visits: [MoneyPattern.format] gives what [money] gives.
  MoneyPattern moneyPattern(String currency, String lang) {
    final l = _marks.containsKey(lang) ? lang : 'en';
    final marks = _marks[l]!;
    final (String, String, int, bool) p;
    if (!RegExp(r'^[A-Za-z]{3}$').hasMatch(currency)) {
      p = ('', ' $currency', 2, true);
    } else {
      final code = currency.toUpperCase();
      final known = _fmt[l]![code];
      final u = _unknown[l]!;
      p = known != null
          ? (known.$1, known.$2, _frac[code] ?? 2, false)
          : (u.$1.replaceAll('¤', code), u.$2.replaceAll('¤', code), 2, false);
    }
    final rtl = lang == 'aeb' || lang == 'ar';
    final iso = rtl && !RegExp('[\u0600-\u06FF]').hasMatch(p.$1 + p.$2);
    return MoneyPattern._(p.$1, p.$2, marks, p.$3, p.$4, iso);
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

/// How an amount of money is written in one currency and language (see [Formats.moneyPattern]).
class MoneyPattern {
  MoneyPattern._(this.pre, this.suf, this._marks, this.frac, this.trim, this.iso);

  /// What comes before and after the number.
  final String pre, suf;
  final _Marks _marks;

  /// The decimals written.
  final int frac;

  /// Trailing zeros of the decimals are left out (a currency given as text, not a code).
  final bool trim;

  /// In right-to-left text the whole is kept in one left-to-right piece (U+2066 … U+2069), without its
  /// U+200E and U+200F marks.
  final bool iso;

  /// Thousands mark and decimal mark.
  String get grp => _marks.grp;
  String get dec => _marks.dec;

  /// 1: group from 4 digits on; 2: from 5 digits on.
  int get minGroup => _marks.minGroup;

  /// [amount] (not negative), as [Formats.money] writes it.
  String format(double amount) {
    final s = '$pre${_number(amount, frac, _marks, trim: trim)}$suf';
    return iso ? '\u2066${s.replaceAll(RegExp('[\u200e\u200f]'), '')}\u2069' : s;
  }

  Map<String, Object?> toJson() =>
      {'pre': pre, 'suf': suf, 'grp': grp, 'dec': dec, 'frac': frac, 'minGroup': minGroup, 'trim': trim, 'iso': iso};
}

/// [v] with at most [frac] decimals and no trailing zero, a minus first when it is below 0.
String _signed(double v, int frac, _Marks m) =>
    v < 0 ? '${m.neg}${_number(-v, frac, m, trim: true)}' : _number(v, frac, m, trim: true);

/// [v] (not negative) with [frac] decimals, grouped; [shift] moves the decimal point right first
/// (2 for a percent), on the number's decimal form as the browser did.
String _number(double v, int frac, _Marks m, {bool trim = false, int shift = 0}) {
  if (v.isNaN) return 'NaN';
  if (v.isInfinite) return '∞';
  final (whole, part) = _round(v, frac, shift: shift);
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

/// [v] (finite, not negative) times 10^[shift], rounded half up to [frac] decimals, as (whole digits,
/// decimals). Rounds the shortest decimal form of the number, as the browser did: 1.005 gives 1.01
/// although the double closest to 1.005 is a little under it, and .285 is 28.5 %.
(String, String) _round(double v, int frac, {int shift = 0}) {
  final s = v.toString(); // shortest form: "12.5", "1.45e-7", "1e+21"
  final e = s.indexOf('e');
  final mant = e < 0 ? s : s.substring(0, e);
  final exp = e < 0 ? 0 : int.parse(s.substring(e + 1));
  final dot = mant.indexOf('.');
  var digits = dot < 0 ? mant : mant.substring(0, dot) + mant.substring(dot + 1);
  var point = (dot < 0 ? mant.length : dot) + exp + shift; // digits before the decimal point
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

/// The browser's relative times in a language: "now", then 1 to 59 minutes ago, 1 to 23 hours ago and 1 to
/// 6 days ago.
class _Rel {
  _Rel(Map<dynamic, dynamic> j)
      : now = j['now'] as String,
        min = [for (final s in j['min'] as List) s as String],
        hr = [for (final s in j['hr'] as List) s as String],
        day = [for (final s in j['day'] as List) s as String];

  final String now;
  final List<String> min, hr, day;
}

/// A date pattern of the browser (tools/gen_formats.cjs): ICU letters (d dd M MM MMM EEE y H HH h hh mm a)
/// and text in single quotes, with the month and weekday names and the halves of the day it needs.
class _DatePattern {
  _DatePattern(Map<dynamic, dynamic> j)
      : _parts = _dateTokens(j['pattern'] as String),
        _months = [for (final m in j['months'] as List? ?? const []) m as String],
        _weekdays = [for (final w in j['weekdays'] as List? ?? const []) w as String],
        _am = j['am'] as String? ?? '',
        _pm = j['pm'] as String? ?? '';

  /// Each part: a field's letters, or null and the text to write.
  final List<(String?, String)> _parts;

  /// The months from January; the weekdays from Monday.
  final List<String> _months, _weekdays;
  final String _am, _pm;

  String format(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final out = StringBuffer();
    for (final (field, text) in _parts) {
      out.write(switch (field) {
        null => text,
        'd' => '${d.day}',
        'dd' => two(d.day),
        'M' => '${d.month}',
        'MM' => two(d.month),
        'MMM' => _months[d.month - 1],
        'EEE' => _weekdays[d.weekday - 1],
        'y' => '${d.year}',
        'H' => '${d.hour}',
        'HH' => two(d.hour),
        'h' => '$h12',
        'hh' => two(h12),
        'mm' => two(d.minute),
        'a' => d.hour < 12 ? _am : _pm,
        _ => throw FormatException('No such date field', field),
      });
    }
    return out.toString();
  }
}

/// The parts of a date pattern: runs of one letter, and quoted text ('' is a quote).
List<(String?, String)> _dateTokens(String p) {
  final out = <(String?, String)>[];
  var i = 0;
  while (i < p.length) {
    var j = i + 1;
    if (p[i] == "'") {
      final text = StringBuffer();
      for (; j < p.length; j++) {
        if (p[j] != "'") {
          text.write(p[j]);
        } else if (j + 1 < p.length && p[j + 1] == "'") {
          text.write("'");
          j++;
        } else {
          break;
        }
      }
      out.add((null, text.toString()));
      i = j + 1;
    } else {
      while (j < p.length && p[j] == p[i]) {
        j++;
      }
      out.add((p.substring(i, j), ''));
      i = j;
    }
  }
  return out;
}
