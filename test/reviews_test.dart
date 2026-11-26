import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yemtrip/core/l10n/app_strings.dart';
import 'package:yemtrip/core/router/app_router.dart';
import 'package:yemtrip/core/theme/app_theme.dart';
import 'package:yemtrip/data/app_state.dart';
import 'package:yemtrip/data/models.dart';
import 'package:yemtrip/data/supabase_backend.dart';
import 'package:yemtrip/features/reviews/reviews_widgets.dart';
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

Future<void> _scrollTo(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first);
  await tester.pumpAndSettle();
}

Place _p(String id, PlaceType type) => Place(
      id: id,
      type: type,
      name: LText(id, id),
      cityId: 'mukalla',
      area: const LText('', ''),
      category: const LText('x', 'x'),
      lat: 0,
      lng: 0,
      image: 'assets/images/city_all.jpg',
      rating: 4.9, // stale value: must be replaced
      reviewsCount: 99,
      description: const LText('', ''),
    );

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  group('parsing', () {
    test('ratings come from place_ratings; no row = "New"', () {
      final places = SupabaseBackend.applyRatings([
        _p('a', PlaceType.landmark),
        _p('a', PlaceType.hotel), // same id, other type
        _p('b', PlaceType.event),
      ], [
        {'item_type': 'landmark', 'item_id': 'a', 'avg_rating': 3.7, 'reviews_count': 3},
        {'item_type': 'event', 'item_id': 'b', 'avg_rating': 5, 'reviews_count': 1},
      ]);
      expect((places[0].rating, places[0].reviewsCount), (3.7, 3));
      expect((places[1].rating, places[1].reviewsCount), (null, 0));
      expect((places[2].rating, places[2].reviewsCount), (5.0, 1));
    });

    test('review row', () {
      final r = SupabaseBackend.parseReview({
        'id': 7, 'user_id': 'u2', 'item_type': 'hotel', 'item_id': 'hotel_nesto', 'rating': 9,
        'comment': null, 'created_at': '2026-11-20T10:00:00Z', 'updated_at': '2026-11-21T10:00:00Z',
        'author_name': 'سالم',
      }, null);
      expect(r.placeType, PlaceType.hotel);
      expect(r.rating, 5, reason: 'clamped to 1–5');
      expect(r.comment, isNull);
      expect(r.edited, isTrue);
      expect(r.authorName, 'سالم');
    });
  });

  testWidgets('review dates: today, yesterday, then the date', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(AppScope(
      state: testState(),
      child: MaterialApp(theme: AppTheme.light, home: Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      })),
    ));
    await tester.runAsync(GoogleFonts.pendingFonts);
    await tester.pumpAndSettle();
    final now = DateTime(2026, 11, 26, 9);
    expect(formatReviewDate(ctx, DateTime(2026, 11, 26, 1), now: now), 'اليوم');
    expect(formatReviewDate(ctx, DateTime(2026, 11, 25, 23), now: now), 'أمس');
    expect(formatReviewDate(ctx, DateTime(2026, 11, 3), now: now), '3/11/2026');
  });

  group('AppState reviews', () {
    test('add, edit and delete update the average and count', () async {
      final backend = FakeBackend();
      final state = testState(backend: backend);
      final place = state.placeById('socotra')!;
      backend.addOtherReview('socotra', rating: 2);
      final v0 = state.reviewsVersion;

      expect(await state.saveReview(place, 5, '  رائع  '), isNull);
      expect(state.placeById('socotra')!.rating, 3.5);
      expect(state.placeById('socotra')!.reviewsCount, 2);
      expect(state.reviewsVersion, greaterThan(v0));
      final mine = backend.reviewsDb.firstWhere((r) => r.userId == FakeBackend.demo.id);
      expect(mine.comment, 'رائع');

      expect(await state.saveReview(place, 4, '', existing: mine), isNull);
      expect(state.placeById('socotra')!.rating, 3.0);
      expect(backend.reviewsDb.firstWhere((r) => r.id == mine.id).comment, isNull);

      expect(await state.deleteReview(place, mine), isTrue);
      expect(state.placeById('socotra')!.reviewsCount, 1);

      backend.reviewsDb.clear();
      final other = backend.addOtherReview('socotra');
      await state.deleteReview(place, other); // not mine: the owner rule keeps it
      expect(backend.reviewsDb, contains(other));
    });

    test('bad input, duplicates, failures and guests', () async {
      final backend = FakeBackend();
      final state = testState(backend: backend);
      final place = state.placeById('socotra')!;
      expect(await state.saveReview(place, 0, 'x'), 'review_pick_stars');
      expect(await state.saveReview(place, 6, 'x'), 'review_pick_stars');
      expect(await state.saveReview(place, 3, 'x' * 501), 'review_too_long');
      expect(await state.saveReview(place, 3, 'x' * 500), isNull);
      expect(await state.saveReview(place, 3, 'again'), 'review_exists');
      backend.failReviews = true;
      expect(await state.saveReview(state.placeById('ghuwaizi')!, 3, null), 'review_save_failed');

      final guest = testState(signedIn: false);
      expect(await guest.saveReview(place, 4, null), 'review_need_account');
    });

    test('my reviews skip places that no longer exist', () async {
      final backend = FakeBackend();
      final state = testState(backend: backend);
      await state.saveReview(state.placeById('socotra')!, 5, null);
      backend.reviewsDb.add(Review(
        id: 99, userId: FakeBackend.demo.id, placeType: PlaceType.landmark, placeId: 'gone', rating: 3,
        createdAt: DateTime.now(), updatedAt: DateTime.now(),
      ));
      final mine = await state.reviewsBy(null);
      expect(mine.map((r) => r.placeId), ['socotra']);
    });
  });

  group('screens', () {
    testWidgets('empty state, then add, edit and delete my review', (tester) async {
      final backend = FakeBackend();
      await _pump(tester, testState(backend: backend), '/place/socotra');
      await _scrollTo(tester, find.text('أضف تقييمك'));
      expect(find.text('لا توجد تقييمات بعد، كن أول من يقيّم'), findsOneWidget);

      await tester.tap(find.text('أضف تقييمك'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('4 من 5 نجوم'));
      await tester.enterText(find.byType(TextField), 'مكان جميل جدًا');
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();
      expect(find.text('مكان جميل جدًا'), findsOneWidget);
      expect(find.text('تقييمك'), findsOneWidget);
      expect(find.text('التقييمات (1)'), findsOneWidget);
      expect(find.text('4.0'), findsOneWidget);
      expect(find.text('لا توجد تقييمات بعد، كن أول من يقيّم'), findsNothing);

      await tester.tap(find.text('تعديل'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('2 من 5 نجوم'));
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();
      expect(backend.reviewsDb.single.rating, 2);
      expect(find.text('2.0'), findsOneWidget);

      await tester.pump(const Duration(seconds: 6)); // the "saved" snackbar covers the buttons
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('حذف'));
      await tester.tap(find.text('حذف'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'حذف').last);
      await tester.pumpAndSettle();
      expect(backend.reviewsDb, isEmpty);
      expect(find.text('لا توجد تقييمات بعد، كن أول من يقيّم'), findsOneWidget);
      expect(find.text('جديد'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('guests read reviews; adding one asks for an account', (tester) async {
      final backend = FakeBackend(signedIn: false);
      backend.addOtherReview('socotra', comment: 'تجربة رائعة');
      final state = testState(backend: backend)..enterGuestMode();
      await _pump(tester, state, '/place/socotra');
      await _scrollTo(tester, find.text('تجربة رائعة'));
      expect(find.text('سالم'), findsOneWidget);
      await tester.ensureVisible(find.text('أضف تقييمك'));
      await tester.tap(find.text('أضف تقييمك'));
      await tester.pumpAndSettle();
      expect(find.text('أنشئ حسابًا لتستفيد من هذه الميزة'), findsOneWidget);
    });

    testWidgets("a reviewer's name opens their public profile (no email)", (tester) async {
      final backend = FakeBackend();
      backend.addOtherReview('socotra', comment: 'تجربة رائعة');
      await _pump(tester, testState(backend: backend), '/place/socotra');
      await _scrollTo(tester, find.text('سالم'));
      await tester.tap(find.text('سالم'));
      await tester.pumpAndSettle();
      expect(appRouter.state.matchedLocation, '/user/u2');
      expect(find.text('سالم'), findsOneWidget);
      expect(find.text('تجربة رائعة'), findsOneWidget);
      expect(find.textContaining('@'), findsNothing);
    });

    testWidgets('My profile lists my reviews with a link to the place', (tester) async {
      final backend = FakeBackend();
      final state = testState(backend: backend);
      await state.saveReview(state.placeById('socotra')!, 5, 'أفضل جزيرة');
      await _pump(tester, state, '/profile');
      await _scrollTo(tester, find.text('أفضل جزيرة'));
      await tester.tap(find.text('أفضل جزيرة'));
      await tester.pumpAndSettle();
      expect(appRouter.state.matchedLocation, '/place/socotra');
    });
  });
}
