import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../data/agent_models.dart';
import '../../data/app_state.dart';
import '../../data/models.dart';
import '../../widgets/app_top_bar.dart';
import '../../widgets/buttons.dart';
import '../../widgets/common.dart';
import '../../widgets/place_cards.dart';
import '../yemai/agent_ui.dart';
import 'trip_result_view.dart';

/// The agents accept at most 7 days.
const maxTripDays = 7;

String _formatDate(DateTime d) => '${d.day}/${d.month}/${d.year}';
String _iso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

// ---------------------------------------------------------------------------
// Plan my trip: form → agents progress → result (or a friendly error)
// ---------------------------------------------------------------------------
class PlanTripScreen extends StatefulWidget {
  const PlanTripScreen({super.key, this.cityId, this.placeId});

  /// From "Add to my plan": the place's city and the place itself.
  final String? cityId;
  final String? placeId;

  @override
  State<PlanTripScreen> createState() => _PlanTripScreenState();
}

class _PlanTripScreenState extends State<PlanTripScreen> {
  String? _city;
  String? _placeId;
  int _days = 3;
  final Set<String> _interests = {'history'};
  late DateTime _start = DateUtils.dateOnly(DateTime.now()).add(const Duration(days: 1));
  bool _working = false;
  AgentException? _error;

  @override
  void initState() {
    super.initState();
    _city = widget.cityId;
    _placeId = widget.placeId;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Pre-select the picked place's interests (once).
    final id = _placeId;
    if (id != null && _interests.length == 1 && _interests.first == 'history') {
      final p = AppScope.read(context).placeById(id);
      final keys = p?.interests.where(interestKeys.contains).toList() ?? const [];
      if (keys.isNotEmpty) {
        _interests
          ..clear()
          ..addAll(keys);
      }
    }
  }

  /// Form text saved with the trip (localized interest labels).
  String _message(AppState state, City city, Place? picked) {
    final interests = _interests.map((k) => context.tr('i_$k')).join(state.isArabic ? '، ' : ', ');
    final name = city.name.of(context);
    if (state.isArabic) {
      return 'أريد خطة رحلة ${daysLabel(context, _days)} في $name، اهتماماتي: $interests'
          '${picked != null ? '، وأريد زيارة ${picked.name.ar}' : ''}';
    }
    return 'Plan a ${daysLabel(context, _days)} trip in $name; interests: $interests'
        '${picked != null ? '; I want to visit ${picked.name.en}' : ''}';
  }

