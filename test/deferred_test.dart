// Performance batch 2: parts of the app loaded on demand (deferred imports).
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yemtrip/data/app_state.dart';
import 'package:yemtrip/widgets/deferred.dart';

import 'support/fake_backend.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  Widget host(Widget child) => AppScope(
        state: testState(),
        child: MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: child)),
      );

  testWidgets('page: spinner while loading, then the screen', (tester) async {
    final gate = Completer<void>();
    Future<void> load() => gate.future;
    await tester.pumpWidget(host(DeferredWidget(load: load, builder: (_) => const Text('شاشة'))));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('شاشة'), findsNothing);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('شاشة'), findsOneWidget);
  });

  testWidgets('page: failed load → Arabic message + retry that loads again', (tester) async {
    var calls = 0;
    Future<void> load() async {
      calls++;
      if (calls == 1) throw Exception('offline');
    }

    await tester.pumpWidget(host(DeferredWidget(load: load, builder: (_) => const Text('شاشة'))));
    await tester.runAsync(GoogleFonts.pendingFonts);
    await tester.pumpAndSettle();
    expect(find.text('تعذّر تحميل هذه الصفحة. تحقّق من اتصالك ثم أعد المحاولة.'), findsOneWidget);
    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pumpAndSettle();
    await tester.runAsync(GoogleFonts.pendingFonts);
    await tester.pumpAndSettle();
    expect(find.text('شاشة'), findsOneWidget);
    expect(calls, 2);
  });

  testWidgets('inline: placeholder of the same size while loading', (tester) async {
    final gate = Completer<void>();
    Future<void> load() => gate.future;
    await tester.pumpWidget(host(DeferredWidget(
      load: load,
      page: false,
      placeholder: const SizedBox(height: 160, child: Text('...')),
      builder: (_) => const SizedBox(height: 160, child: Text('خريطة')),
    )));
    expect(find.text('...'), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('خريطة'), findsOneWidget);
  });

  test('a part is loaded once', () async {
    var calls = 0;
    Future<void> load() async => calls++;
    await loadDeferred(load);
    await loadDeferred(load);
    prefetchDeferred([load]);
    expect(calls, 1);
  });
}
