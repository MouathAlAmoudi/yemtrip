import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// Icons exported from Figma (assets/icons/*.svg).
abstract final class AppIcons {
  static const _p = 'assets/icons';
  static const eyeSlash = '$_p/eye_slash.svg';
  static const instagram = '$_p/instagram.svg';
  static const google = '$_p/google.svg';
  static const facebook = '$_p/facebook.svg';
  static const mapMarker = '$_p/map_marker.svg';
  static const mapMarkerLg = '$_p/map_marker_lg.svg';
  static const starSm = '$_p/star_sm.svg';
  static const star = '$_p/star.svg';
  static const starsRow = '$_p/stars_row.svg';
  static const cardStar = '$_p/card_star.svg';
  static const cardMarker = '$_p/card_marker.svg';
  static const planHeader = '$_p/plan_header.svg';
  static const topMap = '$_p/top_map.svg';
  static const topSearch = '$_p/top_search.svg';
  static const topAi = '$_p/top_ai.svg';
  static const chevronDown = '$_p/chevron_down.svg';
  static const navHome = '$_p/nav_home.svg';
  static const navLandmarks = '$_p/nav_landmarks.svg';
  static const navHotels = '$_p/nav_hotels.svg';
  static const navEvents = '$_p/nav_events.svg';
  static const navAccount = '$_p/nav_account.svg';
  static const menuTrips = '$_p/menu_trips.svg';
  static const menuFavorites = '$_p/menu_favorites.svg';
  static const menuSettings = '$_p/menu_settings.svg';
  static const chevronEnd = '$_p/chevron_end.svg';
  static const robot = '$_p/robot.svg';
  static const chatMenu = '$_p/chat_menu.svg';
  static const chatNew = '$_p/chat_new.svg';
  static const chatWave = '$_p/chat_wave.svg';
  static const chatMic = '$_p/chat_mic.svg';
  static const chatTune = '$_p/chat_tune.svg';
  static const chatPlus = '$_p/chat_plus.svg';
  static const backArrow = '$_p/back_arrow.svg';
  static const heart = '$_p/heart.svg';
}

class AppIcon extends StatelessWidget {
  const AppIcon(
    this.asset, {
    super.key,
    this.size = 24,
    this.width,
    this.height,
    this.color,
    this.mirror = false,
    this.fit = BoxFit.contain,
  });

  final String asset;
  final double size;
  final double? width;
  final double? height;

  /// Tints the whole icon (stroke icons). Leave null to keep Figma colors.
  final Color? color;

  /// Flip horizontally in LTR (for direction-dependent icons like arrows).
  final bool mirror;

  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    Widget icon = SvgPicture.asset(
      asset,
      width: width ?? size,
      height: height ?? size,
      fit: fit,
      colorFilter: color == null ? null : ColorFilter.mode(color!, BlendMode.srcIn),
    );
    if (mirror && Directionality.of(context) == TextDirection.ltr) {
      icon = Transform.flip(flipX: true, child: icon);
    }
    return icon;
  }
}