  Future<void> _generate() async {
    if (_interests.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('plan_pick_interest'))));
      return;
    }
    final state = AppScope.read(context);
    final city = state.cityById(_city ?? state.cityId);
    final picked = _placeId == null ? null : state.placeById(_placeId!);
    final message = _message(state, city, picked);
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      final r = await state.askAgents({
        'message': message,
        'lang': state.isArabic ? 'ar' : 'en',
        'save_chat': false,
        'form': {
          'city': city.id,
          'days': _days,
          'interests': _interests.toList(),
          'start_date': _iso(_start),
          if (picked != null) 'place_ids': [picked.id],
        },
      });
      if (!mounted) return;
      if (!r.hasPlan) throw const AgentException(AgentErrorKind.server, 'no plan');
      final trip = state.addTripFromResult(r, message: message, cityId: city.id, interests: _interests.toList());
      if (!trip.isLocal) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('plan_saved'))));
      }
      context.pushReplacement('/trip/${trip.id}');
    } on AgentException catch (e) {
      if (mounted) setState(() => _error = e);
    } catch (e) {
      if (mounted) setState(() => _error = AgentException(AgentErrorKind.server, '$e'));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final d = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (d != null) setState(() => _start = d);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final selectedCity = _city ?? state.cityId;
    final picked = _placeId == null ? null : state.placeById(_placeId!);
    final bar = AppTopBar(
      title: context.tr('plan_title'),
      showSearch: false,
      showMap: false,
      leading: const BackArrowButton(),
    );

    if (_working) return Scaffold(appBar: bar, body: const AgentProgress());
    if (_error != null) {
      return Scaffold(
        appBar: bar,
        body: AgentErrorView(
          error: _error!,
          title: context.tr('plan_failed_title'),
          onRetry: _generate,
          secondary: TextButton(
            onPressed: () => setState(() => _error = null),
            child: Text(context.tr('plan_title'), style: TextStyle(color: context.palette.primaryDark)),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: bar,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
        children: [
          // Intro banner
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(gradient: context.palette.headerGradient, borderRadius: BorderRadius.circular(AppRadius.chip)),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), shape: BoxShape.circle),
                  child: const Center(child: AiIcon(color: Colors.white)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(context.tr('plan_subtitle'),
                      style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.6, fontWeight: FontWeight.w500)),
                ),
              ],
            ),
          ),

          // Picked place (from "Add to my plan")
          if (picked != null) ...[
            const SizedBox(height: 24),
            Text(context.tr('plan_picked'), style: context.text.detailSection),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(AppRadius.button),
                border: Border.all(color: context.palette.primary, width: 1.5),
              ),
              child: Row(
                children: [
                  AppImage(picked.image, width: 56, height: 56),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(picked.name.of(context), style: context.text.cardTitle),
                        Text(state.cityById(picked.cityId).name.of(context), style: context.text.cardLocation),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: context.tr('delete'),
                    onPressed: () => setState(() => _placeId = null),
                    icon: Icon(Icons.close_rounded, color: context.palette.textSecondary),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 28),

          // City
          Text(context.tr('plan_city'), style: context.text.detailSection),
          const SizedBox(height: 14),
          SizedBox(
            height: 112,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: state.cities.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) {
                final c = state.cities[i];
                final sel = c.id == selectedCity;
                return InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.button),
                  onTap: () => setState(() {
                    _city = c.id;
                    // A picked place from another city no longer fits.
                    if (picked != null && picked.cityId != c.id) _placeId = null;
                  }),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 92,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: context.palette.surface,
                      borderRadius: BorderRadius.circular(AppRadius.button),
                      border: sel ? Border.all(color: context.palette.primary, width: 2) : context.palette.cardOutline,
                    ),
                    child: Column(
                      children: [
                        AppImage(c.image, width: 76, height: 64),
                        const SizedBox(height: 6),
                        Text(c.name.of(context),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, fontWeight: sel ? FontWeight.w700 : FontWeight.w500)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 28),

          // Days
          Text(context.tr('plan_days'), style: context.text.detailSection),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: context.palette.surface,
              borderRadius: BorderRadius.circular(AppRadius.button),
              border: Border.all(color: context.palette.border),
            ),
            child: Row(
              children: [
                _StepButton(icon: Icons.remove_rounded, onTap: _days > 1 ? () => setState(() => _days--) : null),
                Expanded(
                  child: Text(daysLabel(context, _days),
                      textAlign: TextAlign.center, style: context.text.sectionTitle.copyWith(color: context.palette.primaryDark)),
                ),
                _StepButton(icon: Icons.add_rounded, onTap: _days < maxTripDays ? () => setState(() => _days++) : null),
              ],
            ),
          ),
          const SizedBox(height: 28),

          // Start date
          Text(context.tr('plan_start_date'), style: context.text.detailSection),
          const SizedBox(height: 14),
          Material(
            color: context.palette.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.button),
              side: BorderSide(color: context.palette.border),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.button),
              onTap: _pickDate,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                child: Row(
                  children: [
                    Icon(Icons.calendar_today_rounded, color: context.palette.primaryDark),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(_formatDate(_start),
                          style: context.text.cardTitle.copyWith(color: context.palette.textPrimary)),
                    ),
                    Icon(Icons.edit_calendar_outlined, color: context.palette.textSecondary),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 28),

          // Interests
          Text(context.tr('plan_interests'), style: context.text.detailSection),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final k in interestKeys)
                FilterChip(
                  avatar: Icon(interestIcons[k], size: 18,
                      color: _interests.contains(k) ? context.palette.textPrimary : context.palette.textSecondary),
                  label: Text(context.tr('i_$k')),
                  selected: _interests.contains(k),
                  showCheckmark: false,
                  selectedColor: context.palette.primary,
                  backgroundColor: context.palette.surface,
                  side: BorderSide(color: _interests.contains(k) ? context.palette.primary : context.palette.hint),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  labelStyle: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: context.palette.textPrimary),
                  onSelected: (v) => setState(() => v ? _interests.add(k) : _interests.remove(k)),
                ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          child: PrimaryButton(
            label: context.tr('plan_generate'),
            icon: Icons.auto_awesome,
            onPressed: _generate,
          ),
        ),
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton.filled(
      onPressed: onTap,
      style: IconButton.styleFrom(
        backgroundColor: context.palette.primary.withValues(alpha: 0.15),
        foregroundColor: context.palette.primaryDark,
        disabledBackgroundColor: context.palette.border,
        fixedSize: const Size(46, 46),
      ),
      icon: Icon(icon),
    );
  }
}

