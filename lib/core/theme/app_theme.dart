import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

export 'app_palette.dart';

/// Corner radii from Figma.
abstract final class AppRadius {
  static const card = 8.0; // list cards, account tiles, plan inner card, badges
  static const tile = 10.0; // destination tiles, plan buttons
  static const button = 14.0; // main buttons
  static const field = 14.8; // text fields
  static const big = 16.0; // home cards, plan card
  static const gallery = 18.0;
  static const map = 20.0;
  static const chip = 24.0; // filter chips, chat composer
  static const hero = 33.0; // details hero image
  static const nav = 15.0; // bottom nav top corners
  static const sheet = 24.0;
}

/// Spacing from Figma (390pt-wide frames).
abstract final class AppSpacing {
  static const page = 24.0; // side padding on most screens
  static const auth = 37.0; // side padding on login/signup
  static const onboarding = 30.0;
  static const cardGap = 16.0;
}

/// Figma text styles. Figma uses "IBM Plex Sans"; its Arabic companion
/// "IBM Plex Sans Arabic" renders the same Latin glyphs plus Arabic.
/// Urbanist is used for the wordmark and a few numbers. Avenir / Open Sans
/// (rating numbers) are not free fonts, so IBM Plex is used there.
abstract final class AppText {
  static TextStyle plex(double size, FontWeight w, {double? lh, double ls = 0, Color? color}) =>
      GoogleFonts.ibmPlexSansArabic(
        fontSize: size,
        fontWeight: w,
        height: lh == null ? null : lh / size,
        letterSpacing: ls,
        color: color,
      );

  static TextStyle urbanist(double size, FontWeight w, {double? lh, double ls = 0, Color? color}) =>
      GoogleFonts.urbanist(
        fontSize: size,
        fontWeight: w,
        height: lh == null ? null : lh / size,
        letterSpacing: ls,
        color: color,
      );
}

/// Figma text styles, resolved for the current theme (light or dark).
/// Use `context.text.cardTitle` etc.
class AppTextStyles {
  AppTextStyles(this.p);
  final AppPalette p;

  // Bars & headings
  late final pageTitle = AppText.plex(24, FontWeight.w600, lh: 31.2, ls: 0.2, color: p.black);
  late final sectionTitle = AppText.plex(24, FontWeight.w700, lh: 31.2, ls: 0.2, color: p.black);
  late final detailSection = AppText.plex(19, FontWeight.w700, lh: 24.7, ls: -0.19, color: p.black);
  late final navLabel = AppText.plex(11, FontWeight.w600, lh: 14.3, ls: 0.2, color: p.black);

  // Home
  late final welcome = AppText.plex(20, FontWeight.w500, lh: 24, ls: 0.38, color: p.black);
  late final cityName = AppText.plex(48, FontWeight.w600, lh: 56, ls: 0.38, color: p.cityHighlight);
  late final tileLabel = AppText.plex(12, FontWeight.w500, lh: 15.6, color: p.black);

  // Cards
  late final cardTitle = AppText.plex(16, FontWeight.w600, lh: 24, color: p.textPrimary);
  late final cardLocation = AppText.plex(12, FontWeight.w500, lh: 16, color: p.textSecondary);
  late final price = AppText.plex(14, FontWeight.w700, lh: 19, color: p.primaryDark);
  late final rating = AppText.plex(14, FontWeight.w500, lh: 22, color: p.textDisabled);
  late final homeCardTitle = AppText.plex(16, FontWeight.w600, lh: 24, color: p.textCard);
  late final homeCardAddress = AppText.plex(10, FontWeight.w400, lh: 14, color: p.textCard);
  late final homeCardAddressLg = AppText.plex(12, FontWeight.w500, lh: 14, color: p.textCard);
  late final homeScore = AppText.plex(14, FontWeight.w700, lh: 16, color: p.textCard);
  late final homeReviews = AppText.plex(12, FontWeight.w500, lh: 14, color: p.textReviews);
  late final homePrice = AppText.plex(12, FontWeight.w600, lh: 15.6, ls: 0.24, color: p.black);
  late final smallButton = AppText.plex(10, FontWeight.w600, lh: 13, ls: 0.2, color: p.black);
  late final mediumButton = AppText.plex(12, FontWeight.w600, lh: 15.6, ls: 0.24, color: p.black);
  late final chip = AppText.plex(12, FontWeight.w400, lh: 21, ls: -0.32, color: p.black);

