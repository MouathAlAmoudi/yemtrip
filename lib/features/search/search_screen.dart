import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../data/app_state.dart';
import '../../widgets/app_top_bar.dart';
import '../../widgets/common.dart';
import '../../widgets/place_cards.dart';

/// Search across landmarks, hotels and events (top-bar search icon).
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final places = state.places;
    final q = _q.trim().toLowerCase();
    final results = q.isEmpty
        ? places
        : places
            .where((p) =>
                p.name.ar.contains(q) ||
                p.name.en.toLowerCase().contains(q) ||
                p.area.ar.contains(q) ||
                p.area.en.toLowerCase().contains(q) ||
                state.cityById(p.cityId).name.ar.contains(q) ||
                state.cityById(p.cityId).name.en.toLowerCase().contains(q))
            .toList();

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 76,
        titleSpacing: 0,
        leading: const Center(child: BackArrowButton()),
        title: Padding(
          padding: const EdgeInsetsDirectional.only(end: 16),
          child: TextField(
            autofocus: true,
            onChanged: (v) => setState(() => _q = v),
            decoration: InputDecoration(
              hintText: context.tr('search_hint'),
              prefixIcon: const Icon(Icons.search_rounded),
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              filled: true,
              fillColor: context.palette.background,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: BorderSide(color: context.palette.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: BorderSide(color: context.palette.primary),
              ),
            ),
          ),
        ),
      ),
      body: results.isEmpty
          ? EmptyState(icon: Icons.search_off_rounded, title: context.tr('no_results'))
          : ListView.separated(
              padding: const EdgeInsets.all(24),
              itemCount: results.length,
              separatorBuilder: (_, _) => const SizedBox(height: 14),
              itemBuilder: (_, i) => PlaceListCard(place: results[i]),
            ),
    );
  }
}

