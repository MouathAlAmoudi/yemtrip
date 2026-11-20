import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';
import 'package:yemtrip/core/maps/maps_link.dart';
import 'package:yemtrip/core/router/app_router.dart';
import 'support/fake_backend.dart';
import 'support/fixtures.dart';
import 'package:yemtrip/main.dart';

class _FakeLauncher extends UrlLauncherPlatform with MockPlatformInterfaceMixin {
  final launched = <String>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> canLaunch(String url) async => true;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launched.add(url);
    return true;
  }
}

Future<void> _open(WidgetTester tester, String route) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  appRouter.go(route);
  await tester.pumpWidget(YemtripApp(state: testState()));
  await tester.runAsync(GoogleFonts.pendingFonts);
  await tester.pumpAndSettle();
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  test('every place and city has real coordinates inside Yemen', () {
    // Yemen incl. Socotra: lat 12–19 N, lng 42–54.6 E.
    for (final p in places) {
      expect(p.lat, inInclusiveRange(12.0, 19.0), reason: p.id);
      expect(p.lng, inInclusiveRange(42.0, 54.6), reason: p.id);
    }
    for (final c in cities) {
      expect(c.lat, inInclusiveRange(12.0, 19.0), reason: c.id);
      expect(c.lng, inInclusiveRange(42.0, 54.6), reason: c.id);
    }
  });

  test('Google Maps link uses the exact api=1 search format', () {
    expect(googleMapsUri(14.55838, 49.13646).toString(),
        'https://www.google.com/maps/search/?api=1&query=14.55838,49.13646');
  });

  testWidgets('tapping the details location opens Google Maps at the place', (tester) async {
    final fake = _FakeLauncher();
    UrlLauncherPlatform.instance = fake;
    await _open(tester, '/place/ghuwaizi');
    await tester.tap(find.text('المكلا، الغويزي'));
    await tester.pumpAndSettle();
    expect(fake.launched, ['https://www.google.com/maps/search/?api=1&query=14.55838,49.13646']);
  });

  testWidgets('tapping a card location opens Google Maps', (tester) async {
    final fake = _FakeLauncher();
    UrlLauncherPlatform.instance = fake;
    await _open(tester, '/hotels');
    await tester.tap(find.text('المكلا - شارع الستين'));
    await tester.pumpAndSettle();
    expect(fake.launched, ['https://www.google.com/maps/search/?api=1&query=14.52126,49.08868']);
  });
}