  // Buttons & forms
  late final button = AppText.plex(16, FontWeight.w600, lh: 20.8, ls: 0.32, color: p.black);
  late final buttonBold = AppText.plex(16, FontWeight.w700, lh: 20.8, ls: 0.32, color: p.black);
  late final fieldLabel = AppText.plex(11.85, FontWeight.w500, lh: 24.7, ls: 0.12, color: p.hint);
  late final fieldValue = AppText.plex(13.82, FontWeight.w400, lh: 23.7, ls: 0.14, color: p.ink);
  late final checkLabel = AppText.plex(13, FontWeight.w600, lh: 26, ls: 0.52, color: p.checkbox);
  late final wordmark = AppText.urbanist(24, FontWeight.w700, lh: 26, ls: 0.24, color: p.logoTeal);

  // Onboarding
  late final onbTitle = AppText.plex(46, FontWeight.w700, lh: 57, ls: 1.84, color: Colors.white);
  late final onbBody = AppText.plex(16, FontWeight.w400, lh: 26, ls: 0.32, color: Colors.white);

  // Details
  late final heroTitle = AppText.plex(31, FontWeight.w600, lh: 39, ls: 0.31, color: Colors.white);
  late final heroLocation = AppText.plex(15.6, FontWeight.w500, lh: 24, ls: 0.16, color: Colors.white);
  late final paragraph = AppText.plex(12, FontWeight.w500, lh: 25.9, ls: 0.12, color: p.black);
  late final reviewName = AppText.plex(14, FontWeight.w600, lh: 20, ls: 0.2, color: p.ink);
  late final reviewText = AppText.plex(12, FontWeight.w400, lh: 20, ls: 0.2, color: p.ink);
  late final reviewDate = AppText.plex(12, FontWeight.w400, lh: 15.6, ls: 0.2, color: p.textMuted);
  late final detailsPrice = AppText.plex(16.57, FontWeight.w600, lh: 26.9, ls: 0.17, color: p.black);
  late final detailsPer = AppText.plex(12.4, FontWeight.w400, lh: 22.8, ls: 0.12, color: p.textMuted);
  late final galleryMore = AppText.urbanist(24, FontWeight.w600, lh: 25, ls: 0.24, color: Colors.white);
  late final ratingBig = AppText.urbanist(16, FontWeight.w600, lh: 19.2, color: const Color(0xFF0D0D0D));

  // Chat
  late final chatHello = AppText.plex(20, FontWeight.w700, lh: 28, color: p.black);
  late final chatBody = AppText.plex(14, FontWeight.w600, lh: 19.6, color: p.chatBody);
  late final chatInput = AppText.plex(16, FontWeight.w600, lh: 24, color: p.black);

  // Account
  late final profileName = AppText.plex(24, FontWeight.w700, lh: 31.2, color: p.profileText);
  late final profileEmail = AppText.plex(16, FontWeight.w400, lh: 20.8, color: p.profileText);
  late final menuLabel = AppText.plex(16, FontWeight.w500, lh: 20, color: p.textPrimary);

  static final _light = AppTextStyles(AppPalette.light);
  static final _dark = AppTextStyles(AppPalette.dark);
  static AppTextStyles of(AppPalette p) => p.isDark ? _dark : _light;
}

extension TextStylesX on BuildContext {
  AppTextStyles get text => AppTextStyles.of(palette);
}

abstract final class AppTheme {
  static ThemeData get light => _build(AppPalette.light);
  static ThemeData get dark => _build(AppPalette.dark);

  static final _flatButton = ButtonStyle(
    elevation: WidgetStateProperty.all(0),
    shadowColor: WidgetStateProperty.all(Colors.transparent),
  );

