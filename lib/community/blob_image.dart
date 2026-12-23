/// The community's pictures (a post's, a story's, a person's), by their asset id: from the phone when they
/// were downloaded before, else downloaded from their URL and kept. An id is always the same picture (each
/// upload gets a new one), so a kept picture never goes stale.
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../core/community.dart' show assetOk;

class BlobImage extends ImageProvider<BlobImage> {
  const BlobImage(this.id, this.url);

  final String id;

  /// Where it is downloaded from, the first time.
  final String url;

  /// Where pictures are kept (the app's cache), set when the app starts; null keeps none.
  static Directory? dir;

  /// Gets a picture's bytes from its URL (tests give their own).
  static Future<Uint8List> Function(String url) fetch = download;

  /// The most a picture may weigh: what the storage rules let up (3 MB).
  static const maxBytes = 3 * 1024 * 1024;

  /// The longest side a picture is opened at: the app's own are at most 1280 px; a bigger one is opened
  /// smaller, so that a picture takes at most 16 MB of memory.
  static const maxSide = 2048;

  /// The most pixels a picture may have. A few kB of picture can hold one that takes gigabytes to open (made
  /// to crash the phones that show it): one that big is not opened at all.
  static const maxPixels = 4096 * 4096;

  /// The size to open a [w] × [h] picture at, told before any pixel is opened.
  static ui.TargetImageSize _fit(int w, int h) {
    if (w * h > maxPixels) throw UnsupportedError('a picture of $w × $h px is too big to open');
    if (w <= maxSide && h <= maxSide) return const ui.TargetImageSize();
    return w >= h ? const ui.TargetImageSize(width: maxSide) : const ui.TargetImageSize(height: maxSide);
  }

  /// Downloads [url]: its bytes, or an error for an answer other than 200 or a picture too big.
  static Future<Uint8List> download(String url) async {
    final uri = Uri.parse(url);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      final res = await (await client.getUrl(uri)).close();
      if (res.statusCode != HttpStatus.ok) {
        await res.drain<void>();
        throw HttpException('HTTP ${res.statusCode}', uri: uri);
      }
      final out = BytesBuilder(copy: false);
      await for (final chunk in res) {
        out.add(chunk);
        if (out.length > maxBytes) throw HttpException('more than $maxBytes bytes', uri: uri);
      }
      return out.takeBytes();
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<BlobImage> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(BlobImage key, ImageDecoderCallback decode) => MultiFrameImageStreamCompleter(
        codec: _load(key, decode),
        scale: 1,
        debugLabel: 'BlobImage(${key.id})',
        informationCollector: () => [DiagnosticsProperty<String>('id', key.id)],
      );

  static Future<ui.Codec> _load(BlobImage key, ImageDecoderCallback decode) async {
    // The id names the file: anything but an asset id stays away from the disk.
    if (!assetOk(key.id)) throw ArgumentError.value(key.id, 'id', 'not a picture id');
    final d = dir, file = d == null ? null : File('${d.path}/blobs/${key.id}');
    if (file != null) {
      try {
        final kept = await file.readAsBytes();
        if (kept.isNotEmpty) return await decode(await ui.ImmutableBuffer.fromUint8List(kept), getTargetSize: _fit);
      } on Object catch (e) {
        // Not kept yet, or not readable: downloaded again.
        if (e is! FileSystemException) debugPrint('Nafas: a kept picture did not open: $e');
      }
    }
    final bytes = await fetch(key.url);
    final codec = await decode(await ui.ImmutableBuffer.fromUint8List(bytes), getTargetSize: _fit);
    // Kept only once it opened as a picture, and whole (written aside, then renamed).
    if (file != null) await _keep(file, bytes);
    return codec;
  }

  static Future<void> _keep(File f, Uint8List bytes) async {
    try {
      await f.parent.create(recursive: true);
      final part = File('${f.path}.part');
      await part.writeAsBytes(bytes, flush: true);
      await part.rename(f.path);
    } on FileSystemException catch (e) {
      debugPrint('Nafas could not keep a picture: $e');
    }
  }

  @override
  bool operator ==(Object other) => other is BlobImage && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'BlobImage($id)';
}
