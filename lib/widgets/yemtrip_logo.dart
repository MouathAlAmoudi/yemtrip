import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';

/// The YemTrip logo (assets/logo/logo.svg, from design/logo.svg).
/// One widget used everywhere: onboarding, login, signup and the top bar.
class YemtripLogo extends StatelessWidget {
  const YemtripLogo({super.key, this.size = 180, this.showWordmark = false, this.tile});

  /// Logo width/height.
  final double size;

  /// Show "YemTrip" under the logo (login / signup, as in Figma).
  final bool showWordmark;

  /// Draw the logo on a light rounded tile. Null = only in dark mode.
  final bool? tile;

  static const asset = 'assets/logo/logo.svg';

  @override
  Widget build(BuildContext context) {
    final dark = tile ?? context.palette.isDark;
    Widget logo = SvgPicture.asset(asset, width: size, height: size, semanticsLabel: 'YemTrip');
    if (dark) {
      // The castle is brand brown (#564140); give it a soft light tile on dark backgrounds.
      logo = Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF7FBFC),
          borderRadius: BorderRadius.circular(size * 0.22),
        ),
        child: logo,
      );
    }
    if (!showWordmark) return logo;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        logo,
        SizedBox(height: size * 0.02),
        Text('YemTrip', textDirection: TextDirection.ltr, style: context.text.wordmark),
      ],
    );
  }
}
