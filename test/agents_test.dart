import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yemtrip/core/router/app_router.dart';
import 'package:yemtrip/data/agent_models.dart';
import 'package:yemtrip/data/supabase_backend.dart';
import 'package:yemtrip/main.dart';

import 'support/agent_fixtures.dart';
import 'support/fake_backend.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  group('parsing', () {
    test('agents reply → plan, prep, revisions, trace', () {
      final r = AgentResult.fromJson(fixtureAgentsReply());
      expect(r.hasPlan, isTrue);
      expect(r.plan!.days, hasLength(2));
      expect(r.plan!.days.first.slots, hasLength(3));
      expect(r.plan!.placeIds, ['ghuwaizi', 'sikkat_yaqoub', 'khor_mukalla']);
      expect(r.plan!.days[1].slots[1].isDrive, isTrue);
      expect(r.prep!.weatherFor(2)!.source, 'last_year');
      expect(r.revisions.single.problems.map((p) => p.source), ['prep', 'order_check']);
      expect(r.trace, hasLength(10));
      expect(r.trace[6].round, 1);
      expect(r.savedTripId, 'trip-1');
      expect(r.followUps, hasLength(2));
    });

    test('trips row → saved trip with the same result', () {
      final t = SavedTrip.fromRow(fixtureTripRow('abc'));
      expect(t.id, 'abc');
      expect(t.isLocal, isFalse);
      expect(t.daysCount, 2);
      expect(t.placesCount, 3);
      expect(t.formCityId, 'mukalla');
      expect(t.result.trace, hasLength(10));
      expect(t.result.revisions, hasLength(1));
    });

    test('missing fields never throw', () {
      final r = AgentResult.fromJson({'ok': true, 'plan': {'days': [{}]}, 'trace': [{}]});
      expect(r.plan!.days.single.slots, hasLength(3));
      expect(r.trace.single.agent, '');
    });
  });

  group('errors', () {
    test('server texts map to friendly kinds', () {
      expect(AgentException.fromServer(500, 'Gemini error 429 (gemini-3.5-flash-lite): quota').kind, AgentErrorKind.busy);
      expect(AgentException.fromServer(500, 'Gemini error 503: overloaded').kind, AgentErrorKind.busy);
      expect(AgentException.fromServer(500, 'Gemini did not answer in time').kind, AgentErrorKind.timeout);
      expect(AgentException.fromServer(401, 'Invalid JWT').kind, AgentErrorKind.auth);
      expect(AgentException.fromServer(429, 'rate_limited: 20 requests per hour; retry in 12 min').kind,
          AgentErrorKind.limit);
      expect(const AgentException(AgentErrorKind.limit).messageKey, 'ai_err_limit');
      expect(AgentException.fromServer(500, 'something else').kind, AgentErrorKind.server);
    });

    test('the server code wins over the generic Arabic text', () {
      const text = 'حدث خطأ غير متوقع، حاول مرة أخرى.';
      expect(AgentException.fromServer(401, text, code: 'auth').kind, AgentErrorKind.auth);
      expect(AgentException.fromServer(429, text, code: 'rate_limited').kind, AgentErrorKind.limit);
      expect(AgentException.fromServer(503, text, code: 'busy').kind, AgentErrorKind.busy);
      expect(AgentException.fromServer(504, text, code: 'timeout').kind, AgentErrorKind.timeout);
      expect(AgentException.fromServer(413, text, code: 'too_large').kind, AgentErrorKind.server);
      expect(AgentException.fromServer(400, text, code: 'bad_request').kind, AgentErrorKind.server);
      expect(AgentException.fromServer(500, text, code: 'server').kind, AgentErrorKind.server);
      // Unknown / missing code → the old text rules.
      expect(AgentException.fromServer(503, text, code: '').kind, AgentErrorKind.busy);
    });

    test('client errors: no internet → network', () {
      expect(SupabaseBackend.classifyClientError(Exception('ClientException: Failed to fetch')).kind,
          AgentErrorKind.network);
      expect(SupabaseBackend.classifyClientError(Exception('boom')).kind, AgentErrorKind.server);
    });
  });

  group('app state', () {
    test('trips load on sign-in, newest first; delete removes it', () async {
      final backend = FakeBackend();
      final state = testState(backend: backend);
      await state.loadTrips();
      expect(state.latestTrip!.id, 't1');
      expect(await state.deleteTrip('t1'), isTrue);
      expect(state.trips, isEmpty);
      expect(backend.tripsDb, isEmpty);
    });

    test('a result with no saved id becomes a local trip', () {
      final state = testState();
      final t = state.addTripFromResult(AgentResult.fromJson(fixtureAgentsReply(tripId: null)));
      expect(t.isLocal, isTrue);
      expect(state.latestTrip, same(t));
    });
  });

  Future<void> open(WidgetTester tester, String route, FakeBackend backend) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    appRouter.go(route);
    await tester.pumpWidget(YemtripApp(state: testState(backend: backend)));
    await tester.runAsync(GoogleFonts.pendingFonts);
    await tester.pumpAndSettle();
  }

  testWidgets('chat: reply with follow-ups, tappable place and plan button', (tester) async {
    final backend = FakeBackend();
    await open(tester, '/chat?q=رحلة', backend);
    expect(backend.agentCalls.single['message'], 'رحلة');
    expect(find.text('ما أفضل الأكلات في المكلا؟'), findsOneWidget); // follow-up chip
    expect(find.text('عرض الخطة كاملة'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('chat: a follow-up sends the earlier messages as history', (tester) async {
    final backend = FakeBackend();
    await open(tester, '/chat?q=ما أهم المعالم في المكلا؟', backend);
    expect(backend.agentCalls.single['history'], isEmpty);
    await tester.enterText(find.byType(TextField), 'وماذا عن الفنادق؟');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();
    expect(backend.agentCalls, hasLength(2));
    final history = (backend.agentCalls.last['history'] as List).cast<Map<String, String>>();
    expect(history.map((h) => h['role']), ['user', 'assistant']);
    expect(history.first['text'], 'ما أهم المعالم في المكلا؟');
    expect(backend.agentCalls.last['message'], 'وماذا عن الفنادق؟');
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('chat: hourly limit shows its own Arabic message', (tester) async {
    final backend = FakeBackend(agentError: AgentException.fromServer(429, 'rate_limited: 20 requests per hour'));
    await open(tester, '/chat?q=hello', backend);
    expect(find.textContaining('20 طلبًا في الساعة'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('chat: friendly error + retry', (tester) async {
    final backend = FakeBackend(agentError: const AgentException(AgentErrorKind.network));
    await open(tester, '/chat?q=hello', backend);
    expect(find.textContaining('لا يوجد اتصال بالإنترنت'), findsOneWidget);
    backend.agentError = null;
    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pumpAndSettle();
    expect(backend.agentCalls, hasLength(2));
    expect(find.textContaining('لا يوجد اتصال بالإنترنت'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('plan my trip: sends the form with the picked place, opens the plan', (tester) async {
    final backend = FakeBackend(agentDelay: const Duration(seconds: 3));
    await open(tester, '/plan-trip?city=mukalla&place=ghuwaizi', backend);
    await tester.tap(find.text('أنشئ خطتي'));
    await tester.pump(const Duration(milliseconds: 100)); // progress view
    expect(find.text('نفهم طلبك...'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('نجهز التفاصيل...'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    final form = backend.agentCalls.single['form'] as Map;
    expect(form['city'], 'mukalla');
    expect(form['place_ids'], ['ghuwaizi']);
    expect(backend.agentCalls.single['save_chat'], isFalse);
    expect(find.text('يومان بين تاريخ المكلا وبحرها.'), findsOneWidget); // the result screen
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('plan my trip: busy error shows retry', (tester) async {
    final backend = FakeBackend(agentError: const AgentException(AgentErrorKind.busy));
    await open(tester, '/plan-trip', backend);
    await tester.tap(find.text('أنشئ خطتي'));
    await tester.pumpAndSettle();
    expect(find.textContaining('مشغول الآن'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
