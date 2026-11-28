// One-off tool: renders assets/logo/logo.svg to the PNGs flutter_launcher_icons needs.
// Writes tool/app_icon/*.png and web/email/yemtrip-logo.png.
// Run: flutter test test/tool_icon_gen_test.dart --dart-define=GEN_ICONS=true
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _gen = bool.fromEnvironment('GEN_ICONS');

Future<void> _render(WidgetTester tester,
    {required String out, required double logoScale, Color? background, double size = 1024}) async {
  tester.view.physicalSize = Size(size, size);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final key = GlobalKey();
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: key,
        child: Container(
          width: size,
          height: size,
          color: background ?? const Color(0x00000000),
          alignment: Alignment.center,
          child: SvgPicture.asset('assets/logo/logo.svg', width: size * logoScale, height: size * logoScale),
        ),
      ),
    ),
  );
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
  await tester.pump();
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File(out).writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  testWidgets('generate app icon sources', (tester) async {
    if (!_gen) return;
    // Full icon (web, legacy Android): logo on brand white #F7FBFC.
    await _render(tester, out: 'tool/app_icon/app_icon.png', logoScale: 0.88, background: const Color(0xFFF7FBFC));
    // Android adaptive foreground: transparent, logo inside the 66% safe zone.
    await _render(tester, out: 'tool/app_icon/app_icon_foreground.png', logoScale: 0.64);
    // Email logo (Gmail has no SVG): 160×160, transparent, served at https://yemtrip.vercel.app/email/yemtrip-logo.png.
    await _render(tester, out: 'web/email/yemtrip-logo.png', logoScale: 1, size: 160);
  });
}
