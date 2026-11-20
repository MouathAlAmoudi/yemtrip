import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Theme-dependent colors. Light = exact Figma tokens; dark = built on the
/// brand colors (#00A8A8 green, #564140 brown, #F7FBFC white).
/// Read with `context.palette` so widgets repaint when the theme changes.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.isDark,
    required this.primary,
    required this.primaryDark,
    required this.onPrimary,
    required this.cityHighlight,
    required this.logoTeal,
    required this.planCard,
    required this.badge,
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.black,
    required this.ink,
    required this.textPrimary,
    required this.textCard,
    required this.textSecondary,
    required this.textDisabled,
    required this.textMuted,
    required this.textReviews,
    required this.profileText,
    required this.chatBody,
    required this.hint,
    required this.checkbox,
    required this.border,
    required this.navInactive,
    required this.socialBg,
    required this.menuIcon,
    required this.avatarRing,
    required this.headerGradient,
    required this.cardBorder,
  });

  final bool isDark;
  final Color primary;
  final Color primaryDark; // prices, links
  final Color onPrimary; // text/icons on primary buttons
  final Color cityHighlight;
  final Color logoTeal;
  final Color planCard;
  final Color badge;
  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color black; // strongest text (titles)
  final Color ink;
  final Color textPrimary;
  final Color textCard;
  final Color textSecondary;
  final Color textDisabled;
  final Color textMuted;
  final Color textReviews;
  final Color profileText;
  final Color chatBody;
  final Color hint;
  final Color checkbox;
  final Color border;
  final Color navInactive;
  final Color socialBg;
  final Color menuIcon;
  final Color avatarRing;
  final Gradient headerGradient;

  /// Thin 1px outline that keeps cards visible (the app has no shadows).
  final Color cardBorder;
  Border get cardOutline => Border.all(color: cardBorder, width: 1);

  static const light = AppPalette(
    isDark: false,
    primary: AppColors.primary,
    primaryDark: AppColors.primaryDark,
    onPrimary: AppColors.black,
    cityHighlight: AppColors.cityHighlight,
    logoTeal: AppColors.logoTeal,
    planCard: AppColors.planCard,
    badge: AppColors.badge,
    background: AppColors.background,
    surface: AppColors.surface,
    surfaceAlt: AppColors.surfaceAlt,
    black: AppColors.black,
    ink: AppColors.ink,
    textPrimary: AppColors.textPrimary,
    textCard: AppColors.textCard,
    textSecondary: AppColors.textSecondary,
    textDisabled: AppColors.textDisabled,
    textMuted: AppColors.textMuted,
    textReviews: AppColors.textReviews,
    profileText: AppColors.profileText,
    chatBody: AppColors.chatBody,
    hint: AppColors.hint,
    checkbox: AppColors.checkbox,
    border: AppColors.border,
    navInactive: AppColors.navInactive,
    socialBg: AppColors.socialBg,
    menuIcon: AppColors.menuIcon,
    avatarRing: AppColors.avatarRing,
    headerGradient: AppColors.headerGradient,
    cardBorder: AppColors.cardBorder,
  );

  // Brand colors used in dark mode.
  static const brandGreen = Color(0xFF00A8A8);
  static const brandBrown = Color(0xFF564140);
  static const brandWhite = Color(0xFFF7FBFC);


  static const dark = AppPalette(
    isDark: true,
    primary: brandGreen,
    primaryDark: Color(0xFF3CC8C8), // lighter green so prices stay readable on dark
    onPrimary: Color(0xFF041414),
    cityHighlight: Color(0xFF3CC8C8),
    logoTeal: Color(0xFF3CC8C8),
    planCard: Color(0xFF0C4A4A),
    badge: Color(0xFF7A5A58), // brand brown, lifted for contrast
    background: Color(0xFF0D1415),
    surface: Color(0xFF162021),
    surfaceAlt: Color(0xFF131C1D),
    black: brandWhite,
    ink: Color(0xFFE6EEEF),
    textPrimary: Color(0xFFEAF2F3),
    textCard: Color(0xFFE2EBEC),
    textSecondary: Color(0xFFA7B6B7),
    textDisabled: Color(0xFF6E7D7E),
    textMuted: Color(0xFF8C9A9B),
    textReviews: Color(0xFF8C9A9B),
    profileText: Color(0xFFE2EBEC),
    chatBody: Color(0xFF8FA6A3),
    hint: Color(0xFF7E8D8E),
    checkbox: Color(0xFF5D6C6D),
    border: Color(0xFF2B393A),
    navInactive: Color(0xFF6F8684),
    socialBg: Color(0xFF223031),
    menuIcon: Color(0xFF6E7D7E),
    avatarRing: Color(0xFF3B4A4B),
    headerGradient: LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [Color(0xFF062F2F), brandGreen],
    ),
    cardBorder: Color(0xFF2A3536),
  );

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(covariant AppPalette? other, double t) => (other == null || t < 0.5) ? this : other;
}

extension PaletteX on BuildContext {
  AppPalette get palette => Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}
