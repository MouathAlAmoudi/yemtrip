import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/l10n/app_strings.dart';
import 'agent_models.dart';
import 'backend.dart';
import 'catalog.dart';
import 'models.dart';

/// App state: content from Supabase, the signed-in user, favorites, saved
/// trip plans (from the YEMAI agents), settings.
class AppState extends ChangeNotifier {
  AppState({SharedPreferences? prefs, Backend? backend, Catalog? catalog})
      : _prefs = prefs,
        _backend = backend {
    _themeMode = _decodeTheme(prefs?.getString(_themeKey));
    _guest = prefs?.getBool(_guestKey) ?? false;
    if (catalog != null) _setCatalog(catalog);
    _authSub = backend?.userChanges.listen(_onUser);
    _onUser(backend?.currentUser);
  }

  final Backend? _backend;
  StreamSubscription<AppUser?>? _authSub;

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  // ---- Content (cities, landmarks, hotels, events) ----
  Catalog _catalog = Catalog.empty;
  bool _loadingContent = false;
  bool _contentFailed = false;
  bool get hasContent => !_catalog.isEmpty;
  bool get loadingContent => _loadingContent;
  bool get contentFailed => _contentFailed;
  List<City> get cities => _catalog.cities;
  List<Place> get places => _catalog.places;
  Place? placeById(String id) => _catalog.placeOrNull(id);
  List<Place> placesOf(PlaceType type, {String? cityId}) => _catalog.placesOf(type, cityId: cityId);

  /// Never fails: unknown ids fall back to the first city (or a blank one while loading).
  City cityById(String id) =>
      _catalog.cityOrNull(id) ??
      (cities.isNotEmpty ? cities.first : const City(id: '', name: LText('', ''), image: Img.cityAll, lat: 15.5, lng: 47.5));

  Future<void> loadContent() async {
    final backend = _backend;
    if (backend == null || _loadingContent) return;
    _loadingContent = true;
    _contentFailed = false;
    notifyListeners();
    try {
      _setCatalog(await backend.fetchCatalog());
    } catch (e) {
      debugPrint('loadContent failed: $e');
      _contentFailed = true;
    }
    _loadingContent = false;
    notifyListeners();
  }

  void _setCatalog(Catalog c) {
    _catalog = c;
    if (_catalog.cityOrNull(_cityId) == null && cities.isNotEmpty) _cityId = cities.first.id;
  }

  // ---- Auth (Supabase email + password) ----
  AppUser? _user;
  Profile? _profile;
  AppUser? get user => _user;
  bool get isSignedIn => _user != null;
  String? get _profileName => _profile?.name;
  String get displayName => (_profileName?.trim().isNotEmpty ?? false) ? _profileName! : (_user?.displayName ?? '');
  String? get avatarUrl => _profile?.avatarUrl;
  String? get bannerUrl => _profile?.bannerUrl;

  void _onUser(AppUser? u) {
    final changed = u?.id != _user?.id;
    _user = u;
    if (u != null && _guest) _setGuest(false);
    if (u != null) pendingActivationEmail = null;
    if (!changed) return;
    _favorites.clear();
    _profile = null;
    _trips.clear();
    _tripsLoaded = false;
    _tripsFailed = false;
    notifyListeners();
    if (u != null) _loadUserData();
  }

  Future<void> _loadUserData() async {
    final backend = _backend;
    if (backend == null) return;
    // Favorites, profile and trips load in parallel (one round trip instead of three).
    final user = _user?.id;
    Future<void> favorites() async {
      try {
        final favs = await backend.fetchFavorites();
        if (_user?.id != user) return;
        _favorites
          ..clear()
          ..addAll(favs);
      } catch (e) {
        debugPrint('loadFavorites failed: $e');
      }
    }

    Future<void> profile() async {
      try {
        final p = await backend.fetchProfile();
        if (_user?.id == user) _profile = p;
      } catch (e) {
        debugPrint('loadProfile failed: $e');
      }
    }

    await Future.wait([
      Future.wait([favorites(), profile()]).then((_) => notifyListeners()),
      loadTrips(),
    ]);
  }

  Future<AuthResult> signIn(String email, String password) async {
    final backend = _backend;
    if (backend == null) return const AuthResult(errorKey: 'err_generic');
    final r = await backend.signIn(email: email.trim(), password: password);
    if (r.ok) _onUser(backend.currentUser);
    return r;
  }

