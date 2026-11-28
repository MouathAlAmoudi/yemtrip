import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/maps/maps_link.dart';
import '../../core/theme/app_theme.dart';
import '../../data/agent_models.dart';
import '../../data/app_state.dart';
import '../../data/catalog.dart';
import '../../data/models.dart';
import '../../widgets/place_cards.dart';
import '../yemai/agent_ui.dart';
import '../yemai/agents_timeline.dart';

const interestIcons = <String, IconData>{
  'history': Icons.account_balance_outlined,
  'nature': Icons.landscape_outlined,
  'beach': Icons.beach_access_outlined,
  'culture': Icons.theater_comedy_outlined,
  'food': Icons.restaurant_outlined,
  'shopping': Icons.storefront_outlined,
};

String daysLabel(BuildContext context, int days) => '$days ${context.tr(days == 1 ? 'day' : 'days')}';

String shortDate(String iso) {
  final d = DateTime.tryParse(iso);
  return d == null ? iso : '${d.day}/${d.month}';
}

/// Cities the plan visits, in order (from the catalog places), else the request's.
List<City> tripCities(AppState state, SavedTrip trip) {
  final ids = <String>[];
  for (final id in trip.result.plan?.placeIds ?? const <String>[]) {
    final c = state.placeById(id)?.cityId;
    if (c != null && !ids.contains(c)) ids.add(c);
  }
  if (ids.isEmpty && trip.formCityId != null) ids.add(trip.formCityId!);
  if (ids.isEmpty) ids.addAll(trip.result.cityIds);
  return [for (final id in ids) state.cityById(id)];
}

/// "رحلة إلى سيئون، دوعن +1".
String tripTitle(BuildContext context, SavedTrip trip) {
  final cities = tripCities(AppScope.of(context), trip);
  if (cities.isEmpty) return context.tr('my_trips');
  final names = cities.take(2).map((c) => c.name.of(context)).join('، ');
  final more = cities.length > 2 ? ' +${cities.length - 2}' : '';
  return '${context.tr('trip_to')} $names$more';
}

/// First place photo of the plan, else the city photo.
String tripImage(AppState state, SavedTrip trip) {
  for (final id in trip.result.plan?.placeIds ?? const <String>[]) {
    final p = state.placeById(id);
    if (p != null) return p.image;
  }
  final cities = tripCities(state, trip);
  return cities.isNotEmpty ? cities.first.image : Img.cityAll;
}

IconData weatherIcon(DayWeather w) {
  final c = w.code;
  if (w.rainy || (c != null && ((c >= 51 && c <= 67) || (c >= 80 && c <= 82)))) return Icons.water_drop_rounded;
  if (c != null && c >= 95) return Icons.thunderstorm_rounded;
  if (c != null && (c == 45 || c == 48)) return Icons.foggy;
  if (c != null && c >= 1 && c <= 3) return Icons.wb_cloudy_rounded;
  return Icons.wb_sunny_rounded;
}

/// The plan body: summary, days, weather, tips and the agents timeline.
/// Used by the trip details screen (saved plans) and right after planning.
class TripResultSlivers extends StatelessWidget {
  const TripResultSlivers({super.key, required this.trip});
  final SavedTrip trip;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final r = trip.result;
    final plan = r.plan;
    final prep = r.prep;
    final children = <Widget>[
      _InfoChips(trip: trip),
      if (trip.isLocal) ...[const SizedBox(height: 12), _Notice(icon: Icons.cloud_off_rounded, text: context.tr('plan_not_saved'))],
      if (r.revisions.isNotEmpty) ...[
        const SizedBox(height: 12),
        _Notice(icon: Icons.verified_rounded, text: context.tr('plan_revised'), color: context.palette.primaryDark),
      ],
      if ((plan?.summary ?? '').isNotEmpty) ...[
        const SizedBox(height: 20),
        _Section(
          icon: Icons.auto_awesome,
          title: context.tr('plan_summary'),
          child: Text(plan!.summary, textDirection: textDirectionFor(plan.summary), style: context.text.paragraph.copyWith(height: 1.7)),
        ),
      ],
      for (final d in plan?.days ?? const <PlanDay>[]) ...[
        const SizedBox(height: 16),
        _DayCard(day: d, weather: prep?.weatherFor(d.day)),
      ],
      if ((plan?.removed ?? const []).isNotEmpty) ...[
        const SizedBox(height: 16),
        _Section(
          icon: Icons.playlist_remove_rounded,
          title: context.tr('removed_title'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final x in plan!.removed) _Bullet('${x.name}: ${x.reason}'),
            ],
          ),
        ),
      ],
      if (prep != null && prep.weather.isNotEmpty) ...[
        const SizedBox(height: 16),
        _WeatherSection(prep: prep),
      ],
      if (prep != null && prep.hasTips) ...[
        const SizedBox(height: 16),
        _TipsSection(prep: prep),
      ],
      const SizedBox(height: 16),
      AgentsTimeline(
        result: r,
        loading: state.traceLoading(trip.id),
        onRetry: state.traceFailed(trip.id) ? () => state.loadTripTrace(trip.id) : null,
      ),
      const SizedBox(height: 24),
    ];
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      sliver: SliverList.list(children: children),
    );
  }
}

