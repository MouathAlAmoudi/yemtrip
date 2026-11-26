import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../data/app_state.dart';
import '../../data/models.dart';
import '../../widgets/account_gate.dart';
import '../../widgets/buttons.dart';
import '../../widgets/place_cards.dart';
import '../../widgets/user_media.dart';

/// "اليوم", "أمس", otherwise d/m/yyyy.
String formatReviewDate(BuildContext context, DateTime date, {DateTime? now}) {
  final today = DateUtils.dateOnly(now ?? DateTime.now());
  final day = DateUtils.dateOnly(date);
  final days = today.difference(day).inDays;
  if (days <= 0) return context.tr('today');
  if (days == 1) return context.tr('yesterday');
  return '${date.day}/${date.month}/${date.year}';
}

/// Five stars, the first [rating] filled.
class StarsRow extends StatelessWidget {
  const StarsRow({super.key, required this.rating, this.size = 14});
  final int rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.trf('stars_of_5', {'n': rating}),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 1; i <= 5; i++)
            Icon(i <= rating ? Icons.star_rounded : Icons.star_outline_rounded,
                size: size, color: i <= rating ? AppColors.star : context.palette.hint),
        ],
      ),
    );
  }
}

/// Opens a reviewer: my own → My profile, others → their public profile.
void openReviewer(BuildContext context, String userId) {
  final me = AppScope.read(context).user?.id;
  context.push(userId == me ? '/profile' : '/user/$userId');
}