/// Asks before deleting; returns true when the plan was deleted.
Future<bool> confirmDeleteTrip(BuildContext context, SavedTrip trip) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(ctx.tr('delete_trip_q')),
      content: Text(ctx.tr('delete_trip_body')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.tr('cancel'))),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(ctx.tr('delete'), style: const TextStyle(color: revisionColor, fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  final messenger = ScaffoldMessenger.of(context);
  final done = context.tr('trip_deleted');
  final failed = context.tr('delete_failed');
  final deleted = await AppScope.read(context).deleteTrip(trip.id);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(deleted ? done : failed)));
  return deleted;
}

// ---------------------------------------------------------------------------
// My Trips (from the `trips` table)
// ---------------------------------------------------------------------------
class MyTripsScreen extends StatefulWidget {
  const MyTripsScreen({super.key});

  @override
  State<MyTripsScreen> createState() => _MyTripsScreenState();
}

class _MyTripsScreenState extends State<MyTripsScreen> {
  @override
  void initState() {
    super.initState();
    // Always refresh when the screen opens (plans may come from the chat).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppScope.read(context).loadTrips();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final trips = state.trips;
    final Widget body;
    if (trips.isEmpty && state.loadingTrips) {
      body = Center(child: CircularProgressIndicator(color: context.palette.primary));
    } else if (trips.isEmpty && state.tripsFailed) {
      body = EmptyState(
        icon: Icons.wifi_off_rounded,
        title: context.tr('trips_failed'),
        action: SizedBox(width: 220, child: PrimaryButton(label: context.tr('retry'), onPressed: state.loadTrips)),
      );
    } else if (trips.isEmpty) {
      body = EmptyState(
        icon: Icons.luggage_outlined,
        title: context.tr('no_trips'),
        body: context.tr('no_trips_body'),
        action: SizedBox(
          width: 220,
          child: PrimaryButton(label: context.tr('plan_my_trip'), onPressed: () => context.push('/plan-trip')),
        ),
      );
    } else {
      body = RefreshIndicator(
        color: context.palette.primary,
        onRefresh: state.loadTrips,
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
          itemCount: trips.length,
          separatorBuilder: (_, _) => const SizedBox(height: 16),
          itemBuilder: (_, i) => TripCard(trip: trips[i]),
        ),
      );
    }
    return Scaffold(
      appBar: AppTopBar(
        title: context.tr('my_trips'),
        showSearch: false,
        showMap: false,
        leading: const BackArrowButton(fallback: '/account'),
      ),
      body: body,
      bottomNavigationBar: trips.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: PrimaryButton(
                  label: context.tr('plan_my_trip'),
                  icon: Icons.auto_awesome,
                  onPressed: () => context.push('/plan-trip'),
                ),
              ),
            ),
    );
  }
}

