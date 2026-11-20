import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

enum LocationStatus { ok, denied, deniedForever, serviceDisabled, unavailable }

class LocationResult {
  const LocationResult(this.status, [this.position]);
  final LocationStatus status;
  final LatLng? position;
}

/// Gets the device's real GPS position with geolocator.
/// Asking for permission shows the system / browser permission prompt.
abstract final class LocationService {
  static Future<LocationResult> getCurrent() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocationResult(LocationStatus.serviceDisabled);
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission(); // system prompt
      }
      if (permission == LocationPermission.denied) return const LocationResult(LocationStatus.denied);
      if (permission == LocationPermission.deniedForever) {
        return const LocationResult(LocationStatus.deniedForever);
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
      );
      return LocationResult(LocationStatus.ok, LatLng(pos.latitude, pos.longitude));
    } on PermissionDeniedException {
      return const LocationResult(LocationStatus.denied);
    } on LocationServiceDisabledException {
      return const LocationResult(LocationStatus.serviceDisabled);
    } on TimeoutException {
      return const LocationResult(LocationStatus.unavailable);
    } catch (_) {
      return const LocationResult(LocationStatus.unavailable);
    }
  }
}
