import 'models.dart';

/// Filters on the Landmarks / Hotels / Events lists. All set filters apply
/// together (city AND category AND minimum rating).
class PlaceFilter {
  const PlaceFilter({this.cityId, this.category, this.minRating = 0});

  final String? cityId;

  /// Arabic category label (the key the lists group by).
  final String? category;

  /// 0 = no rating filter. Above 0, places without a rating ("New") are hidden.
  final double minRating;

  static const none = PlaceFilter();

  bool get isActive => cityId != null || category != null || minRating > 0;

  PlaceFilter copyWith({String? Function()? cityId, String? Function()? category, double? minRating}) => PlaceFilter(
        cityId: cityId == null ? this.cityId : cityId(),
        category: category == null ? this.category : category(),
        minRating: minRating ?? this.minRating,
      );

  bool matches(Place p) =>
      (cityId == null || p.cityId == cityId) &&
      (category == null || p.category.ar == category) &&
      (minRating <= 0 || (p.rating != null && p.rating! >= minRating));

  List<Place> apply(Iterable<Place> places) => places.where(matches).toList();
}
