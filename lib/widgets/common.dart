import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_strings.dart';
import '../core/theme/app_theme.dart';
import 'app_icon.dart';
import 'app_top_bar.dart';

/// "معالم مميزة في المكلا" (24/700) + optional "عرض الكل".
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.onSeeAll});
  final String title;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
      child: Row(
        children: [
          Expanded(child: Text(title, style: context.text.sectionTitle)),
          if (onSeeAll != null)
            TextButton(
              onPressed: onSeeAll,
              style: TextButton.styleFrom(foregroundColor: context.palette.primaryDark, textStyle: context.text.mediumButton),
              child: Text(context.tr('see_all')),
            ),
        ],
      ),
    );
  }
}

/// Figma account row: 342x56 white, radius 8, 30pt icon, 16/500 label, 7x11 chevron.
class MenuTile extends StatelessWidget {
  const MenuTile({super.key, required this.icon, required this.label, this.onTap, this.trailing, this.badge});

  /// Either an [IconData] or an svg asset path (String).
  final Object icon;
  final String label;
  final VoidCallback? onTap;
  final Widget? trailing;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final iconWidget = icon is String
        ? AppIcon(icon as String, size: 30)
        : Icon(icon as IconData, size: 30, color: context.palette.menuIcon);
    return Material(
      color: context.palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: context.palette.cardBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsetsDirectional.only(start: 16, end: 19),
          child: Row(
            children: [
              iconWidget,
              const SizedBox(width: 8),
              Expanded(child: Text(label, style: context.text.menuLabel)),
              if (badge != null)
                Container(
                  margin: const EdgeInsetsDirectional.only(end: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 1),
                  decoration: BoxDecoration(
                      color: context.palette.primary.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
                  child: Text(badge!, style: context.text.homePrice.copyWith(color: context.palette.primaryDark)),
                ),
              trailing ?? AppIcon(AppIcons.chevronEnd, width: 7, height: 11, mirror: true, color: context.palette.profileText),
            ],
          ),
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.body, this.action});
  final IconData icon;
  final String title;
  final String? body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(color: context.palette.primary.withValues(alpha: 0.12), shape: BoxShape.circle),
              child: Icon(icon, size: 42, color: context.palette.primaryDark),
            ),
            const SizedBox(height: 18),
            Text(title, textAlign: TextAlign.center, style: context.text.cardTitle),
            if (body != null) ...[
              const SizedBox(height: 6),
              Text(body!, textAlign: TextAlign.center, style: context.text.cardLocation),
            ],
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}

/// Secondary screens: same white bar as the main tabs, with a back arrow.
class SimpleBar extends StatelessWidget implements PreferredSizeWidget {
  const SimpleBar({super.key, required this.title, this.actions, this.fallback = '/home'});
  final String title;
  final List<Widget>? actions;
  final String fallback;

  @override
  Size get preferredSize => const Size.fromHeight(AppTopBar.height);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: context.palette.surface),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: AppTopBar.height,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: AppSpacing.page, end: 12, top: 13),
            child: Row(
              children: [
                BackArrowButton(fallback: fallback),
                const SizedBox(width: 12),
                Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.pageTitle)),
                ...?actions,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
