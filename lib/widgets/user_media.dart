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

/// Full-screen photo with pinch to zoom and a close button.
Future<void> showImageViewer(BuildContext context, String url) => Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black,
        pageBuilder: (_, _, _) => ImageViewerPage(url: url),
        transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      ),
    );

class ImageViewerPage extends StatelessWidget {
  const ImageViewerPage({super.key, required this.url});
  final String url;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 5,
              child: Center(
                child: Image.network(
                  url,
                  fit: BoxFit.contain,
                  loadingBuilder: (_, child, p) =>
                      p == null ? child : const CircularProgressIndicator(color: Colors.white),
                  errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: IconButton(
                tooltip: context.tr('close'),
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
