import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yemtrip/core/router/app_router.dart';
import 'package:yemtrip/main.dart';

import 'support/fake_backend.dart';

/// UI quality check: every screen at a small phone (360×640) and a tablet
/// (800×1280), light + dark, Arabic + English. Fails on any overflow or
/// exception. Also runs the small phone with large text (1.3×).
///
/// Screenshots for a visual check (written to build/screens/):
///   flutter test test/layout_matrix_test.dart --dart-define=SCREENSHOTS=true
const _shots = bool.fromEnvironment('SCREENSHOTS');
const _publicRoutes = {'/onboarding', '/login', '/signup'};

const _routes = [
  '/onboarding',
  '/login',
  '/signup',
  '/home',
  '/landmarks',
  '/hotels',
  '/events',
  '/account',
  '/place/socotra',
  '/place/hotel_nesto',
  '/place/event_comedy',
  '/chat',
  '/chat?q=hello',
  '/search',
  '/map',
  '/plan-trip',
  '/plan-trip?city=mukalla&place=ghuwaizi',
  '/my-trips',
  '/trip/t1',
  '/favorites',
  '/settings',
  '/profile',
  '/user/u2',
  '/activated',
];

class _Size {
  const _Size(this.name, this.width, this.height, [this.textScale = 1.0]);
  final String name;
  final double width;
  final double height;
  final double textScale;
}

const _sizes = [
  _Size('phone360', 360, 640),
  _Size('tablet', 800, 1280),
  _Size('phone360-bigtext', 360, 640, 1.3),
];

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;
  final boundary = GlobalKey();

  for (final size in _sizes) {
    for (final dark in [false, true]) {
      // Large text is checked in Arabic light only (the slowest combination is enough).
      if (size.textScale != 1.0 && dark) continue;
      for (final arabic in [true, false]) {
        if (size.textScale != 1.0 && !arabic) continue;
        for (final route in _routes) {
          final label = '${size.name} ${dark ? 'dark' : 'light'} ${arabic ? 'AR' : 'EN'} $route';
          testWidgets(label, (tester) async {
            tester.view.physicalSize = Size(size.width * 2, size.height * 2);
            tester.view.devicePixelRatio = 2;
            if (size.textScale != 1.0) tester.platformDispatcher.textScaleFactorTestValue = size.textScale;
            addTearDown(tester.view.reset);
            addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

            final state = testState(signedIn: !_publicRoutes.contains(route));
            state.setThemeMode(dark ? ThemeMode.dark : ThemeMode.light);
            if (!arabic) state.toggleLanguage();
            appRouter.go(route);
            await tester.pumpWidget(RepaintBoundary(key: boundary, child: YemtripApp(state: state)));
            await tester.runAsync(GoogleFonts.pendingFonts);
            await tester.pumpAndSettle();
            await tester.pump(const Duration(seconds: 2)); // fake chat reply
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: label);

            if (_shots && route != '/map') {
              final name = label.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');
              await tester.runAsync(() async {
                final ro = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
                final image = await ro.toImage(pixelRatio: 1);
                final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
                final file = File('build/screens/$name.png');
                await file.parent.create(recursive: true);
                await file.writeAsBytes(bytes!.buffer.asUint8List());
              });
            }
            await tester.pumpWidget(const SizedBox());
            await tester.pump();
          });
        }
      }
    }
  }
}