class _InfoChips extends StatelessWidget {
  const _InfoChips({required this.trip});
  final SavedTrip trip;

  @override
  Widget build(BuildContext context) {
    final dates = trip.result.plan?.days.map((d) => d.date).where((d) => d.isNotEmpty).toList() ?? const [];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _InfoChip(icon: Icons.event_note_outlined, label: daysLabel(context, trip.daysCount)),
        _InfoChip(icon: Icons.place_outlined, label: '${trip.placesCount} ${context.tr('places')}'),
        if (dates.isNotEmpty)
          _InfoChip(
            icon: Icons.date_range_outlined,
            label: dates.length == 1 ? shortDate(dates.first) : '${shortDate(dates.first)} – ${shortDate(dates.last)}',
          ),
        for (final k in trip.interests.where(interestIcons.containsKey).take(4))
          _InfoChip(icon: interestIcons[k]!, label: context.tr('i_$k')),
      ],
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.palette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: context.palette.primaryDark),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: context.palette.textPrimary)),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text, this.color});
  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.palette.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: c.withValues(alpha: context.palette.isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(AppRadius.button),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: c),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: c))),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.icon, required this.title, required this.child});
  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.big),
        border: context.palette.cardOutline,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: context.palette.primaryDark),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: context.text.cardTitle)),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(color: context.palette.primary, shape: BoxShape.circle),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
              child: Text(text,
                  textDirection: textDirectionFor(text),
                  style: TextStyle(fontSize: 13.5, height: 1.6, color: context.palette.textPrimary))),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// One day
// ---------------------------------------------------------------------------
class _DayCard extends StatelessWidget {
  const _DayCard({required this.day, required this.weather});
  final PlanDay day;
  final DayWeather? weather;

  static const _slotKeys = ['morning', 'afternoon', 'evening'];
  static const _slotIcons = [Icons.wb_twilight_rounded, Icons.light_mode_outlined, Icons.nights_stay_outlined];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final w = weather;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppRadius.big),
        border: p.cardOutline,
      ),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: p.primary, shape: BoxShape.circle),
                child: Text('${day.day}',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: p.onPrimary)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${context.tr('day_n')} ${day.day}${day.date.isNotEmpty ? ' · ${shortDate(day.date)}' : ''}',
                      style: context.text.cardLocation.copyWith(color: p.primaryDark, fontWeight: FontWeight.w600),
                    ),
                    Text(day.title, textDirection: textDirectionFor(day.title), style: context.text.cardTitle),
                  ],
                ),
              ),
              if (w != null && w.tempMax != null) _WeatherBadge(w: w),
            ],
          ),
          if (day.reason.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(day.reason, textDirection: textDirectionFor(day.reason), style: TextStyle(fontSize: 13, height: 1.6, color: p.textSecondary)),
          ],
          const SizedBox(height: 10),
          for (var i = 0; i < day.slots.length; i++)
            _SlotRow(slotKey: _slotKeys[i], icon: _slotIcons[i], slot: day.slots[i]),
          if (day.overnightCityName != null)
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 8),
              child: Row(
                children: [
                  Icon(Icons.hotel_outlined, size: 18, color: p.textSecondary),
                  const SizedBox(width: 6),
                  Text('${context.tr('night_in')} ${day.overnightCityName}',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.textSecondary)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _WeatherBadge extends StatelessWidget {
  const _WeatherBadge({required this.w});
  final DayWeather w;

  @override
  Widget build(BuildContext context) {
    final c = w.rainy ? const Color(0xFF0EA5E9) : (w.veryHot ? revisionColor : const Color(0xFFF59E0B));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: c.withValues(alpha: context.palette.isDark ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(weatherIcon(w), size: 16, color: c),
          const SizedBox(width: 4),
          Text('${w.tempMax!.round()}°',
              textDirection: TextDirection.ltr,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: context.palette.textPrimary)),
        ],
      ),
    );
  }
}

class _SlotRow extends StatelessWidget {
  const _SlotRow({required this.slotKey, required this.icon, required this.slot});
  final String slotKey;
  final IconData icon;
  final PlanSlot slot;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final state = AppScope.of(context);
    final place = slot.placeId == null ? null : state.placeById(slot.placeId!);
    final travel = slot.travelMinutes != null && slot.travelMinutes! > 0
        ? '${slot.travelMinutes} ${context.tr('drive_min')}'
            '${slot.distanceKm != null ? ' · ${slot.distanceKm!.round()} ${context.tr('km')}' : ''}'
            '${slot.fromPreviousDay ? ' · ${context.tr('from_last_night')}' : ''}'
        : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: p.primaryDark),
              const SizedBox(width: 5),
              Text(context.tr(slotKey),
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.primaryDark)),
              if (travel != null) ...[
                const SizedBox(width: 8),
                Icon(Icons.directions_car_outlined, size: 14, color: p.textSecondary),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(travel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: p.textSecondary)),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          if (place != null)
            _PlaceSlotCard(place: place, activity: slot.activity)
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.background,
                borderRadius: BorderRadius.circular(AppRadius.button),
                border: p.cardOutline,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(slot.isDrive ? Icons.route_rounded : Icons.local_cafe_outlined, size: 20, color: p.textSecondary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (slot.placeName != null)
                          Text(slot.placeName!, textDirection: textDirectionFor(slot.placeName!), style: context.text.cardTitle.copyWith(fontSize: 14)),
                        Text(slot.activity.isEmpty ? context.tr('free_time') : slot.activity,
                            textDirection: slot.activity.isEmpty ? null : textDirectionFor(slot.activity),
                            style: TextStyle(fontSize: 13, height: 1.55, color: p.textPrimary)),
                      ],
                    ),
                  ),
                  if (slot.lat != null && slot.lng != null)
                    _MapButton(onTap: () => openExternal(googleMapsUri(slot.lat!, slot.lng!).toString())),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Small place card: photo, name, the planned activity; opens details; map link.
