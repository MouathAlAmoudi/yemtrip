import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:yemtrip/core/router/app_router.dart';
import 'support/fake_backend.dart';
import 'package:yemtrip/main.dart';
import 'package:yemtrip/widgets/places_map.dart';

class _FakeGeolocator extends GeolocatorPlatform with MockPlatformInterfaceMixin {
  _FakeGeolocator({required this.grant});
  final bool grant;
  int requests = 0;

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async => LocationPermission.denied;

  @override
  Future<LocationPermission> requestPermission() async {
    requests++;
    return grant ? LocationPermission.whileInUse : LocationPermission.denied;
  }

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) async => Position(
        latitude: 14.5425,
        longitude: 49.1242,
        timestamp: DateTime(2026),
        accuracy: 5,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      );
}

Future<void> _openMap(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  appRouter.go('/map?locate=1'); // same route as the top-bar location icon
  await tester.pumpWidget(YemtripApp(state: testState()));
  await tester.runAsync(GoogleFonts.pendingFonts);
  await tester.pumpAndSettle();
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  testWidgets('refused permission shows a friendly Arabic message', (tester) async {
    final fake = _FakeGeolocator(grant: false);
    GeolocatorPlatform.instance = fake;
    await _openMap(tester);
    expect(fake.requests, 1, reason: 'the permission prompt must be requested');
    expect(find.text('لم نتمكن من تحديد موقعك'), findsOneWidget);
    expect(find.textContaining('لا بأس! لم تسمح لنا بالوصول إلى موقعك'), findsOneWidget);
    expect(find.byType(UserLocationDot), findsNothing);
    await tester.tap(find.text('حسنًا'));
    await tester.pumpAndSettle();
    expect(find.text('لم نتمكن من تحديد موقعك'), findsNothing);
  });

  testWidgets('granted permission centers the map with a "you are here" marker', (tester) async {
    GeolocatorPlatform.instance = _FakeGeolocator(grant: true);
    await _openMap(tester);
    expect(find.byType(UserLocationDot), findsOneWidget);
    expect(find.text('أنت هنا 📍'), findsOneWidget);
  });
}
