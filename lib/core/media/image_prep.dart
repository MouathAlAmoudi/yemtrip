import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../../data/models.dart';

/// Thrown when the picked file is not a readable image.
class BadImageException implements Exception {
  const BadImageException();
}

/// Target sizes: avatar 512×512 (square), banner 1500×500 (3:1).
({int width, int height}) targetSize(ProfileImageKind kind) => switch (kind) {
      ProfileImageKind.avatar => (width: 512, height: 512),
      ProfileImageKind.banner => (width: 1500, height: 500),
    };

/// Center-crops [bytes] to the kind's aspect ratio, shrinks it (never
/// enlarges) and encodes it as JPEG. Throws [BadImageException].
Uint8List prepareProfileImage(Uint8List bytes, ProfileImageKind kind, {int quality = 82}) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null || decoded.width < 2 || decoded.height < 2) throw const BadImageException();
  final source = img.bakeOrientation(decoded);
  final t = targetSize(kind);
  final ratio = t.width / t.height;

  var w = source.width;
  var h = (w / ratio).round();
  if (h > source.height) {
    h = source.height;
    w = (h * ratio).round();
  }
  final cropped = img.copyCrop(source, x: (source.width - w) ~/ 2, y: (source.height - h) ~/ 2, width: w, height: h);
  final resized = w > t.width
      ? img.copyResize(cropped, width: t.width, height: t.height, interpolation: img.Interpolation.average)
      : cropped;
  return img.encodeJpg(resized, quality: quality);
}