  static ThemeData _build(AppPalette p) {
    final brightness = p.isDark ? Brightness.dark : Brightness.light;
    final t = AppTextStyles.of(p);
    final base = ThemeData(useMaterial3: true, brightness: brightness);
    final text = GoogleFonts.ibmPlexSansArabicTextTheme(base.textTheme)
        .apply(bodyColor: p.black, displayColor: p.black)
        .copyWith(
          headlineLarge: t.cityName,
          headlineMedium: t.pageTitle,
          titleLarge: t.sectionTitle,
          titleMedium: t.cardTitle,
          bodyMedium: AppText.plex(14, FontWeight.w400, lh: 21, color: p.black),
          bodySmall: t.cardLocation,
          labelLarge: t.button,
        );

    OutlineInputBorder outline(Color c) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: BorderSide(color: c, width: 0.99),
        );

    return base.copyWith(
      extensions: [p],
      colorScheme: ColorScheme.fromSeed(
        seedColor: p.primary,
        brightness: brightness,
        primary: p.primary,
        onPrimary: p.onPrimary,
        surface: p.surface,
        onSurface: p.black,
        error: AppColors.danger,
      ),
      scaffoldBackgroundColor: p.background,
      canvasColor: p.background,
      textTheme: text,
      iconTheme: IconThemeData(color: p.black),
      dividerColor: p.border,
      // Flat design: no elevation or shadow anywhere (light + dark).
      shadowColor: Colors.transparent,
      appBarTheme: AppBarTheme(
        backgroundColor: p.surface,
        foregroundColor: p.black,
        elevation: 0,
        scrolledUnderElevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shadowColor: Colors.transparent,
        color: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: p.cardBorder),
        ),
      ),
      chipTheme: ChipThemeData(elevation: 0, pressElevation: 0, shadowColor: Colors.transparent, side: BorderSide(color: p.cardBorder)),
      navigationBarTheme: const NavigationBarThemeData(elevation: 0, shadowColor: Colors.transparent),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(elevation: 0),
      bottomAppBarTheme: const BottomAppBarThemeData(elevation: 0, shadowColor: Colors.transparent),
      popupMenuTheme: PopupMenuThemeData(elevation: 0, shadowColor: Colors.transparent, color: p.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card), side: BorderSide(color: p.cardBorder))),
      menuTheme: const MenuThemeData(style: MenuStyle(elevation: WidgetStatePropertyAll(0), shadowColor: WidgetStatePropertyAll(Colors.transparent))),
      segmentedButtonTheme: SegmentedButtonThemeData(style: _flatButton),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surface,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        labelStyle: t.fieldLabel,
        floatingLabelStyle: t.fieldLabel,
        hintStyle: t.fieldLabel,
        contentPadding: const EdgeInsetsDirectional.fromSTEB(21, 13, 16, 12),
        border: outline(p.border),
        enabledBorder: outline(p.border),
        focusedBorder: outline(p.primary),
      ),
      checkboxTheme: CheckboxThemeData(
        side: BorderSide(color: p.checkbox, width: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.primary : Colors.transparent,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.isDark ? const Color(0xFF223031) : p.planCard,
        contentTextStyle: AppText.plex(14, FontWeight.w500, color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
        elevation: 0,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        elevation: 0,
        modalElevation: 0,
        shadowColor: Colors.transparent,
        backgroundColor: p.surface,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.big), side: BorderSide(color: p.cardBorder)),
      ),
      listTileTheme: ListTileThemeData(textColor: p.black, iconColor: p.black),
      // All buttons are flat in both modes — no elevation, no shadow/glow.
      filledButtonTheme: FilledButtonThemeData(style: _flatButton),
      outlinedButtonTheme: OutlinedButtonThemeData(style: _flatButton),
      textButtonTheme: TextButtonThemeData(style: _flatButton),
      elevatedButtonTheme: ElevatedButtonThemeData(style: _flatButton),
      iconButtonTheme: IconButtonThemeData(style: _flatButton),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
          elevation: 0, focusElevation: 0, hoverElevation: 0, highlightElevation: 0, disabledElevation: 0),
    );
  }
}
