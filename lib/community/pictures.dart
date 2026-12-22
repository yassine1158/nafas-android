/// The community's pictures (data.js shrinkTo): one picked from the phone, made a JPEG at most so many pixels
/// on its longer side, as the web app's canvas made them. Upright, with anything see-through on black, and
/// nothing else from the photo: not where it was taken, not the camera's details.
library;

import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

/// Asks the phone for a picture from [source], shrunk by the phone to at most [max] px on its longer side at
/// full quality: null when none was picked. Tests put their own here.
@visibleForTesting
Future<Uint8List?> Function(int max, ImageSource source) phonePicker = _phonePicker;

Future<Uint8List?> _phonePicker(int max, ImageSource source) async {
  final f = await ImagePicker().pickImage(source: source, maxWidth: max.toDouble(), maxHeight: max.toDouble());
  return f?.readAsBytes();
}

/// A picture from the phone (the photos, unless [source] says the camera), at most [max] px on its longer
/// side, as the phone gives it: null when none was picked. Still to be made a JPEG ([jpegOf]).
Future<Uint8List?> pickPicture(int max, {ImageSource source = ImageSource.gallery}) async {
  final b = await phonePicker(max, source);
  return b == null || b.isEmpty ? null : b;
}

/// A picture from the phone as a JPEG at most [max] px on its longer side: null when none was picked.
Future<Uint8List?> pickJpeg(int max, {ImageSource source = ImageSource.gallery}) async {
  final b = await pickPicture(max, source: source);
  return b == null ? null : jpegOf(b, max);
}

/// [toJpeg], away from the screen's thread.
Future<Uint8List> jpegOf(Uint8List picture, int max) => Isolate.run(() => toJpeg(picture, max));

/// Larger than this, a picture is not read at all (about 40 megapixels; the phone shrinks what it picks).
const _mostPixels = 40000000;

/// [bytes] (a JPEG, PNG, WebP, GIF…: its first frame) as a JPEG at 84 %, at most [max] px on its longer
/// side (never made bigger), turned the way its EXIF says, laid on black, and with no EXIF of its own.
/// A FormatException when it is not a picture.
Uint8List toJpeg(Uint8List bytes, int max) {
  final decoder = img.findDecoderForData(bytes);
  final info = decoder?.startDecode(bytes);
  if (decoder == null || info == null || info.width * info.height > _mostPixels) {
    throw const FormatException('not a picture');
  }
  final first = decoder.decodeFrame(0) ?? (throw const FormatException('not a picture'));
  final o = first.exif.imageIfd.orientation;
  final upright = o == null || o == 1 ? first : img.bakeOrientation(first);
  // data.js shrinkTo: k = min(1, max / longer side); each side rounded, at least 1.
  final k = math.min(1.0, max / math.max(upright.width, upright.height));
  final w = math.max(1, (upright.width * k).round()), h = math.max(1, (upright.height * k).round());
  final sized = w == upright.width && h == upright.height
      ? upright
      : img.copyResize(upright, width: w, height: h, interpolation: img.Interpolation.average);
  // A new image of its own: black under anything see-through, and none of the photo's EXIF.
  final out = img.compositeImage(img.Image(width: w, height: h), sized.convert(numChannels: 4));
  return img.encodeJpg(out, quality: 84, chroma: img.JpegChroma.yuv420);
}
