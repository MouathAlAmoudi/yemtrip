// One-off tool: shrinks the bundled photos and writes their thumbnails.
//  - assets/images/<name>.jpg: longest side ≤ fullLongSide (1600 px), JPEG 85
//    (photos already small enough are left untouched).
//  - assets/images/thumb/<name>.jpg: shorter side = thumbShortSide (360 px), JPEG 80.
// Run after adding or changing a photo:
//   flutter test test/tool_image_gen_test.dart --dart-define=GEN_IMAGES=true
// (Changed photos should get a new file name: the web serves them with a 1-week cache.)
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:yemtrip/core/media/asset_variants.dart';

const _gen = bool.fromEnvironment('GEN_IMAGES');

void main() {
  test('generate photo thumbnails', () {
    if (!_gen) return;
    Directory('assets/images/thumb').createSync(recursive: true);
    final photos = Directory('assets/images').listSync().whereType<File>().where((f) => f.path.endsWith('.jpg'));
    for (final f in photos) {
      final name = f.uri.pathSegments.last;
      // Bake any EXIF rotation into the pixels so the re-encoded photo shows the same way.
      final decoded = img.decodeJpg(f.readAsBytesSync())!;
      final rotated = decoded.exif.imageIfd.orientation != null && decoded.exif.imageIfd.orientation != 1;
      var photo = img.bakeOrientation(decoded);
      final long = photo.width > photo.height ? photo.width : photo.height;
      if (long > fullLongSide || rotated) {
        photo = photo.width >= photo.height
            ? img.copyResize(photo, width: fullLongSide, interpolation: img.Interpolation.average)
            : img.copyResize(photo, height: fullLongSide, interpolation: img.Interpolation.average);
        f.writeAsBytesSync(img.encodeJpg(photo, quality: 85));
      }
      final short = photo.width < photo.height ? photo.width : photo.height;
      final thumb = short <= thumbShortSide
          ? photo
          : photo.width <= photo.height
              ? img.copyResize(photo, width: thumbShortSide, interpolation: img.Interpolation.average)
              : img.copyResize(photo, height: thumbShortSide, interpolation: img.Interpolation.average);
      File('assets/images/thumb/$name').writeAsBytesSync(img.encodeJpg(thumb, quality: 80));
    }
  }, timeout: const Timeout(Duration(minutes: 10)));
}
