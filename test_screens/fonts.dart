import 'dart:convert';
import 'dart:io';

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

/// Loads every font of the app, so tests draw real letters (they draw boxes otherwise); and, where this
/// machine has it, DejaVu Sans Mono as the phone's monospace font (the one the web screenshots got for
/// "monospace").
Future<void> loadAppFonts() async {
  for (final MapEntry(key: family, value: files) in (await fontManifest()).entries) {
    final loader = FontLoader(family);
    for (final asset in files.values) {
      loader.addFont(rootBundle.load(asset));
    }
    await loader.load();
  }
  final mono = File('/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf');
  if (mono.existsSync()) {
    final bytes = mono.readAsBytesSync();
    await (FontLoader('monospace')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }
}
