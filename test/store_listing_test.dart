// The Google Play listing (fastlane/metadata/android/<locale>/) and the words on the store pictures
// (store/shots.json): in the eight listing languages, within Play's limits, with the app's own disclaimer, and
// never calling Nafas free, as it is sold on Google Play.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nafas/i18n/i18n.dart';

/// The listing's languages and the app language each is written from.
const listing = {
  'en-US': 'en', 'ar': 'ar', 'fr-FR': 'fr', 'es-ES': 'es', 'de-DE': 'de', 'it-IT': 'it', 'tr-TR': 'tr', 'pt-BR': 'pt', //
};

String read(String locale, String file) => File('fastlane/metadata/android/$locale/$file').readAsStringSync().trim();

/// Characters as Play counts them: one a code point, so an accent or an Arabic vowel mark counts.
int chars(String s) => s.runes.length;

/// Words that claim a rank, a price or newness, which Play refuses in a title, in the listing's languages.
const claims = {
  'best', 'top', 'free', 'new', 'sale', 'discount', 'meilleur', 'meilleure', 'gratuit', 'nouveau', 'mejor', 'gratis',
  'nuevo', 'beste', 'kostenlos', 'neu', 'migliore', 'gratuito', 'nuovo', 'ücretsiz', 'yeni', 'melhor', 'grátis', 'novo',
  'أفضل', 'مجاني', 'جديد', //
};

/// Words that say Nafas costs nothing, in the app's ten languages. "Smoke-free" says something else.
final costsNothing = RegExp(r'(?<!smoke-)\bfree\b|gratuit|gratis|grátis|kostenlos|ücretsiz|bedava|مجان|بلاش|bla flous',
    caseSensitive: false, unicode: true);

bool emoji(int r) => (r >= 0x1F000 && r <= 0x1FAFF) || (r >= 0x2600 && r <= 0x27BF) || (r >= 0x2B00 && r <= 0x2BFF) ||
    r == 0xFE0F;

void main() {
  test("every listing locale has its texts within Play's limits", () {
    final dirs = Directory('fastlane/metadata/android').listSync().whereType<Directory>()
        .map((d) => d.uri.pathSegments.lastWhere((s) => s.isNotEmpty)).toSet();
    expect(dirs, listing.keys.toSet());
    for (final l in listing.keys) {
      final title = read(l, 'title.txt');
      for (final (file, max) in [('title.txt', 30), ('short_description.txt', 80), ('full_description.txt', 4000)]) {
        final text = read(l, file);
        expect(text, isNotEmpty, reason: '$l $file');
        expect(chars(text), lessThanOrEqualTo(max), reason: '$l $file');
      }
      final words = title.toLowerCase().split(RegExp(r'[^\p{L}]+', unicode: true));
      expect(words.where(claims.contains), isEmpty, reason: '$l title: $title');
      expect(title, isNot(contains('#1')), reason: l);
      expect(title.toLowerCase(), isNot(contains('en iyi')), reason: l);
      expect(title.runes.where(emoji), isEmpty, reason: '$l title: $title');
    }
  });

  test("each full description ends with the app's disclaimer: not a doctor's advice", () {
    for (final MapEntry(key: l, value: lang) in listing.entries) {
      final note = (jsonDecode(File('assets/i18n/$lang.json').readAsStringSync()) as Map)['health.note'] as String;
      final last = read(l, 'full_description.txt').split('\n').last;
      expect(last.toLowerCase(), contains(note.split('. ').last.toLowerCase()), reason: l);
    }
  });

  test('each full description tells about the daily reminder and the home screen widget', () {
    // Each listing's words for a reminder and for the widget (as the app's Settings name them).
    const words = {
      'en-US': ('reminder', 'widget'), 'ar': ('تذكير', 'أداة للشاشة الرئيسية'), 'fr-FR': ('rappel', 'widget'), //
      'es-ES': ('recordatorio', 'widget'), 'de-DE': ('Erinnerung', 'Widget'), //
      'it-IT': ('promemoria', 'widget'), 'tr-TR': ('hatırlatma', 'widget'), 'pt-BR': ('lembrete', 'widget'), //
    };
    expect(words.keys.toSet(), listing.keys.toSet());
    for (final MapEntry(key: l, value: (reminder, widget)) in words.entries) {
      final text = read(l, 'full_description.txt');
      expect(text, contains(reminder), reason: l);
      expect(text, contains(widget), reason: l);
    }
  });

  test('Nafas is sold on Google Play: no listing, store picture, welcome page or website text calls it free', () {
    for (final l in listing.keys) {
      for (final file in ['title.txt', 'short_description.txt', 'full_description.txt']) {
        expect(costsNothing.allMatches(read(l, file)).map((m) => m[0]), isEmpty, reason: '$l $file');
      }
    }
    expect(costsNothing.allMatches(File('store/shots.json').readAsStringSync()).map((m) => m[0]), isEmpty);
    // The welcome's pages and the onboarding (intro.*, ob.*), which the website shows too, and the website's own
    // words (web.*). The community's "free account" (acc.sub) is about the account, not the app.
    expect(I18n.langs, hasLength(10));
    for (final lang in [for (final l in I18n.langs) l.code]) {
      final texts = jsonDecode(File('assets/i18n/$lang.json').readAsStringSync()) as Map<String, dynamic>;
      final shown = texts.entries.where((e) => ['intro.', 'ob.', 'web.'].any(e.key.startsWith));
      expect(shown, isNotEmpty, reason: lang);
      for (final MapEntry(:key, :value) in shown) {
        expect(costsNothing.allMatches('$value').map((m) => m[0]), isEmpty, reason: '$lang $key: $value');
      }
    }
  });

  test('shots.json has 6 captions and a tagline per locale, each ≤ 48 characters', () {
    final shots = jsonDecode(File('store/shots.json').readAsStringSync()) as Map<String, dynamic>;
    expect(shots.keys.toSet(), listing.keys.toSet());
    for (final MapEntry(key: l, value: v) in shots.entries) {
      final captions = (v['captions'] as List).cast<String>();
      expect(captions, hasLength(6), reason: l);
      for (final s in [...captions, v['feature'] as String]) {
        expect(s.trim(), isNotEmpty, reason: l);
        expect(chars(s), lessThanOrEqualTo(48), reason: '$l: $s');
      }
    }
  });
}
