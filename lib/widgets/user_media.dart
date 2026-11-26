import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_strings.dart';
import '../core/theme/app_theme.dart';

/// Round profile picture. No picture → a neutral person icon (never a fake
/// photo). Tapping a real picture opens it large in the viewer.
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
      onTap: () => showImageViewer(context, url!, shape: ViewerShape.rounded),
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

/// How the viewer shows a photo: profile pictures as a big circle, banners as
/// a big rounded rectangle with the banner's own aspect ratio.
enum ViewerShape { circle, rounded }

/// Where the viewer draws the photo in a [viewport]-sized screen (centered).
/// Circle: 80 % of the width, at most 420 px and 80 % of the height.
/// Rounded: 92 % of the width (max 900 px) at [aspect], at most 70 % of the height.
Rect viewerTargetRect(ViewerShape shape, Size viewport, {double aspect = 3}) {
  final center = viewport.center(Offset.zero);
  if (shape == ViewerShape.circle) {
    final d = math.min(math.min(viewport.width * 0.8, 420.0), viewport.height * 0.8);
    return Rect.fromCenter(center: center, width: d, height: d);
  }
  var w = math.min(viewport.width * 0.92, 900.0);
  var h = w / aspect;
  if (h > viewport.height * 0.7) {
    h = viewport.height * 0.7;
    w = h * aspect;
  }
  return Rect.fromCenter(center: center, width: w, height: h);
}

/// Opens [url] in the WhatsApp-style viewer: the current screen stays visible
/// behind, blurred and darkened; the photo grows from the tapped thumbnail to
/// the center (and shrinks back on close). Pinch to zoom; tap outside the
/// photo or swipe down to close.
Future<void> showImageViewer(
  BuildContext context,
  String url, {
  ViewerShape shape = ViewerShape.circle,
  ImageProvider? image,
}) {
  final nav = Navigator.of(context, rootNavigator: true);
  // Where the thumbnail is, in the navigator's coordinates (works across the
  // nested tab navigators, where a Hero would not fly).
  Rect? from;
  final box = context.findRenderObject();
  final navBox = nav.context.findRenderObject();
  if (box is RenderBox && navBox is RenderBox && box.attached && box.hasSize) {
    from = MatrixUtils.transformRect(box.getTransformTo(navBox), Offset.zero & box.size);
  }
  return nav.push(
    PageRouteBuilder<void>(
      opaque: false,
      transitionDuration: const Duration(milliseconds: 300),
      reverseTransitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (_, _, _) => ImageViewerPage(url: url, shape: shape, from: from, image: image),
    ),
  );
}

class ImageViewerPage extends StatefulWidget {
  const ImageViewerPage({super.key, required this.url, this.shape = ViewerShape.circle, this.from, this.image});
  final String url;
  final ViewerShape shape;

  /// The thumbnail's rect: the photo opens from it and closes back into it.
  final Rect? from;

  /// Overrides the network image (tests).
  final ImageProvider? image;

  /// Swipe down at least this far (or fast) to close.
  static const closeDistance = 120.0;
  static const blurSigma = 24.0;
  static const dimAlpha = 0.45;

  @override
  State<ImageViewerPage> createState() => _ImageViewerPageState();
}

class _ImageViewerPageState extends State<ImageViewerPage> with SingleTickerProviderStateMixin {
  final _zoom = TransformationController();
  late final ImageProvider _provider = widget.image ?? NetworkImage(widget.url);
  ImageStream? _stream;
  late final ImageStreamListener _listener = ImageStreamListener(_onImage, onError: (_, _) {});
  double? _aspect; // real banner aspect once decoded
  Animation<double>? _route;

  double _drag = 0; // swipe-down offset (only when not zoomed)
  double _dragStart = 0;
  late final AnimationController _back = AnimationController(vsync: this, duration: const Duration(milliseconds: 180))
    ..addListener(() => setState(() => _drag = _dragStart * (1 - _back.value)));

