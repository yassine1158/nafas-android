/// Moving people's data from the old app on the first start of this one.
///
/// The old app was a web page in a WebView at https://appassets.androidplatform.net and kept
/// everything in that WebView's storage: localStorage ('nafas.*' texts) and IndexedDB (the face
/// photos). assets/migrate/export.js runs there in a hidden WebView and sends it all over the
/// NafasExport channel; here it is added to the LocalStore and the PhotoStore. The WebView's data is
/// never deleted, so a later version could read it again.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:flutter/widgets.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/core.dart' show kMaxTime;
import 'local_store.dart';
import 'photo_store.dart';

/// The old app's address (androidx WebViewAssetLoader), where its storage is.
const oldAppBase = 'https://appassets.androidplatform.net/assets/www/';

/// Set once the move is done (or found nothing to move); never removed, not even by a reset,
/// or the old data would come back.
const migratedKey = 'nafas.migrated';

/// Set when, after a failed move, the person chose to start without the old data: it is not read again
/// (it stays in the WebView, so a later version could still read it).
const skippedKey = 'nafas.migrateSkipped';

/// The new app's own keys: never taken from the old storage.
const _ownKeys = {migratedKey, skippedKey, PhotoStore.key};

class LegacyPhoto {
  const LegacyPhoto({required this.id, required this.at, required this.type, required this.bytes});
  final String id;
  final int at;
  final String type;
  final Uint8List bytes;
}

class LegacyExport {
  const LegacyExport({required this.local, required this.photos});

  /// The old localStorage texts, by key (only 'nafas.*').
  final Map<String, String> local;
  final List<LegacyPhoto> photos;
}

/// Reads the export's messages in order. It is over at {t:'done'}, at {t:'error'} or at a message
/// that cannot be read; then [result] is the export, or null with the reason in [error].
class ExportCollector {
  final _photos = <LegacyPhoto>[];
  var _received = 0;
  var _finished = false;
  LegacyExport? _result;
  String? _error;

  bool get finished => _finished;
  LegacyExport? get result => _result;
  String? get error => _error;

  /// Takes one message; true once the export is over.
  bool add(String message) {
    if (_finished) return true;
    Object? m;
    try {
      m = jsonDecode(message);
    } on FormatException {
      return _fail('unreadable message');
    }
    if (m is! Map) return _fail('unreadable message');
    switch (m['t']) {
      case 'photo':
        // A photo that cannot be used is left out; it still counts, so the end adds up.
        _received++;
        final p = _photo(m);
        if (p != null) _photos.add(p);
        return false;
      case 'done':
        final local = m['local'];
        if (local is! Map || m['photos'] != _received) return _fail('incomplete export');
        final texts = <String, String>{};
        for (final e in local.entries) {
          if (e.key is! String || e.value is! String) return _fail('incomplete export');
          if ((e.key as String).startsWith('nafas.')) texts[e.key as String] = e.value as String;
        }
        _result = LegacyExport(local: texts, photos: List.unmodifiable(_photos));
        _finished = true;
        return true;
      case 'error':
        return _fail('${m['msg']}');
      default:
        return _fail('unknown message');
    }
  }

  bool _fail(String why) {
    _error = why;
    _finished = true;
    return true;
  }

  static LegacyPhoto? _photo(Map<dynamic, dynamic> m) {
    final id = m['id'], at = m['at'], type = m['type'], b64 = m['b64'];
    if (id is! String || !PhotoRec.idOk.hasMatch(id) || type is! String || b64 is! String) return null;
    if (at is! num || !at.isFinite || at.abs() > kMaxTime) return null;
    try {
      final bytes = base64Decode(b64);
      return bytes.isEmpty ? null : LegacyPhoto(id: id, at: at.toInt(), type: type, bytes: bytes);
    } on FormatException {
      return null;
    }
  }
}

class MigrationResult {
  const MigrationResult({required this.keys, required this.photos, required this.fresh});

  /// Texts and photos added.
  final int keys, photos;

  /// The old app had nothing on this phone: a new install.
  final bool fresh;
}

/// Adds what the new app does not have yet: a key or a photo already there stays as it is, so
/// moving twice adds nothing twice.
Future<MigrationResult> importLegacy(LegacyExport x, LocalStore store, PhotoStore photos) async {
  var keys = 0, added = 0;
  for (final e in x.local.entries) {
    if (_ownKeys.contains(e.key) || store.getItem(e.key) != null) continue;
    await store.setItem(e.key, e.value);
    keys++;
  }
  for (final p in x.photos) {
    if (photos.has(p.id)) continue;
    await photos.put(PhotoRec(id: p.id, at: p.at, type: p.type), p.bytes);
    added++;
  }
  return MigrationResult(keys: keys, photos: added, fresh: x.local.isEmpty && x.photos.isEmpty);
}

