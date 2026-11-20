import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/maps/maps_link.dart';
import '../../core/theme/app_theme.dart';
import '../../data/app_state.dart';
import '../../data/models.dart';
import '../../data/sample_reviews.dart';
import '../../widgets/common.dart';
import '../../widgets/app_icon.dart';
import '../map/map_screen.dart';
import '../../widgets/buttons.dart';
import '../../widgets/place_cards.dart';

/// Figma "تفاصيل المعلم" (details.png). The "حجز" button is replaced by
/// "Add to my plan" + "Ask YEMAI" (no bookings or payments).
class PlaceDetailsScreen extends StatelessWidget {
  const PlaceDetailsScreen({super.key, required this.placeId});
  final String placeId;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final place = state.placeById(placeId);
    if (place == null) {
      return Scaffold(
        appBar: const SimpleBar(title: ''),
        body: EmptyState(icon: Icons.search_off_rounded, title: context.tr('place_not_found')),
      );
    }
    final fav = state.isFavorite(place.id);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _Hero(place: place, fav: fav)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.page, 33, AppSpacing.page, 24),
            sliver: SliverList.list(
              children: [
                Text(context.tr('about_place'), style: context.text.detailSection),
                const SizedBox(height: 12),
                Text(place.description.of(context), style: context.text.paragraph),
                if (place.gallery.isNotEmpty) ...[
                  const SizedBox(height: 28),
                  Text(context.tr('gallery'), style: context.text.detailSection),
                  const SizedBox(height: 16),
                  _Gallery(images: place.gallery),
                ],
                const SizedBox(height: 24),
                Text(context.tr('location'), style: context.text.detailSection),
                const SizedBox(height: 16),
                PlaceMapPreview(place: place),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        state.isArabic
                            ? '(${place.reviewsCount}) ${context.tr('reviews')}'
                            : '${place.reviewsCount} ${context.tr('reviews')}',
                        style: context.text.detailSection,
                      ),
                    ),
                    if (place.rating case final r?) ...[
                      Text(r.toStringAsFixed(r % 1 == 0 ? 0 : 1), style: context.text.ratingBig),
                      const SizedBox(width: 4),
                      const AppIcon(AppIcons.star, size: 20),
                    ],
                  ],
                ),
                const SizedBox(height: 24),
                for (final r in sampleReviews) _ReviewTile(review: r),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: _ActionBar(place: place),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.place, required this.fav});
  final Place place;
  final bool fav;

  @override
  Widget build(BuildContext context) {
    const h = 515.6;
    final city = AppScope.of(context).cityById(place.cityId).name.of(context);
    final area = place.area.of(context);
    return SizedBox(
      height: h + 20,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: h,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(AppRadius.hero)),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AppImage(place.heroImage, radius: 0),
                  // Figma: #2A2A2A 50% → transparent (40%) → #2A2A2A 50% (71%), starting at 22%.
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(0, -0.56),
                        end: Alignment.bottomCenter,
                        colors: [Color(0x802A2A2A), Color(0x002F2F2F), Color(0x802A2A2A)],
                        stops: [0, 0.40, 0.71],
                      ),
                    ),
                  ),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 6, 24, 0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleIconButton(
                            onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
                            child: const AppIcon(AppIcons.backArrow, mirror: true),
                          ),
                          const Spacer(),
                          CircleIconButton(
                            onPressed: () async {
                              final messenger = ScaffoldMessenger.of(context);
                              final done = context.tr(fav ? 'removed_fav' : 'added_fav');
                              final failed = context.tr('fav_failed');
                              final ok = await AppScope.read(context).toggleFavorite(place.id);
                              messenger
                                ..hideCurrentSnackBar()
                                ..showSnackBar(SnackBar(content: Text(ok ? done : failed)));
                            },
                            child: fav
                                ? const AppIcon(AppIcons.heart)
                                : Icon(Icons.favorite_border_rounded, size: 24, color: context.palette.black),
                          ),
                        ],
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    start: 24,
                    end: 24,
                    bottom: 35,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(place.name.of(context), style: context.text.heroTitle),
                        // Tap the location to open Google Maps at the exact place.
                        Tooltip(
                          message: context.tr('open_google_maps'),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => openInGoogleMaps(context, place),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const AppIcon(AppIcons.mapMarkerLg, size: 20),
                                  const SizedBox(width: 6.5),
                                  Text((area.isEmpty || area == city) ? city : '$city، $area', style: context.text.heroLocation),
                                  const SizedBox(width: 6),
                                  const Icon(Icons.open_in_new_rounded, size: 16, color: Colors.white),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Three 100x100 tiles, radius 18, 16pt apart; the last shows "+N" on a 20% black overlay.
class _Gallery extends StatelessWidget {
  const _Gallery({required this.images});
  final List<String> images;

  @override
  Widget build(BuildContext context) {
    final shown = images.take(3).toList();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: Row(
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: 16),
            Expanded(
              child: i >= shown.length
                  ? const SizedBox()
                  : AspectRatio(
                      aspectRatio: 1,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          AppImage(shown[i], radius: AppRadius.gallery),
                          if (i == 2 && images.length > 3)
                            Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(AppRadius.gallery),
                              ),
                              child: Text('+${images.length - 2}',
                                  textDirection: TextDirection.ltr, style: context.text.galleryMore),
                            ),
                        ],
                      ),
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.review});
  final Review review;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipOval(child: Image.asset(review.avatar, width: 40, height: 40, fit: BoxFit.cover)),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(review.name.of(context), style: context.text.reviewName)),
                    Text(context.tr('today'), style: context.text.reviewDate),
                  ],
                ),
                const SizedBox(height: 5),
                const AppIcon(AppIcons.starsRow, width: 90, height: 14),
                const SizedBox(height: 11),
                Text(review.text.of(context), style: context.text.reviewText),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Figma "Navbar": white, 93pt, flat (no shadow). Buttons use the Figma
/// "Button" style (51.7pt, radius 15.5, glow).
class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.place});
  final Place place;

  @override
  Widget build(BuildContext context) {
    final hasPrice = place.price != null && place.type != PlaceType.landmark;
    return Container(
      decoration: BoxDecoration(color: context.palette.surface),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(23.4, 20.7, 23.4, 20.7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (hasPrice)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      PriceText(price: place.price, style: context.text.detailsPrice),
                      if (place.type == PlaceType.hotel && (place.price ?? 0) > 0) ...[
                        const SizedBox(width: 6),
                        Text(context.tr('per_night'), style: context.text.detailsPer),
                      ],
                    ],
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: PrimaryButton(
                      label: context.tr('add_to_plan'),
                      icon: Icons.playlist_add_rounded,
                      height: 51.7,
                      radius: 15.5,
                      // Opens "Plan my trip" with this city and the place pre-selected.
                      onPressed: () => context.push(Uri(
                        path: '/plan-trip',
                        queryParameters: {'city': place.cityId, 'place': place.id},
                      ).toString()),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlineAppButton(
                      label: context.tr('ask_yemai'),
                      icon: Icons.auto_awesome_outlined,
                      height: 51.7,
                      radius: 15.5,
                      color: context.palette.primaryDark,
                      borderColor: context.palette.primary,
                      onPressed: () => context.push(Uri(
                        path: '/chat',
                        queryParameters: {'q': context.trf('ask_place_q', {'place': place.name.of(context)})},
                      ).toString()),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
