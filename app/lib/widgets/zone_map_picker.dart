import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../models/parking_zone.dart';

/// OpenStreetMap view with one marker per parking zone. Tapping a marker
/// selects that zone.
class ZoneMapPicker extends StatefulWidget {
  final List<ParkingZone> zones;
  final int? selectedId;
  final ValueChanged<int> onSelected;
  final LatLng? userLocation; // shown as a blue dot when known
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

class _ZoneMapPickerState extends State<ZoneMapPicker> {
  final _controller = MapController();

  LatLng _at(ParkingZone z) => LatLng(z.latitude, z.longitude);

  @override
  void didUpdateWidget(ZoneMapPicker old) {
    super.didUpdateWidget(old);
    // Selected from the dropdown: bring that zone into view
    if (widget.selectedId != null && widget.selectedId != old.selectedId) {
      for (final z in widget.zones) {
        if (z.id == widget.selectedId) {
          _controller.move(_at(z), _controller.camera.zoom);
          break;
        }
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _zoom(double delta) {
    final cam = _controller.camera;
    _controller.move(cam.center, (cam.zoom + delta).clamp(10.0, 18.0));
  }

  void _goToMe() {
    final me = widget.userLocation;
    if (me != null) {
      _controller.move(me, 16);
    } else {
      widget.onLocate?.call(); // no position yet: ask the screen to look again
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final points = widget.zones.map(_at).toList();

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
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
                    width: 20,
                    height: 20,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.blue,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black38)],
                      ),
                    ),
                  ),
                for (final z in widget.zones)
                  Marker(
                    point: _at(z),
                    width: 44,
                    height: 44,
                    alignment: Alignment.topCenter,
                    child: GestureDetector(
                      onTap: () => widget.onSelected(z.id),
                      child: Tooltip(
                        message: z.name,
                        child: Icon(
                          Icons.location_on,
                          size: z.id == widget.selectedId ? 44 : 34,
                          color: z.id == widget.selectedId ? scheme.primary : scheme.error,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const RichAttributionWidget(
              showFlutterMapAttribution: false,
              attributions: [TextSourceAttribution('© OpenStreetMap contributors')],
            ),
            // Zoom in, zoom out, my location (left edge, so the corner button on the
            // right and the attribution on the bottom right stay clear)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _MapButton(icon: Icons.add, tooltip: 'Zoom in', onPressed: () => _zoom(1)),
                    const SizedBox(height: 4),
                    _MapButton(icon: Icons.remove, tooltip: 'Zoom out', onPressed: () => _zoom(-1)),
                    const SizedBox(height: 4),
                    _MapButton(
                      icon: Icons.my_location,
                      tooltip: widget.userLocation == null ? 'Find my location' : 'My location',
                      onPressed: _goToMe,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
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
      width: 30,
      height: 30,
      child: IconButton.filledTonal(
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        iconSize: 18,
        onPressed: onPressed,
        icon: Icon(icon),
      ),
    );
  }
}
