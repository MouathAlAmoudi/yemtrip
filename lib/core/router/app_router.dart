import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/app_state.dart';
import '../../data/models.dart';
import '../../features/account/account_screens.dart';
import '../../features/auth/auth_screens.dart';
import '../../features/chat/chat_screen.dart';
import '../../features/details/place_details_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/landmarks/place_list_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/map/map_screen.dart';
import '../../features/search/search_screen.dart';
import '../../features/trips/trip_screens.dart';
import '../../widgets/content_gate.dart';
import '../../widgets/main_shell.dart';

const _publicPaths = {'/onboarding', '/login', '/signup'};

/// Signed-in users skip onboarding/login; everything else needs an account.
String? _authRedirect(BuildContext context, GoRouterState s) {
  final state = AppScope.maybeRead(context);
  if (state == null) return null;
  final isPublic = _publicPaths.contains(s.matchedLocation);
  if (state.isSignedIn && isPublic) return '/home';
  if (!state.isSignedIn && !isPublic) return '/login';
  return null;
}

/// Screens that show places wait for the content from Supabase.
Widget _gated(Widget child) => ContentGate(child: child);

final appRouter = GoRouter(
  initialLocation: '/onboarding',
  redirect: _authRedirect,
  routes: [
    GoRoute(path: '/', redirect: (_, _) => '/onboarding'),
    GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
    GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
    GoRoute(path: '/signup', builder: (_, _) => const SignupScreen()),

    // Bottom navigation tabs
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => _gated(MainShell(shell: shell)),
      branches: [
        StatefulShellBranch(routes: [GoRoute(path: '/home', builder: (_, _) => const HomeScreen())]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/landmarks', builder: (_, _) => const PlaceListScreen(type: PlaceType.landmark)),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/hotels', builder: (_, _) => const PlaceListScreen(type: PlaceType.hotel)),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/events', builder: (_, _) => const PlaceListScreen(type: PlaceType.event)),
        ]),
        StatefulShellBranch(routes: [GoRoute(path: '/account', builder: (_, _) => const AccountScreen())]),
      ],
    ),

    // Full-screen pages
    GoRoute(
      path: '/place/:id',
      builder: (_, s) => _gated(PlaceDetailsScreen(placeId: s.pathParameters['id']!)),
    ),
    GoRoute(
      path: '/chat',
      builder: (_, s) => _gated(ChatScreen(
        initialPrompt: s.uri.queryParameters['q'],
        draft: s.uri.queryParameters['draft'],
      )),
    ),
    GoRoute(path: '/search', builder: (_, _) => _gated(const SearchScreen())),
    GoRoute(
      path: '/map',
      builder: (_, s) => _gated(MapScreen(
        focusId: s.uri.queryParameters['focus'],
        locate: s.uri.queryParameters['locate'] == '1',
      )),
    ),
    GoRoute(
      path: '/plan-trip',
      builder: (_, s) => _gated(PlanTripScreen(
        cityId: s.uri.queryParameters['city'],
        placeId: s.uri.queryParameters['place'],
      )),
    ),
    GoRoute(path: '/my-trips', builder: (_, _) => _gated(const MyTripsScreen())),
    GoRoute(path: '/trip/:id', builder: (_, s) => _gated(TripDetailsScreen(planId: s.pathParameters['id']!))),
    GoRoute(path: '/favorites', builder: (_, _) => _gated(const FavoritesScreen())),
    GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
  ],
  errorBuilder: (_, _) => const Scaffold(body: Center(child: Text('404'))),
);
