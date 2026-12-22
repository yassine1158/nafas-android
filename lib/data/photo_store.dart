/// The face photos: kept on this phone only, as files in the app's folder (photos/), with their
/// list (id, time, type) under the LocalStore key 'nafas.photos'. Android's cloud backup leaves the
/// folder out (res/xml/backup_rules.xml, res/xml/data_extraction_rules.xml).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'local_store.dart';

class PhotoRec {
  const PhotoRec({required this.id, required this.at, required this.type});

  /// Letters, digits, "_" and "-" only (it names the file).
  final String id;

  /// When it was taken, in ms.
  final int at;

  /// Its MIME type, such as image/jpeg.
  final String type;

  static final idOk = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

  Map<String, Object?> toJson() => {'id': id, 'at': at, 'type': type};

  static PhotoRec? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'], at = j['at'], type = j['type'];
    if (id is! String || !idOk.hasMatch(id) || at is! int || type is! String) return null;
    return PhotoRec(id: id, at: at, type: type);
  }
}

/// Tells its listeners when the list changes: at once, before the files are written or removed.
class PhotoStore extends ChangeNotifier {
  PhotoStore._(this._dir, this._store, this._list);

  static const key = 'nafas.photos';

  final Directory _dir;
  final LocalStore _store;
  final List<PhotoRec> _list;

  static Future<PhotoStore> open(Directory dir, LocalStore store) async {
    final photos = await Directory('${dir.path}/photos').create(recursive: true);
    final list = <PhotoRec>[];
    try {
      final raw = jsonDecode(store.getItem(key) ?? '[]');
      if (raw is List) list.addAll(raw.map(PhotoRec.fromJson).whereType<PhotoRec>());
    } on FormatException {
      // An unreadable list shows no photos; their files stay.
    }
    // A photo whose file is gone is left out (a phone restored from a backup has the list, not the files).
    final kept = [for (final p in list) if (await File('${photos.path}/${p.id}').exists()) p];
    return PhotoStore._(photos, store, kept);
  }

  /// Oldest first.
  List<PhotoRec> all() => [..._list]..sort((a, b) => a.at.compareTo(b.at));

  bool has(String id) => _list.any((p) => p.id == id);

  File file(String id) {
    if (!PhotoRec.idOk.hasMatch(id)) throw ArgumentError.value(id, 'id');
    return File('${_dir.path}/$id');
  }

  /// Saves the picture (replacing one with the same id): the file first, then the list.
  Future<void> put(PhotoRec rec, Uint8List bytes) async {
    final f = file(rec.id), tmp = File('${f.path}.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(f.path);
    _list
      ..removeWhere((p) => p.id == rec.id)
      ..add(rec);
    notifyListeners();
    await _saveList();
  }

  /// Removes the picture: the list first, then the file. Gives its bytes back (for an undo), if it had a file.
  Future<Uint8List?> delete(String id) async {
    _list.removeWhere((p) => p.id == id);
    notifyListeners();
    await _saveList();
    final f = file(id);
    if (!await f.exists()) return null;
    final bytes = await f.readAsBytes();
    await f.delete();
    return bytes;
  }

  /// Removes every picture (the settings' reset): the list first, then every file in the folder.
  Future<void> clear() async {
    _list.clear();
    notifyListeners();
    await _saveList();
    await for (final f in _dir.list()) {
      if (f is File) await f.delete();
    }
  }

  Future<void> _saveList() => _store.setItem(key, jsonEncode([for (final p in _list) p.toJson()]));
}