/// One review: picture (opens the viewer), name (opens the profile), stars,
/// date and comment. [actions] = edit/delete for my own review.
class ReviewTile extends StatelessWidget {
  const ReviewTile({super.key, required this.review, this.mine = false, this.onEdit, this.onDelete});
  final Review review;
  final bool mine;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final name = (review.authorName?.trim().isNotEmpty ?? false) ? review.authorName!.trim() : context.tr('reviewer_anonymous');
    final comment = review.comment?.trim() ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UserAvatar(url: review.authorAvatarUrl, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(4),
                        onTap: () => openReviewer(context, review.userId),
                        child: Text(name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textDirection: textDirectionFor(name),
                            style: context.text.reviewName),
                      ),
                    ),
                    if (mine) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                        decoration: BoxDecoration(
                          color: context.palette.primary.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(context.tr('your_review'),
                            style: context.text.cardLocation.copyWith(color: context.palette.primaryDark)),
                      ),
                    ],
                    const Spacer(),
                    Text(formatReviewDate(context, review.createdAt), style: context.text.reviewDate),
                  ],
                ),
                const SizedBox(height: 5),
                StarsRow(rating: review.rating),
                if (comment.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(comment, textDirection: textDirectionFor(comment), style: context.text.reviewText),
                ],
                if (review.edited) ...[
                  const SizedBox(height: 4),
                  Text(context.tr('review_edited'), style: context.text.reviewDate),
                ],
                if (mine)
                  Row(
                    children: [
                      TextButton.icon(
                        onPressed: onEdit,
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: Text(context.tr('edit')),
                        style: TextButton.styleFrom(foregroundColor: context.palette.primaryDark),
                      ),
                      TextButton.icon(
                        onPressed: onDelete,
                        icon: const Icon(Icons.delete_outline_rounded, size: 16),
                        label: Text(context.tr('delete')),
                        style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Bottom sheet: pick 1–5 stars + optional comment (≤ 500). Pops (rating, comment).
class ReviewFormSheet extends StatefulWidget {
  const ReviewFormSheet({super.key, this.existing});
  final Review? existing;

  @override
  State<ReviewFormSheet> createState() => _ReviewFormSheetState();
}

class _ReviewFormSheetState extends State<ReviewFormSheet> {
  late int _rating = widget.existing?.rating ?? 0;
  late final _comment = TextEditingController(text: widget.existing?.comment ?? '');

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.page, 20, AppSpacing.page, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(context.tr(widget.existing == null ? 'add_review' : 'edit_review'),
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 1; i <= 5; i++)
                      IconButton(
                        tooltip: context.trf('stars_of_5', {'n': i}),
                        iconSize: 38,
                        onPressed: () => setState(() => _rating = i),
                        icon: Icon(i <= _rating ? Icons.star_rounded : Icons.star_outline_rounded,
                            color: i <= _rating ? AppColors.star : context.palette.hint),
                      ),
                  ],
                ),
              ),
              if (_rating == 0)
                Center(child: Text(context.tr('review_pick_stars'), style: context.text.cardLocation)),
              const SizedBox(height: 12),
              TextField(
                controller: _comment,
                minLines: 3,
                maxLines: 6,
                maxLength: Review.maxComment,
                textInputAction: TextInputAction.newline,
                decoration: InputDecoration(
                  hintText: context.tr('review_comment_hint'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.card)),
                ),
              ),
              const SizedBox(height: 12),
              PrimaryButton(
                label: context.tr('save'),
                onPressed: _rating == 0 ? null : () => Navigator.pop(context, (_rating, _comment.text.trim())),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Reviews part of the place details: average + count, my review (edit /
/// delete) or "أضف تقييمك", the list, and the empty state.
class ReviewsSection extends StatefulWidget {
  const ReviewsSection({super.key, required this.place});
  final Place place;

  @override
  State<ReviewsSection> createState() => _ReviewsSectionState();
}

class _ReviewsSectionState extends State<ReviewsSection> {
  List<Review>? _reviews;
  bool _failed = false;
  int? _version;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final v = AppScope.of(context).reviewsVersion;
    if (v != _version) {
      _version = v;
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final list = await AppScope.read(context).reviewsFor(widget.place);
      if (mounted) setState(() => _reviews = list);
    } catch (e) {
      debugPrint('load reviews failed: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  void _snack(String key, {VoidCallback? retry, bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(context.tr(key)),
        backgroundColor: error ? AppColors.danger : null,
        action: retry == null ? null : SnackBarAction(label: context.tr('retry'), textColor: Colors.white, onPressed: retry),
      ));
  }

  Future<void> _openForm({Review? existing}) async {
    if (!requireAccount(context)) return;
    final result = await showModalBottomSheet<(int, String)>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ReviewFormSheet(existing: existing),
    );
    if (result == null || !mounted) return;
    await _save(result.$1, result.$2, existing);
  }

  Future<void> _save(int rating, String comment, Review? existing) async {
    setState(() => _busy = true);
    final err = await AppScope.read(context).saveReview(widget.place, rating, comment, existing: existing);
    if (!mounted) return;
    setState(() => _busy = false);
    err == null
        ? _snack('review_saved')
        : _snack(err, error: true, retry: () => _save(rating, comment, existing));
  }

  Future<void> _delete(Review r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('delete_review_q')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(context.tr('cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(context.tr('delete')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final done = await AppScope.read(context).deleteReview(widget.place, r);
    if (!mounted) return;
    setState(() => _busy = false);
    done ? _snack('review_deleted') : _snack('review_delete_failed', error: true, retry: () => _delete(r));
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final place = state.placeById(widget.place.id) ?? widget.place;
    final me = state.user?.id;
    final reviews = _reviews;
    final mine = reviews?.where((r) => r.userId == me).firstOrNull;
    final others = reviews?.where((r) => r.userId != me).toList() ?? const <Review>[];
    final count = place.reviewsCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                count == 0 ? context.tr('reviews_title') : '${context.tr('reviews_title')} ($count)',
                style: context.text.detailSection,
              ),
            ),
            if (place.rating case final r?) ...[
              Text(r.toStringAsFixed(1), style: context.text.ratingBig.copyWith(color: context.palette.black)),
              const SizedBox(width: 4),
              const Icon(Icons.star_rounded, color: AppColors.star, size: 22),
            ] else
              Text(context.tr('new_place'), style: context.text.rating.copyWith(color: AppColors.star)),
          ],
        ),
        const SizedBox(height: 16),
        if (reviews == null && !_failed)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_failed)
          _InlineError(onRetry: _load)
        else ...[
          if (mine != null)
            ReviewTile(
              review: mine,
              mine: true,
              onEdit: _busy ? null : () => _openForm(existing: mine),
              onDelete: _busy ? null : () => _delete(mine),
            )
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: OutlineAppButton(
                label: context.tr('add_review'),
                icon: Icons.rate_review_outlined,
                height: 46,
                color: context.palette.primaryDark,
                borderColor: context.palette.primary,
                onPressed: _busy ? null : () => _openForm(),
              ),
            ),
          if (reviews!.isEmpty)
            _NoReviews()
          else
            for (final r in others) ReviewTile(review: r),
        ],
      ],
    );
  }
}

