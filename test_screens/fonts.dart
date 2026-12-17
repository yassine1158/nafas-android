import 'dart:convert';

import 'package:flutter/services.dart';

/// The app's fonts as the font manifest lists them: family -> weight -> asset path.
Future<Map<String, Map<int, String>>> fontManifest() async {
  final list = json.decode(await rootBundle.loadString('FontManifest.json')) as List<Object?>;
  return {
    for (final f in list.cast<Map<String, Object?>>())
      f['family']! as String: {
        for (final a in (f['fonts']! as List<Object?>).cast<Map<String, Object?>>())
          (a['weight'] as int?) ?? 400: a['asset']! as String,
      },
  };
}

/// Loads every font of the app, so tests draw real letters (they draw boxes otherwise).
Future<void> loadAppFonts() async {
  for (final MapEntry(key: family, value: files) in (await fontManifest()).entries) {
    final loader = FontLoader(family);
    for (final asset in files.values) {
      loader.addFont(rootBundle.load(asset));
    }
    await loader.load();
  }
}
