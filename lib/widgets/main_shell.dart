import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_strings.dart';
import '../core/theme/app_theme.dart';
import 'app_icon.dart';

/// Figma "Navigation / Bottom Tab Bar View": white, top radius 15,
/// 48pt tabs (24pt icon + 11/600 label, 8pt gap), 36pt side padding.
/// Active tab black, inactive #9CABA8.
class MainShell extends StatelessWidget {
  const MainShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  static const _items = [
    (AppIcons.navHome, 'nav_home'),
    (AppIcons.navLandmarks, 'nav_landmarks'),
    (AppIcons.navHotels, 'nav_hotels'),
    (AppIcons.navEvents, 'nav_events'),
    (AppIcons.navAccount, 'nav_account'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      extendBody: true,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: context.palette.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.nav)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(36, 8, 36, 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < _items.length; i++)
                  _NavItem(
                    icon: _items[i].$1,
                    label: context.tr(_items[i].$2),
                    selected: shell.currentIndex == i,
                    onTap: () => shell.goBranch(i, initialLocation: i == shell.currentIndex),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.icon, required this.label, required this.selected, required this.onTap});
  final String icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? context.palette.black : context.palette.navInactive;
    return InkResponse(
      onTap: onTap,
      radius: 32,
      child: SizedBox(
        width: 56,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(icon, color: color),
            const SizedBox(height: 2),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.visible,
                softWrap: false,
                style: context.text.navLabel.copyWith(color: color)),
          ],
        ),
      ),
    );
  }
}