  Future<AuthResult> signUp(String name, String email, String password) async {
    final backend = _backend;
    if (backend == null) return const AuthResult(errorKey: 'err_generic');
    final r = await backend.signUp(name: name.trim(), email: email.trim(), password: password);
    if (r.ok && !r.needsEmailConfirmation) _onUser(backend.currentUser);
    if (r.ok && r.needsEmailConfirmation) {
      // An activation email was just sent: show the notice on login and wait
      // before allowing a resend.
      pendingActivationEmail = email.trim();
      _lastResend = clock();
    }
    return r;
  }

  // ---- Activation email (resend with a cooldown) ----
  /// Email that still has to be activated (kept in memory only, never in the URL).
  String? pendingActivationEmail;
  static const resendCooldown = Duration(seconds: 60);

  /// Replaceable clock for tests.
  DateTime Function() clock = DateTime.now;
  DateTime? _lastResend;

  /// Seconds until the activation email may be sent again (0 = now).
  int get resendSecondsLeft {
    final last = _lastResend;
    if (last == null) return 0;
    final left = resendCooldown - clock().difference(last);
    return left.isNegative ? 0 : (left.inMilliseconds / 1000).ceil();
  }

  /// Sends the activation email again. Returns an app_strings error key or
  /// null. Refused locally during the cooldown; the server rate-limits too.
  Future<String?> resendActivation(String email) async {
    final backend = _backend;
    final clean = email.trim();
    if (backend == null) return 'err_generic';
    if (clean.isEmpty) return 'err_fill_fields';
    if (resendSecondsLeft > 0) return 'resend_wait';
    _lastResend = clock();
    final r = await backend.resendConfirmation(clean);
    if (r.ok) pendingActivationEmail = clean;
    notifyListeners();
    return r.errorKey;
  }

  Future<void> signOut() async {
    try {
      await _backend?.signOut();
    } catch (e) {
      debugPrint('signOut failed: $e');
    }
    _onUser(null);
  }

  // ---- Guest mode (browse without an account; saved on this device) ----
  static const _guestKey = 'guest_mode';
  bool _guest = false;

  /// Browsing without an account. Only changes what the app shows: the
  /// server still refuses agents, favorites, trips and reviews without a user.
  bool get isGuest => _guest && !isSignedIn;

  void enterGuestMode() => _setGuest(true);

  void _setGuest(bool v) {
    if (_guest == v) return;
    _guest = v;
    _prefs?.setBool(_guestKey, v);
    notifyListeners();
  }

  // ---- Profile: name, picture, banner ----
  /// Saves the display name. Returns false on failure (nothing changes).
  Future<bool> updateName(String name) async {
    final backend = _backend;
    final clean = name.trim();
    if (backend == null || !isSignedIn || clean.isEmpty || clean.length > maxNameLength) return false;
    try {
      await backend.updateProfileName(clean);
      _profile = (_profile ?? Profile(id: _user!.id)).copyWith(name: clean);
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('updateName failed: $e');
      return false;
    }
  }

  static const maxNameLength = 60;

  /// Uploads a prepared JPEG as the picture or banner. Returns false on failure.
  Future<bool> setProfileImage(ProfileImageKind kind, Uint8List jpeg) async {
    final backend = _backend;
    if (backend == null || !isSignedIn) return false;
    try {
      final url = await backend.uploadProfileImage(kind, jpeg);
      _setImageUrl(kind, url);
      return true;
    } catch (e) {
      debugPrint('setProfileImage failed: $e');
      return false;
    }
  }

  Future<bool> removeProfileImage(ProfileImageKind kind) async {
    final backend = _backend;
    if (backend == null || !isSignedIn) return false;
    try {
      await backend.removeProfileImage(kind);
      _setImageUrl(kind, null);
      return true;
    } catch (e) {
      debugPrint('removeProfileImage failed: $e');
      return false;
    }
  }

  void _setImageUrl(ProfileImageKind kind, String? url) {
    final p = _profile ?? Profile(id: _user!.id);
    _profile = kind == ProfileImageKind.avatar ? p.copyWith(avatarUrl: () => url) : p.copyWith(bannerUrl: () => url);
    notifyListeners();
  }

  // ---- Theme (Light / Dark / System), saved across restarts ----
  static const _themeKey = 'theme_mode';
  final SharedPreferences? _prefs;
  ThemeMode _themeMode = ThemeMode.system;
  ThemeMode get themeMode => _themeMode;

  void setThemeMode(ThemeMode mode) {
    if (mode == _themeMode) return;
    _themeMode = mode;
    _prefs?.setString(_themeKey, mode.name);
    notifyListeners();
  }

  static ThemeMode _decodeTheme(String? v) =>
      ThemeMode.values.firstWhere((m) => m.name == v, orElse: () => ThemeMode.system);

