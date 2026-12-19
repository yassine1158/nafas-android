/// The app's texts in its 10 languages, from `assets/i18n/<lang>.json` (first brought from the web
/// app's i18n.js by tools/gen_i18n.cjs). Lookups fall back as the web app did: the language,
/// then English, then the key itself.
library;

import 'dart:convert';
import 'dart:ui' show Locale, TextDirection;

import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:intl/intl.dart' show DateFormat;

class I18n {
  /// Texts by language, then by key.
  I18n(this._str);

  final Map<String, Map<String, String>> _str;

  /// The languages, in the order the language picker shows them.
  static const List<({String code, String label})> langs = [
    (code: 'aeb', label: 'تونسي'),
    (code: 'ar', label: 'العربية'),
    (code: 'en', label: 'English'),
    (code: 'fr', label: 'Français'),
    (code: 'es', label: 'Español'),
    (code: 'de', label: 'Deutsch'),
    (code: 'it', label: 'Italiano'),
    (code: 'tr', label: 'Türkçe'),
    (code: 'pt', label: 'Português'),
    (code: 'aeb-latn', label: 'Derja (latin)'),
  ];

  static const _locales = {
    'aeb': 'ar-TN', 'ar': 'ar-u-nu-latn', 'en': 'en-GB', 'fr': 'fr-FR', 'es': 'es',
    'de': 'de-DE', 'it': 'it-IT', 'tr': 'tr-TR', 'pt': 'pt-BR', 'aeb-latn': 'fr-TN',
  };

  static Future<I18n> load([AssetBundle? bundle]) async {
    final b = bundle ?? rootBundle;
    return I18n({
      for (final l in langs)
        l.code: Map<String, String>.from(jsonDecode(await b.loadString('assets/i18n/${l.code}.json')) as Map),
    });
  }

  /// The text [key] in [lang], with each {name} in it replaced by vars[name] when given.
  String t(String lang, String key, [Map<String, Object?>? vars]) {
    String? pick(String l) {
      final s = _str[l]?[key];
      return s == null || s.isEmpty ? null : s;
    }

    final s = pick(lang) ?? pick('en') ?? key;
    if (vars == null) return s;
    return s.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) => vars.containsKey(m[1]) ? _show(vars[m[1]]) : m[0]!);
  }

  /// The word "day" for [n] days, in the plural form [lang] uses for n.
  String dayWord(String lang, int n) {
    final String form;
    if (lang == 'aeb' || lang == 'ar' || lang == 'aeb-latn') {
      form = n == 1 ? 'one' : n == 2 ? 'two' : n >= 3 && n <= 10 ? 'few' : 'other';
    } else if (lang == 'fr') {
      form = n < 2 ? 'one' : 'other';
    } else {
      form = n == 1 ? 'one' : 'other';
    }
    return t(lang, 'd.$form');
  }

  /// The locale used for dates and numbers in [lang].
  static String locale(String lang) => _locales[lang] ?? 'en-GB';

  /// The locale of the system's own words in [lang] (the date and time pickers): [locale]'s language
  /// and region.
  static Locale uiLocale(String lang) {
    final p = locale(lang).split('-');
    return Locale(p[0], p.length > 1 && p[1].length == 2 ? p[1] : null);
  }

  /// The app writes Latin digits in Arabic ('ar-u-nu-latn', 'ar-TN'); this makes the system's date and
  /// time pickers do the same, where they would write Arabic-Indic ones. Call it before they are built.
  static void useLatinDigits() {
    for (final l in ['ar', 'ar_TN']) {
      DateFormat.useNativeDigitsByDefaultFor(l, false);
    }
  }

  /// The [uiLocale]s of the languages.
  static final List<Locale> uiLocales = [for (final l in langs) uiLocale(l.code)];

  /// Arabic-script languages are written right to left.
  static TextDirection dir(String lang) => lang == 'aeb' || lang == 'ar' ? TextDirection.rtl : TextDirection.ltr;
}

/// A value as JavaScript's String() wrote it: a whole number without ".0".
String _show(Object? v) =>
    v is double && v.isFinite && v == v.truncateToDouble() && v.abs() < 1e21 ? v.toInt().toString() : '$v';