class _NoReviews extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: context.palette.cardOutline,
      ),
      child: Column(
        children: [
          Icon(Icons.reviews_outlined, size: 36, color: context.palette.primaryDark),
          const SizedBox(height: 10),
          Text(context.tr('no_reviews'), textAlign: TextAlign.center, style: context.text.cardTitle),
        ],
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(context.tr('reviews_load_failed'), textAlign: TextAlign.center, style: context.text.cardLocation),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded),
          label: Text(context.tr('retry')),
          style: TextButton.styleFrom(foregroundColor: context.palette.primaryDark),
        ),
      ],
    );
  }
}

/// A review in a profile list: the place (photo + name → details), stars,
/// date and comment.
class UserReviewTile extends StatelessWidget {
  const UserReviewTile({super.key, required this.review});
  final Review review;

  @override
  Widget build(BuildContext context) {
    final place = AppScope.of(context).placeById(review.placeId);
    if (place == null) return const SizedBox.shrink();
    final comment = review.comment?.trim() ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: context.palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: context.palette.cardBorder),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.card),
          onTap: () => context.push('/place/${place.id}'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppImage(place.image, width: 64, height: 64, radius: 10),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(place.name.of(context),
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.cardTitle),
                          ),
                          Text(formatReviewDate(context, review.createdAt), style: context.text.reviewDate),
                        ],
                      ),
                      const SizedBox(height: 4),
                      StarsRow(rating: review.rating),
                      if (comment.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(comment,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            textDirection: textDirectionFor(comment),
                            style: context.text.reviewText),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Loads and lists one user's reviews (My profile / public profile).
class UserReviewsList extends StatefulWidget {
  const UserReviewsList({super.key, this.userId, required this.emptyTitle, this.emptyBody});

  /// Null = the signed-in user.
  final String? userId;
  final String emptyTitle;
  final String? emptyBody;

  @override
  State<UserReviewsList> createState() => _UserReviewsListState();
}

class _UserReviewsListState extends State<UserReviewsList> {
  List<Review>? _reviews;
  bool _failed = false;
  int? _version;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final v = AppScope.of(context).reviewsVersion;
    if (v != _version) {
      _version = v;
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final list = await AppScope.read(context).reviewsBy(widget.userId);
      if (mounted) setState(() => _reviews = list);
    } catch (e) {
      debugPrint('load user reviews failed: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return _InlineError(onRetry: _load);
    final list = _reviews;
    if (list == null) {
      return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
    }
    if (list.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        decoration: BoxDecoration(
          color: context.palette.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: context.palette.cardOutline,
        ),
        child: Column(
          children: [
            Icon(Icons.rate_review_outlined, size: 36, color: context.palette.primaryDark),
            const SizedBox(height: 10),
            Text(widget.emptyTitle, textAlign: TextAlign.center, style: context.text.cardTitle),
            if (widget.emptyBody != null) ...[
              const SizedBox(height: 4),
              Text(widget.emptyBody!, textAlign: TextAlign.center, style: context.text.cardLocation),
            ],
          ],
        ),
      );
    }
    return Column(children: [for (final r in list) UserReviewTile(review: r)]);
  }
}
