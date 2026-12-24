import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../core/app_theme.dart';
import '../core/haptics.dart';
import '../models/parking_zone.dart';

/// OpenStreetMap view with one pin per parking zone. Tapping a pin selects that zone.
class ZoneMapPicker extends StatefulWidget {
  final List<ParkingZone> zones;
  final int? selectedId;
  final ValueChanged<int> onSelected;
  final LatLng? userLocation; // shown as a pulsing blue dot when known
  final double height;
  final VoidCallback? onLocate; // called by the location button when the position is unknown

  const ZoneMapPicker({
    this.height = 240,
    this.onLocate,
    super.key,
    required this.zones,
    required this.selectedId,
    required this.onSelected,
    this.userLocation,
  });

  @override
  State<ZoneMapPicker> createState() => _ZoneMapPickerState();
}

class _ZoneMapPickerState extends State<ZoneMapPicker> with SingleTickerProviderStateMixin {
  final _controller = MapController();

  // Smooth camera moves: the camera glides from where it is to where it should be
  late final AnimationController _glide = AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
  late final Animation<double> _glideCurve = CurvedAnimation(parent: _glide, curve: Curves.easeInOutCubic);
  LatLng _fromCenter = const LatLng(0, 0), _toCenter = const LatLng(0, 0);
  double _fromZoom = 14, _toZoom = 14;

  LatLng _at(ParkingZone z) => LatLng(z.latitude, z.longitude);

  @override
  void initState() {
    super.initState();
    _glide.addListener(() {
      final t = _glideCurve.value;
      _controller.move(
        LatLng(
          lerpDouble(_fromCenter.latitude, _toCenter.latitude, t)!,
          lerpDouble(_fromCenter.longitude, _toCenter.longitude, t)!,
        ),
        lerpDouble(_fromZoom, _toZoom, t)!,
      );
    });
  }

  void _glideTo(LatLng center, double zoom) {
    final target = zoom.clamp(10.0, 18.0);
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _controller.move(center, target);
      return;
    }
    final cam = _controller.camera;
    _fromCenter = cam.center;
    _fromZoom = cam.zoom;
    _toCenter = center;
    _toZoom = target;
    _glide.forward(from: 0);
  }

  @override
  void didUpdateWidget(ZoneMapPicker old) {
    super.didUpdateWidget(old);
    // A zone was chosen (from the list or a pin): glide to it
    if (widget.selectedId != null && widget.selectedId != old.selectedId) {
      for (final z in widget.zones) {
        if (z.id == widget.selectedId) {
          _glideTo(_at(z), _controller.camera.zoom);
          break;
        }
      }
    }
  }

  @override
  void dispose() {
    _glide.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _zoom(double delta) => _glideTo(_controller.camera.center, _controller.camera.zoom + delta);

  void _goToMe() {
    final me = widget.userLocation;
    if (me != null) {
      _glideTo(me, 16);
    } else {
      widget.onLocate?.call(); // no position yet: ask the screen to look again
    }
  }

  @override
  Widget build(BuildContext context) {
    final points = widget.zones.map(_at).toList();
    // The chosen pin is drawn last so it sits on top of its neighbours
    final ordered = [...widget.zones]..sort((a, b) => (a.id == widget.selectedId ? 1 : 0) - (b.id == widget.selectedId ? 1 : 0));

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        height: widget.height,
        child: FlutterMap(
          mapController: _controller,
          options: MapOptions(
            initialCameraFit: points.length > 1
                ? CameraFit.coordinates(coordinates: points, padding: const EdgeInsets.all(40))
                : null,
            initialCenter: points.isEmpty ? const LatLng(3.0733, 101.6070) : points.first,
            initialZoom: 14,
            minZoom: 10,
            maxZoom: 18,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
          ),
          children: [
            TileLayer(
              // CARTO now serves an "API key required" watermark without a key, so
              // stay on OpenStreetMap (free, no key).
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'ParkAhead-FYP-student-app',
              maxNativeZoom: 19,
              errorTileCallback: (tile, error, _) =>
                  debugPrint('[map] tile ${tile.coordinates} failed: $error'),
              // OSM's server returns 403 when it sees bursts of requests, so send
              // fewer tile requests while the user pinches or zooms
              tileUpdateTransformer: TileUpdateTransformers.throttle(
                const Duration(milliseconds: 400),
              ),
            ),
            MarkerLayer(
              markers: [
                if (widget.userLocation != null)
                  Marker(
                    point: widget.userLocation!,
                    width: 52,
                    height: 52,
                    child: const _PulsingDot(),
                  ),
                for (final z in ordered)
                  Marker(
                    point: _at(z),
                    width: 40,
                    height: 40,
                    alignment: Alignment.topCenter,
                    child: _ZonePin(
                      name: z.name,
                      selected: z.id == widget.selectedId,
                      onTap: () {
                        Haptics.tap();
                        widget.onSelected(z.id);
                      },
                    ),
                  ),
              ],
            ),
            const RichAttributionWidget(
              showFlutterMapAttribution: false,
              attributions: [TextSourceAttribution('© OpenStreetMap contributors')],
            ),
            // Zoom in, zoom out and my location in one small control on the left edge
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Material(
                  color: Colors.white.withValues(alpha: 0.92),
                  elevation: 2,
                  borderRadius: BorderRadius.circular(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _MapButton(icon: Icons.add, tooltip: 'Zoom in', onPressed: () => _zoom(1)),
                      _MapButton(icon: Icons.remove, tooltip: 'Zoom out', onPressed: () => _zoom(-1)),
                      _MapButton(
                        icon: Icons.my_location,
                        tooltip: widget.userLocation == null ? 'Find my location' : 'My location',
                        onPressed: _goToMe,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A plain pin. The chosen one grows and turns navy; the zone name shows on long press.
class _ZonePin extends StatelessWidget {
  final String name;
  final bool selected;
  final VoidCallback onTap;

  const _ZonePin({required this.name, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Tooltip(
        message: name,
        child: AnimatedScale(
          scale: selected ? 1.2 : 1,
          alignment: Alignment.bottomCenter,
          duration: reduce ? Duration.zero : const Duration(milliseconds: 350),
          curve: Curves.easeOutBack,
          child: Icon(
            Icons.location_on,
            size: 36,
            color: selected ? AppColors.ink : AppColors.blue,
            shadows: const [Shadow(blurRadius: 4, color: Colors.black26)],
          ),
        ),
      ),
    );
  }
}

/// "You are here": a blue dot with a soft ring that keeps spreading out and fading
class _PulsingDot extends StatefulWidget {
  const _PulsingDot();

  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = Curves.easeOut.transform(_c.value);
        return Stack(
          alignment: Alignment.center,
          children: [
            Opacity(
              opacity: (1 - t) * 0.45,
              child: Container(
                width: 18 + 34 * t,
                height: 18 + 34 * t,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF1E88E5)),
              ),
            ),
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: const Color(0xFF1E88E5),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black38)],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MapButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  const _MapButton({required this.icon, required this.tooltip, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 34,
      height: 34,
      child: IconButton(
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        iconSize: 19,
        color: AppColors.ink,
        onPressed: onPressed,
        icon: Icon(icon),
      ),
    );
  }
}
