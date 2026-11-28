import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yemtrip/core/router/access.dart';
import 'package:yemtrip/core/router/app_router.dart';
import 'package:yemtrip/data/app_state.dart';
import 'package:yemtrip/data/backend.dart';
import 'package:yemtrip/data/supabase_backend.dart';
import 'package:yemtrip/features/auth/activated_screen.dart';
import 'package:yemtrip/main.dart';

import 'support/fake_backend.dart';

Future<void> _pump(WidgetTester tester, AppState state, String route) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  appRouter.go(route);
  await tester.pumpWidget(YemtripApp(state: state));
  await tester.runAsync(GoogleFonts.pendingFonts);
  await tester.pumpAndSettle();
}

/// Removes the app so periodic timers (the resend countdown) stop.
Future<void> _done(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 6)); // snackbars
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
}

/// A clock the test moves by hand.
class _Clock {
  DateTime now = DateTime(2026, 11, 26, 12);
  DateTime call() => now;
  void add(int seconds) => now = now.add(Duration(seconds: seconds));
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  group('activation link', () {
    test('redirect: live site, local web runs, Android', () {
      expect(SupabaseBackend.activationRedirect(Uri.parse('https://yemtrip.vercel.app/#/signup')),
          'https://yemtrip.vercel.app/#/activated');
      expect(SupabaseBackend.activationRedirect(Uri.parse('http://localhost:5173/#/signup')),
          'http://localhost:5173/#/activated');
      expect(SupabaseBackend.activationRedirect(Uri.parse('file:///')), 'https://yemtrip.vercel.app/#/activated');
      expect(SupabaseBackend.activationRedirect(Uri.parse('https://evil.test/')), 'https://yemtrip.vercel.app/#/activated');
    });

    test('Supabase error codes are read from the hash route', () {
      expect(activationErrorIn('error=access_denied&error_code=otp_expired&error_description=Email+link+is+invalid'),
          'otp_expired');
      expect(activationErrorIn('/error=access_denied'), 'access_denied');
      expect(activationErrorIn('/home'), isNull);
      expect(activationErrorIn('/activated'), isNull);
    });

    test('the activated page also reads ?error_code= from the page URL', () {
      expect(ActivatedScreen.errorFrom(null, Uri.parse('https://yemtrip.vercel.app/?error_code=otp_expired#/activated')),
          'otp_expired');
      expect(ActivatedScreen.errorFrom(null, Uri.parse('https://yemtrip.vercel.app/?code=abc#/activated')), isNull);
      expect(ActivatedScreen.errorFrom('x', Uri.parse('https://yemtrip.vercel.app/')), 'x');
    });
  });

  group('resend cooldown', () {
    test('60 s after sign-up and after each resend', () async {
      final backend = FakeBackend(signedIn: false);
      final clock = _Clock();
      final state = testState(backend: backend)..clock = clock.call;
      expect(state.resendSecondsLeft, 0);

      await state.signUp('سارة', 'sara@yemtrip.app', 'secret123');
      expect(state.pendingActivationEmail, 'sara@yemtrip.app');
      expect(state.resendSecondsLeft, 60);
      expect(await state.resendActivation('sara@yemtrip.app'), 'resend_wait');
      expect(backend.resent, isEmpty);

      clock.add(59);
      expect(state.resendSecondsLeft, 1);
      clock.add(1);
      expect(await state.resendActivation(' sara@yemtrip.app '), isNull);
      expect(backend.resent, ['sara@yemtrip.app']);
      expect(state.resendSecondsLeft, 60);
      expect(await state.resendActivation('sara@yemtrip.app'), 'resend_wait');

      clock.add(60);
      backend.resendResult = const AuthResult(errorKey: 'err_rate_limit');
      expect(await state.resendActivation('sara@yemtrip.app'), 'err_rate_limit');
      expect(await state.resendActivation(''), 'err_fill_fields');
    });
  });

