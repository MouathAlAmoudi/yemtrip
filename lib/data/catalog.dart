import 'models.dart';

/// Bundled UI images that are not part of the database content.
abstract final class Img {
  static const _p = 'assets/images';
  static const onboarding1 = '$_p/onboarding1.jpg';
  static const onboarding2 = '$_p/onboarding2.jpg';
  static const onboarding3 = '$_p/onboarding3.jpg';
  static const robot = '$_p/robot.png';
  static const avatar = '$_p/avatar.jpg';
  static const cityAll = '$_p/city_all.jpg';
}

/// All content loaded from Supabase: cities + landmarks, hotels and events.
class Catalog {
  Catalog({required this.cities, required this.places})
      : _cityIndex = {for (final c in cities) c.id: c},
        _placeIndex = {for (final p in places) p.id: p};

  static final empty = Catalog(cities: const [], places: const []);

  final List<City> cities;
  final List<Place> places;
  final Map<String, City> _cityIndex;
  final Map<String, Place> _placeIndex;

  bool get isEmpty => cities.isEmpty && places.isEmpty;

  City? cityOrNull(String id) => _cityIndex[id];
  Place? placeOrNull(String id) => _placeIndex[id];

  List<Place> placesOf(PlaceType type, {String? cityId}) =>
      places.where((p) => p.type == type && (cityId == null || p.cityId == cityId)).toList();
}
