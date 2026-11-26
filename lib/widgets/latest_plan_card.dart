import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_strings.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../data/agent_models.dart';
import '../data/app_state.dart';
import '../features/trips/trip_result_view.dart';
import 'app_icon.dart';
import 'place_cards.dart';
import 'account_gate.dart';

/// Home card "Your latest trip plan". Same layout as the Figma "حجز قادم" card
/// (342x181, #095446, radius 16), with the booking content replaced by the plan.
class LatestPlanCard extends StatelessWidget {
  const LatestPlanCard({super.key, required this.trip});

  /// The user's newest saved plan (null → inviting empty state).
  final SavedTrip? trip;

  @override
  Widget build(BuildContext context) {
    final plan = trip;
    final state = AppScope.of(context);
    final firstPlace = plan?.result.plan?.placeIds.map(state.placeById).nonNulls.firstOrNull;
    final titleStyle = AppText.plex(16, FontWeight.w700, lh: 24, color: AppColors.planCardText);
    final subStyle = AppText.plex(12, FontWeight.w500, lh: 16, color: AppColors.planCardSubtitle);
    final btnText = AppText.plex(13, FontWeight.w600, lh: 16.9, ls: 0.26);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
      decoration: BoxDecoration(
        color: context.palette.planCard,
        borderRadius: BorderRadius.circular(AppRadius.big),
        border: context.palette.cardOutline,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 13, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 23,
                  child: Row(
                    children: [
                      const AppIcon(AppIcons.planHeader, size: 14, color: Colors.white),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(context.tr('latest_plan'),
                            style: AppText.plex(11, FontWeight.w600, lh: 24, color: Colors.white)),
                      ),
                      if (plan != null) ...[
                        InkResponse(
                          radius: 16,
                          onTap: () => pushWithAccount(context, '/plan-trip'),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6),
                            child: Icon(Icons.add_rounded, size: 18, color: AppColors.planCardSubtitle),
                          ),
                        ),
                        Container(
                          width: 70,
                          alignment: Alignment.center,
                          decoration:
                              BoxDecoration(color: context.palette.badge, borderRadius: BorderRadius.circular(AppRadius.card)),
                          child: Text(daysLabel(context, plan.daysCount),
                              style: AppText.plex(10, FontWeight.w600, lh: 24, color: Colors.white)),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  // Figma height 82; grows instead of clipping with large text.
                  constraints: const BoxConstraints(minHeight: 82),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    border: context.palette.cardOutline,
                  ),
                  child: Row(
                    children: [
                      if (firstPlace != null)
                        AppImage(firstPlace.image, width: 58, height: 58)
                      else
                        Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(AppRadius.tile)),
                          child: const Icon(Icons.auto_awesome, color: Colors.white),
                        ),
                      const SizedBox(width: 17),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              plan == null
                                  ? context.tr('no_plan_title')
                                  : tripTitle(context, plan),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: titleStyle,
                            ),
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                AppIcon(AppIcons.mapMarker, size: 16, color: AppColors.planCardSubtitle),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    plan == null
                                        ? context.tr('no_plan_body')
                                        : '${plan.placesCount} ${context.tr('places')}'
                                            '${firstPlace != null ? ' · ${firstPlace.name.of(context)}' : ''}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: subStyle,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _PlanButton(
                        label: context.tr(plan == null ? 'plan_my_trip' : 'view_plan'),
                        filled: true,
                        style: btnText.copyWith(color: context.palette.planCard),
                        onTap: () => pushWithAccount(context, plan == null ? '/plan-trip' : '/trip/${plan.id}'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _PlanButton(
                        label: context.tr('ask_yemai'),
                        filled: false,
                        style: btnText.copyWith(color: AppColors.planCardText),
                        onTap: () => pushWithAccount(context, '/chat'),
                      ),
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

class _PlanButton extends StatelessWidget {
  const _PlanButton({required this.label, required this.filled, required this.style, required this.onTap});
  final String label;
  final bool filled;
  final TextStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled ? Colors.white : Colors.white.withValues(alpha: 0.06),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.tile),
        side: filled ? BorderSide.none : const BorderSide(color: AppColors.planCardStroke),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.tile),
        onTap: onTap,
        child: SizedBox(
          height: 35,
          child: Center(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
        ),
      ),
    );
  }
}
