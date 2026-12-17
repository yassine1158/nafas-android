/// The app's storage, like the web app's localStorage: text under a key. Everything is kept in
/// one file, nafas_storage.json, written whole on each change: first to nafas_storage.json.tmp,
/// then renamed over the old file, so a crash never leaves half a file behind.
library;

import 'dart:convert';
import 'dart:io';

class LocalStore {
  LocalStore._(this._file, this._items);

  static const fileName = 'nafas_storage.json';

  final File _file;
  final Map<String, String> _items;

  /// The last write in line; it always completes normally, so a failed write never blocks the next.
  Future<void> _writing = Future.value();

  /// A write waiting for its turn: changes made before it starts are written by it too.
  Future<void>? _waiting;

  /// Opens the store kept in [dir]. A file that cannot be read is kept aside as
  /// nafas_storage.bad.json and the store starts empty.
  static Future<LocalStore> open(Directory dir) async {
    final file = File('${dir.path}/$fileName');
    var items = <String, String>{};
    if (await file.exists()) {
      try {
        items = Map<String, String>.from(jsonDecode(await file.readAsString()) as Map);
      } catch (_) {
        try {
          await file.rename('${dir.path}/nafas_storage.bad.json');
        } on FileSystemException {
          // Could not keep it aside: the next write replaces it.
        }
      }
    }
    return LocalStore._(file, items);
  }

  String? getItem(String key) => _items[key];

  Iterable<String> get keys => _items.keys;

  /// Sets [key] at once (getItem sees it) and resolves when it is on disk.
  /// Throws a FileSystemException when it cannot be written; the value stays set in memory.
  Future<void> setItem(String key, String value) {
    _items[key] = value;
    return _save();
  }

  Future<void> removeItem(String key) {
    if (!_items.containsKey(key)) return Future.value();
    _items.remove(key);
    return _save();
  }

  Future<void> _save() {
    final waiting = _waiting;
    if (waiting != null) return waiting;
    final w = _writing.then((_) {
      _waiting = null; // from here on, changes need a new write
      return _write();
    });
    _waiting = w;
    _writing = w.then((_) {}, onError: (_) {});
    return w;
  }

  Future<void> _write() async {
    final tmp = File('${_file.path}.tmp');
    await tmp.writeAsString(jsonEncode(_items), flush: true);
    await tmp.rename(_file.path);
  }
}