  // ---- Language ----
  Locale _locale = const Locale('ar');
  Locale get locale => _locale;
  bool get isArabic => _locale.languageCode == 'ar';
  void toggleLanguage() {
    _locale = isArabic ? const Locale('en') : const Locale('ar');
    notifyListeners();
  }

  // ---- Current city ----
  String _cityId = 'mukalla';
  String get cityId => _cityId;
  City get city => cityById(_cityId);
  void setCity(String id) {
    _cityId = id;
    notifyListeners();
  }

  // ---- Reviews ----
  /// Goes up after every add/edit/delete, so lists can reload.
  int _reviewsVersion = 0;
  int get reviewsVersion => _reviewsVersion;

  Future<List<Review>> reviewsFor(Place place) async {
    final backend = _backend;
    if (backend == null) return const [];
    return backend.fetchReviews(place.type, place.id);
  }

  /// Reviews by [userId] (default: me), only for places that still exist.
  Future<List<Review>> reviewsBy(String? userId) async {
    final backend = _backend;
    final id = userId ?? _user?.id;
    if (backend == null || id == null) return const [];
    final all = await backend.fetchUserReviews(id);
    return [for (final r in all) if (placeById(r.placeId) != null) r];
  }

  Future<Profile?> publicProfile(String userId) async => _backend?.fetchPublicProfile(userId);

  /// Adds or edits the signed-in user's review. Returns an app_strings error
  /// key, or null on success. The server checks the owner (RLS) and limits.
  Future<String?> saveReview(Place place, int rating, String? comment, {Review? existing}) async {
    final backend = _backend;
    if (backend == null || !isSignedIn) return 'review_need_account';
    if (rating < 1 || rating > 5) return 'review_pick_stars';
    if ((comment ?? '').trim().length > Review.maxComment) return 'review_too_long';
    try {
      await backend.saveReview(
          type: place.type, id: place.id, rating: rating, comment: comment, existingId: existing?.id);
    } catch (e) {
      debugPrint('saveReview failed: $e');
      return '$e'.contains('23505') ? 'review_exists' : 'review_save_failed';
    }
    await _refreshRating(place);
    return null;
  }

  Future<bool> deleteReview(Place place, Review review) async {
    final backend = _backend;
    if (backend == null || !isSignedIn) return false;
    try {
      await backend.deleteReview(review.id);
    } catch (e) {
      debugPrint('deleteReview failed: $e');
      return false;
    }
    await _refreshRating(place);
    return true;
  }

  /// Reloads one place's average + count and tells the lists to reload.
  Future<void> _refreshRating(Place place) async {
    _reviewsVersion++;
    try {
      final (avg, count) = await _backend!.fetchPlaceRating(place.type, place.id);
      final current = placeById(place.id);
      if (current != null) {
        _catalog = Catalog(
          cities: _catalog.cities,
          places: [for (final p in _catalog.places) p.id == place.id ? current.withRating(avg, count) : p],
        );
      }
    } catch (e) {
      debugPrint('refreshRating failed: $e');
    }
    notifyListeners();
  }

  // ---- Favorites (saved in Supabase per user) ----
  final Set<String> _favorites = {};
  Set<String> get favorites => Set.unmodifiable(_favorites);
  bool isFavorite(String id) => _favorites.contains(id);

  /// Saves or removes a favorite. Updates the UI at once and rolls back if the
  /// server call fails. Returns false on failure.
  Future<bool> toggleFavorite(String id) async {
    final place = placeById(id);
    final backend = _backend;
    if (place == null || backend == null || !isSignedIn) return false;
    final adding = !_favorites.contains(id);
    adding ? _favorites.add(id) : _favorites.remove(id);
    notifyListeners();
    try {
      adding ? await backend.addFavorite(place.type, id) : await backend.removeFavorite(place.type, id);
      return true;
    } catch (e) {
      debugPrint('toggleFavorite failed: $e');
      adding ? _favorites.remove(id) : _favorites.add(id);
      notifyListeners();
      return false;
    }
  }

  // ---- Trip plans (saved by the agents in `trips`) ----
  final List<SavedTrip> _trips = [];
  bool _loadingTrips = false;
  bool _tripsFailed = false;
  bool _tripsLoaded = false;
  List<SavedTrip> get trips => List.unmodifiable(_trips);
  SavedTrip? get latestTrip => _trips.isEmpty ? null : _trips.first;
  bool get loadingTrips => _loadingTrips;
  bool get tripsFailed => _tripsFailed;
  bool get tripsLoaded => _tripsLoaded;