  group('screens', () {
    testWidgets('login before activating shows the notice and resends with a countdown', (tester) async {
      final backend = FakeBackend(signedIn: false);
      final clock = _Clock();
      final state = testState(backend: backend)..clock = clock.call;
      await _pump(tester, state, '/login');
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), FakeBackend.unconfirmedEmail);
      await tester.enterText(fields.at(1), 'secret123');
      await tester.tap(find.widgetWithText(InkWell, 'تسجيل الدخول').last);
      await tester.pumpAndSettle();
      expect(find.text('حسابك غير مفعّل بعد'), findsOneWidget);
      expect(state.isSignedIn, isFalse);

      await tester.tap(find.text('إعادة إرسال رسالة التفعيل'));
      await tester.pumpAndSettle();
      expect(backend.resent, [FakeBackend.unconfirmedEmail]);
      expect(find.text('أرسلنا رسالة تفعيل جديدة إلى بريدك'), findsOneWidget);
      expect(find.text('يمكنك إعادة الإرسال بعد 60 ثانية'), findsOneWidget);

      clock.add(25);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('يمكنك إعادة الإرسال بعد 35 ثانية'), findsOneWidget);
      await tester.tap(find.textContaining('يمكنك إعادة الإرسال')); // disabled
      await tester.pump();
      expect(backend.resent, hasLength(1));

      clock.add(35);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('إعادة إرسال رسالة التفعيل'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('after sign-up, login opens with the email and the notice', (tester) async {
      final state = testState(signedIn: false);
      await _pump(tester, state, '/signup');
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'سارة');
      await tester.enterText(fields.at(1), 'sara@yemtrip.app');
      await tester.enterText(fields.at(2), 'secret123');
      await tester.tap(find.widgetWithText(InkWell, 'إنشاء حساب').last);
      await tester.pumpAndSettle();
      expect(appRouter.state.matchedLocation, '/login');
      expect(find.text('sara@yemtrip.app'), findsOneWidget);
      expect(find.text('حسابك غير مفعّل بعد'), findsOneWidget);
      expect(find.textContaining('يمكنك إعادة الإرسال بعد'), findsOneWidget);
      await _done(tester);
    });

    testWidgets('sign-up refuses a name over 60 characters and a weak password, in Arabic', (tester) async {
      final state = testState(signedIn: false);
      await _pump(tester, state, '/signup');
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'س' * 61);
      await tester.enterText(fields.at(1), 'sara@yemtrip.app');
      await tester.enterText(fields.at(2), 'secret123');
      await tester.tap(find.widgetWithText(InkWell, 'إنشاء حساب').last);
      await tester.pump();
      expect(find.text('الاسم طويل جدًا، الحد الأقصى 60 حرفًا'), findsOneWidget);
      expect(appRouter.state.matchedLocation, '/signup');
      await tester.pump(const Duration(seconds: 5));

      await tester.enterText(fields.at(0), 'سارة');
      await tester.enterText(fields.at(2), 'onlyletters');
      await tester.tap(find.widgetWithText(InkWell, 'إنشاء حساب').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 750));
      expect(find.text('كلمة المرور يجب أن تحتوي على حروف وأرقام'), findsOneWidget);
      expect(appRouter.state.matchedLocation, '/signup');
      await _done(tester);
    });

    testWidgets('activated page, signed out (other device) → login', (tester) async {
      await _pump(tester, testState(signedIn: false), '/activated');
      expect(appRouter.state.matchedLocation, '/activated');
      expect(find.text('تم تفعيل حسابك بنجاح'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      await tester.tap(find.text('ابدأ الاستكشاف'));
      await tester.pumpAndSettle();
      expect(appRouter.state.matchedLocation, '/login');
    });

    testWidgets('activated page, signed in (same browser) → home', (tester) async {
      await _pump(tester, testState(), '/activated');
      expect(find.text('أهلًا بك في YEMTRIP! يمكنك الآن استخدام كل الميزات.'), findsOneWidget);
      await tester.tap(find.text('ابدأ الاستكشاف'));
      await tester.pumpAndSettle();
      expect(appRouter.state.matchedLocation, '/home');
    });

    testWidgets('an expired link shows a clear message', (tester) async {
      await _pump(tester, testState(signedIn: false), 'error=access_denied&error_code=otp_expired&error_description=x');
      expect(appRouter.state.matchedLocation, '/activated');
      expect(find.text('رابط التفعيل غير صالح أو انتهت صلاحيته'), findsOneWidget);
    });
  });

  group('email template', () {
    final html = File('supabase/templates/confirm_signup.html').readAsStringSync();

    test('uses the confirmation link (button + fallback), never a code', () {
      expect('{{ .ConfirmationURL }}'.allMatches(html).length, 3); // button href, fallback href + text
      expect(html, isNot(contains('.Token')));
    });

    test('name from sign-up metadata, else the email', () {
      expect(html, contains('{{ if .Data.full_name }}{{ .Data.full_name }}{{ else }}{{ .Email }}{{ end }}'));
    });

    test('RTL, brand colors, public PNG logo, email-safe', () {
      expect(html, contains('dir="rtl"'));
      expect(html, contains('#00A8A8'));
      expect(html, contains('#F7FBFC'));
      expect(html, contains('src="https://yemtrip.vercel.app/email/yemtrip-logo.png"'));
      expect(File('web/email/yemtrip-logo.png').existsSync(), isTrue, reason: 'deployed with the site');
      expect(html, isNot(contains('<script')));
      expect(html, isNot(contains('<style')));
      expect(html, isNot(contains('.svg')));
      expect(html, contains('تفعيل الحساب | Activate account'));
      expect(html, contains('إذا لم تنشئ هذا الحساب، تجاهل هذه الرسالة'));
    });
  });
}
