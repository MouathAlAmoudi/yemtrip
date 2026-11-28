// Performance batch 1: photo thumbnails, parallel user data, lazy agent trace,
// web loading screen.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:yemtrip/core/media/asset_variants.dart';
import 'package:yemtrip/core/router/app_router.dart';
import 'package:yemtrip/data/app_state.dart';
import 'package:yemtrip/main.dart';
import 'package:yemtrip/widgets/place_cards.dart';

import 'support/fake_backend.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  group('photo variants', () {
    test('thumbnail path only for bundled top-level photos', () {
      expect(thumbOf('assets/images/shibam.jpg'), 'assets/images/thumb/shibam.jpg');
      expect(thumbOf('assets/images/thumb/shibam.jpg'), isNull);
      expect(thumbOf('assets/icons/robot.svg'), isNull);
      expect(thumbOf('https://x.supabase.co/a.jpg'), isNull);
    });

    test('small boxes use the thumbnail, big or unknown boxes the full photo', () {
      const p = 'assets/images/city_aden.jpg';
      expect(assetForBox(p, width: 46, height: 46, dpr: 3), 'assets/images/thumb/city_aden.jpg'); // city row
      expect(assetForBox(p, width: 89, height: 85, dpr: 3), 'assets/images/thumb/city_aden.jpg'); // list card
      expect(assetForBox(p, width: 275, height: 227, dpr: 2), p); // home card
      expect(assetForBox(p, width: null, height: 220, dpr: 1), p);
    });

    test('full photos are decoded no bigger than the box needs', () {
      expect(decodeSideFor(width: 275, height: 227, dpr: 2), 1100);
      expect(decodeSideFor(width: 390, height: 300, dpr: 3), isNull); // ≥ the photo itself
      expect(decodeSideFor(width: null, height: 300, dpr: 3), isNull);
    });

    test('every bundled photo is ≤ 1600 px and has a small thumbnail', () {
      final photos = Directory('assets/images').listSync().whereType<File>().where((f) => f.path.endsWith('.jpg'));
      expect(photos, isNotEmpty);
      for (final f in photos) {
        final name = f.uri.pathSegments.last;
        final info = img.JpegDecoder().startDecode(f.readAsBytesSync())!;
        expect(info.width <= fullLongSide && info.height <= fullLongSide, isTrue, reason: '$name is too big');
        final thumb = File('assets/images/thumb/$name');
        expect(thumb.existsSync(), isTrue, reason: 'no thumbnail for $name (run test/tool_image_gen_test.dart)');
        final t = img.JpegDecoder().startDecode(thumb.readAsBytesSync())!;
        expect(t.width < t.height ? t.width : t.height, lessThanOrEqualTo(thumbShortSide), reason: name);
      }
    });

    testWidgets('AppImage loads the thumbnail in a small box', (tester) async {
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(AppScope(
        state: testState(),
        child: const Directionality(
          textDirection: TextDirection.rtl,
          child: Center(child: AppImage('assets/images/city_aden.jpg', width: 46, height: 46)),
        ),
      ));
      final image = tester.widget<Image>(find.byType(Image).first);
      expect((image.image as AssetImage).assetName, 'assets/images/thumb/city_aden.jpg');
    });
  });

  group('user data', () {
    test('favorites, profile and trips load in parallel after sign-in', () async {
      final backend = FakeBackend()..holdFavorites = Completer<void>();
      final state = testState(backend: backend);
      await Future<void>.delayed(Duration.zero);
      // Favorites are still waiting, yet profile and trips already started.
      expect(backend.profileCalls, 1);
      expect(backend.tripsCalls, 1);
      backend.holdFavorites!.complete();
      await Future<void>.delayed(Duration.zero);
      expect(state.tripsLoaded, isTrue);
    });
  });

  group('lazy agent trace', () {
    test('My Trips list has no trace; it loads once when asked', () async {
      final backend = FakeBackend();
      final state = testState(backend: backend);
      await state.loadTrips();
      final listed = state.tripById('t1')!;
      expect(listed.traceLoaded, isFalse);
      expect(listed.result.trace, isEmpty);
      expect(listed.result.hasPlan, isTrue); // the plan itself is there

      await state.loadTripTrace('t1');
      final full = state.tripById('t1')!;
      expect(full.traceLoaded, isTrue);
      expect(full.result.trace, isNotEmpty);
      expect(full.result.revisions.length, listed.result.revisions.length);
      await state.loadTripTrace('t1');
      expect(backend.traceCalls, 1);
    });

    test('a failed trace load is remembered so the UI can retry', () async {
      final backend = FakeBackend()..failTrace = true;
      final state = testState(backend: backend);
      await state.loadTrips();
      await state.loadTripTrace('t1');
      expect(state.traceFailed('t1'), isTrue);
      backend.failTrace = false;
      await state.loadTripTrace('t1');
      expect(state.traceFailed('t1'), isFalse);
      expect(state.tripById('t1')!.traceLoaded, isTrue);
    });

    Future<void> openTrip(WidgetTester tester, FakeBackend backend) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      appRouter.go('/trip/t1');
      await tester.pumpWidget(YemtripApp(state: testState(backend: backend)));
      await tester.runAsync(GoogleFonts.pendingFonts);
      await tester.pumpAndSettle();
    }

    testWidgets('trip details load the trace and show the agents timeline', (tester) async {
      final backend = FakeBackend();
      await openTrip(tester, backend);
      expect(backend.traceCalls, 1);
      await tester.scrollUntilVisible(find.text('كيف اشتغل الوكلاء'), 400, scrollable: find.byType(Scrollable).first);
      expect(find.text('لا يوجد سجل لهذه الخطة'), findsNothing);
      expect(find.textContaining('خطوات'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('trip details: failed trace → Arabic message + retry', (tester) async {
      final backend = FakeBackend()..failTrace = true;
      await openTrip(tester, backend);
      await tester.scrollUntilVisible(find.text('تعذّر تحميل خطوات الوكلاء.'), 400,
          scrollable: find.byType(Scrollable).first);
      backend.failTrace = false;
      await tester.tap(find.text('إعادة المحاولة'));
      await tester.pumpAndSettle();
      expect(find.text('تعذّر تحميل خطوات الوكلاء.'), findsNothing);
      expect(backend.traceCalls, 2);
    });
  });

  group('web loading screen', () {
    test('index.html has the splash: logo, green spinner, Arabic text, light/dark, no inline script', () {
      final html = File('web/index.html').readAsStringSync();
      expect(html, contains('id="splash"'));
      expect(html, contains('assets/assets/logo/logo.svg'));
      expect(html, contains('جارٍ التحميل...'));
      expect(html, contains('#00A8A8'));
      expect(html, contains('prefers-color-scheme: dark'));
      expect(html, isNot(contains('box-shadow')));
      // CSP allows only script files from the site: no inline <script> code.
      expect(RegExp(r'<script(?![^>]*\ssrc=)[^>]*>').hasMatch(html), isFalse);
    });

    test('flutter_bootstrap.js removes the splash after the first frame', () {
      final js = File('web/flutter_bootstrap.js').readAsStringSync();
      expect(js, contains('{{flutter_js}}'));
      expect(js, contains('{{flutter_build_config}}'));
      expect(js, contains("getElementById('splash')"));
      expect(js, contains('runApp()'));
    });
  });
}
