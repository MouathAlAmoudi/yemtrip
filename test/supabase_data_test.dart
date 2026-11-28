import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yemtrip/core/l10n/app_strings.dart';
import 'package:yemtrip/core/router/app_router.dart';
import 'package:yemtrip/data/app_state.dart';
import 'package:yemtrip/data/catalog.dart';
import 'package:yemtrip/data/models.dart';
import 'package:yemtrip/data/supabase_backend.dart';
import 'package:yemtrip/features/auth/auth_screens.dart';
import 'package:yemtrip/main.dart';

import 'support/fake_backend.dart';

Future<void> _pump(WidgetTester tester, AppState state, String route) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  appRouter.go(route);
  await tester.pumpWidget(YemtripApp(state: state));
  await tester.runAsync(GoogleFonts.pendingFonts);
  await tester.pumpAndSettle();
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  group('Supabase rows → models', () {
    const city = City(id: 'taiz', name: LText('تعز', 'Taiz'), image: 'assets/images/city_taiz.jpg', lat: 13.5, lng: 44);

    test('a full event row', () {
      final p = SupabaseBackend.placeFromRow({
        'id': 'event_boat', 'name_ar': 'قارب', 'name_en': 'Boat', 'city_id': 'taiz',
        'area_ar': 'المكلا', 'area_en': 'Mukalla', 'category': 'sea_trip', 'category_ar': 'رحلة بحرية',
        'category_en': 'Sea trip', 'images': ['assets/images/a.jpg', 'assets/images/b.jpg'],
        'large_image': null, 'lat': 14.5, 'lng': 49.1, 'approx_location': false, 'is_featured': true,
        'price_yer': 15000, 'interests': ['beach'],
        'description_ar': 'وصف', 'description_en': 'desc', 'date_label_ar': 'كل جمعة', 'date_label_en': 'Every Friday',
      }, PlaceType.event, city);
      expect(p.image, 'assets/images/a.jpg');
      expect(p.gallery, hasLength(2));
      expect(p.rating, isNull, reason: 'ratings come only from place_ratings');
      expect(p.featured, isTrue);
      expect(p.date!.en, 'Every Friday');
      expect(p.category.ar, 'رحلة بحرية');
    });

    test('a new place without photo or rating', () {
      final p = SupabaseBackend.placeFromRow({
        'id': 'x', 'name_ar': 'س', 'name_en': 'X', 'city_id': 'taiz', 'category': 'history',
        'images': <String>[], 'lat': 13, 'lng': 44,
      }, PlaceType.landmark, city);
      expect(p.image, city.image, reason: 'falls back to the city photo');
      expect(p.rating, isNull);
      expect(p.gallery, isEmpty);
      expect(p.category.en, 'history');
    });

    test('a city without image uses the generic photo', () {
      final c = SupabaseBackend.cityFromRow({'id': 'a', 'name_ar': 'أ', 'name_en': 'A', 'image': null, 'lat': 1, 'lng': 2});
      expect(c.image, Img.cityAll);
    });
  });

  test('auth errors map to friendly messages', () {
    expect(SupabaseBackend.authErrorKey('invalid_credentials', 'Invalid login credentials', '400'), 'err_invalid_login');
    expect(SupabaseBackend.authErrorKey('email_not_confirmed', 'Email not confirmed', '400'), 'err_email_not_confirmed');
    expect(SupabaseBackend.authErrorKey('user_already_exists', 'User already registered', '422'), 'err_email_taken');
    expect(SupabaseBackend.authErrorKey(null, 'whatever', '429'), 'err_rate_limit');
    expect(SupabaseBackend.authErrorKey(null, 'boom', '500'), 'err_generic');
  });

  test('sign-up never reveals whether an email is registered', () {
    // Supabase answers an existing email with a fake user and no session, like a new one.
    final r = SupabaseBackend.signUpResult(hasSession: false);
    expect(r.ok, isTrue);
    expect(r.errorKey, isNull);
    expect(r.needsEmailConfirmation, isTrue);
    expect(SupabaseBackend.signUpResult(hasSession: true).needsEmailConfirmation, isFalse);
  });

  test('new password: at least 8 characters with letters and numbers', () {
    expect(newPasswordError('abc12'), 'err_short_password');
    expect(newPasswordError('abcdefgh'), 'err_password_letters_digits');
    expect(newPasswordError('12345678'), 'err_password_letters_digits');
    expect(newPasswordError('secret123'), isNull);
    expect(newPasswordError('سفر٢٠٢٦يمن'), isNull);
  });

  group('favorites', () {
    test('are loaded for the user, saved and removed', () async {
      final backend = FakeBackend(favorites: {'socotra'});
      final state = testState(backend: backend);
      await Future<void>.delayed(Duration.zero);
      expect(state.isFavorite('socotra'), isTrue);

      expect(await state.toggleFavorite('ghuwaizi'), isTrue);
      expect(backend.favoritesDb, containsAll(['socotra', 'ghuwaizi']));
      expect(await state.toggleFavorite('socotra'), isTrue);
      expect(backend.favoritesDb, isNot(contains('socotra')));
    });

    test('roll back when the server fails', () async {
      final state = testState(backend: FakeBackend(failFavorites: true));
      await Future<void>.delayed(Duration.zero);
      expect(await state.toggleFavorite('ghuwaizi'), isFalse);
      expect(state.isFavorite('ghuwaizi'), isFalse);
    });

    test('are cleared on logout', () async {
      final state = testState(backend: FakeBackend(favorites: {'socotra'}));
      await Future<void>.delayed(Duration.zero);
      await state.signOut();
      expect(state.isSignedIn, isFalse);
      expect(state.favorites, isEmpty);
    });
  });

  testWidgets('signed-out users are sent to login', (tester) async {
    await _pump(tester, testState(signedIn: false), '/home');
    expect(find.text('تسجيل الدخول'), findsWidgets);
    expect(find.byType(TextFormField), findsNWidgets(2));
  });

  testWidgets('login shows an error, then succeeds and opens Home', (tester) async {
    final state = testState(signedIn: false);
    await _pump(tester, state, '/login');
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'demo@yemtrip.app');
    await tester.enterText(fields.at(1), 'wrongpass');
    await tester.tap(find.widgetWithText(InkWell, 'تسجيل الدخول').last);
    await tester.pumpAndSettle();
    expect(find.text('البريد أو كلمة المرور غير صحيحة'), findsOneWidget);

    await tester.enterText(fields.at(1), 'secret123');
    await tester.tap(find.widgetWithText(InkWell, 'تسجيل الدخول').last);
    await tester.pumpAndSettle();
    expect(state.isSignedIn, isTrue);
    expect(appRouter.state.matchedLocation, '/home');
    await tester.pump(const Duration(seconds: 6)); // let the snackbar timer finish
  });

  testWidgets('account shows the profile and logs out', (tester) async {
    final state = testState();
    await _pump(tester, state, '/account');
    expect(find.text('منار'), findsOneWidget);
    expect(find.text('demo@yemtrip.app'), findsOneWidget);
    await tester.tap(find.text('خروج'));
    await tester.pumpAndSettle();
    expect(state.isSignedIn, isFalse);
    expect(appRouter.state.matchedLocation, '/login');
  });
}
