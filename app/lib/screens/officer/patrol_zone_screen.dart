import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/location_service.dart';
import '../../models/parking_zone.dart';
import '../../providers/location_provider.dart';

/// Searchable list of zones for the officer to choose where they are patrolling.
/// Pops with the chosen zone id. Nearest first when the officer's location is known.
class PatrolZoneScreen extends StatefulWidget {
  final List<ParkingZone> zones;
  final int? selectedId;

  const PatrolZoneScreen({super.key, required this.zones, required this.selectedId});

  @override
  State<PatrolZoneScreen> createState() => _PatrolZoneScreenState();
}

class _PatrolZoneScreenState extends State<PatrolZoneScreen> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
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

  List<ZoneDistance> _visibleFor(LocationProvider loc) {
    final pos = loc.position;
    final q = _query.trim().toLowerCase();
    final matching = widget.zones.where((z) => q.isEmpty || z.name.toLowerCase().contains(q)).toList();
    if (pos != null) return zonesByDistance(matching, pos.latitude, pos.longitude);
    matching.sort((a, b) => a.name.compareTo(b.name));
    return matching.map((z) => ZoneDistance(z, -1)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loc = context.watch<LocationProvider>(); // updates by itself when a newer position arrives
    final items = _visibleFor(loc);
    final sortedByDistance = loc.position != null;

    return Scaffold(
      appBar: AppBar(title: const Text('Zone you are patrolling')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Search ${widget.zones.length} zones',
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
          if (sortedByDistance)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Nearest first', style: theme.textTheme.labelMedium),
              ),
            ),
          Expanded(
            child: items.isEmpty
                ? Center(child: Text('No zones match "$_query".'))
                : ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final zd = items[i];
                      final z = zd.zone;
                      final selected = z.id == widget.selectedId;
                      return ListTile(
                        selected: selected,
                        leading: Icon(selected ? Icons.check_circle : Icons.location_on_outlined),
                        title: Text(z.name, maxLines: 2, overflow: TextOverflow.ellipsis),
                        subtitle: zd.meters >= 0 ? Text('${fmtDistance(zd.meters)} away') : null,
                        onTap: () => Navigator.of(context).pop(z.id),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
