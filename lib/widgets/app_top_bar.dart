import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import 'app_icon.dart';
import 'yemtrip_logo.dart';
import 'account_gate.dart';

/// Figma "الشريط العلوي للرئيسية": white, 68pt below the status bar,
/// title 24/600 on the start side, 24pt icons (AI, search, map) 8pt apart on the end side.
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar({
    super.key,
    this.title,
    this.titleWidget,
    this.showSearch = true,
    this.showMap = true,
    this.showAi = true,
    this.leading,
    this.showLogo = true,
  });

  final String? title;
  final Widget? titleWidget;
  final bool showSearch;
  final bool showMap;
  final bool showAi;
  final Widget? leading;

  /// Small YemTrip logo before the title (main tabs; hidden when [leading] is set).
  final bool showLogo;

  static const height = 68.0;

  @override
  Size get preferredSize => const Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    final icons = <Widget>[
      if (showAi) _BarIcon(onTap: () => pushWithAccount(context, '/chat'), asset: AppIcons.topAi),
      if (showSearch) _BarIcon(onTap: () => context.push('/search'), asset: AppIcons.topSearch),
      if (showMap) _BarIcon(onTap: () => context.push('/map?locate=1'), asset: AppIcons.topMap),
    ];
    return Container(
      decoration: BoxDecoration(color: context.palette.surface),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: height,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: AppSpacing.page, end: AppSpacing.page, top: 13),
            child: Row(
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 8)]
                else if (showLogo) ...[const YemtripLogo(size: 32), const SizedBox(width: 10)],
                Expanded(
                  child: titleWidget ??
                      Text(title ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.pageTitle),
                ),
                for (var i = 0; i < icons.length; i++) ...[if (i > 0) const SizedBox(width: 8), icons[i]],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BarIcon extends StatelessWidget {
  const _BarIcon({required this.asset, required this.onTap});
  final String asset;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) =>
      InkResponse(onTap: onTap, radius: 22, child: AppIcon(asset, color: context.palette.black));
}

/// Back arrow from Figma (points right in RTL, mirrored in LTR).
class BackArrowButton extends StatelessWidget {
  const BackArrowButton({super.key, this.color, this.fallback = '/home'});
  final Color? color;
  final String fallback;

  @override
  Widget build(BuildContext context) => InkResponse(
        radius: 22,
        onTap: () => context.canPop() ? context.pop() : context.go(fallback),
        child: AppIcon(AppIcons.backArrow, color: color ?? context.palette.black, mirror: true),
      );
}

/// The YEMAI icon (speech bubble with "AI") from Figma.
class AiIcon extends StatelessWidget {
  const AiIcon({super.key, this.size = 24, this.color});
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => AppIcon(AppIcons.topAi, size: size, color: color ?? context.palette.black);
}
