import 'dart:async';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/l10n/app_strings.dart';
import 'agent_models.dart';
import 'backend.dart';
import 'catalog.dart';
import 'models.dart';

/// The real [Backend]: content, auth, profile + media, reviews, favorites,
/// trips, chat history and the YEMAI agents function, all through Supabase.
class SupabaseBackend implements Backend {
  SupabaseBackend(this._db);
  final SupabaseClient _db;

  // ---------- Content ----------
  @override
  Future<Catalog> fetchCatalog() async {
    final results = await Future.wait([
      _db.from('cities').select().order('sort_order'),
      _db.from('landmarks').select().order('is_featured', ascending: false).order('id'),
      _db.from('hotels').select().order('is_featured', ascending: false).order('id'),
      _db.from('events').select().order('is_featured', ascending: false).order('id'),
      _db.from('place_ratings').select(),
    ]);
    final cities = results[0].map(cityFromRow).toList();
    final byId = {for (final c in cities) c.id: c};
    Place place(Map<String, dynamic> r, PlaceType t) => placeFromRow(r, t, byId[r['city_id']]);
    return Catalog(
      cities: cities,
      places: applyRatings([
        for (final r in results[1]) place(r, PlaceType.landmark),
        for (final r in results[2]) place(r, PlaceType.hotel),
        for (final r in results[3]) place(r, PlaceType.event),
      ], results[4]),
    );
  }

  /// Puts the real review averages (`place_ratings` rows) on the places;
  /// places without reviews get no rating ("New").
  static List<Place> applyRatings(List<Place> places, List<Map<String, dynamic>> rows) {
    final byKey = {for (final r in rows) '${r['item_type']}/${r['item_id']}': r};
    return [
      for (final p in places)
        if (byKey['${p.type.name}/${p.id}'] case final r?)
          p.withRating((r['avg_rating'] as num?)?.toDouble(), (r['reviews_count'] as num?)?.toInt() ?? 0)
        else
          p.withRating(null, 0),
    ];
  }

  static City cityFromRow(Map<String, dynamic> r) => City(
        id: r['id'] as String,
        name: LText(r['name_ar'] as String, r['name_en'] as String),
        image: (r['image'] as String?) ?? Img.cityAll,
        lat: (r['lat'] as num).toDouble(),
        lng: (r['lng'] as num).toDouble(),
      );

  static Place placeFromRow(Map<String, dynamic> r, PlaceType type, City? city) {
    final images = ((r['images'] as List?) ?? const []).cast<String>();
    final category = r['category'] as String;
    final dateAr = r['date_label_ar'] as String?;
    final dateEn = r['date_label_en'] as String?;
    return Place(
      id: r['id'] as String,
      type: type,
      name: LText(r['name_ar'] as String, r['name_en'] as String),
      cityId: r['city_id'] as String,
      area: LText((r['area_ar'] as String?) ?? '', (r['area_en'] as String?) ?? ''),
      category: LText((r['category_ar'] as String?) ?? category, (r['category_en'] as String?) ?? category),
      lat: (r['lat'] as num).toDouble(),
      lng: (r['lng'] as num).toDouble(),
      approxLocation: (r['approx_location'] as bool?) ?? false,
      // No photo yet → show the city photo instead of an empty box.
      image: images.isNotEmpty ? images.first : (city?.image ?? Img.cityAll),
      largeImage: r['large_image'] as String?,
      gallery: images.length > 1 ? images : const [],
      featured: (r['is_featured'] as bool?) ?? false,
      description: LText((r['description_ar'] as String?) ?? '', (r['description_en'] as String?) ?? ''),
      date: (dateAr ?? dateEn) == null ? null : LText(dateAr ?? dateEn!, dateEn ?? dateAr!),
      interests: ((r['interests'] as List?) ?? const []).cast<String>(),
    );
  }

  // ---------- Auth ----------
  static AppUser? _toAppUser(User? u) => u == null
      ? null
      : AppUser(id: u.id, email: u.email ?? '', name: u.userMetadata?['full_name'] as String?);

  @override
  AppUser? get currentUser => _toAppUser(_db.auth.currentUser);

