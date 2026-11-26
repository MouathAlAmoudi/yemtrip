import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_strings.dart';
import '../core/router/access.dart';
import '../core/theme/app_theme.dart';
import '../data/app_state.dart';
import 'buttons.dart';

/// True when signed in. Otherwise shows the "create an account" sheet and
/// returns false. [target] is where to go after signing in (default: the
/// current page). This only guides the user: the server refuses these
/// features without a signed-in user anyway.
bool requireAccount(BuildContext context, {String? target}) {
  if (AppScope.read(context).isSignedIn) return true;
  final back = target ?? GoRouter.of(context).routerDelegate.currentConfiguration.uri.toString();
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => AccountRequiredSheet(returnTo: back),
  );
  return false;
}

class AccountRequiredSheet extends StatelessWidget {
  const AccountRequiredSheet({super.key, required this.returnTo});
  final String returnTo;

  @override
  Widget build(BuildContext context) {
    void open(String page) {
      final router = GoRouter.of(context);
      Navigator.pop(context);
      router.push(authPath(page, from: returnTo));
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.page, 24, AppSpacing.page, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(color: context.palette.primary.withValues(alpha: 0.12), shape: BoxShape.circle),
                child: Icon(Icons.lock_person_outlined, size: 36, color: context.palette.primaryDark),
              ),
            ),
            const SizedBox(height: 16),
            Text(context.tr('guest_need_account'), textAlign: TextAlign.center, style: context.text.cardTitle),
            const SizedBox(height: 6),
            Text(context.tr('guest_need_account_body'), textAlign: TextAlign.center, style: context.text.cardLocation),
            const SizedBox(height: 24),
            PrimaryButton(label: context.tr('signup'), onPressed: () => open('/signup')),
            const SizedBox(height: 12),
            OutlineAppButton(label: context.tr('login'), onPressed: () => open('/login')),
          ],
        ),
      ),
    );
  }
}

/// Opens [path] when signed in; otherwise shows the account sheet and, after
/// signing in, goes to [path].
void pushWithAccount(BuildContext context, String path) {
  if (requireAccount(context, target: path)) context.push(path);
}
