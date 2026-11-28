import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_strings.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import 'app_icon.dart';

/// Figma "زر": teal, 49pt high, radius 14, black 16/600 label.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.height = 49,
    this.radius = AppRadius.button,
    this.bold = false,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;
  final double radius;
  final bool bold;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius)),
      child: FilledButton(
        onPressed: loading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: context.palette.primary,
          disabledBackgroundColor: context.palette.primary.withValues(alpha: 0.6),
          foregroundColor: context.palette.black,
          minimumSize: Size.fromHeight(height),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
          textStyle: bold ? context.text.buttonBold : context.text.button,
        ),
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
                  Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1))),
                ],
              ),
      ),
    );
  }
}

/// Figma white "زر" with #E8E8E8 stroke (إنشاء حساب on login, خروج on account).
class OutlineAppButton extends StatelessWidget {
  const OutlineAppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.height = 51,
    this.radius = AppRadius.button,
    this.color,
    this.borderColor,
    this.background,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;
  final double radius;
  final Color? color;
  final Color? borderColor;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: Size.fromHeight(height),
        backgroundColor: background ?? context.palette.surface,
        foregroundColor: color ?? context.palette.black,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        side: BorderSide(color: borderColor ?? context.palette.border, width: 1),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
        textStyle: context.text.button,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1))),
        ],
      ),
    );
  }
}

/// Small teal button inside home cards ("عرض التفاصيل").
/// Compact: 105x37 with 10pt label (events/hotels). Wide: 36.6 high with 12pt label (landmarks).
class PillButton extends StatelessWidget {
  const PillButton({super.key, required this.label, required this.onPressed, this.wide = false, this.icon});

  final String label;
  final VoidCallback? onPressed;
  final bool wide;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: context.palette.primary,
        foregroundColor: context.palette.black,
        minimumSize: Size(wide ? double.infinity : 105, wide ? 36.6 : 37),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
        textStyle: wide ? context.text.mediumButton : context.text.smallButton,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 16), const SizedBox(width: 6)],
          Text(label),
        ],
      ),
    );
  }
}

/// White 44pt circle used on the details hero (back / favorite).
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({super.key, required this.child, required this.onPressed, this.size = 44});

  final Widget child;
  final VoidCallback onPressed;
  final double size;

  /// Icons on this circle: it stays white in both themes, so they use the
  /// light theme's dark text color (never `palette.black`, which is white in dark mode).
  static const iconColor = AppColors.black;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: SizedBox(
          width: size,
          height: size,
          child: Center(child: child),
        ),
      ),
    );
  }
}

/// Facebook / Google / Instagram (42pt, exported from Figma), 50pt apart.
class SocialButtons extends StatelessWidget {
  const SocialButtons({super.key});

  @override
  Widget build(BuildContext context) {
    Widget item(String asset) => InkWell(
      customBorder: const CircleBorder(),
      onTap: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('soon')))),
      child: AppIcon(asset, size: 42),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      textDirection: TextDirection.ltr,
      children: [
        item(AppIcons.facebook),
        const SizedBox(width: 50),
        item(AppIcons.google),
        const SizedBox(width: 50),
        item(AppIcons.instagram),
      ],
    );
  }
}