  @override
  Stream<AppUser?> get userChanges => _db.auth.onAuthStateChange.map((e) => _toAppUser(e.session?.user));

  @override
  Future<AuthResult> signIn({required String email, required String password}) =>
      _guard(() async {
        await _db.auth.signInWithPassword(email: email, password: password);
        return const AuthResult();
      });

  @override
  Future<AuthResult> signUp({required String name, required String email, required String password}) =>
      _guard(() async {
        final res = await _db.auth.signUp(
          email: email,
          password: password,
          data: {'full_name': name},
          emailRedirectTo: activationRedirect(Uri.base),
        );
        return signUpResult(hasSession: res.session != null);
      });

  /// What the sign-up screen shows. With email confirmation on, Supabase answers
  /// an already-registered email with a fake user and no session, exactly like a
  /// new one, and sends no mail. The app must not tell them apart (no account
  /// enumeration, F3 of docs/audits/security_report.md): both get "check your
  /// email".
  static AuthResult signUpResult({required bool hasSession}) =>
      AuthResult(needsEmailConfirmation: !hasSession);

  @override
  Future<void> signOut() => _db.auth.signOut();

  @override
  Future<AuthResult> resendConfirmation(String email) => _guard(() async {
        await _db.auth.resend(type: OtpType.signup, email: email, emailRedirectTo: activationRedirect(Uri.base));
        return const AuthResult();
      });

  /// Where the activation link lands: the "account activated" page. Local web
  /// runs (localhost) come back to themselves; everything else (the live site,
  /// Android) goes to the published site. Must be in Auth → Redirect URLs.
  static String activationRedirect(Uri base) {
    final local = (base.scheme == 'http' || base.scheme == 'https') &&
        (base.host == 'localhost' || base.host == '127.0.0.1');
    return local ? '${base.origin}/#/activated' : '$siteUrl/#/activated';
  }

  static const siteUrl = 'https://yemtrip.vercel.app';

  static Future<AuthResult> _guard(Future<AuthResult> Function() run) async {
    try {
      return await run();
    } on AuthException catch (e) {
      return AuthResult(errorKey: authErrorKey(e.code, e.message, e.statusCode));
    } catch (_) {
      return const AuthResult(errorKey: 'err_network');
    }
  }

  /// Maps Supabase Auth errors to friendly app_strings keys.
  static String authErrorKey(String? code, String message, String? status) {
    final m = message.toLowerCase();
    if (code == 'invalid_credentials' || m.contains('invalid login')) return 'err_invalid_login';
    if (code == 'email_not_confirmed' || m.contains('not confirmed')) return 'err_email_not_confirmed';
    if (code == 'user_already_exists' || code == 'email_exists' || m.contains('already registered')) {
      return 'err_email_taken';
    }
    if (code == 'weak_password' || m.contains('password should')) return 'err_weak_password';
    if (code == 'email_address_invalid' || m.contains('invalid format') || m.contains('is invalid')) {
      return 'err_invalid_email';
    }
    if (code == 'over_email_send_rate_limit' || code == 'over_request_rate_limit' || status == '429') {
      return 'err_rate_limit';
    }
    if (code == 'signup_disabled' || code == 'email_provider_disabled') return 'err_signup_disabled';
    return 'err_generic';
  }

  // ---------- Profile (RLS: owner only) + media (Storage `profile-media`) ----------
  static const mediaBucket = 'profile-media';

  String? _publicUrl(String? path) =>
      (path == null || path.isEmpty) ? null : _db.storage.from(mediaBucket).getPublicUrl(path);

  static String _column(ProfileImageKind kind) => kind == ProfileImageKind.avatar ? 'avatar_path' : 'banner_path';

