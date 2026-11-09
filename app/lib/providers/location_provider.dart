import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import '../core/location_service.dart';

/// The phone's position, kept ready for the pages that need it (nearest zone, blue dot).
///
/// It starts when the user lands on Home, so the position already exists by the time a
/// zone page opens. It asks for permission once, uses the phone's last known position
/// straight away, then refreshes every 30 seconds while the app is in the foreground.
/// The position stays on the phone: it is never sent to the server.
class LocationProvider extends ChangeNotifier with WidgetsBindingObserver {
  static const refreshEvery = Duration(seconds: 30);
  static const _movedEnoughMeters = 5.0; // ignore GPS jitter when deciding whether to rebuild pages

  LocationResult? result;
  DateTime? updatedAt;

  Timer? _timer;
  bool _started = false;
  bool _foreground = true;
  bool _refreshing = false;

  Position? get position => result?.position;
  LatLng? get latLng => position == null ? null : LatLng(position!.latitude, position!.longitude);

  /// True only while there is nothing to show yet (the very first fix)
  bool get waitingForFirstFix =>
      result == null || (result!.position == null && result!.status == LocationStatus.ok);

  /// Call once the user is logged in and on Home. Safe to call again.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    await _init();
  }

  /// Call on logout: stops the timer and forgets the position
  void stop() {
    _timer?.cancel();
    _timer = null;
    if (_started) WidgetsBinding.instance.removeObserver(this);
    _started = false;
    _refreshing = false;
    result = null;
    updatedAt = null;
    notifyListeners();
  }

  /// "Retry" buttons: ask for permission again and look again
  Future<void> retry() async {
    if (!_started) return;
    result = null;
    notifyListeners();
    await _init();
  }

  Future<void> _init() async {
    final status = await ensureLocationPermission(); // the one-time permission prompt
    if (!_started) return;
    if (status != LocationStatus.ok) {
      _timer?.cancel();
      _timer = null;
      result = LocationResult(status);
      notifyListeners();
      return;
    }
    final last = await lastKnownPosition(); // instant, so pages are never empty
    if (!_started) return;
    if (last != null) _set(last);
    await refresh();
    _timer ??= Timer.periodic(refreshEvery, (_) {
      if (_foreground) refresh();
    });
  }

  /// Looks for a fresh position. Pages call this when they open; the timer calls it every 30 s.
  Future<void> refresh() async {
    if (!_started || _refreshing) return;
    if (result != null && result!.status != LocationStatus.ok) return; // needs retry(), not a refresh
    _refreshing = true;
    try {
      final fresh = await freshPosition();
      if (!_started) return;
      if (fresh != null) {
        _set(fresh);
      } else if (result == null || result!.position == null) {
        result = const LocationResult(LocationStatus.failed);
        notifyListeners();
      } // otherwise keep showing the last good position
    } finally {
      _refreshing = false;
    }
  }

  void _set(Position p) {
    final old = position;
    final moved = old == null ||
        Geolocator.distanceBetween(old.latitude, old.longitude, p.latitude, p.longitude) >
            _movedEnoughMeters;
    result = LocationResult(LocationStatus.ok, p);
    updatedAt = DateTime.now();
    if (moved) notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // No refreshing while the app is in the background: saves battery
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) refresh();
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_started) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
