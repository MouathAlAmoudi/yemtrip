import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yemtrip/core/router/app_router.dart';
import 'support/fake_backend.dart';
import 'package:yemtrip/main.dart';

/// Opens every screen at phone size in Arabic and English and fails on any
/// layout overflow or exception.
const _publicRoutes = {'/onboarding', '/login', '/signup'};

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  // Onboarding/login/signup are only reachable when signed out.
  const routes = [
    '/onboarding',
    '/login',
    '/signup',
    '/home',
    '/landmarks',
    '/hotels',
    '/events',
    '/account',
    '/place/socotra',
    '/place/hotel_nesto',
    '/place/event_comedy',
    '/chat',
    '/chat?q=hello',
    '/search',
    '/map',
    '/plan-trip',
    '/plan-trip?city=mukalla&place=ghuwaizi',
    '/my-trips',
    '/trip/t1',
    '/chat?draft=hi',
    '/favorites',
    '/settings',
    '/profile',
    '/user/u2',
    '/activated',
  ];

  for (final arabic in [true, false]) {
    for (final route in routes) {
      testWidgets('${arabic ? 'AR' : 'EN'} $route', (tester) async {
        tester.view.physicalSize = const Size(390 * 3, 844 * 3);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);

        final state = testState(signedIn: !_publicRoutes.contains(route));
        if (!arabic) state.toggleLanguage();
        // The router is a global singleton: navigate before building so the
        // previous test's screen is never rendered here.
        appRouter.go(route);
        await tester.pumpWidget(YemtripApp(state: state));
        await tester.runAsync(GoogleFonts.pendingFonts); // wait for bundled fonts
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 2)); // let the chat's fake reply arrive
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        // Tear down inside the test so no font-reload frame is left scheduled.
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      });
    }
  }

  testWidgets('trip details shows the plan and the agents timeline', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final state = testState();
    appRouter.go('/trip/t1');
    await tester.pumpWidget(YemtripApp(state: state));
    await tester.runAsync(GoogleFonts.pendingFonts);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('رحلة إلى'), findsWidgets);
    // Open the timeline (scroll down to it first).
    final header = find.text('كيف اشتغل الوكلاء');
    await tester.scrollUntilVisible(header, 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(header);
    await tester.pumpAndSettle();
    expect(find.text('جولة مراجعة 1'), findsOneWidget);
    expect(find.text('ما الذي تغيّر'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