  @override
  Future<Profile?> fetchProfile() async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) return null;
    final row =
        await _db.from('profiles').select('full_name, avatar_path, banner_path').eq('id', uid).maybeSingle();
    return Profile(
      id: uid,
      name: row?['full_name'] as String?,
      avatarUrl: _publicUrl(row?['avatar_path'] as String?),
      bannerUrl: _publicUrl(row?['banner_path'] as String?),
    );
  }

  @override
  Future<void> updateProfileName(String name) async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) throw const AuthException('not signed in');
    await _db.from('profiles').upsert({'id': uid, 'full_name': name});
  }

  @override
  Future<String> uploadProfileImage(ProfileImageKind kind, Uint8List jpeg) async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) throw const AuthException('not signed in');
    final column = _column(kind);
    final old = await _db.from('profiles').select(column).eq('id', uid).maybeSingle();
    // A new name every time, so cached copies of the old image never show.
    final path = '$uid/${kind.name}-${DateTime.now().millisecondsSinceEpoch}.jpg';
    await _db.storage.from(mediaBucket).uploadBinary(
          path,
          jpeg,
          fileOptions: const FileOptions(contentType: 'image/jpeg', cacheControl: '31536000'),
        );
    await _db.from('profiles').upsert({'id': uid, column: path});
    await _removeFile(old?[column] as String?);
    return _publicUrl(path)!;
  }

  @override
  Future<void> removeProfileImage(ProfileImageKind kind) async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) throw const AuthException('not signed in');
    final column = _column(kind);
    final old = await _db.from('profiles').select(column).eq('id', uid).maybeSingle();
    await _db.from('profiles').update({column: null}).eq('id', uid);
    await _removeFile(old?[column] as String?);
  }

  /// Best effort: a leftover file is harmless (the profile no longer points at it).
  Future<void> _removeFile(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      await _db.storage.from(mediaBucket).remove([path]);
    } catch (_) {}
  }

  // ---------- Reviews (RLS: everyone reads; owners add/edit/delete) ----------
  static const _feedColumns =
      'id, user_id, item_type, item_id, rating, comment, created_at, updated_at, author_name, author_avatar_path';

  Review reviewFromRow(Map<String, dynamic> r) => parseReview(r, _publicUrl(r['author_avatar_path'] as String?));

  static Review parseReview(Map<String, dynamic> r, String? avatarUrl) => Review(
        id: (r['id'] as num).toInt(),
        userId: r['user_id'] as String,
        placeType: PlaceType.values.firstWhere((t) => t.name == r['item_type'], orElse: () => PlaceType.landmark),
        placeId: r['item_id'] as String,
        rating: (r['rating'] as num).toInt().clamp(1, 5),
        comment: r['comment'] as String?,
        createdAt: DateTime.tryParse(r['created_at'] as String? ?? '')?.toLocal() ?? DateTime.now(),
        updatedAt: DateTime.tryParse(r['updated_at'] as String? ?? '')?.toLocal() ?? DateTime.now(),
        authorName: r['author_name'] as String?,
        authorAvatarUrl: avatarUrl,
      );

  @override
  Future<List<Review>> fetchReviews(PlaceType type, String id, {int limit = 100}) async {
    final rows = await _db
        .from('review_feed')
        .select(_feedColumns)
        .eq('item_type', type.name)
        .eq('item_id', id)
        .order('created_at', ascending: false)
        .limit(limit);
    return [for (final r in rows) reviewFromRow(r)];
  }

  @override
  Future<List<Review>> fetchUserReviews(String userId, {int limit = 100}) async {
    final rows = await _db
        .from('review_feed')
        .select(_feedColumns)
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(limit);
    return [for (final r in rows) reviewFromRow(r)];
  }

  @override
  Future<void> saveReview({
    required PlaceType type,
    required String id,
    required int rating,
    String? comment,
    int? existingId,
  }) async {
    final text = (comment ?? '').trim();
    final values = {'rating': rating, 'comment': text.isEmpty ? null : text};
    if (existingId != null) {
      // RLS lets this touch only the user's own row.
      await _db.from('reviews').update(values).eq('id', existingId);
    } else {
      await _db.from('reviews').insert({'item_type': type.name, 'item_id': id, ...values});
    }
  }

  @override
  Future<void> deleteReview(int id) => _db.from('reviews').delete().eq('id', id);

  @override
  Future<(double?, int)> fetchPlaceRating(PlaceType type, String id) async {
    final row = await _db
        .from('place_ratings')
        .select('avg_rating, reviews_count')
        .eq('item_type', type.name)
        .eq('item_id', id)
        .maybeSingle();
    final count = (row?['reviews_count'] as num?)?.toInt() ?? 0;
    return (count == 0 ? null : (row?['avg_rating'] as num?)?.toDouble(), count);
  }

  @override
  Future<Profile?> fetchPublicProfile(String userId) async {
    final row = await _db
        .from('public_profiles')
        .select('id, full_name, avatar_path, banner_path')
        .eq('id', userId)
        .maybeSingle();
    if (row == null) return null;
    return Profile(
      id: row['id'] as String,
      name: row['full_name'] as String?,
      avatarUrl: _publicUrl(row['avatar_path'] as String?),
      bannerUrl: _publicUrl(row['banner_path'] as String?),
    );
  }

  // ---------- Favorites (RLS: owner only) ----------
  @override
  Future<Set<String>> fetchFavorites() async {
    final rows = await _db.from('favorites').select('item_id');
    return {for (final r in rows) r['item_id'] as String};
  }

  @override
  Future<void> addFavorite(PlaceType type, String id) =>
      _db.from('favorites').upsert({'item_type': type.name, 'item_id': id},
          onConflict: 'user_id,item_type,item_id', ignoreDuplicates: true);

  @override
  Future<void> removeFavorite(PlaceType type, String id) =>
      _db.from('favorites').delete().eq('item_type', type.name).eq('item_id', id);

  // ---------- YEMAI agents ----------
  /// The function itself stops at ~150 s; give it a little more on the wire.
  /// Longer than the server worst case (150 s platform limit; the function answers by ~125 s).
  static const agentsTimeout = Duration(seconds: 170);

  @override
  Future<AgentResult> askAgents(Map<String, dynamic> body) async {
    final FunctionResponse res;
    try {
      // invoke() sends the signed-in user's access token automatically.
      res = await _db.functions.invoke('agents', body: body).timeout(agentsTimeout);
    } on TimeoutException {
      throw const AgentException(AgentErrorKind.timeout);
    } on FunctionException catch (e) {
      final d = e.details;
      final detail = d is Map ? '${d['error'] ?? d}' : '${d ?? e.reasonPhrase ?? ''}';
      throw AgentException.fromServer(e.status, detail, code: d is Map ? '${d['code'] ?? ''}' : null);
    } catch (e) {
      throw classifyClientError(e);
    }
    final data = res.data;
    if (data is! Map) throw const AgentException(AgentErrorKind.server, 'bad reply');
    final json = data.cast<String, dynamic>();
    if (json['ok'] != true) {
      throw AgentException.fromServer(res.status, '${json['error'] ?? ''}', code: '${json['code'] ?? ''}');
    }
    return AgentResult.fromJson(json);
  }

  /// Network failures look different on web and mobile; match on the text.
  static AgentException classifyClientError(Object e) {
    final t = e.toString();
    const net = ['ClientException', 'SocketException', 'Failed host lookup', 'Failed to fetch', 'XMLHttpRequest', 'Connection'];
    if (net.any(t.contains)) return AgentException(AgentErrorKind.network, t);
    return AgentException(AgentErrorKind.server, t);
  }

  @override
  Future<List<SavedTrip>> fetchTrips() async {
    final rows = await _db
        .from('trips')
        .select('id, created_at, request, plan_json')
        .order('created_at', ascending: false)
        .limit(50);
    return [for (final r in rows) SavedTrip.fromRow(r)];
  }

  @override
  Future<List<TraceStep>> fetchTripTrace(String id) async {
    final row = await _db.from('trips').select('agent_trace_json').eq('id', id).maybeSingle();
    return parseTrace(row?['agent_trace_json']);
  }

  @override
  Future<void> deleteTrip(String id) => _db.from('trips').delete().eq('id', id);

  @override
  Future<List<ChatEntry>> fetchChat({DateTime? since, int limit = 60}) async {
    var q = _db.from('chat_messages').select('role, content, created_at');
    if (since != null) q = q.gt('created_at', since.toUtc().toIso8601String());
    final rows = await q.order('id', ascending: false).limit(limit);
    return [
      for (final r in rows.reversed)
        if (r['role'] != 'system')
          ChatEntry(
            fromUser: r['role'] == 'user',
            text: r['content'] as String? ?? '',
            createdAt: DateTime.tryParse(r['created_at'] as String? ?? ''),
          ),
    ];
  }
}