enum MigrationStatus { alreadyDone, moved, fresh, failed, skipped }

int _now(int Function()? clock) => clock?.call() ?? DateTime.now().millisecondsSinceEpoch;

/// Whether the old data still has to be moved (not done, and the person did not start without it).
bool needsMigration(LocalStore store) => store.getItem(migratedKey) == null && store.getItem(skippedKey) == null;

/// The old app was a WebView: its storage is in app_webview/, next to the app's files/ ([supportDir]).
/// Without that folder the old app never ran on this phone.
Future<bool> hasOldAppData(Directory supportDir) => Directory('${supportDir.parent.path}/app_webview').exists();

/// Before the first start's read: true when there is old data to read. On a phone where the old app never
/// ran, the move is done at once (nothing to move, and no WebView is started).
Future<bool> prepareMigration(LocalStore store, Directory supportDir, {int Function()? clock}) async {
  if (!needsMigration(store)) return false;
  if (await hasOldAppData(supportDir)) return true;
  await store.setItem(migratedKey, jsonEncode({'at': _now(clock), 'keys': 0, 'photos': 0}));
  return false;
}

/// After a failed move, the person starts without the old data: it is not read again.
Future<void> skipMigration(LocalStore store, {int Function()? clock}) =>
    store.setItem(skippedKey, jsonEncode({'at': _now(clock)}));

/// Moves the old app's data. Marked done only when it worked: after a failure the person is asked to try
/// again or to start without it (until then nothing is saved that the old data would have to fit with),
/// and a start that ends there tries again.
Future<MigrationStatus> migrateOnce(LocalStore store, PhotoStore photos,
    {required Future<LegacyExport?> Function() read, int Function()? clock}) async {
  if (store.getItem(migratedKey) != null) return MigrationStatus.alreadyDone;
  if (store.getItem(skippedKey) != null) return MigrationStatus.skipped;
  try {
    final x = await read();
    if (x != null) {
      final r = await importLegacy(x, store, photos);
      await store.setItem(migratedKey, jsonEncode({'at': _now(clock), 'keys': r.keys, 'photos': r.photos}));
      return r.fresh ? MigrationStatus.fresh : MigrationStatus.moved;
    }
  } catch (e) {
    // Whatever went wrong, the old data is still where it was.
    debugPrint('Nafas could not move the old data: $e');
  }
  return MigrationStatus.failed;
}

/// The page the WebView loads: only the export script (tools/test_export.cjs runs the same page).
String exportPage(String js) {
  if (js.toLowerCase().contains('</script')) throw ArgumentError('the script would end the page early');
  return '<!doctype html><html><head><meta charset="utf-8"></head><body><script>$js</script></body></html>';
}

/// Where the old app's data comes from, and what to show while it is read.
abstract class LegacySource {
  /// Put in the widget tree (it can be 1×1 and covered) while [read] runs.
  Widget view();

  /// The export, or null when it could not be read.
  Future<LegacyExport?> read();
}

/// Reads it in a WebView at the old app's address. The WebView is shown (1×1, covered by the
/// launch colour) while it reads: a WebView outside the widget tree is not promised to run. Each read
/// has its own WebView, so a late message from a read that timed out never mixes into the next one.
class LegacyReader implements LegacySource {
  LegacyReader({this.timeout = const Duration(seconds: 20), AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final Duration timeout;
  final AssetBundle _bundle;
  WebViewController? _web;
  var _reads = 0;

  WebViewController get _current => _web ??= WebViewController();

  @override
  Widget view() => SizedBox(width: 1, height: 1, child: WebViewWidget(key: ObjectKey(_current), controller: _current));

  @override
  Future<LegacyExport?> read() async {
    if (_reads++ > 0) _web = WebViewController();
    final web = _current;
    final c = ExportCollector();
    final over = Completer<void>();
    try {
      final js = await _bundle.loadString('assets/migrate/export.js');
      await web.setJavaScriptMode(JavaScriptMode.unrestricted);
      await web.addJavaScriptChannel('NafasExport', onMessageReceived: (m) {
        if (c.add(m.message) && !over.isCompleted) over.complete();
      });
      await web.loadHtmlString(exportPage(js), baseUrl: oldAppBase);
      await over.future.timeout(timeout);
    } catch (e) {
      debugPrint("Nafas could not read the old app's data: $e");
      return null;
    }
    if (c.error != null) debugPrint("Nafas could not read the old app's data: ${c.error}");
    return c.result;
  }
}
