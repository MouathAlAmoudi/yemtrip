import 'dart:typed_data';

import 'agent_models.dart';
import 'catalog.dart';
import 'models.dart';

/// Result of an auth call. [errorKey] is an app_strings key (null = success).
class AuthResult {
  const AuthResult({this.errorKey, this.needsEmailConfirmation = false});
  final String? errorKey;

  /// Sign-up worked but Supabase waits for the user to confirm the email.
  final bool needsEmailConfirmation;
  bool get ok => errorKey == null;
}

/// Everything the app needs from the server. [SupabaseBackend] is the real
/// one; tests use an in-memory fake.
abstract class Backend {
  Future<Catalog> fetchCatalog();

  AppUser? get currentUser;

  /// Emits whenever the user signs in, signs out or the session is restored.
  Stream<AppUser?> get userChanges;

  Future<AuthResult> signIn({required String email, required String password});
  Future<AuthResult> signUp({required String name, required String email, required String password});
  Future<void> signOut();

  /// Sends the activation email again (Supabase also rate-limits this).
  Future<AuthResult> resendConfirmation(String email);

  /// The signed-in user's profile (name, picture, banner). Null when signed out.
  Future<Profile?> fetchProfile();

  /// Saves a new display name (max 60 characters).
  Future<void> updateProfileName(String name);

  /// Uploads an already prepared JPEG as the user's picture or banner, points
  /// the profile at it, removes the old file and returns the new public URL.
  Future<String> uploadProfileImage(ProfileImageKind kind, Uint8List jpeg);

  /// Clears the picture or banner (back to the empty state).
  Future<void> removeProfileImage(ProfileImageKind kind);

  // ---- Reviews (RLS: everyone reads, owners write) ----

  /// Reviews of one place, newest first (at most [limit]).
  Future<List<Review>> fetchReviews(PlaceType type, String id, {int limit = 100});

  /// Reviews written by one user, newest first.
  Future<List<Review>> fetchUserReviews(String userId, {int limit = 100});

  /// Adds the signed-in user's review of a place, or updates it when
  /// [existingId] is given. [comment] null/blank = stars only.
  Future<void> saveReview({required PlaceType type, required String id, required int rating, String? comment, int? existingId});

  Future<void> deleteReview(int id);

  /// Average and count of one place's reviews (count 0 → rating null).
  Future<(double?, int)> fetchPlaceRating(PlaceType type, String id);

  /// Public profile (name, picture, banner — no email) of a user who wrote a
  /// review. Null when there is none.
  Future<Profile?> fetchPublicProfile(String userId);

  /// Ids of the user's favorite places.
  Future<Set<String>> fetchFavorites();
  Future<void> addFavorite(PlaceType type, String id);
  Future<void> removeFavorite(PlaceType type, String id);

  // ---- YEMAI agents (Edge Function `agents`) ----

  /// Sends [body] to the agents with the signed-in user's token and returns the
  /// parsed reply. Throws [AgentException] with a friendly error kind.
  Future<AgentResult> askAgents(Map<String, dynamic> body);

  /// The user's saved plans (`trips`), newest first, without the agent trace
  /// (it is the biggest column and only the trip details need it).
  Future<List<SavedTrip>> fetchTrips();

  /// The agent trace of one saved plan (shown in the trip details).
  Future<List<TraceStep>> fetchTripTrace(String id);
  Future<void> deleteTrip(String id);

  /// Chat history (`chat_messages`), oldest first, only after [since] when given.
  Future<List<ChatEntry>> fetchChat({DateTime? since, int limit = 60});
}
