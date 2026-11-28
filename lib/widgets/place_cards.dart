import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_strings.dart';
import '../core/maps/maps_link.dart';
import '../core/media/asset_variants.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../data/models.dart';
import '../data/app_state.dart';
import 'app_icon.dart';
import 'buttons.dart';

/// 112500 → "112.500" (the Figma screens use a dot as thousands separator).
String formatNumber(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}

/// Rounded image with a soft placeholder. Paths starting with `assets/` are
/// bundled; http(s) URLs (e.g. Supabase Storage) are loaded from the network.
class AppImage extends StatelessWidget {
  const AppImage(
    this.path, {
    super.key,
    this.width,
    this.height,
    this.radius = AppRadius.tile,
    this.borderRadius,
    this.fit = BoxFit.cover,
  });

  final String path;
  final double? width;
  final double? height;
  final double radius;
  final BorderRadius? borderRadius;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    Widget placeholder(BuildContext context, Object _, StackTrace? _) => Container(
          width: width,
          height: height,
          color: context.palette.border,
          child: Icon(Icons.image_outlined, color: context.palette.hint),
        );
    // Same flat color while the photo loads as when it fails (no "pop-in" on slow networks).
    Widget loading(BuildContext context, Widget child, int? frame, bool sync) => sync || frame != null
        ? child
        : Container(width: width, height: height, color: context.palette.border);
    Widget image(double? w, double? h) {
      if (path.startsWith('http')) {
        return Image.network(path,
            width: width, height: height, fit: fit, frameBuilder: loading, errorBuilder: placeholder);
      }
      // Small boxes get the small copy; full photos are decoded no bigger than the box needs.
      final dpr = MediaQuery.devicePixelRatioOf(context);
      final asset = assetForBox(path, width: w, height: h, dpr: dpr);
      final side = asset == path ? decodeSideFor(width: w, height: h, dpr: dpr) : null;
      ImageProvider provider = AssetImage(asset);
      if (side != null) provider = ResizeImage(provider, width: side, height: side, policy: ResizeImagePolicy.fit);
      return Image(
        image: provider,
        width: width,
        height: height,
        fit: fit,
        frameBuilder: loading,
        // A missing thumbnail falls back to the full photo.
        errorBuilder: asset == path
            ? placeholder
            : (_, _, _) => Image.asset(path, width: width, height: height, fit: fit, errorBuilder: placeholder),
      );
    }

    return ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.circular(radius),
      child: width != null && height != null
          ? image(width, height)
          : LayoutBuilder(
              builder: (context, c) => image(
                width ?? (c.hasBoundedWidth ? c.maxWidth : null),
                height ?? (c.hasBoundedHeight ? c.maxHeight : null),
              ),
            ),
    );
  }
}

/// List-card rating: ★ 4.8 (32) — score in #FFB444, count in #B8B8B8.
class RatingRow extends StatelessWidget {
  const RatingRow({super.key, required this.rating, required this.count});
  final double? rating;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AppIcon(AppIcons.starSm, size: 12),
        const SizedBox(width: 6),
        Text.rich(
          TextSpan(children: [
            TextSpan(
                text: rating?.toStringAsFixed(1) ?? context.tr('new_place'),
                style: context.text.rating.copyWith(color: AppColors.star)),
            if (rating != null) TextSpan(text: ' ($count)', style: context.text.rating),
          ]),
          textDirection: TextDirection.ltr,
        ),
      ],
    );
  }
}

/// Home-card rating: ★ 4.9 (104) — score bold #1E1F20, count #787979.
class HomeRatingRow extends StatelessWidget {
  const HomeRatingRow({super.key, required this.rating, required this.count});
  final double? rating;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AppIcon(AppIcons.cardStar, size: 16),
        const SizedBox(width: 4),
        Text(rating?.toStringAsFixed(1) ?? context.tr('new_place'), style: context.text.homeScore),
        if (rating != null) ...[
          const SizedBox(width: 2),
          Text('($count)', textDirection: TextDirection.ltr, style: context.text.homeReviews),
        ],
      ],
    );
  }
}

