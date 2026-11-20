import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/models.dart';
import '../l10n/app_strings.dart';

/// Google Maps search link for exact coordinates:
/// https://www.google.com/maps/search/?api=1&query=LAT,LNG
Uri googleMapsUri(double lat, double lng) =>
    Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');

/// Opens Google Maps (app if installed, otherwise the browser) at the place.
Future<void> openInGoogleMaps(BuildContext context, Place place) async {
  final messenger = ScaffoldMessenger.of(context);
  final failText = context.tr('maps_open_failed');
  final ok = await launchUrl(googleMapsUri(place.lat, place.lng), mode: LaunchMode.externalApplication);
  if (!ok) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(failText)));
  }
}

/// Opens any external link (e.g. the OpenStreetMap copyright page).
Future<void> openExternal(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
