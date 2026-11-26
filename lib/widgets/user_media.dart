import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_strings.dart';
import '../core/theme/app_theme.dart';

/// Round profile picture. No picture → a neutral person icon (never a fake
/// photo). Tapping a real picture opens it full screen (pinch to zoom).
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.url, this.size = 40, this.ringWidth = 0, this.viewable = true});
  final String? url;
  final double size;
  final double ringWidth;
  final bool viewable;

  @override
  Widget build(BuildContext context) {
    final px = (size * MediaQuery.devicePixelRatioOf(context)).round();
    final placeholder = Icon(Icons.person_rounded, size: size * 0.58, color: context.palette.hint);
    final child = url == null
        ? placeholder
        : Image.network(
            url!,
            fit: BoxFit.cover,
            width: size,
            height: size,
            cacheWidth: px,
            errorBuilder: (_, _, _) => placeholder,
          );
    final circle = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: context.palette.socialBg,
        border: ringWidth > 0 ? Border.all(color: context.palette.surface, width: ringWidth) : null,
      ),
      child: ClipOval(child: child),
    );
    if (url == null || !viewable) return circle;
    return Semantics(
      button: true,
      label: context.tr('view_photo'),
      child: GestureDetector(onTap: () => showImageViewer(context, url!), child: circle),
    );
  }
}

/// Wide profile banner. No banner → a flat neutral area (no gradient).
class ProfileBanner extends StatelessWidget {
  const ProfileBanner({super.key, required this.url, required this.height, this.emptyHint});
  final String? url;
  final double height;

  /// Shown in the empty state (e.g. "add a cover photo" for the owner).
  final String? emptyHint;

  @override
  Widget build(BuildContext context) {
    final empty = Container(
      height: height,
      color: context.palette.socialBg,
      alignment: Alignment.center,
      child: emptyHint == null
          ? Icon(Icons.landscape_outlined, size: 34, color: context.palette.hint)
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add_photo_alternate_outlined, size: 22, color: context.palette.hint),
                const SizedBox(width: 6),
                Text(emptyHint!, style: context.text.cardLocation),
              ],
            ),
    );
    if (url == null) return empty;
    return GestureDetector(
      onTap: () => showImageViewer(context, url!),
      child: Image.network(
        url!,
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        cacheWidth: 1500,
        errorBuilder: (_, _, _) => empty,
      ),
    );
  }
}

/// Full-screen photo: centered, as big as fits (BoxFit.contain), pinch to
/// zoom. Closes with the X button, a tap outside the photo, or a swipe down.
Future<void> showImageViewer(BuildContext context, String url, {ImageProvider? image}) =>
    Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierDismissible: false,
        pageBuilder: (_, _, _) => ImageViewerPage(url: url, image: image),
        transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      ),
    );

/// Where the viewer draws a photo of [image] size: centered and as big as
/// fits in [viewport] without cropping (BoxFit.contain), same in RTL and LTR.
Rect viewerPhotoRect(Size image, Size viewport) {
  final fitted = applyBoxFit(BoxFit.contain, image, viewport).destination;
  return Alignment.center.inscribe(fitted, Offset.zero & viewport);
}

class ImageViewerPage extends StatefulWidget {
  const ImageViewerPage({super.key, required this.url, this.image});
  final String url;

  /// Overrides the network image (tests).
  final ImageProvider? image;

  /// Swipe down at least this far (or fast) to close.
  static const closeDistance = 120.0;

  @override
  State<ImageViewerPage> createState() => _ImageViewerPageState();
}

class _ImageViewerPageState extends State<ImageViewerPage> with SingleTickerProviderStateMixin {
  final _zoom = TransformationController();
  late final ImageProvider _provider = widget.image ?? NetworkImage(widget.url);
  ImageStream? _stream;
  late final ImageStreamListener _listener = ImageStreamListener(_onImage, onError: _onError);
  Size? _imageSize;
  bool _failed = false;

  /// Vertical offset while swiping down (only when not zoomed in).
  double _drag = 0;
  late final AnimationController _back = AnimationController(vsync: this, duration: const Duration(milliseconds: 180))
    ..addListener(() => setState(() => _drag = _dragStart * (1 - _back.value)));
  double _dragStart = 0;

  bool get _zoomed => _zoom.value.getMaxScaleOnAxis() > 1.01;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stream = _provider.resolve(createLocalImageConfiguration(context));
    if (stream.key != _stream?.key) {
      _stream?.removeListener(_listener);
      _stream = stream..addListener(_listener);
    }
  }

  void _onImage(ImageInfo info, bool _) {
    if (!mounted) return;
    setState(() => _imageSize = Size(info.image.width.toDouble(), info.image.height.toDouble()));
  }

  void _onError(Object _, StackTrace? _) {
    if (mounted) setState(() => _failed = true);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _zoom.dispose();
    _back.dispose();
    super.dispose();
  }

  void _close() => Navigator.of(context).maybePop();

  void _onTapUp(TapUpDetails d, Size viewport) {
    final size = _imageSize;
    if (size == null) return _close();
    // Tap position in the photo's own (unzoomed) coordinates.
    final scene = _zoom.toScene(d.localPosition - Offset(0, _drag));
    if (!viewerPhotoRect(size, viewport).contains(scene)) _close();
  }

  void _onUpdate(ScaleUpdateDetails d) {
    if (_zoomed || d.pointerCount != 1) return;
    setState(() => _drag = (_drag + d.focalPointDelta.dy).clamp(0, double.infinity));
  }

  void _onEnd(ScaleEndDetails d) {
    if (_drag == 0) return;
    if (_drag > ImageViewerPage.closeDistance || d.velocity.pixelsPerSecond.dy > 700) return _close();
    _dragStart = _drag;
    _back.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final fade = (1 - _drag / 400).clamp(0.3, 1.0);
    return Scaffold(
      backgroundColor: Colors.black.withValues(alpha: fade),
      body: SizedBox.expand(
        child: LayoutBuilder(
          builder: (context, box) {
            final viewport = box.biggest;
            final Widget photo;
            if (_failed) {
              photo = const Center(child: Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48));
            } else if (_imageSize == null) {
              photo = const Center(child: CircularProgressIndicator(color: Colors.white));
            } else {
              photo = Image(
                key: const ValueKey('viewer-photo'),
                image: _provider,
                width: viewport.width,
                height: viewport.height,
                fit: BoxFit.contain,
                alignment: Alignment.center,
                gaplessPlayback: true,
              );
            }
            return Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) => _onTapUp(d, viewport),
                  child: Transform.translate(
                    offset: Offset(0, _drag),
                    child: InteractiveViewer(
                      transformationController: _zoom,
                      minScale: 1,
                      maxScale: 5,
                      onInteractionUpdate: _onUpdate,
                      onInteractionEnd: _onEnd,
                      child: SizedBox(width: viewport.width, height: viewport.height, child: photo),
                    ),
                  ),
                ),
                PositionedDirectional(
                  top: 0,
                  end: 0,
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: IconButton(
                        tooltip: context.tr('close'),
                        onPressed: _close,
                        style: IconButton.styleFrom(backgroundColor: Colors.black.withValues(alpha: 0.45)),
                        icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
