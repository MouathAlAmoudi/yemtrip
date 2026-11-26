import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models.dart';
import '../../data/app_state.dart';
import '../../data/place_filter.dart';
import '../../widgets/app_top_bar.dart';
import '../../widgets/buttons.dart';
import '../../widgets/common.dart';
import '../../widgets/filter_chip_button.dart';
import '../../widgets/place_cards.dart';

/// Shared list layout for landmarks.png, hotels.png and events.png.
/// Filters (all apply together): City (every city in the database) +
/// Category/Type + minimum Rating (slider). Hotels and events also show a
/// Price chip that only says "soon" (the app shows no prices).
class PlaceListScreen extends StatefulWidget {
  const PlaceListScreen({super.key, required this.type});
  final PlaceType type;

  @override
  State<PlaceListScreen> createState() => _PlaceListScreenState();
}

class _PlaceListScreenState extends State<PlaceListScreen> {
  PlaceFilter _filter = PlaceFilter.none;

  String get _titleKey => switch (widget.type) {
        PlaceType.landmark => 'landmarks_title',
        PlaceType.hotel => 'hotels_title',
        PlaceType.event => 'events_title',
      };

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final all = state.placesOf(widget.type);
    final items = _filter.apply(all);

    final categories = <String, LText>{for (final p in all) p.category.ar: p.category};

    final filters = [
      FilterChipButton<String>(
        label: context.tr('f_city'),
        primary: true,
        value: _filter.cityId,
        options: [for (final c in state.cities) FilterOption(c.id, c.name.of(context))],
        onChanged: (v) => setState(() => _filter = _filter.copyWith(cityId: () => v)),
      ),
      FilterChipButton<String>(
        label: context.tr(widget.type == PlaceType.event ? 'f_type' : 'f_category'),
        value: _filter.category,
        options: [for (final e in categories.entries) FilterOption(e.key, e.value.of(context))],
        onChanged: (v) => setState(() => _filter = _filter.copyWith(category: () => v)),
      ),
      RatingFilterChip(
        value: _filter.minRating,
        onChanged: (v) => setState(() => _filter = _filter.copyWith(minRating: v)),
      ),
      if (widget.type != PlaceType.landmark) SoonFilterChip(label: context.tr('f_price')),
    ];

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
              child: EmptyState(
                icon: Icons.filter_alt_off_outlined,
                title: context.tr('no_results'),
                body: context.tr(_filter.isActive ? 'no_results_filters' : 'no_results_none'),
                action: _filter.isActive
                    ? SizedBox(
                        width: 200,
                        child: OutlineAppButton(
                          label: context.tr('f_clear'),
                          icon: Icons.close_rounded,
                          height: 46,
                          color: context.palette.primaryDark,
                          borderColor: context.palette.primary,
                          onPressed: () => setState(() => _filter = PlaceFilter.none),
                        ),
                      )
                    : null,
              ),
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
