import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../data/models.dart';
import '../../data/app_state.dart';
import '../../widgets/app_top_bar.dart';
import '../../widgets/common.dart';
import '../../widgets/filter_chip_button.dart';
import '../../widgets/place_cards.dart';

enum _PriceRange { low, mid, high }

/// Shared list layout for landmarks.png, hotels.png and events.png.
/// Filters: City + (Category | Price) + (Rating | Type), matching each design.
class PlaceListScreen extends StatefulWidget {
  const PlaceListScreen({super.key, required this.type});
  final PlaceType type;

  @override
  State<PlaceListScreen> createState() => _PlaceListScreenState();
}

class _PlaceListScreenState extends State<PlaceListScreen> {
  String? _city;
  String? _category; // category Arabic label used as key
  double? _minRating;
  _PriceRange? _price;

  String get _titleKey => switch (widget.type) {
        PlaceType.landmark => 'landmarks_title',
        PlaceType.hotel => 'hotels_title',
        PlaceType.event => 'events_title',
      };

  bool _priceMatches(int? p) => switch (_price) {
        null => true,
        _PriceRange.low => (p ?? 0) < 10000,
        _PriceRange.mid => (p ?? 0) >= 10000 && (p ?? 0) <= 50000,
        _PriceRange.high => (p ?? 0) > 50000,
      };

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final all = state.placesOf(widget.type);
    final items = all
        .where((p) =>
            (_city == null || p.cityId == _city) &&
            (_category == null || p.category.ar == _category) &&
            (_minRating == null || (p.rating ?? 0) >= _minRating!) &&
            _priceMatches(p.price))
        .toList();

    final categories = <String, LText>{for (final p in all) p.category.ar: p.category};

    final cityFilter = FilterChipButton<String>(
      label: context.tr('f_city'),
      primary: true,
      value: _city,
      options: [for (final c in state.cities) FilterOption(c.id, c.name.of(context))],
      onChanged: (v) => setState(() => _city = v),
    );
    final categoryFilter = FilterChipButton<String>(
      label: context.tr(widget.type == PlaceType.event ? 'f_type' : 'f_category'),
      value: _category,
      options: [for (final e in categories.entries) FilterOption(e.key, e.value.of(context))],
      onChanged: (v) => setState(() => _category = v),
    );
    final ratingFilter = FilterChipButton<double>(
      label: context.tr('f_rating'),
      value: _minRating,
      options: [FilterOption(4.0, context.tr('rating_4')), FilterOption(4.5, context.tr('rating_45'))],
      onChanged: (v) => setState(() => _minRating = v),
    );
    final priceFilter = FilterChipButton<_PriceRange>(
      label: context.tr('f_price'),
      value: _price,
      options: [
        FilterOption(_PriceRange.low, context.tr('price_low')),
        FilterOption(_PriceRange.mid, context.tr('price_mid')),
        FilterOption(_PriceRange.high, context.tr('price_high')),
      ],
      onChanged: (v) => setState(() => _price = v),
    );

    final filters = switch (widget.type) {
      PlaceType.landmark => [cityFilter, categoryFilter, ratingFilter],
      PlaceType.hotel => [cityFilter, priceFilter, ratingFilter],
      PlaceType.event => [cityFilter, priceFilter, categoryFilter],
    };

    return Scaffold(
      appBar: AppTopBar(title: context.tr(_titleKey)),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
              child: Wrap(spacing: 8, runSpacing: 8, children: filters),
            ),
          ),
          if (items.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(icon: Icons.search_off_rounded, title: context.tr('no_results')),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 110),
              sliver: SliverList.separated(
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 16),
                itemBuilder: (_, i) => PlaceListCard(place: items[i]),
              ),
            ),
        ],
      ),
    );
  }
}