  bool get _zoomed => _zoom.value.getMaxScaleOnAxis() > 1.01;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final parent = ModalRoute.of(context)?.animation;
    if (parent != null && _route == null) {
      _route = CurvedAnimation(parent: parent, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    }
    final stream = _provider.resolve(createLocalImageConfiguration(context));
    if (stream.key != _stream?.key) {
      _stream?.removeListener(_listener);
      _stream = stream..addListener(_listener);
    }
  }

  void _onImage(ImageInfo info, bool _) {
    if (!mounted || info.image.height == 0) return;
    setState(() => _aspect = info.image.width / info.image.height);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _zoom.dispose();
    _back.dispose();
    super.dispose();
  }

  void _close() => Navigator.of(context).maybePop();

  Rect _target(Size viewport) {
    final fallback = widget.from == null || widget.from!.height == 0 ? 3.0 : widget.from!.width / widget.from!.height;
    return viewerTargetRect(widget.shape, viewport, aspect: _aspect ?? fallback);
  }

  bool _hits(Offset scene, Rect r) => widget.shape == ViewerShape.circle
      ? (scene - r.center).distance <= r.width / 2
      : RRect.fromRectAndRadius(r, const Radius.circular(18)).contains(scene);

  void _onTapUp(TapUpDetails d, Size viewport) {
    final scene = _zoom.toScene(d.localPosition);
    if (!_hits(scene, _target(viewport))) _close();
  }

  void _onUpdate(ScaleUpdateDetails d) {
    if (_zoomed || d.pointerCount != 1) return;
    setState(() => _drag = math.max(0, _drag + d.focalPointDelta.dy));
  }

  void _onEnd(ScaleEndDetails d) {
    if (_drag == 0) return;
    if (_drag > ImageViewerPage.closeDistance || d.velocity.pixelsPerSecond.dy > 700) return _close();
    _dragStart = _drag;
    _back.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final route = _route ?? const AlwaysStoppedAnimation<double>(1);
    return Material(
      type: MaterialType.transparency,
      child: LayoutBuilder(
        builder: (context, box) {
          final viewport = box.biggest;
          return AnimatedBuilder(
            animation: route,
            builder: (context, _) {
              final t = route.value.clamp(0.0, 1.0);
              final target = _target(viewport).shift(Offset(0, _drag));
              final start =
                  widget.from ??
                  Rect.fromCenter(center: target.center, width: target.width * 0.8, height: target.height * 0.8);
              final rect = Rect.lerp(start, target, t)!;
              final radius = widget.shape == ViewerShape.circle ? rect.shortestSide / 2 : 18.0 * t;
              final dragFade = (1 - _drag / 500).clamp(0.4, 1.0);
              return Stack(
                fit: StackFit.expand,
                children: [
                  // The page behind stays visible: blurred and darkened.
                  BackdropFilter(
                    filter: ImageFilter.blur(
                      sigmaX: ImageViewerPage.blurSigma * t,
                      sigmaY: ImageViewerPage.blurSigma * t,
                    ),
                    child: ColoredBox(color: Colors.black.withValues(alpha: ImageViewerPage.dimAlpha * t * dragFade)),
                  ),
                  Semantics(
                    label: context.tr('close'),
                    button: true,
                    onTap: _close,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (d) => _onTapUp(d, viewport),
                      child: InteractiveViewer(
                        transformationController: _zoom,
                        minScale: 1,
                        maxScale: 4,
                        onInteractionUpdate: _onUpdate,
                        onInteractionEnd: _onEnd,
                        child: SizedBox(
                          width: viewport.width,
                          height: viewport.height,
                          child: Stack(
                            children: [
                              Positioned.fromRect(
                                key: const ValueKey('viewer-photo'),
                                rect: rect,
                                child: Opacity(
                                  opacity: widget.from == null ? t : (t * 4).clamp(0.0, 1.0),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(radius),
                                    child: ColoredBox(
                                      color: context.palette.socialBg,
                                      child: Image(
                                        image: _provider,
                                        fit: BoxFit.cover,
                                        gaplessPlayback: true,
                                        errorBuilder: (_, _, _) =>
                                            Icon(Icons.broken_image_outlined, color: context.palette.hint, size: 40),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
