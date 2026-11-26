import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:yemtrip/core/theme/app_theme.dart';
import 'package:yemtrip/data/app_state.dart';
import 'package:yemtrip/widgets/user_media.dart';

import 'support/fake_backend.dart';

/// A real decodable photo: square 300×300, or a 900×300 (3:1) banner.
MemoryImage _photo(ViewerShape shape) => MemoryImage(
  img.encodePng(shape == ViewerShape.circle ? img.Image(width: 300, height: 300) : img.Image(width: 900, height: 300)),
);

const _phone = Size(390, 844);
const _web = Size(1280, 800);
const _photoKey = ValueKey('viewer-photo');

/// Opens the viewer from a 40 px thumbnail near the top-start corner.
Future<void> _open(
  WidgetTester tester, {
  Size size = _phone,
  bool rtl = true,
  bool dark = false,
  ViewerShape shape = ViewerShape.circle,
  bool settle = true,
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final photo = _photo(shape);
  final state = testState();
  if (!rtl) state.toggleLanguage();
  await tester.pumpWidget(
    AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        builder: (context, child) =>
            Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: child!),
        home: Scaffold(
          body: Align(
            alignment: AlignmentDirectional.topStart,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Builder(
                builder: (context) => GestureDetector(
                  onTap: () => showImageViewer(context, 'https://x.test/a.jpg', shape: shape, image: photo),
                  child: Container(key: const ValueKey('thumb'), width: 40, height: 40, color: Colors.teal),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey('thumb')));
  await tester.pump();
  if (!settle) return;
  // Let the PNG decode (real async work), then finish the open animation.
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pumpAndSettle();
}

/// Rects match to within half a pixel (layout uses doubles).
Matcher _near(Rect r) => predicate<Rect>(
  (a) =>
      (a.left - r.left).abs() < 0.5 &&
      (a.top - r.top).abs() < 0.5 &&
      (a.right - r.right).abs() < 0.5 &&
      (a.bottom - r.bottom).abs() < 0.5,
  'within 0.5 px of $r',
);

bool _isOpen() => find.byType(ImageViewerPage).evaluate().isNotEmpty;
Rect _photoRect(WidgetTester tester) => tester.getRect(find.byKey(_photoKey));

double _scale(WidgetTester tester) => tester
    .widget<InteractiveViewer>(find.byType(InteractiveViewer))
    .transformationController!
    .value
    .getMaxScaleOnAxis();

void main() {
  group('viewerTargetRect', () {
    test('circle: 80 % of a phone width, centered', () {
      final r = viewerTargetRect(ViewerShape.circle, _phone);
      expect(r.width, 312);
      expect(r.height, 312);
      expect(r.center, const Offset(195, 422));
    });

    test('circle: at most 420 px on a wide web window', () {
      expect(
        viewerTargetRect(ViewerShape.circle, _web),
        Rect.fromCenter(center: const Offset(640, 400), width: 420, height: 420),
      );
    });

    test('circle: fits a short landscape screen', () {
      expect(viewerTargetRect(ViewerShape.circle, const Size(800, 300)).width, 240);
    });

    test('banner keeps its aspect ratio', () {
      final phone = viewerTargetRect(ViewerShape.rounded, _phone, aspect: 3);
      expect(phone.width, closeTo(358.8, 0.01));
      expect(phone.width / phone.height, closeTo(3, 0.001));
      expect((phone.center - const Offset(195, 422)).distance, lessThan(0.01));
      final web = viewerTargetRect(ViewerShape.rounded, _web, aspect: 3);
      expect(web.width, 900);
      final tall = viewerTargetRect(ViewerShape.rounded, const Size(800, 300), aspect: 1.5);
      expect(tall.height, closeTo(210, 0.01)); // capped at 70 % of the height
      expect(tall.width / tall.height, closeTo(1.5, 0.001));
    });
  });

  for (final rtl in [true, false]) {
    for (final (name, size) in [('phone', _phone), ('web', _web)]) {
      for (final dark in [false, true]) {
        testWidgets(
          '${rtl ? 'RTL' : 'LTR'} $name ${dark ? 'dark' : 'light'}: big centered circle over a blurred page',
          (tester) async {
            await _open(tester, size: size, rtl: rtl, dark: dark);
            expect(_photoRect(tester), _near(viewerTargetRect(ViewerShape.circle, size)));
            // The page behind is still there (not replaced by a solid screen).
            expect(find.byKey(const ValueKey('thumb')), findsOneWidget);
            final blur = tester.widget<BackdropFilter>(find.byType(BackdropFilter));
            expect(blur.filter, isNotNull);
            final dim = tester.widget<ColoredBox>(
              find.descendant(of: find.byType(BackdropFilter), matching: find.byType(ColoredBox)).first,
            );
            expect(dim.color.a, closeTo(ImageViewerPage.dimAlpha, 0.01)); // semi-transparent, not solid
            final photo = tester.widget<Image>(
              find.descendant(of: find.byKey(_photoKey), matching: find.byType(Image)),
            );
            expect(photo.fit, BoxFit.cover);
            final clip = tester.widget<ClipRRect>(
              find.descendant(of: find.byKey(_photoKey), matching: find.byType(ClipRRect)),
            );
            expect(clip.borderRadius, BorderRadius.circular(_photoRect(tester).width / 2)); // a circle
            expect(find.byIcon(Icons.close_rounded), findsNothing); // no X button
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }

  testWidgets('banner: big rounded rectangle with the banner aspect ratio', (tester) async {
    await _open(tester, shape: ViewerShape.rounded);
    final r = _photoRect(tester);
    expect(r, _near(viewerTargetRect(ViewerShape.rounded, _phone, aspect: 3)));
    final clip = tester.widget<ClipRRect>(find.descendant(of: find.byKey(_photoKey), matching: find.byType(ClipRRect)));
    expect(clip.borderRadius, BorderRadius.circular(18));
  });

  testWidgets('opens by growing from the thumbnail and closes back into it', (tester) async {
    await _open(tester, settle: false);
    final thumb = tester.getRect(find.byKey(const ValueKey('thumb')));
    final target = viewerTargetRect(ViewerShape.circle, _phone);
    await tester.pump(const Duration(milliseconds: 1));
    expect((_photoRect(tester).center - thumb.center).distance, lessThan(10)); // starts at the thumbnail
    await tester.pump(const Duration(milliseconds: 120));
    final mid = _photoRect(tester);
    expect(mid.width, greaterThan(thumb.width));
    expect(mid.width, lessThan(target.width));
    await tester.pumpAndSettle();
    expect(_photoRect(tester), _near(target));

    await tester.tapAt(const Offset(195, 800)); // outside → close
    await tester.pump(); // the close animation starts on this frame
    await tester.pump(const Duration(milliseconds: 120));
    expect(_photoRect(tester).width, lessThan(target.width)); // shrinking back
    await tester.pumpAndSettle();
    expect(_isOpen(), isFalse);
  });

  testWidgets('a tap on the photo keeps it open; outside the circle closes', (tester) async {
    await _open(tester);
    final r = _photoRect(tester);
    await tester.tapAt(r.center);
    await tester.pumpAndSettle();
    expect(_isOpen(), isTrue);
    await tester.tapAt(r.topLeft + const Offset(8, 8)); // inside the square, outside the circle
    await tester.pumpAndSettle();
    expect(_isOpen(), isFalse);
  });

  testWidgets('pinch zooms in', (tester) async {
    await _open(tester);
    const c = Offset(195, 422);
    final a = await tester.startGesture(c - const Offset(20, 0));
    final b = await tester.startGesture(c + const Offset(20, 0), pointer: 2);
    for (var i = 1; i <= 10; i++) {
      await a.moveTo(c - Offset(20.0 + i * 10, 0));
      await b.moveTo(c + Offset(20.0 + i * 10, 0));
      await tester.pump();
    }
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
    expect(_scale(tester), greaterThan(1.5));
    expect(_isOpen(), isTrue);
  });

  testWidgets('a short swipe down springs back; a long one closes', (tester) async {
    await _open(tester);
    final target = _photoRect(tester);
    await tester.timedDrag(find.byType(InteractiveViewer), const Offset(0, 60), const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    expect(_isOpen(), isTrue);
    expect(_photoRect(tester), _near(target));
    await tester.drag(find.byType(InteractiveViewer), const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(_isOpen(), isFalse);
  });
}
