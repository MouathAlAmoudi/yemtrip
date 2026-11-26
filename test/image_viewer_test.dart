import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:yemtrip/core/theme/app_theme.dart';
import 'package:yemtrip/data/app_state.dart';
import 'package:yemtrip/widgets/user_media.dart';

import 'support/fake_backend.dart';

/// A real decodable photo: 400×200 (2:1), or 200×400 when [tall].
MemoryImage _photo({bool tall = false}) =>
    MemoryImage(img.encodePng(img.Image(width: tall ? 200 : 400, height: tall ? 400 : 200)));

const _phone = Size(390, 844);
const _web = Size(1280, 800);
const _photoKey = ValueKey('viewer-photo');

/// Opens the viewer from a page and waits until the photo is decoded.
Future<void> _open(WidgetTester tester, {Size size = _phone, bool rtl = true, bool tall = false}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final photo = _photo(tall: tall);
  final state = testState();
  if (!rtl) state.toggleLanguage();
  await tester.pumpWidget(AppScope(
    state: state,
    child: MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) =>
          Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: child!),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => showImageViewer(context, 'https://x.test/a.jpg', image: photo),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pump();
  for (var i = 0; i < 30 && find.byKey(_photoKey).evaluate().isEmpty; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
  }
  await tester.pumpAndSettle();
  expect(find.byKey(_photoKey), findsOneWidget);
}

bool _isOpen() => find.byType(ImageViewerPage).evaluate().isNotEmpty;

double _scale(WidgetTester tester) => tester
    .widget<InteractiveViewer>(find.byType(InteractiveViewer))
    .transformationController!
    .value
    .getMaxScaleOnAxis();

void main() {
  group('viewerPhotoRect (BoxFit.contain, centered)', () {
    test('wide photo on a phone: full width, centered vertically', () {
      expect(viewerPhotoRect(const Size(400, 200), _phone), const Rect.fromLTWH(0, 324.5, 390, 195));
    });

    test('tall photo on a wide web window: full height, centered horizontally', () {
      expect(viewerPhotoRect(const Size(200, 400), _web), const Rect.fromLTWH(440, 0, 400, 800));
    });

    test('a small photo is enlarged to fit', () {
      final r = viewerPhotoRect(const Size(40, 20), _phone);
      expect(r.width, 390);
      expect(r.center, const Offset(195, 422));
    });
  });

  for (final rtl in [true, false]) {
    for (final (name, size) in [('phone', _phone), ('web', _web)]) {
      testWidgets('${rtl ? 'RTL' : 'LTR'} $name: the photo fills the screen, centered', (tester) async {
        await _open(tester, size: size, rtl: rtl, tall: size == _web);
        // The old bug: the photo sat in a small box in a corner.
        expect(tester.getRect(find.byKey(_photoKey)), Offset.zero & size);
        final image = tester.widget<Image>(find.byKey(_photoKey));
        expect(image.fit, BoxFit.contain);
        expect(image.alignment, Alignment.center);
        expect(find.byTooltip(rtl ? 'إغلاق' : 'Close'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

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

  testWidgets('the X button closes', (tester) async {
    await _open(tester);
    await tester.tap(find.byTooltip('إغلاق'));
    await tester.pumpAndSettle();
    expect(_isOpen(), isFalse);
  });

  testWidgets('a tap on the photo keeps it open; a tap outside closes', (tester) async {
    await _open(tester); // 2:1 photo, drawn at y 324.5–519.5
    await tester.tapAt(const Offset(195, 422));
    await tester.pumpAndSettle();
    expect(_isOpen(), isTrue);
    await tester.tapAt(const Offset(195, 700));
    await tester.pumpAndSettle();
    expect(_isOpen(), isFalse);
  });

  testWidgets('a short swipe down springs back; a long one closes', (tester) async {
    await _open(tester);
    await tester.timedDrag(find.byType(InteractiveViewer), const Offset(0, 60), const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    expect(_isOpen(), isTrue);
    await tester.drag(find.byType(InteractiveViewer), const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(_isOpen(), isFalse);
  });
}
