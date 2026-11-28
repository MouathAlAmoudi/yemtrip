import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'data/app_state.dart';
import 'data/supabase_backend.dart';

/// Read from .env at build time: run with `--dart-define-from-file=.env`.
const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabaseKey = String.fromEnvironment('SUPABASE_ANON_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Fonts are bundled in assets/google_fonts so the app works offline.
  GoogleFonts.config.allowRuntimeFetching = false;
  // Saved settings (theme mode) survive app restarts.
  final prefs = await SharedPreferences.getInstance();
  if (_supabaseUrl.isEmpty || _supabaseKey.isEmpty) {
    runApp(const _MissingConfigApp());
    return;
  }
  // Restores the saved session, so a signed-in user goes straight to Home.
  await Supabase.initialize(url: _supabaseUrl, publishableKey: _supabaseKey);
  final state = AppState(prefs: prefs, backend: SupabaseBackend(Supabase.instance.client));
  state.loadContent(); // screens show a spinner until the data arrives
  runApp(YemtripApp(state: state));
  // Chat, trips, map and profile are separate on-demand parts on the web: load
  // them quietly a few seconds after the first frame, so opening them is instant.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    Future<void>.delayed(const Duration(seconds: 6), prefetchAppParts);
  });
}

/// Shown when the app was started without the Supabase keys.
class _MissingConfigApp extends StatelessWidget {
  const _MissingConfigApp();

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: SelectableText(
              'مفاتيح Supabase غير موجودة.\nشغّل التطبيق هكذا:\n\n'
              'flutter run -d chrome --dart-define-from-file=.env\n\n'
              'Supabase keys are missing. Run the app with --dart-define-from-file=.env',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

class YemtripApp extends StatelessWidget {
  const YemtripApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: ListenableBuilder(
        listenable: state,
        builder: (context, _) => MaterialApp.router(
          title: 'YEMTRIP',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: state.themeMode,
          routerConfig: appRouter,
          // Arabic first (RTL), English toggle in onboarding/login/settings.
          locale: state.locale,
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          // Keep the mobile layout readable on wide browser windows.
          builder: (context, child) => ColoredBox(
            color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF070B0C) : const Color(0xFFE9EEED),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
