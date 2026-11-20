import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../core/maps/maps_link.dart';
import '../core/theme/app_colors.dart';
import '../data/models.dart';

/// Interactive OpenStreetMap map (flutter_map, no API key).
/// OSM tile policy: identify the app (userAgentPackageName) and show attribution.
class PlacesMap extends StatelessWidget {
  const PlacesMap({
    super.key,
    required this.places,
    required this.center,
    this.zoom = 12,
    this.controller,
    this.selectedId,
    this.onMarkerTap,
    this.interactive = true,
    this.userLocation,
    this.showAttribution = true,
  });

  final List<Place> places;
  final LatLng center;
  final double zoom;
  final MapController? controller;
  final String? selectedId;
  final ValueChanged<Place>? onMarkerTap;
  final bool interactive;
  final LatLng? userLocation;
  final bool showAttribution;

  static const tileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const userAgent = 'com.yemtrip.app';

  /// Marker colors: brand green (landmarks), brand brown (hotels), amber (events).
  static Color colorFor(PlaceType t) => switch (t) {
        PlaceType.landmark => const Color(0xFF00A8A8),
        PlaceType.hotel => const Color(0xFF564140),
        PlaceType.event => AppColors.badge,
      };

  static IconData iconFor(PlaceType t) => switch (t) {
        PlaceType.landmark => Icons.account_balance_rounded,
        PlaceType.hotel => Icons.bed_rounded,
        PlaceType.event => Icons.celebration_rounded,
      };

  @override
  Widget build(BuildContext context) {
    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        initialCenter: center,
        initialZoom: zoom,
        minZoom: 4,
        maxZoom: 18,
        interactionOptions: InteractionOptions(
          flags: interactive ? InteractiveFlag.all & ~InteractiveFlag.rotate : InteractiveFlag.none,
        ),
      ),
      children: [
        TileLayer(urlTemplate: tileUrl, userAgentPackageName: userAgent, maxZoom: 19),
        MarkerLayer(
          markers: [
            for (final p in places)
              Marker(
                point: LatLng(p.lat, p.lng),
                width: p.id == selectedId ? 52 : 40,
                height: p.id == selectedId ? 52 : 40,
                alignment: Alignment.topCenter,
                child: _PlaceMarker(
                  place: p,
                  selected: p.id == selectedId,
                  onTap: onMarkerTap == null ? null : () => onMarkerTap!(p),
                ),
              ),
            if (userLocation != null)
              Marker(point: userLocation!, width: 28, height: 28, child: const UserLocationDot()),
          ],
        ),
        if (showAttribution) const OsmAttribution(),
      ],
    );
  }
}

class _PlaceMarker extends StatelessWidget {
  const _PlaceMarker({required this.place, required this.selected, this.onTap});
  final Place place;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = PlacesMap.colorFor(place.type);
    return Semantics(
      button: onTap != null,
      label: place.name.en,
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            Icon(Icons.location_on, size: selected ? 52 : 40, color: color),
            Padding(
              padding: EdgeInsets.only(top: selected ? 11 : 8),
              child: Icon(PlacesMap.iconFor(place.type), size: selected ? 18 : 14, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

/// Blue "you are here" dot with a white ring.
class UserLocationDot extends StatelessWidget {
  const UserLocationDot({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF1E88E5),
        border: Border.all(color: Colors.white, width: 4),
      ),
    );
  }
}

/// Required OpenStreetMap credit, kept small so it fits narrow phones.
class OsmAttribution extends StatelessWidget {
  const OsmAttribution({super.key});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.bottomStart,
      child: GestureDetector(
        onTap: () => openExternal('https://www.openstreetmap.org/copyright'),
        child: Container(
        margin: const EdgeInsets.all(6),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(4)),
        child: const Text(
          '© OpenStreetMap',
          textDirection: TextDirection.ltr,
          style: TextStyle(fontSize: 10, color: Color(0xFF333333)),
        ),
      ),
      ),
    );
  }
}
