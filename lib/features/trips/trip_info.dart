// Small trip helpers shared by Home (latest plan card), My Trips and the trip
// details. Kept apart from trip_result_view.dart so Home does not load the
// agents timeline code (that part of the app is loaded on demand on the web).
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../data/agent_models.dart';
import '../../data/app_state.dart';
import '../../data/catalog.dart';
import '../../data/models.dart';

const interestIcons = <String, IconData>{
  'history': Icons.account_balance_outlined,
  'nature': Icons.landscape_outlined,
  'beach': Icons.beach_access_outlined,
  'culture': Icons.theater_comedy_outlined,
  'food': Icons.restaurant_outlined,
  'shopping': Icons.storefront_outlined,
};

String daysLabel(BuildContext context, int days) => '$days ${context.tr(days == 1 ? 'day' : 'days')}';

String shortDate(String iso) {
  final d = DateTime.tryParse(iso);
  return d == null ? iso : '${d.day}/${d.month}';
}

/// Cities the plan visits, in order (from the catalog places), else the request's.
List<City> tripCities(AppState state, SavedTrip trip) {
  final ids = <String>[];
  for (final id in trip.result.plan?.placeIds ?? const <String>[]) {
    final c = state.placeById(id)?.cityId;
    if (c != null && !ids.contains(c)) ids.add(c);
  }
  if (ids.isEmpty && trip.formCityId != null) ids.add(trip.formCityId!);
  if (ids.isEmpty) ids.addAll(trip.result.cityIds);
  return [for (final id in ids) state.cityById(id)];
}

/// "رحلة إلى سيئون، دوعن +1".
String tripTitle(BuildContext context, SavedTrip trip) {
  final cities = tripCities(AppScope.of(context), trip);
  if (cities.isEmpty) return context.tr('my_trips');
  final names = cities.take(2).map((c) => c.name.of(context)).join('، ');
  final more = cities.length > 2 ? ' +${cities.length - 2}' : '';
  return '${context.tr('trip_to')} $names$more';
}

/// First place photo of the plan, else the city photo.
String tripImage(AppState state, SavedTrip trip) {
  for (final id in trip.result.plan?.placeIds ?? const <String>[]) {
    final p = state.placeById(id);
    if (p != null) return p.image;
  }
  final cities = tripCities(state, trip);
  return cities.isNotEmpty ? cities.first.image : Img.cityAll;
}
