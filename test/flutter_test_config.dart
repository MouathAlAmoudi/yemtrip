import 'dart:async';

import 'package:yemtrip/core/router/app_router.dart';

/// Runs before every test file. The app's on-demand parts (deferred imports:
/// chat, trips, map, profile) are loaded here, in real async: inside widget
/// tests (fake async) `loadLibrary()` would never finish.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  await loadAppParts();
  await testMain();
}
