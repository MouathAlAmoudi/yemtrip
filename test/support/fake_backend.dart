import 'dart:async';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:yemtrip/data/agent_models.dart';
import 'package:yemtrip/data/app_state.dart';
import 'package:yemtrip/data/backend.dart';
import 'package:yemtrip/data/catalog.dart';
import 'package:yemtrip/data/models.dart';

import 'agent_fixtures.dart';
import 'fixtures.dart';

/// In-memory [Backend] so tests never touch the network.
class FakeBackend implements Backend {
  FakeBackend({
    this.signedIn = true,
    Set<String>? favorites,
    this.failFavorites = false,
    this.agentError,
    this.agentDelay = Duration.zero,
    List<Map<String, dynamic>>? trips,
  })  : favoritesDb = favorites ?? {},
        tripsDb = trips ?? [fixtureTripRow('t1')];

  bool signedIn;
  bool failFavorites;
  final Set<String> favoritesDb;
  final List<Map<String, dynamic>> tripsDb;

  /// When set, every agents call fails with it.
  AgentException? agentError;

  /// How long a fake agents call takes (to see the progress view in tests).
  Duration agentDelay;
  final List<Map<String, dynamic>> agentCalls = [];
  final List<ChatEntry> chatDb = [];

  /// When set, fetchFavorites waits for it (to check that user data loads in parallel).
  Completer<void>? holdFavorites;
  int profileCalls = 0;
  int tripsCalls = 0;
  int traceCalls = 0;

  /// When true, loading a trip's trace fails.
  bool failTrace = false;
  final _users = StreamController<AppUser?>.broadcast();

  /// Signs in like a user who has not opened the activation email yet.
  static const unconfirmedEmail = 'new@yemtrip.app';

  static const demo = AppUser(id: 'u1', email: 'demo@yemtrip.app', name: 'Demo');

  @override
  Future<Catalog> fetchCatalog() async => fixtureCatalog();

  @override
  AppUser? get currentUser => signedIn ? demo : null;

  @override
  Stream<AppUser?> get userChanges => _users.stream;

  @override
  Future<AuthResult> signIn({required String email, required String password}) async {
    if (email == unconfirmedEmail) return const AuthResult(errorKey: 'err_email_not_confirmed');
    if (password != 'secret123') return const AuthResult(errorKey: 'err_invalid_login');
    signedIn = true;
    return const AuthResult();
  }

  @override
  Future<AuthResult> signUp({required String name, required String email, required String password}) async =>
      const AuthResult(needsEmailConfirmation: true);

  @override
  Future<void> signOut() async => signedIn = false;

  final List<String> resent = [];
  AuthResult resendResult = const AuthResult();

  @override
  Future<AuthResult> resendConfirmation(String email) async {
    resent.add(email);
    return resendResult;
  }

  String? profileName = 'منار';
  String? avatarUrl;
  String? bannerUrl;
  bool failProfile = false;
  final List<(ProfileImageKind, int)> uploads = [];

  @override
  Future<Profile?> fetchProfile() async {
    profileCalls++;
    return signedIn ? Profile(id: demo.id, name: profileName, avatarUrl: avatarUrl, bannerUrl: bannerUrl) : null;
  }

  @override
  Future<void> updateProfileName(String name) async {
    if (failProfile) throw Exception('offline');
    profileName = name;
  }

  @override
  Future<String> uploadProfileImage(ProfileImageKind kind, Uint8List jpeg) async {
    if (failProfile) throw Exception('offline');
    uploads.add((kind, jpeg.length));
    final url = 'https://example.test/${demo.id}/${kind.name}-${uploads.length}.jpg';
    kind == ProfileImageKind.avatar ? avatarUrl = url : bannerUrl = url;
    return url;
  }

  @override
  Future<void> removeProfileImage(ProfileImageKind kind) async {
    if (failProfile) throw Exception('offline');
    kind == ProfileImageKind.avatar ? avatarUrl = null : bannerUrl = null;
  }

  // ---- Reviews: same owner rule as the RLS policies ----
  final List<Review> reviewsDb = [];
  bool failReviews = false;
  int _nextReviewId = 1;

  /// Adds a review by someone else (for tests).
  Review addOtherReview(String placeId, {String userId = 'u2', String name = 'سالم', int rating = 4, String? comment}) {
    final now = DateTime.now();
    final r = Review(
      id: _nextReviewId++,
      userId: userId,
      placeType: fixtureCatalog().placeOrNull(placeId)!.type,
      placeId: placeId,
      rating: rating,
      comment: comment,
      createdAt: now,
      updatedAt: now,
      authorName: name,
    );
    reviewsDb.insert(0, r);
    return r;
  }

  @override
  Future<List<Review>> fetchReviews(PlaceType type, String id, {int limit = 100}) async {
    if (failReviews) throw Exception('offline');
    return reviewsDb.where((r) => r.placeType == type && r.placeId == id).take(limit).toList();
  }