  SavedTrip? tripById(String id) {
    for (final t in _trips) {
      if (t.id == id) return t;
    }
    return null;
  }

  Future<void> loadTrips() async {
    final backend = _backend;
    if (backend == null || !isSignedIn || _loadingTrips) return;
    _loadingTrips = true;
    _tripsFailed = false;
    notifyListeners();
    try {
      final fromDb = await backend.fetchTrips();
      // Keep plans that only exist in memory (their save failed).
      final local = _trips.where((t) => t.isLocal).toList();
      _trips
        ..clear()
        ..addAll([...local, ...fromDb]);
      _tripsLoaded = true;
    } catch (e) {
      debugPrint('loadTrips failed: $e');
      _tripsFailed = true;
    }
    _loadingTrips = false;
    notifyListeners();
  }

  final Set<String> _traceLoading = {};
  final Set<String> _traceFailed = {};
  bool traceLoading(String tripId) => _traceLoading.contains(tripId);
  bool traceFailed(String tripId) => _traceFailed.contains(tripId);

  /// Loads the agent trace of a saved plan (the My Trips list leaves it out).
  Future<void> loadTripTrace(String id) async {
    final backend = _backend;
    final trip = tripById(id);
    if (backend == null || trip == null || trip.traceLoaded || trip.isLocal || _traceLoading.contains(id)) return;
    _traceLoading.add(id);
    _traceFailed.remove(id);
    notifyListeners();
    try {
      final steps = await backend.fetchTripTrace(id);
      final i = _trips.indexWhere((t) => t.id == id);
      if (i >= 0) _trips[i] = _trips[i].withTrace(steps);
    } catch (e) {
      debugPrint('loadTripTrace failed: $e');
      _traceFailed.add(id);
    }
    _traceLoading.remove(id);
    notifyListeners();
  }

  /// Adds a finished plan (already saved on the server by the agents function)
  /// to the top of My Trips. Returns the trip (local id when it was not saved).
  SavedTrip addTripFromResult(AgentResult r, {String message = '', String? cityId, List<String>? interests}) {
    final id = r.savedTripId ?? 'local-${DateTime.now().microsecondsSinceEpoch}';
    final existing = tripById(id);
    if (existing != null) return existing;
    final trip = SavedTrip.fromResult(r, id: id, message: message, cityId: cityId, interests: interests);
    _trips.insert(0, trip);
    notifyListeners();
    return trip;
  }

  /// Deletes a plan (optimistic; puts it back on failure). Returns false on failure.
  Future<bool> deleteTrip(String id) async {
    final i = _trips.indexWhere((t) => t.id == id);
    if (i < 0) return true;
    final trip = _trips.removeAt(i);
    notifyListeners();
    if (trip.isLocal) return true;
    try {
      await _backend?.deleteTrip(id);
      return true;
    } catch (e) {
      debugPrint('deleteTrip failed: $e');
      _trips.insert(i, trip);
      notifyListeners();
      return false;
    }
  }

  // ---- YEMAI chat + agents ----
  /// Calls the agents function. Throws [AgentException].
  Future<AgentResult> askAgents(Map<String, dynamic> body) {
    final backend = _backend;
    if (backend == null) return Future.error(const AgentException(AgentErrorKind.server, 'no backend'));
    return backend.askAgents(body);
  }

  String get _chatClearedKey => 'chat_cleared_${_user?.id ?? ''}';

  /// "New chat" hides older messages (they stay saved in chat_messages).
  DateTime? get chatClearedAt => DateTime.tryParse(_prefs?.getString(_chatClearedKey) ?? '');
  void clearChat() => _prefs?.setString(_chatClearedKey, DateTime.now().toUtc().toIso8601String());

  Future<List<ChatEntry>> loadChatHistory() async {
    final backend = _backend;
    if (backend == null || !isSignedIn) return const [];
    return backend.fetchChat(since: chatClearedAt);
  }

  /// Catalog places whose name (ar or en) appears in [text], longest names first
  /// so "قصر سيئون" wins over "سيئون". Used to make names in replies tappable.
  List<Place> placesNamedIn(String text) {
    final found = <Place>[];
    final sorted = [...places]..sort((a, b) => b.name.ar.length.compareTo(a.name.ar.length));
    for (final p in sorted) {
      if ((p.name.ar.length > 2 && text.contains(p.name.ar)) || (p.name.en.length > 2 && text.contains(p.name.en))) {
        found.add(p);
      }
    }
    return found;
  }
}

/// Provides [AppState] to the widget tree and rebuilds dependents on change.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Read without subscribing (for callbacks).
  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;

  static AppState? maybeRead(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()?.notifier;
}
