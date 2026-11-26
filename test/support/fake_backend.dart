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
  final _users = StreamController<AppUser?>.broadcast();

  static const demo = AppUser(id: 'u1', email: 'demo@yemtrip.app', name: 'Demo');

  @override
  Future<Catalog> fetchCatalog() async => fixtureCatalog();

  @override
  AppUser? get currentUser => signedIn ? demo : null;

  @override
  Stream<AppUser?> get userChanges => _users.stream;

  @override
  Future<AuthResult> signIn({required String email, required String password}) async {
    if (password != 'secret123') return const AuthResult(errorKey: 'err_invalid_login');
    signedIn = true;
    return const AuthResult();
  }

  @override
  Future<AuthResult> signUp({required String name, required String email, required String password}) async =>
      const AuthResult(needsEmailConfirmation: true);

  @override
  Future<void> signOut() async => signedIn = false;

  String? profileName = 'منار';
  String? avatarUrl;
  String? bannerUrl;
  bool failProfile = false;
  final List<(ProfileImageKind, int)> uploads = [];

  @override
  Future<Profile?> fetchProfile() async =>
      signedIn ? Profile(id: demo.id, name: profileName, avatarUrl: avatarUrl, bannerUrl: bannerUrl) : null;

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

  @override
  Future<Set<String>> fetchFavorites() async => {...favoritesDb};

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
  Future<List<SavedTrip>> fetchTrips() async => [for (final r in tripsDb) SavedTrip.fromRow(r)];

  @override
  Future<void> deleteTrip(String id) async => tripsDb.removeWhere((r) => r['id'] == id);

  @override
  Future<List<ChatEntry>> fetchChat({DateTime? since, int limit = 60}) async => [...chatDb];
}

/// App state with the fixture content and (by default) a signed-in user.
AppState testState({bool signedIn = true, FakeBackend? backend, SharedPreferences? prefs}) =>
    AppState(backend: backend ?? FakeBackend(signedIn: signedIn), catalog: fixtureCatalog(), prefs: prefs);