class TripCard extends StatelessWidget {
  const TripCard({super.key, required this.trip});
  final SavedTrip trip;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final revised = trip.result.revisions.isNotEmpty;
    return Container(
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.button),
        border: context.palette.cardOutline,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.button),
          onTap: () => context.push('/trip/${trip.id}'),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 4, 12),
            child: Row(
              children: [
                AppImage(tripImage(state, trip), width: 90, height: 90),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tripTitle(context, trip),
                          maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.cardTitle),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.event_note_outlined, size: 16, color: context.palette.textSecondary),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              '${daysLabel(context, trip.daysCount)} · ${trip.placesCount} ${context.tr('places')}',
                              style: context.text.cardLocation,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(_formatDate(trip.createdAt), style: context.text.cardLocation.copyWith(fontSize: 12)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (revised)
                            _MiniTag(icon: Icons.sync_rounded, label: context.tr('plan_revised_short'), color: revisionColor),
                          for (final k in trip.interests.where(interestIcons.containsKey).take(2))
                            _MiniTag(label: context.tr('i_$k'), color: context.palette.primaryDark),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: context.tr('delete'),
                  onPressed: () => confirmDeleteTrip(context, trip),
                  icon: Icon(Icons.delete_outline_rounded, color: context.palette.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({required this.label, required this.color, this.icon});
  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: context.palette.isDark ? 0.2 : 0.11),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 12, color: color), const SizedBox(width: 3)],
          Flexible(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: color, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Trip details (a saved or just-made plan)
// ---------------------------------------------------------------------------
class TripDetailsScreen extends StatefulWidget {
  const TripDetailsScreen({super.key, required this.planId});
  final String planId;

  @override
  State<TripDetailsScreen> createState() => _TripDetailsScreenState();
}

class _TripDetailsScreenState extends State<TripDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadTrace();
    });
  }

  Future<void> _loadTrace() async {
    final state = AppScope.read(context);
    // Opened by link before the trips were loaded.
    if (state.tripById(widget.planId) == null && !state.tripsLoaded) await state.loadTrips();
    // The My Trips list leaves the trace out: load it now.
    await state.loadTripTrace(widget.planId);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final trip = state.tripById(widget.planId);
    if (trip == null) {
      final waiting = state.loadingTrips || (!state.tripsLoaded && !state.tripsFailed);
      return Scaffold(
        appBar: SimpleBar(title: context.tr('my_trips'), fallback: '/my-trips'),
        body: waiting
            ? Center(child: CircularProgressIndicator(color: context.palette.primary))
            : EmptyState(icon: Icons.luggage_outlined, title: context.tr('trip_not_found')),
      );
    }
    final title = tripTitle(context, trip);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 220,
            pinned: true,
            backgroundColor: AppColors.deepGreen,
            foregroundColor: Colors.white,
            leading: const Center(child: BackArrowButton(color: Colors.white, fallback: '/my-trips')),
            actions: [
              IconButton(
                tooltip: context.tr('delete'),
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () async {
                  final deleted = await confirmDeleteTrip(context, trip);
                  if (deleted && context.mounted) context.canPop() ? context.pop() : context.go('/my-trips');
                },
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsetsDirectional.only(start: 56, bottom: 16, end: 56),
              title: Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 17)),
              background: Stack(
                fit: StackFit.expand,
                children: [
                  AppImage(tripImage(state, trip), radius: 0),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.black38, Colors.transparent, Color(0xCC0B4A3C)],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          TripResultSlivers(trip: trip),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          child: OutlineAppButton(
            label: context.tr('ask_yemai_plan'),
            icon: Icons.auto_awesome_outlined,
            color: context.palette.primaryDark,
            borderColor: context.palette.primary,
            // Prefilled, not sent: the user finishes the question about this plan.
            onPressed: () => context.push(Uri(path: '/chat', queryParameters: {
              'draft': '$title (${daysLabel(context, trip.daysCount)}): ',
            }).toString()),
          ),
        ),
      ),
    );
  }
}