/// 📍 المكلا - الغويزي (pin 16pt, 4pt gap).
class LocationRow extends StatelessWidget {
  const LocationRow({
    super.key,
    required this.place,
    this.separator = ' - ',
    this.withCategory = false,
    this.style,
    this.iconAsset = AppIcons.mapMarker,
    this.openMaps = true,
    this.iconSize = 16,
  });
  final Place place;
  final String separator;
  final bool withCategory;
  final TextStyle? style;
  final String iconAsset;
  /// Tapping the location opens Google Maps at the place.
  final bool openMaps;

  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppIcon(iconAsset, size: iconSize, color: context.palette.isDark ? context.palette.textSecondary : null),
        const SizedBox(width: 4),
        Flexible(
          child: Text(placeSubtitle(context, place, separator: separator, withCategory: withCategory),
              maxLines: 1, overflow: TextOverflow.ellipsis, style: style ?? context.text.cardLocation),
        ),
      ],
    );
    if (!openMaps) return row;
    return Tooltip(
      message: context.tr('open_google_maps'),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => openInGoogleMaps(context, place),
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: row),
      ),
    );
  }
}

String placeSubtitle(BuildContext context, Place place, {String separator = ' - ', bool withCategory = false}) {
  final city = AppScope.of(context).cityById(place.cityId).name.of(context);
  final second = withCategory ? place.category.of(context) : place.area.of(context);
  return (second.isEmpty || second == city) ? city : '$city$separator$second';
}

/// Figma "كرت": 342x109 white card, radius 8, padding 12/16, 89x85 image.
class PlaceListCard extends StatelessWidget {
  const PlaceListCard({super.key, required this.place, this.trailing});
  final Place place;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: context.palette.cardOutline,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.card),
          onTap: () => context.push('/place/${place.id}'),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                AppImage(
                  place.image,
                  width: 89,
                  height: 85,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                ),
                const SizedBox(width: 17),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(place.name.of(context), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.cardTitle),
                      const SizedBox(height: 5),
                      LocationRow(
                        place: place,
                        separator: place.type == PlaceType.event ? ' | ' : ' - ',
                        withCategory: place.type == PlaceType.event,
                      ),
                      const SizedBox(height: 8),
                      RatingRow(rating: place.rating, count: place.reviewsCount),
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Figma "place_shortcut": 275pt wide home card, radius 16 (image top 12).
/// Landmarks: 197.6pt image, full-width button. Events/hotels: 227pt image,
/// compact button on the start side (no prices: the app does not sell).
class FeaturedPlaceCard extends StatelessWidget {
  const FeaturedPlaceCard({super.key, required this.place});
  final Place place;

  static const width = 275.0;
  static const height = 392.0;

  @override
  Widget build(BuildContext context) {
    final isLandmark = place.type == PlaceType.landmark;
    void open() => context.push('/place/${place.id}');
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.big),
        border: context.palette.cardOutline,
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: open,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppImage(
                place.heroImage,
                height: isLandmark ? 197.6 : 227,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: isLandmark
                        ? [
                            const SizedBox(height: 23.7),
                            Text(place.name.of(context),
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.homeCardTitle),
                            const SizedBox(height: 13),
                            LocationRow(
                              place: place,
                              separator: ' | ',
                              withCategory: true,
                              style: context.text.homeCardAddressLg,
                              iconAsset: AppIcons.cardMarker,
                              iconSize: 12.9,
                            ),
                            const SizedBox(height: 8),
                            HomeRatingRow(rating: place.rating, count: place.reviewsCount),
                            const Spacer(),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 7.7),
                              child: PillButton(label: context.tr('view_details'), onPressed: open, wide: true),
                            ),
                            const SizedBox(height: 39),
                          ]
                        : [
                            const SizedBox(height: 14),
                            LocationRow(
                              place: place,
                              separator: ' | ',
                              withCategory: place.type == PlaceType.event,
                              style: context.text.homeCardAddress,
                              iconAsset: AppIcons.cardMarker,
                              iconSize: 12.9,
                            ),
                            const SizedBox(height: 11),
                            Text(place.name.of(context),
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.homeCardTitle),
                            const SizedBox(height: 8),
                            HomeRatingRow(rating: place.rating, count: place.reviewsCount),
                            const Spacer(),
                            Row(children: [PillButton(label: context.tr('view_details'), onPressed: open)]),
                            const SizedBox(height: 24),
                          ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
