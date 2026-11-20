import 'package:material_ui/material_ui.dart';

export 'app_palette.dart';

/// Colors taken from the Figma page "YEMTRIP" (node 437:1836) via the REST API.
/// Figma style names are noted where the design uses a named style.
abstract final class AppColors {
  // Brand
  static const primary = Color(0xFF16D1AF); // buttons, active chip, indicators
  static const primaryDark = Color(0xFF12A78C); // prices
  static const cityHighlight = Color(0xFF45C69F); // big city name on Home
  static const logoTeal = Color(0xFF1CB4B2); // "YemTrip" wordmark
  static const deepGreen = Color(0xFF073F34); // account header gradient start
  static const planCard = Color(0xFF095446); // home plan card
  static const planCardStroke = Color(0xFF65A38E);
  static const planCardSubtitle = Color(0xFFAFE4D2);
  static const planCardText = Color(0xFFFBFFFE);
  static const badge = Color(0xFFB07539);

  // Neutrals
  static const background = Color(0xFFFAFCFC);
  static const surface = Colors.white;
  static const surfaceAlt = Color(0xFFFDFFFE); // chat bars
  static const black = Color(0xFF000000); // titles ("Grays/Black")
  static const ink = Color(0xFF0C0507); // "Primary/Black/900": field values, review text
  static const textPrimary = Color(0xFF2A2A2A); // "ContentPrimary": card titles
  static const textCard = Color(0xFF1E1F20); // home card texts
  static const textSecondary = Color(0xFF5A5A5A); // "ContentTertiary": locations
  static const textDisabled = Color(0xFFB8B8B8); // "ContentDisbaled": review counts
  static const textMuted = Color(0xFF767676); // "Primary/Black/400": dates, "/ person"
  static const textReviews = Color(0xFF787979);
  static const profileText = Color(0xFF595454);
  static const chatBody = Color(0xFF96A5A1);
  static const hint = Color(0xFFBABABA); // "Primary/Black/300": field labels, chip stroke
  static const checkbox = Color(0xFFD3D3D3); // remember me / forgot password
  static const border = Color(0xFFE8E8E8); // field + outline button stroke
  static const navInactive = Color(0xFF9CABA8);
  static const indicatorInactive = Color(0xFF899093);
  static const socialBg = Color(0xFFF3F3F3);
  static const menuIcon = Color(0xFFBDBDBD);
  static const avatarRing = Color(0xFF757373);

  // Accents
  static const star = Color(0xFFFFB444); // "Secondary color"
  static const warning = Color(0xFFFFBD16); // "Primary/Warning/500": map pin, rating star
  static const heart = Color(0xFFF73838);
  static const danger = Color(0xFFB13030);
  static const dangerBorder = Color(0xFFE7B3B3);

  /// Account header: #073F34 (left) → #16D1AF (right).
  static const headerGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [deepGreen, primary],
  );

  // No shadows anywhere: cards use a 1px border instead.
  static const cardBorder = Color(0xFFE6E8E8);
}
