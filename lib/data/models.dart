import '../core/l10n/app_strings.dart';

enum PlaceType { landmark, hotel, event }

/// Interest keys used by the trip planner (labels live in app_strings as `i_key`).
const interestKeys = ['history', 'nature', 'beach', 'culture', 'food', 'shopping'];

class City {
  const City({required this.id, required this.name, required this.image, required this.lat, required this.lng});
  final String id;
  final LText name;
  final String image;
  final double lat;
  final double lng;
}

class Review {
  const Review({required this.name, required this.avatar, required this.text, this.stars = 5});
  final LText name;
  final String avatar;
  final LText text;
  final int stars;
}

class Place {
  const Place({
    required this.id,
    required this.type,
    required this.name,
    required this.cityId,
    required this.area,
    required this.category,
    required this.lat,
    required this.lng,
    this.approxLocation = false,
    required this.image,
    this.largeImage,
    this.gallery = const [],
    this.rating,
    this.reviewsCount = 0,
    this.featured = false,
    required this.description,
    this.date,
    this.interests = const [],
  });

  final String id;
  final PlaceType type;

  /// Real WGS84 coordinates (sources in CREDITS.md).
  final double lat;
  final double lng;

  /// True when the exact spot could not be verified (pinned to its neighborhood).
  final bool approxLocation;
  final LText name;
  final String cityId;
  final LText area;
  final LText category;
  final String image;
  final String? largeImage;
  final List<String> gallery;
  /// Null for new places that have no ratings yet.
  final double? rating;
  final int reviewsCount;
  final bool featured;

  final LText description;
  final LText? date;
  final List<String> interests;

  String get heroImage => largeImage ?? image;
}

/// The signed-in user (Supabase Auth).
class AppUser {
  const AppUser({required this.id, required this.email, this.name});
  final String id;
  final String email;
  final String? name;

  String get displayName => (name != null && name!.trim().isNotEmpty) ? name! : email.split('@').first;
}

/// Which profile image: the round picture or the wide banner.
enum ProfileImageKind { avatar, banner }

/// Public part of a profile (never the email).
class Profile {
  const Profile({required this.id, this.name, this.avatarUrl, this.bannerUrl});
  final String id;
  final String? name;
  final String? avatarUrl;
  final String? bannerUrl;

  Profile copyWith({String? name, String? Function()? avatarUrl, String? Function()? bannerUrl}) => Profile(
        id: id,
        name: name ?? this.name,
        avatarUrl: avatarUrl == null ? this.avatarUrl : avatarUrl(),
        bannerUrl: bannerUrl == null ? this.bannerUrl : bannerUrl(),
      );
}
