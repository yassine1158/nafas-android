// How long something lasts or is still to go, written as the web app wrote it (base.js fmtDur, fmtSpan).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nafas/core/core.dart' show kDay, kHour, kMin;
import 'package:nafas/core/formats.dart';
import 'package:nafas/i18n/durations.dart';
import 'package:nafas/i18n/i18n.dart';

Map<String, String> file(String lang) =>
    Map<String, String>.from(jsonDecode(File('assets/i18n/$lang.json').readAsStringSync()) as Map);

void main() {
  final i18n = I18n({for (final l in I18n.langs) l.code: file(l.code)});
  final f = Formats.fromJson(jsonDecode(File('assets/i18n/formats.json').readAsStringSync()) as Map<String, dynamic>);
  String dur(num ms, [String lang = 'en']) => fmtDur(i18n, f, lang, ms);
  String span(int ms, [String lang = 'en']) => fmtSpan(i18n, f, lang, ms);

  test('fmtDur: whole minutes rounded up and at least 1, then hours and days', () {
    expect(dur(0), '1 min');
    expect(dur(59000), '1 min');
    expect(dur(kMin + 1), '2 min');
    expect(dur(2 * kHour), '2 h');
    expect(dur(2 * kHour + 5 * kMin + 1), '2 h 6 min');
    expect(dur(kDay), '1 d');
    expect(dur(10 * kDay + 18 * kHour + 47 * kMin + 30000), '10 d 18 h', reason: 'days leave out the minutes');
    expect(dur(1246.8 * kMin), '20 h 47 min', reason: 'a time in minutes that are not whole (life won back)');
  });

  test('fmtDur: months from 61 days, years from 730, counted down', () {
    expect(dur(60 * kDay + 23 * kHour), '60 d 23 h');
    expect(dur(61 * kDay), '2 months');
    expect(dur(100 * kDay), '3 months');
    expect(dur(729 * kDay), '23 months');
    expect(dur(730 * kDay), '1 years', reason: 'as the web app wrote it: 730 / 365.25 is 1.99');
    expect(dur(800 * kDay), '2 years');
  });

  test('fmtDur in other languages: their words, Latin digits, grouped big numbers', () {
    final t = 10 * kDay + 18 * kHour + 47 * kMin + 30000;
    expect(dur(t, 'ar'), '10 يوم 18 ساعة');
    expect(dur(t, 'de'), '10 T. 18 Std.');
    expect(dur(3 * kHour + 4 * kMin, 'fr'), '3 h 4 min');
    expect(dur(1200 * kDay * 365.25, 'de'), '1.200 Jahre');
  });

  test('fmtSpan: whole days with the right word for the number, else hours, else minutes', () {
    expect(span(0), '0 min');
    expect(span(59 * kMin + 59000), '59 min');
    expect(span(3 * kHour + 59 * kMin), '3 h');
    expect(span(kDay), '1 day');
    expect(span(2 * kDay + 3 * kHour), '2 days');
    expect(span(2 * kDay, 'ar'), '2 يومان');
    expect(span(5 * kDay, 'ar'), '5 أيام');
    expect(span(11 * kDay, 'ar'), '11 يومًا');
    expect(span(1500 * kDay, 'de'), '1.500 Tage');
  });
}