class _PlaceSlotCard extends StatelessWidget {
  const _PlaceSlotCard({required this.place, required this.activity});
  final Place place;
  final String activity;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.button),
        side: BorderSide(color: p.cardBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.button),
        onTap: () => context.push('/place/${place.id}'),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              AppImage(place.image, width: 66, height: 66),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(place.name.of(context),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.cardTitle.copyWith(fontSize: 14.5)),
                    const SizedBox(height: 2),
                    Text(activity,
                        textDirection: textDirectionFor(activity),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, height: 1.5, color: p.textSecondary)),
                  ],
                ),
              ),
              _MapButton(onTap: () => openInGoogleMaps(context, place)),
            ],
          ),
        ),
      ),
    );
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: context.tr('open_maps'),
      child: InkResponse(
        radius: 22,
        onTap: onTap,
        child: Container(
          width: 38,
          height: 38,
          margin: const EdgeInsetsDirectional.only(start: 6),
          decoration: BoxDecoration(
            color: context.palette.primary.withValues(alpha: 0.14),
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.map_outlined, size: 20, color: context.palette.primaryDark),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Weather + tips
// ---------------------------------------------------------------------------
class _WeatherSection extends StatelessWidget {
  const _WeatherSection({required this.prep});
  final AgentPrep prep;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return _Section(
      icon: Icons.cloud_outlined,
      title: context.tr('weather'),
      child: Column(
        children: [
          for (final w in prep.weather)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0EA5E9).withValues(alpha: p.isDark ? 0.18 : 0.10),
                      borderRadius: BorderRadius.circular(AppRadius.tile),
                    ),
                    child: Icon(weatherIcon(w), color: const Color(0xFF0EA5E9)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '${context.trf('day_short', {'n': w.day})}${w.date.isNotEmpty ? ' · ${shortDate(w.date)}' : ''}',
                              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.textPrimary),
                            ),
                            if (w.tempMax != null)
                              Text(
                                '${w.tempMax!.round()}° / ${w.tempMin?.round() ?? '—'}°'
                                '${w.rainChance != null ? ' · ${context.tr('w_rain')} ${w.rainChance}%' : ''}',
                                textDirection: TextDirection.ltr,
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: p.primaryDark),
                              ),
                            Text(
                              context.tr(switch (w.source) {
                                'forecast' => 'w_forecast',
                                'last_year' => 'w_last_year',
                                _ => 'w_none',
                              }),
                              style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                            ),
                          ],
                        ),
                        if (w.summary.isNotEmpty)
                          Text(w.summary, textDirection: textDirectionFor(w.summary), style: TextStyle(fontSize: 13, height: 1.55, color: p.textPrimary)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _TipsSection extends StatelessWidget {
  const _TipsSection({required this.prep});
  final AgentPrep prep;

  @override
  Widget build(BuildContext context) {
    Widget group(IconData icon, String title, List<String> items, Color color) => Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          decoration: BoxDecoration(
            color: context.palette.surface,
            borderRadius: BorderRadius.circular(AppRadius.big),
            border: context.palette.cardOutline,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: context.palette.isDark ? 0.2 : 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 18, color: color),
                  ),
                  const SizedBox(width: 10),
                  Text(title, style: context.text.cardTitle),
                ],
              ),
              const SizedBox(height: 10),
              for (final x in items) _Bullet(x),
            ],
          ),
        );

    return Column(
      children: [
        if (prep.clothing.isNotEmpty)
          group(Icons.checkroom_rounded, context.tr('tips_clothing'), prep.clothing, const Color(0xFFEC4899)),
        if (prep.items.isNotEmpty)
          group(Icons.backpack_outlined, context.tr('tips_items'), prep.items, const Color(0xFF6366F1)),
        if (prep.safety.isNotEmpty)
          group(Icons.health_and_safety_outlined, context.tr('tips_safety'), prep.safety, const Color(0xFF10B981)),
        if (prep.placeTips.isNotEmpty)
          group(
            Icons.terrain_rounded,
            context.tr('tips_places'),
            [for (final t in prep.placeTips) '${context.tr('pt_${t.type}')}: ${t.tip}'],
            const Color(0xFFF59E0B),
          ),
      ],
    );
  }
}
