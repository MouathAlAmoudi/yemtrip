import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yemtrip/core/l10n/app_strings.dart';
import 'package:yemtrip/core/media/image_prep.dart';
import 'package:yemtrip/core/router/access.dart';
import 'package:yemtrip/core/router/app_router.dart';
import 'package:yemtrip/core/theme/app_colors.dart';
import 'package:yemtrip/core/theme/app_theme.dart';
import 'package:yemtrip/data/app_state.dart';
import 'package:yemtrip/data/models.dart';
import 'package:yemtrip/data/place_filter.dart';
import 'package:yemtrip/main.dart';
import 'package:yemtrip/widgets/app_icon.dart';
import 'package:yemtrip/widgets/place_cards.dart';
import 'package:yemtrip/widgets/user_media.dart';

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

Place _p(String id, {String city = 'mukalla', String cat = 'تاريخي', double? rating}) => Place(
      id: id,
      type: PlaceType.landmark,
      name: LText(id, id),
      cityId: city,
      area: const LText('', ''),
      category: LText(cat, cat),
      lat: 0,
      lng: 0,
      image: 'assets/images/city_all.jpg',
      rating: rating,
      description: const LText('', ''),
    );

Uint8List _png(int w, int h) => img.encodePng(img.Image(width: w, height: h));

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  group('PlaceFilter', () {
    final places = [
      _p('a', city: 'mukalla', cat: 'تاريخي', rating: 4.8),
      _p('b', city: 'mukalla', cat: 'طبيعة', rating: 3.5),
      _p('c', city: 'aden', cat: 'تاريخي', rating: 4.2),
      _p('d', city: 'aden', cat: 'طبيعة'), // new: no rating
    ];
    List<String> ids(PlaceFilter f) => f.apply(places).map((p) => p.id).toList();

    test('no filter keeps everything', () {
      expect(ids(PlaceFilter.none), ['a', 'b', 'c', 'd']);
      expect(PlaceFilter.none.isActive, isFalse);
    });

    test('city, category and rating apply together', () {
      expect(ids(const PlaceFilter(cityId: 'mukalla')), ['a', 'b']);
      expect(ids(const PlaceFilter(category: 'تاريخي')), ['a', 'c']);
      expect(ids(const PlaceFilter(minRating: 4)), ['a', 'c']);
      expect(ids(const PlaceFilter(cityId: 'aden', category: 'تاريخي', minRating: 4)), ['c']);
      expect(ids(const PlaceFilter(cityId: 'mukalla', category: 'طبيعة', minRating: 4)), isEmpty);
    });

    test('minimum rating is inclusive; unrated places only show without it', () {
      expect(ids(const PlaceFilter(minRating: 4.8)), ['a']);
      expect(ids(const PlaceFilter(minRating: 5)), isEmpty);
      expect(ids(const PlaceFilter(cityId: 'aden')), ['c', 'd']);
    });

    test('copyWith can clear a value', () {
      const f = PlaceFilter(cityId: 'aden', minRating: 3);
      expect(f.copyWith(cityId: () => null).cityId, isNull);
      expect(f.copyWith(minRating: 0).isActive, isTrue); // city still set
      expect(f.copyWith(cityId: () => null, minRating: 0).isActive, isFalse);
    });
  });

  group('return path after login', () {
    test('accepts plain app paths', () {
      expect(safeReturnPath('/chat'), '/chat');
      expect(safeReturnPath('/place/socotra'), '/place/socotra');
      expect(safeReturnPath('/chat?q=hello'), '/chat?q=hello');
    });

    test('refuses outside links and login pages', () {
      for (final bad in [null, '', 'https://evil.test', '//evil.test', r'/\evil.test', 'chat', '/login', '/signup?from=/x']) {
        expect(safeReturnPath(bad), isNull, reason: '$bad');
      }
    });

    test('authPath adds from only when it is safe', () {
      expect(authPath('/login', from: '/chat'), '/login?from=%2Fchat');
      expect(authPath('/login', from: '//evil.test'), '/login');
    });

    test('what guests may open', () {
      for (final ok in ['/home', '/landmarks', '/hotels', '/events', '/place/x', '/map', '/search', '/account']) {
        expect(guestCanOpen(ok), isTrue, reason: ok);
      }
      for (final no in ['/chat', '/plan-trip', '/favorites', '/my-trips', '/trip/t1', '/profile']) {
        expect(guestCanOpen(no), isFalse, reason: no);
      }
    });
  });

  group('profile image preparation', () {
    test('avatar is a center-cropped square, shrunk to 512', () {
      final out = img.decodeJpg(prepareProfileImage(_png(2000, 1000), ProfileImageKind.avatar))!;
      expect((out.width, out.height), (512, 512));
    });

    test('banner is 3:1, shrunk to 1500×500', () {
      final out = img.decodeJpg(prepareProfileImage(_png(3000, 3000), ProfileImageKind.banner))!;
      expect((out.width, out.height), (1500, 500));
    });

    test('small images are cropped but never enlarged', () {
      final out = img.decodeJpg(prepareProfileImage(_png(300, 200), ProfileImageKind.avatar))!;
      expect((out.width, out.height), (200, 200));
    });

    test('not an image → BadImageException', () {
      expect(() => prepareProfileImage(Uint8List.fromList([1, 2, 3]), ProfileImageKind.avatar),
          throwsA(isA<BadImageException>()));
    });
  });

  group('AppState profile + guest', () {
    test('guest mode is saved and ends on sign-in', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final state = testState(signedIn: false, prefs: prefs);
      expect(state.isGuest, isFalse);
      state.enterGuestMode();
      expect(state.isGuest, isTrue);
      expect(testState(signedIn: false, prefs: prefs).isGuest, isTrue); // restored

      await state.signIn('demo@yemtrip.app', 'secret123');
      expect(state.isSignedIn, isTrue);
      expect(state.isGuest, isFalse);
      expect(prefs.getBool('guest_mode'), isFalse);
    });

    test('name, picture and banner', () async {
      final backend = FakeBackend();
      final state = testState(backend: backend);
      await pumpEventQueue();
      expect(state.displayName, 'منار');
      expect(state.avatarUrl, isNull);
      expect(state.bannerUrl, isNull);

      expect(await state.updateName('  سارة  '), isTrue);
      expect(state.displayName, 'سارة');
      expect(await state.updateName('   '), isFalse);
      expect(await state.updateName('x' * 61), isFalse);

      expect(await state.setProfileImage(ProfileImageKind.avatar, Uint8List(10)), isTrue);
      expect(state.avatarUrl, contains('avatar'));
      expect(state.bannerUrl, isNull);
      expect(await state.removeProfileImage(ProfileImageKind.avatar), isTrue);
      expect(state.avatarUrl, isNull);

      backend.failProfile = true;
      expect(await state.setProfileImage(ProfileImageKind.banner, Uint8List(10)), isFalse);
      expect(state.bannerUrl, isNull);
      expect(await state.updateName('علي'), isFalse);
      expect(state.displayName, 'سارة');
    });
  });

  group('screens', () {
    testWidgets('filters with no match show the empty state; clearing brings results back', (tester) async {
      await _pump(tester, testState(), '/hotels');
      final cards = find.byType(PlaceListCard).evaluate().length;
      // Rating slider: pick 5 → no hotel in the fixtures has 5.0.
      await tester.tap(find.text('التقييم'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Slider), const Offset(-600, 0)); // RTL: left = higher
      await tester.pumpAndSettle();
      await tester.tap(find.text('تطبيق'));
      await tester.pumpAndSettle();
      expect(find.text('لا توجد نتائج'), findsOneWidget);
      expect(find.text('مسح الفلاتر'), findsOneWidget);
      await tester.tap(find.text('مسح الفلاتر'));
      await tester.pumpAndSettle();
      expect(find.text('لا توجد نتائج'), findsNothing);
      expect(find.byType(PlaceListCard).evaluate().length, cards);
    });

    testWidgets('price chip says coming soon; no prices on cards', (tester) async {
      await _pump(tester, testState(), '/hotels');
      expect(find.textContaining('ر.ي'), findsNothing);
      await tester.tap(find.text('السعر'));
      await tester.pump();
      expect(find.text('قريبًا'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('city filter lists every city', (tester) async {
      final state = testState();
      await _pump(tester, state, '/landmarks');
      await tester.tap(find.text('المدينة'));
      await tester.pumpAndSettle();
      for (final c in state.cities) {
        expect(find.text(c.name.ar), findsWidgets, reason: c.id);
      }
    });

    testWidgets('guest can browse; chat sends to login and returns after it', (tester) async {
      final state = testState(signedIn: false)..enterGuestMode();
      await _pump(tester, state, '/landmarks');
      expect(appRouter.state.matchedLocation, '/landmarks');

      appRouter.go('/chat');
      await tester.pumpAndSettle();
      expect(appRouter.state.matchedLocation, '/login');
      expect(appRouter.state.uri.queryParameters['from'], '/chat');

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'demo@yemtrip.app');
      await tester.enterText(fields.at(1), 'secret123');
      await tester.tap(find.widgetWithText(InkWell, 'تسجيل الدخول').last);
      await tester.pumpAndSettle();
      expect(state.isSignedIn, isTrue);
      expect(appRouter.state.matchedLocation, '/chat');
      await tester.runAsync(GoogleFonts.pendingFonts);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    testWidgets('guest tapping favorite sees the account sheet', (tester) async {
      final state = testState(signedIn: false)..enterGuestMode();
      await _pump(tester, state, '/place/socotra');
      await tester.tap(find.byIcon(Icons.favorite_border_rounded));
      await tester.pumpAndSettle();
      expect(find.text('أنشئ حسابًا لتستفيد من هذه الميزة'), findsOneWidget);
      await tester.tap(find.widgetWithText(InkWell, 'إنشاء حساب').last);
      await tester.pumpAndSettle();
      expect(appRouter.state.matchedLocation, '/signup');
      expect(appRouter.state.uri.queryParameters['from'], '/place/socotra');
    });

    testWidgets('"continue as guest" opens Home', (tester) async {
      final state = testState(signedIn: false);
      await _pump(tester, state, '/login');
      await tester.ensureVisible(find.text('الدخول كزائر'));
      await tester.tap(find.text('الدخول كزائر'));
      await tester.pumpAndSettle();
      expect(state.isGuest, isTrue);
      expect(appRouter.state.matchedLocation, '/home');
    });

    testWidgets('account card opens My profile with empty picture and banner', (tester) async {
      await _pump(tester, testState(), '/account');
      expect(find.byIcon(Icons.person_rounded), findsOneWidget);
      await tester.tap(find.text('منار'));
      await tester.pumpAndSettle();
      expect(appRouter.state.matchedLocation, '/profile');
      expect(find.text('ملفي الشخصي'), findsOneWidget);
      expect(find.text('أضف صورة غلاف'), findsOneWidget);
      expect(find.text('لم تكتب أي تقييم بعد'), findsOneWidget);
      expect(find.byTooltip('تغيير الصورة الشخصية'), findsOneWidget);
    });

    testWidgets('a real picture opens the full-screen viewer', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(AppScope(
        state: testState(),
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: Center(child: UserAvatar(url: 'https://x.test/a.jpg'))),
        ),
      ));
      await tester.tap(find.byType(UserAvatar));
      await tester.pumpAndSettle();
      expect(find.byType(ImageViewerPage), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsOneWidget);
    });

    // The favorite button is a white circle in both themes: the empty heart
    // must stay dark (it was white on white in dark mode), the saved one red.
    for (final dark in [false, true]) {
      testWidgets('details favorite heart is visible (${dark ? 'dark' : 'light'})', (tester) async {
        final state = testState()..setThemeMode(dark ? ThemeMode.dark : ThemeMode.light);
        await _pump(tester, state, '/place/socotra');

        final circle = find.ancestor(of: find.byKey(const ValueKey('fav_off')), matching: find.byType(Material)).first;
        expect(tester.widget<Material>(circle).color, Colors.white);
        final empty = tester.widget<Icon>(find.byKey(const ValueKey('fav_off')));
        expect(empty.color, AppColors.black);
        expect(empty.icon, Icons.favorite_border_rounded);

        await tester.tap(find.byKey(const ValueKey('fav_off')));
        await tester.pumpAndSettle();
        expect(state.isFavorite('socotra'), isTrue);
        final full = tester.widget<AppIcon>(find.byKey(const ValueKey('fav_on')));
        expect(full.asset, AppIcons.heart);
        expect(full.color, isNull, reason: 'keeps the red fill of the Figma heart');
        expect(find.byKey(const ValueKey('fav_off')), findsNothing);
        await tester.pump(const Duration(seconds: 6)); // snack bar + late font frames
        await tester.pumpAndSettle();
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      });
    }
  });
}
