/// Which routes need an account, and where to return after signing in.
library;

/// Onboarding, login and sign-up: only for signed-out users.
const publicPaths = {'/onboarding', '/login', '/signup'};

/// What a guest (no account) may open: browsing, details (with reviews),
/// public profiles, map, search, settings.
bool guestCanOpen(String path) =>
    const {'/home', '/landmarks', '/hotels', '/events', '/account', '/search', '/map', '/settings'}.contains(path) ||
    path.startsWith('/place/') ||
    path.startsWith('/user/');

/// A safe in-app path to go back to after login/sign-up, or null.
/// Refuses anything that is not a plain app path (no "//host", no scheme,
/// no login pages) so the link can never send the user elsewhere.
String? safeReturnPath(String? from) {
  if (from == null || from.isEmpty || from.length > 500) return null;
  if (!from.startsWith('/') || from.startsWith('//') || from.contains(r'\') || from.contains('://')) return null;
  final path = Uri.tryParse(from)?.path;
  if (path == null || publicPaths.contains(path)) return null;
  return from;
}

/// `/login` or `/signup` with `?from=` when there is somewhere to return to.
String authPath(String page, {String? from}) {
  final back = safeReturnPath(from);
  return back == null ? page : Uri(path: page, queryParameters: {'from': back}).toString();
}
