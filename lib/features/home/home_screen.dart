import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../data/app_state.dart';
import '../../data/models.dart';
import '../../data/catalog.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_top_bar.dart';
import '../../widgets/common.dart';
import '../../widgets/latest_plan_card.dart';
import '../../widgets/place_cards.dart';
import '../../widgets/yemeni_pattern_band.dart';

/// Figma "الرئيسية" (home.png).
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final cityName = state.city.name.of(context);

    return Scaffold(
      appBar: AppTopBar(titleWidget: CityPickerTitle(cityName: cityName)),
      body: ListView(
        padding: const EdgeInsets.only(top: 13, bottom: 110),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('welcome_to'), style: context.text.welcome),
                const SizedBox(height: 12),
                Text(cityName, style: context.text.cityName),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const _DestinationsRow(),
          const SizedBox(height: 33), // 55pt in Figma, minus the tile row padding
          // Decorative band (original Yemeni geometric pattern) between the cities and the next section.
          const YemeniPatternBand(),
          const SizedBox(height: 24),
          LatestPlanCard(trip: state.latestTrip),
          const SizedBox(height: 45),
          _Section(
            title: '${context.tr('featured_landmarks')} $cityName',
            items: state.placesOf(PlaceType.landmark, cityId: state.cityId),
            onSeeAll: () => context.go('/landmarks'),
          ),
          _Section(
            title: '${context.tr('featured_events')} $cityName',
            items: state.placesOf(PlaceType.event, cityId: state.cityId),
            onSeeAll: () => context.go('/events'),
          ),
          _Section(
            title: '${context.tr('featured_hotels')} $cityName',
            items: state.placesOf(PlaceType.hotel, cityId: state.cityId),
            onSeeAll: () => context.go('/hotels'),
          ),
        ],
      ),
    );
  }
}

/// "اكتشف المكلا ⌄" — city name in #16D1AF; opens the city picker.
class CityPickerTitle extends StatelessWidget {
  const CityPickerTitle({super.key, required this.cityName});
  final String cityName;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => showCityPicker(context),
        // Shrinks a little on narrow phones ("Discover Mukalla" in English) instead of cutting the city name.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${context.tr('discover')} ', style: context.text.pageTitle),
              Text(cityName, maxLines: 1, style: context.text.pageTitle.copyWith(color: context.palette.primary)),
              Padding(
                padding: EdgeInsets.only(top: 6),
                child: AppIcon(AppIcons.chevronDown, color: context.palette.primary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showCityPicker(BuildContext context) {
  final state = AppScope.read(context);
  return showModalBottomSheet(
    context: context,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(24, 0, 24, 8),
              child: Text(context.tr('choose_city'), style: context.text.sectionTitle),
            ),
            for (final c in state.cities)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 2),
                leading: AppImage(c.image, width: 46, height: 46),
                title: Text(c.name.of(context), style: context.text.cardTitle),
                trailing:
                    c.id == state.cityId ? Icon(Icons.check_circle_rounded, color: context.palette.primary) : null,
                onTap: () {
                  state.setCity(c.id);
                  Navigator.pop(ctx);
                },
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    ),
  );
}

/// Figma "Frame 61136": 65pt tiles (radius 10, 1px border) with 12/500 labels.
class _DestinationsRow extends StatelessWidget {
  const _DestinationsRow();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final others = state.cities.where((c) => c.id != state.cityId);
    return SizedBox(
      height: 112,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(AppSpacing.page, 10, AppSpacing.page, 12),
        clipBehavior: Clip.none,
        children: [
          _DestinationTile(image: state.city.image, label: state.city.name.of(context), onTap: () {}),
          Container(
            width: 0.5,
            height: 75,
            margin: const EdgeInsetsDirectional.only(start: 37, end: 19, bottom: 15),
            color: context.palette.black,
          ),
          _DestinationTile(
            image: Img.cityAll,
            label: context.tr('all_destinations'),
            onTap: () => showCityPicker(context),
          ),
          for (final c in others) ...[
            const SizedBox(width: 15),
            _DestinationTile(image: c.image, label: c.name.of(context), onTap: () => state.setCity(c.id)),
          ],
        ],
      ),
    );
  }
}

class _DestinationTile extends StatelessWidget {
  const _DestinationTile({required this.image, required this.label, required this.onTap});
  final String image;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.tile),
      onTap: onTap,
      child: SizedBox(
        width: 70,
        child: Column(
          children: [
            Container(
              width: 65,
              height: 65,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppRadius.tile),
                border: context.palette.cardOutline,
              ),
              child: AppImage(image, width: 65, height: 65),
            ),
            const SizedBox(height: 9),
            // Figma tile with a fixed-height row: the one-line label keeps its designed size.
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.0,
              child: Text(label, maxLines: 1, overflow: TextOverflow.visible, softWrap: false, style: context.text.tileLabel),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.items, required this.onSeeAll});
  final String title;
  final List<Place> items;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(title: title, onSeeAll: onSeeAll),
          SizedBox(
            height: FeaturedPlaceCard.height + 32,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              padding: const EdgeInsets.fromLTRB(AppSpacing.page, 16, AppSpacing.page, 16),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.cardGap),
              itemBuilder: (_, i) => FeaturedPlaceCard(place: items[i]),
            ),
          ),
        ],
      ),
    );
  }
}
