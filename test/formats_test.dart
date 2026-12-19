// Numbers and dates written as the web app wrote them. The expected values come from
// tools/gen_formats.cjs (the browser's Intl, run in Node with TZ=Europe/Paris).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nafas/core/formats.dart';

final Map<String, dynamic> vectors =
    jsonDecode(File('test/fixtures/format_vectors.json').readAsStringSync()) as Map<String, dynamic>;

void main() {
  final f = Formats.fromJson(jsonDecode(File('assets/i18n/formats.json').readAsStringSync()) as Map<String, dynamic>);
  final numbers = vectors['numbers'] as Map<String, dynamic>;
  final dates = vectors['dates'] as Map<String, dynamic>;

  test('whole numbers, one decimal and percents are written as the web app did, in every language', () {
    for (final lang in numbers.keys) {
      final v = numbers[lang] as Map<String, dynamic>;
      for (final c in v['fmtInt'] as List) {
        expect(f.fmtInt(c[0] as num, lang), c[1], reason: '$lang fmtInt ${c[0]}');
      }
      for (final c in v['fmt1'] as List) {
        expect(f.fmt1(c[0] as num, lang), c[1], reason: '$lang fmt1 ${c[0]}');
      }
      for (final c in v['pct'] as List) {
        expect(f.pct((c[0] as num).toDouble(), lang), c[1], reason: '$lang pct ${c[0]}');
      }
    }
    expect(numbers.keys, hasLength(10));
  });

  test('dates, with and without the time, are written as the web app did, in every language', () {
    expect(DateTime(2026, 7, 1).timeZoneOffset, const Duration(hours: 2),
        reason: 'Run the tests with TZ=${vectors['tz']} (tools/test.sh)');
    for (final lang in dates.keys) {
      final v = dates[lang] as Map<String, dynamic>;
      for (final c in v['dt'] as List) {
        expect(f.dateTime(c[0] as int, lang), c[1], reason: '$lang dateTime ${c[0]}');
      }
      for (final c in v['d'] as List) {
        expect(f.date(c[0] as int, lang), c[1], reason: '$lang date ${c[0]}');
      }
    }
    expect(dates.keys, hasLength(10));
  });

  test('a few by hand: Arabic keeps Latin digits and its marks, an unknown language is written as English', () {
    final at = DateTime(2026, 12, 16, 10, 17).millisecondsSinceEpoch;
    expect(f.dateTime(at, 'en'), '16 Dec 2026, 10:17');
    expect(f.dateTime(at, 'ar'), '16\u200f/12\u200f/2026\u060c 10:17 \u0635');
    expect(f.date(at, 'de'), '16.12.2026');
    expect(f.pct(.455, 'fr'), '46\u00a0%');
    expect(f.pct(.5, 'tr'), '%50');
    expect(f.fmtInt(12345.9, 'aeb'), '12.345');
    expect(f.fmt1(3.15, 'de'), '3,1');
    expect(f.fmtInt(1234, 'xx'), f.fmtInt(1234, 'en'));
    expect(f.date(at, 'xx'), f.date(at, 'en'));
  });
}
