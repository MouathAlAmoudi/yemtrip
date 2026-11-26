import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../data/app_state.dart';
import '../../core/router/access.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_top_bar.dart';
import '../../widgets/buttons.dart';
import '../../widgets/common.dart';
import '../../widgets/place_cards.dart';
import '../../widgets/user_media.dart';
import '../../widgets/yemtrip_logo.dart';

/// Figma "حسابي" (account.png). "حجوزاتي" → My Trips; "طرق الدفع" removed (no payments).
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    if (!state.isSignedIn) return const _GuestAccount();
    return Scaffold(
      appBar: AppTopBar(title: context.tr('nav_account'), showSearch: false),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.page, 24, AppSpacing.page, 110),
        children: [
          const _ProfileCard(),
          const SizedBox(height: 24),
          MenuTile(
            icon: AppIcons.menuTrips,
            label: context.tr('my_trips'),
            badge: '${state.trips.length}',
            onTap: () => context.push('/my-trips'),
          ),
          const SizedBox(height: 12),
          MenuTile(
            icon: AppIcons.menuFavorites,
            label: context.tr('favorites'),
            badge: '${state.favorites.length}',
            onTap: () => context.push('/favorites'),
          ),
          const SizedBox(height: 12),
          MenuTile(icon: AppIcons.menuSettings, label: context.tr('settings'), onTap: () => context.push('/settings')),
          const SizedBox(height: 30),
          OutlineAppButton(
            label: context.tr('logout'),
            color: AppColors.danger,
            borderColor: AppColors.dangerBorder,
            background: Colors.transparent,
            onPressed: () async {
              await AppScope.read(context).signOut();
              if (context.mounted) context.go('/login');
            },
          ),
        ],
      ),
    );
  }
}

/// Account tab for a guest: invite to sign up / log in, settings still open.
class _GuestAccount extends StatelessWidget {
  const _GuestAccount();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppTopBar(title: context.tr('nav_account'), showSearch: false),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.page, 24, AppSpacing.page, 110),
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            decoration: BoxDecoration(
              color: context.palette.surface,
              borderRadius: BorderRadius.circular(AppRadius.button),
              border: context.palette.cardOutline,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: UserAvatar(url: null, size: 64)),
                const SizedBox(height: 14),
                Text(context.tr('guest_title'), textAlign: TextAlign.center, style: context.text.cardTitle),
                const SizedBox(height: 6),
                Text(context.tr('guest_need_account_body'),
                    textAlign: TextAlign.center, style: context.text.cardLocation),
                const SizedBox(height: 20),
                PrimaryButton(label: context.tr('signup'), onPressed: () => context.push(authPath('/signup', from: '/account'))),
                const SizedBox(height: 12),
                OutlineAppButton(label: context.tr('login'), onPressed: () => context.push(authPath('/login', from: '/account'))),
              ],
            ),
          ),
          const SizedBox(height: 24),
          MenuTile(icon: AppIcons.menuSettings, label: context.tr('settings'), onTap: () => context.push('/settings')),
        ],
      ),
    );
  }
}

