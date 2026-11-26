import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/media/image_prep.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../data/app_state.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';
import '../reviews/reviews_widgets.dart';
import '../../widgets/user_media.dart';

/// "ملفي الشخصي": banner, picture, name (editable) and the user's reviews.
class MyProfileScreen extends StatefulWidget {
  const MyProfileScreen({super.key});

  @override
  State<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends State<MyProfileScreen> {
  final Set<ProfileImageKind> _busy = {};

  void _snack(String text, {VoidCallback? retry, bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(text),
        backgroundColor: error ? AppColors.danger : null,
        action: retry == null
            ? null
            : SnackBarAction(label: context.tr('retry'), textColor: Colors.white, onPressed: retry),
      ));
  }

  Future<void> _changeImage(ProfileImageKind kind) async {
    final state = AppScope.read(context);
    final has = (kind == ProfileImageKind.avatar ? state.avatarUrl : state.bannerUrl) != null;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            ListTile(
              leading: Icon(Icons.photo_library_outlined, color: context.palette.primaryDark),
              title: Text(context.tr('pick_from_gallery')),
              onTap: () => Navigator.pop(ctx, 'pick'),
            ),
            if (has)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
                title: Text(context.tr(kind == ProfileImageKind.avatar ? 'remove_avatar' : 'remove_banner')),
                onTap: () => Navigator.pop(ctx, 'remove'),
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'remove') return _remove(kind);

    final XFile? file;
    try {
      file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2400, maxHeight: 2400, imageQuality: 95);
    } catch (e) {
      debugPrint('pickImage failed: $e');
      if (mounted) _snack(context.tr('img_pick_failed'), error: true);
      return;
    }
    if (file == null || !mounted) return;
    setState(() => _busy.add(kind));
    try {
      final jpeg = prepareProfileImage(await file.readAsBytes(), kind);
      await _upload(kind, jpeg);
    } on BadImageException {
      if (mounted) _snack(context.tr('img_bad'), error: true);
    } catch (e) {
      debugPrint('prepare image failed: $e');
      if (mounted) _snack(context.tr('img_bad'), error: true);
    }
    if (mounted) setState(() => _busy.remove(kind));
  }

  Future<void> _upload(ProfileImageKind kind, Uint8List jpeg) async {
    setState(() => _busy.add(kind));
    final ok = await AppScope.read(context).setProfileImage(kind, jpeg);
    if (!mounted) return;
    setState(() => _busy.remove(kind));
    ok
        ? _snack(context.tr('img_saved'))
        : _snack(context.tr('img_upload_failed'), error: true, retry: () => _upload(kind, jpeg));
  }

  Future<void> _remove(ProfileImageKind kind) async {
    setState(() => _busy.add(kind));
    final ok = await AppScope.read(context).removeProfileImage(kind);
    if (!mounted) return;
    setState(() => _busy.remove(kind));
    if (!ok) _snack(context.tr('img_remove_failed'), error: true, retry: () => _remove(kind));
  }

  Future<void> _editName() async {
    final state = AppScope.read(context);
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(initial: state.displayName),
    );
    if (name == null || !mounted || name.trim() == state.displayName) return;
    final ok = await state.updateName(name);
    if (!mounted) return;
    ok ? _snack(context.tr('name_saved')) : _snack(context.tr('name_failed'), error: true, retry: _editName);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Scaffold(
      appBar: SimpleBar(title: context.tr('my_profile'), fallback: '/account'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.page, 24, AppSpacing.page, 40),
        children: [
          ProfileHeaderCard(
            name: state.displayName,
            email: state.user?.email,
            avatarUrl: state.avatarUrl,
            bannerUrl: state.bannerUrl,
            busy: _busy,
            onEditAvatar: () => _changeImage(ProfileImageKind.avatar),
            onEditBanner: () => _changeImage(ProfileImageKind.banner),
            onEditName: _editName,
          ),
          const SizedBox(height: 28),
          Text(context.tr('my_reviews'), style: context.text.detailSection),
          const SizedBox(height: 8),
          UserReviewsList(emptyTitle: context.tr('my_reviews_empty'), emptyBody: context.tr('my_reviews_empty_body')),
        ],
      ),
    );
  }
}

