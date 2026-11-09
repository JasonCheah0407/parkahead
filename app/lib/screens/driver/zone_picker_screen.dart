import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:provider/provider.dart';
import '../../core/format.dart';
import '../../core/location_service.dart';
import '../../models/parking_zone.dart';
import '../../providers/location_provider.dart';
import '../../widgets/zone_map_picker.dart';

/// Full-screen zone chooser: search box, a map that grows when you touch it,
/// and the zones (nearest first) below. Pops with the chosen zone id.
class ZonePickerScreen extends StatefulWidget {
  final List<ParkingZone> zones;
  final int? selectedId;

  const ZonePickerScreen({super.key, required this.zones, required this.selectedId});

  @override
  State<ZonePickerScreen> createState() => _ZonePickerScreenState();
}

class _ZonePickerScreenState extends State<ZonePickerScreen> {
  static const double _nearbyMeters = 25000; // beyond this, don't call a zone "nearest"
  static const double _smallMap = 130;

  final _search = TextEditingController();
  String _query = '';
  int? _selectedId;
  bool _mapExpanded = false;

  @override
  void initState() {
    super.initState();
    _selectedId = widget.selectedId;
    // The position is already loaded (kept fresh by LocationProvider); just ask for a newer one quietly
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<LocationProvider>().refresh();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _setExpanded(bool v) {
    if (v != _mapExpanded) setState(() => _mapExpanded = v);
  }

  // Zones matching the search, nearest first when the position is known, else by name
  List<ZoneDistance> _visibleFor(LocationProvider loc) {
    final q = _query.trim().toLowerCase();
    final matching = widget.zones.where((z) => q.isEmpty || z.name.toLowerCase().contains(q)).toList();
    final p = loc.position;
    if (p != null) return zonesByDistance(matching, p.latitude, p.longitude);
    matching.sort((a, b) => a.name.compareTo(b.name));
    return matching.map((z) => ZoneDistance(z, -1)).toList();
  }

  Widget _locationNote(LocationProvider loc, List<ZoneDistance> sorted) {
    if (loc.waitingForFirstFix) {
      return const ListTile(
        dense: true,
        leading: SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2)),
        title: Text('Finding your location…'),
      );
    }
    if (loc.position == null) {
      final msg = switch (loc.result?.status) {
        LocationStatus.serviceOff => 'Turn on location services to see the nearest zone.',
        LocationStatus.denied => 'Allow location access to see the nearest zone.',
        LocationStatus.deniedForever =>
          'Location is blocked. Enable it in app settings to see the nearest zone.',
        _ => 'Could not get your location.',
      };
      return ListTile(
        dense: true,
        leading: const Icon(Icons.location_off),
        title: Text(msg),
        trailing: TextButton(onPressed: loc.retry, child: const Text('Retry')),
      );
    }
    if (sorted.isNotEmpty && sorted.first.meters > _nearbyMeters && _query.isEmpty) {
      return const ListTile(
        dense: true,
        leading: Icon(Icons.info_outline),
        title: Text('No parking zones near you. Pick one from the list or map.'),
      );
    }
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loc = context.watch<LocationProvider>(); // updates by itself when a newer position arrives
    final sorted = _visibleFor(loc);
    final pos = loc.position;
    final hasNearest = pos != null && _query.isEmpty && sorted.isNotEmpty && sorted.first.meters <= _nearbyMeters;
    final bigMap = (MediaQuery.of(context).size.height * 0.45).clamp(280.0, 420.0);

    return Scaffold(
      appBar: AppBar(title: const Text('Choose parking zone')),
      body: Column(
        children: [
          // Search
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onTap: () => _setExpanded(false),
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Search ${widget.zones.length} parking areas',
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        tooltip: 'Clear',
                        onPressed: () {
                          _search.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
            ),
          ),

          // Map: small until touched, then it grows. The corner button toggles it too.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Stack(
              children: [
                Listener(
                  onPointerDown: (_) {
                    FocusScope.of(context).unfocus();
                    _setExpanded(true);
                  },
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: _mapExpanded ? bigMap : _smallMap),
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOut,
                    builder: (_, h, _) => ZoneMapPicker(
                      zones: sorted.map((e) => e.zone).toList(),
                      selectedId: _selectedId,
                      onSelected: (id) => setState(() => _selectedId = id),
                      userLocation: loc.latLng,
                      height: h,
                      onLocate: loc.retry,
                    ),
                  ),
                ),
                Positioned(
                  right: 8,
                  top: 8,
                  child: IconButton.filledTonal(
                    tooltip: _mapExpanded ? 'Shrink map' : 'Enlarge map',
                    icon: Icon(_mapExpanded ? Icons.close_fullscreen : Icons.open_in_full, size: 18),
                    onPressed: () => _setExpanded(!_mapExpanded),
                  ),
                ),
              ],
            ),
          ),

          _locationNote(loc, sorted),

          // Zones
          Expanded(
            child: sorted.isEmpty
                ? Center(child: Text('No parking areas match "$_query".'))
                : NotificationListener<UserScrollNotification>(
                    // Scrolling the list means the user wants the list: give it the room
                    onNotification: (n) {
                      if (n.direction != ScrollDirection.idle) _setExpanded(false);
                      return false;
                    },
                    child: ListView.separated(
                      padding: const EdgeInsets.only(bottom: 8),
                      itemCount: sorted.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final zd = sorted[i];
                        final z = zd.zone;
                        final isNearest = hasNearest && i == 0;
                        return ListTile(
                          selected: z.id == _selectedId,
                          leading: Icon(z.id == _selectedId
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked),
                          title: Text(z.name, maxLines: 2, overflow: TextOverflow.ellipsis),
                          subtitle: Text('${fmtMoney(z.ratePerHour)}/hr'
                              '${zd.meters >= 0 ? ' · ${fmtDistance(zd.meters)} away' : ''}'),
                          trailing: isNearest
                              ? Chip(
                                  label: const Text('Nearest'),
                                  visualDensity: VisualDensity.compact,
                                  backgroundColor: theme.colorScheme.primaryContainer,
                                )
                              : null,
                          onTap: () {
                            FocusScope.of(context).unfocus();
                            setState(() {
                              _selectedId = z.id;
                              _mapExpanded = false;
                            });
                          },
                        );
                      },
                    ),
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _selectedId == null
                      ? null
                      : () => Navigator.of(context).pop(_selectedId),
                  child: const Text('Select this zone'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
