import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../data/app_state.dart';
import '../../widgets/buttons.dart';
import '../../widgets/yemtrip_logo.dart';

/// Where the activation email's button lands (`/#/activated`). Supabase has
/// already confirmed the account in the database before it redirects here,
/// so this page only reports the result; it decides nothing.
/// [error] = Supabase's `error_code` (e.g. `otp_expired`) when the link failed.
class ActivatedScreen extends StatelessWidget {
  const ActivatedScreen({super.key, this.error});
  final String? error;

  /// The error code from the route, or from the page URL's query
  /// (`?error_code=` — how Supabase reports some failures).
  static String? errorFrom(String? routeError, Uri base) {
    final e = routeError ?? base.queryParameters['error_code'] ?? base.queryParameters['error'];
    return (e == null || e.isEmpty) ? null : e;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final failed = error != null;
    final signedIn = state.isSignedIn;
    final color = failed ? AppColors.danger : context.palette.primaryDark;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.auth, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: YemtripLogo(size: 120, showWordmark: true)),
                  const SizedBox(height: 32),
                  Center(
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
                      child: Icon(
                        failed ? Icons.link_off_rounded : Icons.check_circle_rounded,
                        size: 56,
                        color: color,
                        semanticLabel: context.tr(failed ? 'activation_failed_title' : 'activated_title'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    context.tr(failed ? 'activation_failed_title' : 'activated_title'),
                    textAlign: TextAlign.center,
                    style: context.text.sectionTitle,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    context.tr(failed
                        ? 'activation_failed_body'
                        : signedIn
                            ? 'activated_body_in'
                            : 'activated_body_out'),
                    textAlign: TextAlign.center,
                    style: context.text.paragraph,
                  ),
                  const SizedBox(height: 32),
                  PrimaryButton(
                    label: context.tr(failed ? 'login' : 'start_exploring'),
                    icon: failed ? null : Icons.travel_explore_rounded,
                    bold: true,
                    onPressed: () => context.go(signedIn ? '/home' : '/login'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