  @override
  Future<List<Review>> fetchUserReviews(String userId, {int limit = 100}) async {
    if (failReviews) throw Exception('offline');
    return reviewsDb.where((r) => r.userId == userId).take(limit).toList();
  }

  @override
  Future<void> saveReview({
    required PlaceType type,
    required String id,
    required int rating,
    String? comment,
    int? existingId,
  }) async {
    if (failReviews) throw Exception('offline');
    if (!signedIn) throw Exception('401');
    final text = (comment ?? '').trim();
    final now = DateTime.now();
    if (existingId != null) {
      final i = reviewsDb.indexWhere((r) => r.id == existingId && r.userId == demo.id); // RLS: own rows only
      if (i < 0) return; // like PostgREST: 0 rows updated
      final old = reviewsDb[i];
      reviewsDb[i] = Review(
        id: old.id,
        userId: old.userId,
        placeType: old.placeType,
        placeId: old.placeId,
        rating: rating,
        comment: text.isEmpty ? null : text,
        createdAt: old.createdAt,
        updatedAt: now.add(const Duration(minutes: 1)),
        authorName: old.authorName,
        authorAvatarUrl: old.authorAvatarUrl,
      );
      return;
    }
    if (reviewsDb.any((r) => r.userId == demo.id && r.placeType == type && r.placeId == id)) {
      throw Exception('duplicate key (23505)');
    }
    reviewsDb.insert(
      0,
      Review(
        id: _nextReviewId++,
        userId: demo.id,
        placeType: type,
        placeId: id,
        rating: rating,
        comment: text.isEmpty ? null : text,
        createdAt: now,
        updatedAt: now,
        authorName: profileName,
        authorAvatarUrl: avatarUrl,
      ),
    );
  }

  @override
  Future<void> deleteReview(int id) async {
    if (failReviews) throw Exception('offline');
    reviewsDb.removeWhere((r) => r.id == id && r.userId == demo.id); // RLS: own rows only
  }

  @override
  Future<(double?, int)> fetchPlaceRating(PlaceType type, String id) async {
    final list = reviewsDb.where((r) => r.placeType == type && r.placeId == id).toList();
    if (list.isEmpty) return (null, 0);
    final avg = list.map((r) => r.rating).reduce((a, b) => a + b) / list.length;
    return ((avg * 10).round() / 10, list.length);
  }

  @override
  Future<Profile?> fetchPublicProfile(String userId) async {
    final r = reviewsDb.where((r) => r.userId == userId).firstOrNull;
    return r == null ? null : Profile(id: userId, name: r.authorName, avatarUrl: r.authorAvatarUrl);
  }

  @override
  Future<Set<String>> fetchFavorites() async {
    await holdFavorites?.future;
    return {...favoritesDb};
  }

  @override
  Future<void> addFavorite(PlaceType type, String id) async {
    if (failFavorites) throw Exception('offline');
    favoritesDb.add(id);
  }

  @override
  Future<void> removeFavorite(PlaceType type, String id) async {
    if (failFavorites) throw Exception('offline');
    favoritesDb.remove(id);
  }

  @override
  Future<AgentResult> askAgents(Map<String, dynamic> body) async {
    agentCalls.add(body);
    if (agentDelay > Duration.zero) await Future<void>.delayed(agentDelay);
    if (agentError != null) throw agentError!;
    final id = 'trip-${agentCalls.length}';
    final r = AgentResult.fromJson(fixtureAgentsReply(tripId: id));
    tripsDb.insert(0, fixtureTripRow(id));
    if (body['save_chat'] != false) {
      chatDb.addAll([ChatEntry(fromUser: true, text: '${body['message']}'), ChatEntry(fromUser: false, text: r.answer)]);
    }
    return r;
  }

  @override
  Future<List<SavedTrip>> fetchTrips() async {
    tripsCalls++;
    // Like SupabaseBackend: the list leaves out the trace.
    return [
      for (final r in tripsDb) SavedTrip.fromRow({...r}..remove('agent_trace_json')),
    ];
  }

  @override
  Future<List<TraceStep>> fetchTripTrace(String id) async {
    traceCalls++;
    if (failTrace) throw Exception('offline');
    final row = tripsDb.firstWhere((r) => r['id'] == id, orElse: () => const {});
    return parseTrace(row['agent_trace_json']);
  }

  @override
  Future<void> deleteTrip(String id) async => tripsDb.removeWhere((r) => r['id'] == id);

  @override
  Future<List<ChatEntry>> fetchChat({DateTime? since, int limit = 60}) async => [...chatDb];
}

/// App state with the fixture content and (by default) a signed-in user.
AppState testState({bool signedIn = true, FakeBackend? backend, SharedPreferences? prefs}) =>
    AppState(backend: backend ?? FakeBackend(signedIn: signedIn), catalog: fixtureCatalog(), prefs: prefs);
