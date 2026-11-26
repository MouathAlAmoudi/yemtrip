import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/access.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../data/app_state.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/buttons.dart';
import '../../widgets/yemtrip_logo.dart';

/// Shared layout for Figma "تسجيل الدخول" and "إنشاء حساب" (Supabase email + password).
class _AuthScaffold extends StatelessWidget {
  const _AuthScaffold({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.auth, 17, AppSpacing.auth, 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 316),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: YemtripLogo(size: 180, showWordmark: true)),
                      const SizedBox(height: 40),
                      ...children,
                      const SizedBox(height: 51),
                      const SocialButtons(),
                    ],
                  ),
                ),
              ),
            ),
            // Language toggle (not in Figma; needed for the English mode).
            PositionedDirectional(
              top: 4,
              end: 8,
              child: TextButton.icon(
                onPressed: () => AppScope.read(context).toggleLanguage(),
                icon: const Icon(Icons.language, size: 16),
                label: Text(context.tr('lang_toggle')),
                style: TextButton.styleFrom(foregroundColor: context.palette.hint, textStyle: context.text.checkLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 20pt checkbox (radius 6, #D3D3D3 2pt stroke) + "تذكرني".
class _RememberMe extends StatefulWidget {
  const _RememberMe();
  @override
  State<_RememberMe> createState() => _RememberMeState();
}

class _RememberMeState extends State<_RememberMe> {
  bool _value = false;
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => setState(() => _value = !_value),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: _value ? context.palette.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: _value ? context.palette.primary : context.palette.checkbox, width: 2),
            ),
            child: _value ? const Icon(Icons.check_rounded, size: 14, color: Colors.white) : null,
          ),
          const SizedBox(width: 8),
          Text(context.tr('remember_me'), style: context.text.checkLabel),
        ],
      ),
    );
  }
}

/// Checks the form before calling Supabase. Returns an app_strings key or null.
String? _validate({String? name, required String email, required String password}) {
  if ((name != null && name.trim().isEmpty) || email.trim().isEmpty || password.isEmpty) return 'err_fill_fields';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim())) return 'err_invalid_email';
  if (password.length < 6) return 'err_short_password';
  return null;
}

void _showMessage(BuildContext context, String key, {bool error = true}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(context.tr(key)),
      backgroundColor: error ? AppColors.danger : null,
      duration: const Duration(seconds: 5),
    ));
}

/// "الدخول كزائر": browse without an account (chat, plans, favorites and
/// reviews ask for an account).
class _GuestButton extends StatelessWidget {
  const _GuestButton();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton.icon(
        onPressed: () {
          AppScope.read(context).enterGuestMode();
          context.go('/home');
        },
        icon: const Icon(Icons.travel_explore_rounded, size: 18),
        label: Text(context.tr('continue_guest')),
        style: TextButton.styleFrom(
          foregroundColor: context.palette.primaryDark,
          textStyle: context.text.mediumButton,
          minimumSize: const Size(48, 44),
        ),
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.from});

  /// Page to return to after signing in (checked by [safeReturnPath]).
  final String? from;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final invalid = _validate(email: _email.text, password: _password.text);
    if (invalid != null) return _showMessage(context, invalid);
    setState(() => _busy = true);
    final r = await AppScope.read(context).signIn(_email.text, _password.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) return _showMessage(context, r.errorKey!);
    context.go(safeReturnPath(widget.from) ?? '/home');
  }

  @override
  Widget build(BuildContext context) {
    return _AuthScaffold(
      children: [
        AppTextField(
            label: context.tr('email'),
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textDirection: TextDirection.ltr),
        const SizedBox(height: 38),
        AppTextField(label: context.tr('password'), controller: _password, isPassword: true),
        const SizedBox(height: 17),
        SizedBox(
          height: 26,
          child: Row(
            children: [
              const _RememberMe(),
              const SizedBox(width: 8),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: InkWell(
                      onTap: () => _showMessage(context, 'soon', error: false),
                      child: Text(context.tr('forgot_password'), style: context.text.checkLabel),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 98),
        OutlineAppButton(
          label: context.tr('signup'),
          onPressed: () => context.push(authPath('/signup', from: widget.from)),
        ),
        const SizedBox(height: 19),
        PrimaryButton(label: context.tr('login'), loading: _busy, onPressed: _busy ? null : _submit),
        const SizedBox(height: 8),
        const _GuestButton(),
      ],
    );
  }
}

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key, this.from});

  /// Page to return to after signing in (checked by [safeReturnPath]).
  final String? from;

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final invalid = _validate(name: _name.text, email: _email.text, password: _password.text);
    if (invalid != null) return _showMessage(context, invalid);
    setState(() => _busy = true);
    final r = await AppScope.read(context).signUp(_name.text, _email.text, _password.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) return _showMessage(context, r.errorKey!);
    if (r.needsEmailConfirmation) {
      _showMessage(context, 'check_email_confirm', error: false);
      context.go(authPath('/login', from: widget.from));
      return;
    }
    context.go(safeReturnPath(widget.from) ?? '/home');
  }

  @override
  Widget build(BuildContext context) {
    return _AuthScaffold(
      children: [
        AppTextField(label: context.tr('full_name'), controller: _name),
        const SizedBox(height: 38),
        AppTextField(
            label: context.tr('email'),
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textDirection: TextDirection.ltr),
        const SizedBox(height: 38),
        AppTextField(label: context.tr('password'), controller: _password, isPassword: true),
        const SizedBox(height: 17),
        SizedBox(
          height: 26,
          child: Row(
            children: [
              const _RememberMe(),
              const SizedBox(width: 8),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(context.tr('have_account'),
                            style: context.text.checkLabel.copyWith(fontWeight: FontWeight.w400)),
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: () => context.canPop() ? context.pop() : context.go(authPath('/login', from: widget.from)),
                          child: Text(context.tr('login'), style: context.text.checkLabel.copyWith(color: context.palette.black)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 46),
        PrimaryButton(label: context.tr('signup'), loading: _busy, onPressed: _busy ? null : _submit),
        const SizedBox(height: 8),
        const _GuestButton(),
      ],
    );
  }
}
