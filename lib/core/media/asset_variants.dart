// Picks a small copy of a bundled photo for small image boxes.
//
// `tool/` generator (test/tool_image_gen_test.dart) writes, for every
// `assets/images/<name>.jpg`, a thumbnail `assets/images/thumb/<name>.jpg`
// whose SHORTER side is [thumbShortSide] px. With BoxFit.cover the shorter side
// of the photo always covers the box, so the thumbnail is sharp whenever the
// box's longer side × devicePixelRatio is ≤ [thumbShortSide].

/// Shorter side of every thumbnail, in pixels.
const thumbShortSide = 360;

/// Longest side of the full photos after resizing, in pixels.
const fullLongSide = 1600;

const _photos = 'assets/images/';
const _thumbs = 'assets/images/thumb/';

/// The thumbnail path of a bundled photo, or null when it has none.
String? thumbOf(String path) {
  if (!path.startsWith(_photos) || path.startsWith(_thumbs) || !path.endsWith('.jpg')) return null;
  final name = path.substring(_photos.length);
  if (name.contains('/')) return null;
  return '$_thumbs$name';
}

/// The asset to load for a box of [width] × [height] logical pixels
/// (either may be unknown) on a screen with [dpr]: the thumbnail when it is
/// big enough, else the full photo.
String assetForBox(String path, {double? width, double? height, required double dpr}) {
  final thumb = thumbOf(path);
  if (thumb == null || width == null || height == null) return path;
  final needed = (width > height ? width : height) * dpr;
  return needed <= thumbShortSide ? thumb : path;
}

/// Decode size for a full photo shown in a box: the decoded image is fitted
/// into a square of this side, which keeps BoxFit.cover sharp for photos up to
/// a 2:1 aspect (all bundled photos), while never decoding more than needed.
int? decodeSideFor({double? width, double? height, required double dpr}) {
  if (width == null || height == null || !width.isFinite || !height.isFinite) return null;
  final needed = (width > height ? width : height) * dpr * 2;
  final side = needed.ceil();
  return side >= fullLongSide ? null : side;
}
