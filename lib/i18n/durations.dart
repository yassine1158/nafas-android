/// How long something lasts or is still to go, written as the web app wrote it (js/app/base.js).
library;

import 'dart:math' as math;

import '../core/core.dart' show kDay, kHour, kMin;
import '../core/formats.dart';
import 'i18n.dart';

/// A time to go or gone (fmtDur): its minutes rounded up and at least 1; from 730 days in years, from
/// 61 days in months, else days and hours, or hours and minutes.
String fmtDur(I18n i18n, Formats f, String lang, num ms) {
  String t(String key, Object n) => i18n.t(lang, key, {'n': n});
  final min = math.max(1, (ms / kMin).ceil());
  final d = min ~/ 1440, h = (min % 1440) ~/ 60, m = min % 60;
  if (d >= 730) return t('dur.y', f.fmtInt(d / 365.25, lang));
  if (d >= 61) return t('dur.mo', f.fmtInt(d / 30.44, lang));
  if (d > 0) return t('dur.d', f.fmtInt(d, lang)) + (h > 0 ? ' ${t('dur.h', h)}' : '');
  if (h > 0) return t('dur.h', h) + (m > 0 ? ' ${t('dur.m', m)}' : '');
  return t('dur.m', m);
}

/// A time gone, counted down (fmtSpan): whole days with the word for that many, else hours, else minutes.
String fmtSpan(I18n i18n, Formats f, String lang, int ms) {
  final d = ms ~/ kDay, h = (ms % kDay) ~/ kHour, m = (ms % kHour) ~/ kMin;
  if (d > 0) return '${f.fmtInt(d, lang)} ${i18n.dayWord(lang, d)}';
  if (h > 0) return i18n.t(lang, 'dur.h', {'n': h});
  return i18n.t(lang, 'dur.m', {'n': m});
}
