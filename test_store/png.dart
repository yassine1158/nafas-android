// PNG files as Google Play takes them: the screenshots and the feature graphic without an alpha channel
// (24-bit, PNG colour type 2), the icon with one (32-bit, colour type 6).
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// [rgba] ([width] x [height] pixels, straight alpha, as dart:ui's rawStraightRgba gives them) as a PNG file,
/// with its alpha channel or, when [alpha] is false, without (the pictures are opaque: nothing is lost).
Uint8List encodePng(Uint8List rgba, int width, int height, {required bool alpha}) {
  final image = img.Image.fromBytes(
      width: width, height: height, bytes: rgba.buffer, bytesOffset: rgba.offsetInBytes, numChannels: 4,
      order: img.ChannelOrder.rgba);
  return img.encodePng(alpha ? image : image.convert(numChannels: 3));
}
