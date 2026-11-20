import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../data/app_state.dart';
import '../../data/catalog.dart';
import '../../widgets/buttons.dart';

/// Figma "صفحة الترحيب_1/2/3" (onboarding1-3.png).
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _index = 0;

  /// image, title, body, overlay (gradient end stop, layer opacity) from Figma.
  static const _pages = [
    (Img.onboarding1, 'onb1_title', 'onb1_body', 0.45, 0.60),
    (Img.onboarding2, 'onb2_title', 'onb2_body', 0.50, 0.82),
    (Img.onboarding3, 'onb3_title', 'onb3_body', 0.65, 0.80),
  ];

  void _next() {
    if (_index == _pages.length - 1) {
      context.go('/login');
    } else {
      _controller.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: _pages.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, i) => _Background(image: _pages[i].$1, stop: _pages[i].$4, opacity: _pages[i].$5),
          ),
          // Language toggle + skip (not in Figma; needed for the English toggle).
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  _GlassButton(
                    label: context.tr('lang_toggle'),
                    icon: Icons.language,
                    onTap: () => AppScope.read(context).toggleLanguage(),
                  ),
                  const Spacer(),
                  // Keep the space on the last page so the language button doesn't move.
                  Visibility(
                    visible: _index < _pages.length - 1,
                    maintainSize: true,
                    maintainAnimation: true,
                    maintainState: true,
                    child: _GlassButton(label: context.tr('skip'), onTap: () => context.go('/login')),
                  ),
                ],
              ),
            ),
          ),
          // Text, indicator and button — positions measured from the 390x844 frame.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 390),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.onboarding, 0, AppSpacing.onboarding, 61),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: Column(
                            key: ValueKey(_index),
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsetsDirectional.only(end: 27),
                                child: Text(context.tr(_pages[_index].$2), style: context.text.onbTitle),
                              ),
                              const SizedBox(height: 25),
                              Padding(
                                padding: const EdgeInsetsDirectional.only(end: 27),
                                child: Text(context.tr(_pages[_index].$3), style: context.text.onbBody),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 25),
                        _Indicator(index: _index, count: _pages.length),
                        const SizedBox(height: 99),
                        PrimaryButton(
                          label: context.tr(_index == _pages.length - 1 ? 'start' : 'next'),
                          onPressed: _next,
                          bold: true,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Background extends StatelessWidget {
  const _Background({required this.image, required this.stop, required this.opacity});
  final String image;
  final double stop;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(image, fit: BoxFit.cover),
        // Figma: linear gradient top→bottom, transparent → black at [stop], layer opacity [opacity].
        Opacity(
          opacity: opacity,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: const [Colors.transparent, Colors.black],
                stops: [0, stop],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Three 100x2 lines, 8pt apart; filled from the start side.
class _Indicator extends StatelessWidget {
  const _Indicator({required this.index, required this.count});
  final int index;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              height: 2,
              color: i <= index ? context.palette.primary : AppColors.indicatorInactive,
            ),
          ),
        ],
      ],
    );
  }
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({required this.label, required this.onTap, this.icon});
  final String label;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.25),
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, color: Colors.white, size: 16), const SizedBox(width: 6)],
              Text(label, style: AppText.plex(13, FontWeight.w600, color: Colors.white)),
            ],
          ),
        ),
      ),
    );
  }
}