/// Figma "معلومات المستخدم": 342x226 card (radius 14) with a 90pt banner and
/// a 64pt picture overlapping it. Empty banner/picture = neutral placeholders.
/// Tapping the card opens "My profile"; tapping the picture enlarges it.
class _ProfileCard extends StatelessWidget {
  const _ProfileCard();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Material(
      color: context.palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.button),
        side: BorderSide(color: context.palette.cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/profile'),
        child: SizedBox(
          height: 226,
          child: Stack(
            children: [
              Positioned(left: 0, right: 0, top: 0, child: ProfileBanner(url: state.bannerUrl, height: 90)),
              PositionedDirectional(
                start: 24,
                top: 58,
                child: UserAvatar(url: state.avatarUrl, size: 64, ringWidth: 2),
              ),
              PositionedDirectional(
                start: 24,
                end: 20,
                top: 141,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.profileName,
                          ),
                          const SizedBox(height: 9),
                          Text(
                            state.user?.email ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textDirection: TextDirection.ltr,
                            style: context.text.profileEmail,
                          ),
                        ],
                      ),
                    ),
                    Semantics(
                      label: context.tr('my_profile'),
                      child: AppIcon(AppIcons.chevronEnd,
                          width: 7.7, height: 11, mirror: true, color: context.palette.profileText),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final favs = state.favorites.map(state.placeById).nonNulls.toList();
    return Scaffold(
      appBar: SimpleBar(title: context.tr('favorites')),
      body: favs.isEmpty
          ? EmptyState(icon: Icons.favorite_border_rounded, title: context.tr('no_favorites'))
          : ListView.separated(
              padding: const EdgeInsets.all(24),
              itemCount: favs.length,
              separatorBuilder: (_, _) => const SizedBox(height: 16),
              itemBuilder: (_, i) => PlaceListCard(
                place: favs[i],
                trailing: IconButton(
                  icon: const Icon(Icons.favorite_rounded, color: Color(0xFFE53935)),
                  onPressed: () => state.toggleFavorite(favs[i].id),
                ),
              ),
            ),
    );
  }
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notifications = true;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Scaffold(
      appBar: SimpleBar(title: context.tr('settings')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          MenuTile(
            icon: Icons.language_rounded,
            label: context.tr('language'),
            onTap: state.toggleLanguage,
            trailing: SegmentedButton<bool>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: context.palette.primary,
                selectedForegroundColor: context.palette.textPrimary,
              ),
              segments: const [
                ButtonSegment(value: true, label: Text('عربي')),
                ButtonSegment(value: false, label: Text('EN')),
              ],
              selected: {state.isArabic},
              onSelectionChanged: (s) {
                if (s.first != state.isArabic) state.toggleLanguage();
              },
            ),
          ),
          const SizedBox(height: 12),
          // Appearance: Light / Dark / System (saved with shared_preferences).
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            decoration: BoxDecoration(
              color: context.palette.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: context.palette.cardOutline,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.contrast_rounded, size: 30, color: context.palette.menuIcon),
                    const SizedBox(width: 8),
                    Text(context.tr('appearance'), style: context.text.menuLabel),
                  ],
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, c) {
                    // Small phones: text only, so "حسب الجهاز" keeps its size on one line.
                    final narrow = c.maxWidth < 330;
                    return SegmentedButton<ThemeMode>(
                      showSelectedIcon: false,
                      style: SegmentedButton.styleFrom(
                        selectedBackgroundColor: context.palette.primary,
                        selectedForegroundColor: context.palette.onPrimary,
                        foregroundColor: context.palette.black,
                        side: BorderSide(color: context.palette.border),
                      ),
                      segments: [
                        ButtonSegment(
                          value: ThemeMode.light,
                          icon: narrow ? null : const Icon(Icons.light_mode_outlined),
                          label: _SegmentLabel(context.tr('theme_light')),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          icon: narrow ? null : const Icon(Icons.dark_mode_outlined),
                          label: _SegmentLabel(context.tr('theme_dark')),
                        ),
                        ButtonSegment(
                          value: ThemeMode.system,
                          icon: narrow ? null : const Icon(Icons.brightness_auto_outlined),
                          label: _SegmentLabel(context.tr('theme_system')),
                        ),
                      ],
                      selected: {state.themeMode},
                      onSelectionChanged: (s) => state.setThemeMode(s.first),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          MenuTile(
            icon: Icons.notifications_none_rounded,
            label: context.tr('notifications'),
            onTap: () => setState(() => _notifications = !_notifications),
            trailing: Switch(
              value: _notifications,
              activeTrackColor: context.palette.primary,
              onChanged: (v) => setState(() => _notifications = v),
            ),
          ),
          const SizedBox(height: 12),
          MenuTile(
            icon: Icons.info_outline_rounded,
            label: context.tr('about_app'),
            onTap: () => showAboutDialog(
              context: context,
              applicationName: 'YemTrip',
              applicationVersion: '1.0.0',
              applicationIcon: const YemtripLogo(size: 48),
            ),
          ),
          const SizedBox(height: 40),
          Center(child: Text('${context.tr('version')} 1.0.0', style: context.text.cardLocation)),
        ],
      ),
    );
  }
}

/// One-line segment label: shrinks on narrow phones instead of breaking a word
/// ("حسب الجهاز" used to wrap in the middle at 360 px).
class _SegmentLabel extends StatelessWidget {
  const _SegmentLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1, softWrap: false));
}
