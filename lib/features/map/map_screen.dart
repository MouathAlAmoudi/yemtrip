import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/location/location_service.dart';
import '../../core/maps/maps_link.dart';
import '../../core/theme/app_theme.dart';
import '../../data/app_state.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';
import '../../widgets/place_cards.dart';
import '../../widgets/places_map.dart';

/// Interactive map of all landmarks, hotels and events (OpenStreetMap).
class MapScreen extends StatefulWidget {
  const MapScreen({super.key, this.focusId, this.locate = false});

  /// Place to select and center on when the screen opens.
  final String? focusId;

  /// Ask for the user's location as soon as the screen opens (top-bar location icon).
  final bool locate;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final _map = MapController();
  PlaceType? _type;
  String? _selectedId;
  LatLng? _user;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _selectedId = widget.focusId;
    if (widget.locate) WidgetsBinding.instance.addPostFrameCallback((_) => _locate());
  }

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  List<Place> get _visible => AppScope.read(context).places.where((p) => _type == null || p.type == _type).toList();

  /// Marker tap: highlight it, center on it and open Google Maps at the exact place.
  void _select(Place p) {
    setState(() => _selectedId = p.id);
    _map.move(LatLng(p.lat, p.lng), 15);
    openInGoogleMaps(context, p);
  }

  Future<void> _locate() async {
    if (_locating) return;
    setState(() => _locating = true);
    final r = await LocationService.getCurrent();
    if (!mounted) return;
    setState(() => _locating = false);
    if (r.status == LocationStatus.ok) {
      setState(() => _user = r.position);
      _map.move(r.position!, 15);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(context.tr('loc_here'))));
      return;
    }
    final key = switch (r.status) {
      LocationStatus.denied => 'loc_denied',
      LocationStatus.deniedForever => 'loc_denied_forever',
      LocationStatus.serviceDisabled => 'loc_service_off',
      _ => 'loc_unavailable',
    };
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.location_off_outlined, color: context.palette.primaryDark, size: 36),
        title: Text(context.tr('loc_title'), textAlign: TextAlign.center),
        content: Text(context.tr(key), textAlign: TextAlign.center),
        actions: [
          if (r.status == LocationStatus.denied)
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _locate();
              },
              child: Text(context.tr('loc_retry')),
            ),
          FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(context.tr('loc_ok'))),
        ],
      ),
    );
  }

  void _fitAll() {
    final pts = _visible.map((p) => LatLng(p.lat, p.lng)).toList();
    if (pts.isEmpty) return;
    _map.fitCamera(CameraFit.coordinates(coordinates: pts, padding: const EdgeInsets.all(48)));
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final focus = widget.focusId == null ? null : state.placeById(widget.focusId!);
    final center = focus != null ? LatLng(focus.lat, focus.lng) : LatLng(state.city.lat, state.city.lng);
    final selected = _selectedId == null ? null : state.placeById(_selectedId!);

    return Scaffold(
      appBar: SimpleBar(title: context.tr('map')),
      body: Stack(
        children: [
          PlacesMap(
            controller: _map,
            places: _visible,
            center: center,
            zoom: focus != null ? 15 : 12,
            selectedId: _selectedId,
            onMarkerTap: _select,
            userLocation: _user,
          ),
          // Type filter
          PositionedDirectional(
            top: 12,
            start: 12,
            end: 12,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final t in <PlaceType?>[null, ...PlaceType.values]) ...[
                    _TypeChip(
                      label: context.tr(switch (t) {
                        null => 'f_all',
                        PlaceType.landmark => 'nav_landmarks',
                        PlaceType.hotel => 'nav_hotels',
                        PlaceType.event => 'nav_events',
                      }),
                      color: t == null ? context.palette.primary : PlacesMap.colorFor(t),
                      selected: _type == t,
                      onTap: () => setState(() {
                        _type = t;
                        if (selected != null && t != null && selected.type != t) _selectedId = null;
                      }),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ),
          // Map buttons
          PositionedDirectional(
            end: 12,
            bottom: selected == null ? 28 : 170,
            child: Column(
              children: [
                _RoundButton(
                  icon: _locating ? Icons.more_horiz_rounded : Icons.my_location_rounded,
                  tooltip: context.tr('loc_my'),
                  onTap: _locate,
                ),
                const SizedBox(height: 10),
                _RoundButton(icon: Icons.zoom_out_map_rounded, tooltip: context.tr('map_fit_all'), onTap: _fitAll),
              ],
            ),
          ),
          if (selected != null)
            Positioned(
              left: 12,
              right: 12,
              bottom: 24,
              child: _SelectedCard(place: selected, onClose: () => setState(() => _selectedId = null)),
            ),
        ],
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({required this.label, required this.color, required this.selected, required this.onTap});
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? color : Theme.of(context).colorScheme.surface,
      shape: StadiumBorder(side: BorderSide(color: color)),
      elevation: 0,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Text(label, style: context.text.chip.copyWith(color: selected ? Colors.white : color)),
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.onTap, required this.tooltip});
  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        shape: CircleBorder(side: BorderSide(color: context.palette.cardBorder)),
        elevation: 0,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: 48, height: 48, child: Icon(icon, color: context.palette.primaryDark)),
        ),
      ),
    );
  }
}

class _SelectedCard extends StatelessWidget {
  const _SelectedCard({required this.place, required this.onClose});
  final Place place;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        PlaceListCard(place: place),
        PositionedDirectional(
          top: -10,
          end: -6,
          child: Material(
            color: Theme.of(context).colorScheme.surface,
            shape: CircleBorder(side: BorderSide(color: context.palette.cardBorder)),
            elevation: 0,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onClose,
              child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.close_rounded, size: 18)),
            ),
          ),
        ),
      ],
    );
  }
}

/// Small static map used on the details screen. Tap opens the full map focused on the place.
class PlaceMapPreview extends StatelessWidget {
  const PlaceMapPreview({super.key, required this.place, this.height = 160});
  final Place place;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.map),
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            PlacesMap(
              places: [place],
              center: LatLng(place.lat, place.lng),
              zoom: 14,
              interactive: false,
              selectedId: place.id,
            ),
            // Tap the map: open Google Maps at the exact place.
            Positioned.fill(
              child: Material(
                color: Colors.transparent,
                child: InkWell(onTap: () => openInGoogleMaps(context, place)),
              ),
            ),
            PositionedDirectional(
              bottom: 10,
              end: 10,
              child: Row(
                children: [
                  _MiniAction(
                    icon: Icons.fullscreen_rounded,
                    label: context.tr('map'),
                    onTap: () => context.push('/map?focus=${place.id}'),
                  ),
                  const SizedBox(width: 8),
                  _MiniAction(
                    icon: Icons.open_in_new_rounded,
                    label: context.tr('open_google_maps'),
                    filled: true,
                    onTap: () => openInGoogleMaps(context, place),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniAction extends StatelessWidget {
  const _MiniAction({required this.icon, required this.label, required this.onTap, this.filled = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final fg = filled ? context.palette.black : context.palette.primaryDark;
    return Material(
      color: filled ? context.palette.primary : Theme.of(context).colorScheme.surface,
      shape: StadiumBorder(side: BorderSide(color: filled ? context.palette.primary : context.palette.cardBorder)),
      elevation: 0,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 6),
              Text(label, style: context.text.mediumButton.copyWith(color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}
