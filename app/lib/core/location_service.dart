import 'package:geolocator/geolocator.dart';
import '../models/parking_zone.dart';

enum LocationStatus { ok, serviceOff, denied, deniedForever, failed }

class LocationResult {
  final Position? position;
  final LocationStatus status;
  const LocationResult(this.status, [this.position]);
}

class ZoneDistance {
  final ParkingZone zone;
  final double meters;
  const ZoneDistance(this.zone, this.meters);
}

/// Checks the location permission, asking the user if needed. Never throws.
Future<LocationStatus> ensureLocationPermission() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return LocationStatus.serviceOff;
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied) return LocationStatus.denied;
    if (perm == LocationPermission.deniedForever) return LocationStatus.deniedForever;
    return LocationStatus.ok;
  } catch (_) {
    return LocationStatus.failed;
  }
}

/// The phone's most recent position: instant, but may be a little old.
Future<Position?> lastKnownPosition() async {
  try {
    return await Geolocator.getLastKnownPosition();
  } catch (_) {
    return null;
  }
}

/// A fresh position: can take several seconds. Null if none could be found.
Future<Position?> freshPosition() => _bestPosition();

/// Permission check plus a fresh position, in one call. Never throws.
Future<LocationResult> getCurrentLocation() async {
  final status = await ensureLocationPermission();
  if (status != LocationStatus.ok) return LocationResult(status);
  final pos = await _bestPosition();
  return pos == null ? const LocationResult(LocationStatus.failed) : LocationResult(LocationStatus.ok, pos);
}

// Try Google's fused provider, then Android's own location manager (works on
// emulators/devices without Play Services), then the last known position.
Future<Position?> _bestPosition() async {
  try {
    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 12),
      ),
    );
  } catch (_) {}
  try {
    return await Geolocator.getCurrentPosition(
      locationSettings: AndroidSettings(
        accuracy: LocationAccuracy.medium,
        forceLocationManager: true,
        timeLimit: const Duration(seconds: 8),
      ),
    );
  } catch (_) {}
  try {
    return await Geolocator.getLastKnownPosition();
  } catch (_) {
    return null;
  }
}

/// Zones sorted nearest first.
List<ZoneDistance> zonesByDistance(List<ParkingZone> zones, double lat, double lon) {
  final list = zones
      .map((z) => ZoneDistance(z, Geolocator.distanceBetween(lat, lon, z.latitude, z.longitude)))
      .toList()
    ..sort((a, b) => a.meters.compareTo(b.meters));
  return list;
}

String fmtDistance(double meters) =>
    meters < 1000 ? '${(meters / 10).round() * 10} m' : '${(meters / 1000).toStringAsFixed(1)} km';