/// Another user's public page: banner, picture, name and their reviews.
/// Never shows the email (the `public_profiles` view has no such column).
class PublicProfileScreen extends StatefulWidget {
  const PublicProfileScreen({super.key, required this.userId});
  final String userId;

  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> {
  late Future<Profile?> _profile = _fetch();

  Future<Profile?> _fetch() => AppScope.read(context).publicProfile(widget.userId);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: SimpleBar(title: context.tr('public_profile')),
      body: FutureBuilder<Profile?>(
        future: _profile,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return EmptyState(
              icon: Icons.wifi_off_rounded,
              title: context.tr('profile_load_failed'),
              action: TextButton.icon(
                onPressed: () => setState(() => _profile = _fetch()),
                icon: const Icon(Icons.refresh_rounded),
                label: Text(context.tr('retry')),
              ),
            );
          }
          final p = snap.data;
          if (p == null) {
            return EmptyState(icon: Icons.person_off_outlined, title: context.tr('profile_not_found'));
          }
          final name = (p.name?.trim().isNotEmpty ?? false) ? p.name!.trim() : context.tr('reviewer_anonymous');
          return ListView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.page, 24, AppSpacing.page, 40),
            children: [
              ProfileHeaderCard(name: name, avatarUrl: p.avatarUrl, bannerUrl: p.bannerUrl),
              const SizedBox(height: 28),
              Text(context.tr('their_reviews'), style: context.text.detailSection),
              const SizedBox(height: 8),
              UserReviewsList(userId: p.id, emptyTitle: context.tr('no_reviews_user')),
            ],
          );
        },
      ),
    );
  }
}

/// Banner + overlapping picture + name. Used by "My profile" (editable, with
/// the email) and later by public profiles (no email, not editable).
class ProfileHeaderCard extends StatelessWidget {
  const ProfileHeaderCard({
    super.key,
    required this.name,
    required this.avatarUrl,
    required this.bannerUrl,
    this.email,
    this.busy = const {},
    this.onEditAvatar,
    this.onEditBanner,
    this.onEditName,
  });

  final String name;
  final String? email;
  final String? avatarUrl;
  final String? bannerUrl;
  final Set<ProfileImageKind> busy;
  final VoidCallback? onEditAvatar;
  final VoidCallback? onEditBanner;
  final VoidCallback? onEditName;

  static const _bannerH = 130.0;
  static const _avatar = 96.0;

  @override
  Widget build(BuildContext context) {
    final editable = onEditAvatar != null;
    return Container(
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.button),
        border: context.palette.cardOutline,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: _bannerH + _avatar / 2,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: ProfileBanner(
                    url: bannerUrl,
                    height: _bannerH,
                    emptyHint: editable ? context.tr('add_banner') : null,
                  ),
                ),
                if (onEditBanner != null)
                  PositionedDirectional(
                    top: 10,
                    end: 10,
                    child: _EditBadge(
                      tooltip: context.tr('change_banner'),
                      busy: busy.contains(ProfileImageKind.banner),
                      onTap: onEditBanner!,
                    ),
                  ),
                PositionedDirectional(
                  start: 20,
                  top: _bannerH - _avatar / 2,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      UserAvatar(url: avatarUrl, size: _avatar, ringWidth: 3),
                      if (onEditAvatar != null)
                        PositionedDirectional(
                          end: -4,
                          bottom: -2,
                          child: _EditBadge(
                            tooltip: context.tr('change_avatar'),
                            busy: busy.contains(ProfileImageKind.avatar),
                            onTap: onEditAvatar!,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 12, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textDirection: textDirectionFor(name),
                          style: context.text.profileName),
                    ),
                    if (onEditName != null)
                      IconButton(
                        tooltip: context.tr('edit_name'),
                        onPressed: onEditName,
                        icon: Icon(Icons.edit_outlined, size: 20, color: context.palette.primaryDark),
                      ),
                  ],
                ),
                if (email != null && email!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(email!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.ltr,
                      style: context.text.profileEmail),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Small round camera button on the picture / banner.
class _EditBadge extends StatelessWidget {
  const _EditBadge({required this.tooltip, required this.busy, required this.onTap});
  final String tooltip;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: context.palette.primary,
        shape: CircleBorder(side: BorderSide(color: context.palette.surface, width: 2)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: busy ? null : onTap,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Center(
              child: busy
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: context.palette.onPrimary),
                    )
                  : Icon(Icons.photo_camera_outlined, size: 18, color: context.palette.onPrimary),
            ),
          ),
        ),
      ),
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial});
  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.tr('edit_name')),
      content: TextField(
        controller: _c,
        autofocus: true,
        maxLength: AppState.maxNameLength,
        decoration: InputDecoration(labelText: context.tr('full_name')),
        onChanged: (_) => setState(() {}),
        onSubmitted: (v) => v.trim().isEmpty ? null : Navigator.pop(context, v.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.tr('cancel'))),
        FilledButton(
          onPressed: _c.text.trim().isEmpty ? null : () => Navigator.pop(context, _c.text.trim()),
          style: FilledButton.styleFrom(
            backgroundColor: context.palette.primary,
            foregroundColor: context.palette.black,
            elevation: 0,
          ),
          child: Text(context.tr('save')),
        ),
      ],
    );
  }
}
