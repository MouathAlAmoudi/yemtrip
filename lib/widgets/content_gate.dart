import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_strings.dart';
import '../core/theme/app_theme.dart';
import '../data/app_state.dart';
import 'buttons.dart';

/// Shows [child] once the content is loaded from Supabase; until then a
/// spinner, or a friendly error with a retry button.
class ContentGate extends StatelessWidget {
  const ContentGate({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    if (state.hasContent) return child;
    final failed = state.contentFailed && !state.loadingContent;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (failed)
                Icon(Icons.wifi_off_rounded, size: 48, color: context.palette.hint)
              else
                CircularProgressIndicator(color: context.palette.primary),
              const SizedBox(height: 20),
              Text(context.tr(failed ? 'content_failed' : 'loading_content'),
                  textAlign: TextAlign.center, style: context.text.paragraph),
              if (failed) ...[
                const SizedBox(height: 20),
                PrimaryButton(label: context.tr('retry'), onPressed: state.loadContent),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
