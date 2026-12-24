import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/format.dart';
import '../../models/parking_session.dart';
import '../../models/vehicle.dart';
import '../../providers/sessions_provider.dart';
import '../../providers/vehicles_provider.dart';
import '../../core/app_theme.dart';
import '../../widgets/countdown.dart';
import '../../widgets/hero_card.dart';
import '../../widgets/motion.dart';
import '../../widgets/error_view.dart';
import '../../widgets/plate_badge.dart';
import '../../widgets/skeleton.dart';
import 'schedule_screen.dart';
import 'vehicle_dialog.dart';

/// Vehicles and parking together: one card per vehicle with its parking status on it.
class ParkingScreen extends StatefulWidget {
  const ParkingScreen({super.key});

  @override
  State<ParkingScreen> createState() => _ParkingScreenState();
}

class _ParkingScreenState extends State<ParkingScreen> {
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    // Re-fetch every 30 seconds so statuses change (Scheduled -> Active -> Expired) on their own
    _refresh = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) context.read<SessionsProvider>().load(silent: true);
    });
  }

  @override
  void dispose() {
    _refresh?.cancel();
    super.dispose();
  }

  Future<void> _reload() => Future.wait([
        context.read<VehiclesProvider>().load(silent: true),
        context.read<SessionsProvider>().load(silent: true),
      ]);

  void _open(Widget screen) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

  Future<void> _delete(Vehicle v) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete vehicle?'),
        content: Text('Remove ${v.plateNumber}? This also removes its parking history.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final err = await context.read<VehiclesProvider>().delete(v.id);
    if (!mounted) return;
    if (err != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
  }

  void _addVehicle() => showDialog<bool>(context: context, builder: (_) => const VehicleDialog());

  @override
  Widget build(BuildContext context) {
    final vehicles = context.watch<VehiclesProvider>();
    final sessions = context.watch<SessionsProvider>();

    if (vehicles.loading && vehicles.vehicles.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Column(children: [SkeletonCard(height: 170), SkeletonCard(height: 120)]),
      );
    }
    if (vehicles.error != null && vehicles.vehicles.isEmpty) {
      return ErrorView(message: vehicles.error!, onRetry: () => vehicles.load());
    }

    return RefreshIndicator(
      onRefresh: _reload,
      child: vehicles.vehicles.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                const SizedBox(height: 80),
                const Icon(Icons.directions_car, size: 64),
                const SizedBox(height: 12),
                const Text('No vehicles yet.\nAdd a vehicle to start parking.',
                    textAlign: TextAlign.center),
                const SizedBox(height: 16),
                Center(
                  child: FilledButton.icon(
                    onPressed: _addVehicle,
                    icon: const Icon(Icons.add),
                    label: const Text('Add vehicle'),
                  ),
                ),
              ],
            )
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                for (final (i, v) in vehicles.vehicles.indexed)
                  RiseIn(
                    index: i,
                    child: _VehicleCard(
                    key: ValueKey(v.id),
                    vehicle: v,
                    sessions: sessions.sessions.where((s) => s.vehicleId == v.id).toList(),
                    onPark: () => _open(ScheduleScreen(initialVehicleId: v.id)),
                    onParkAgain: (s) => _open(ScheduleScreen(
                      initialVehicleId: v.id,
                      initialZoneId: s.zoneId,
                      initialStart: toMy(s.plannedEnd),
                    )),
                    onEdit: () => showDialog<bool>(
                      context: context,
                      builder: (_) => VehicleDialog(existing: v),
                    ),
                    onDelete: () => _delete(v),
                  )),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: _addVehicle,
                    icon: const Icon(Icons.add),
                    label: const Text('Add vehicle'),
                  ),
                ),
              ],
            ),
    );
  }
}

class _VehicleCard extends StatelessWidget {
  final Vehicle vehicle;
  final List<ParkingSession> sessions;
  final VoidCallback onPark;
  final void Function(ParkingSession active) onParkAgain;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _VehicleCard({
    super.key,
    required this.vehicle,
    required this.sessions,
    required this.onPark,
    required this.onParkAgain,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final active = sessions.where((s) => s.status == 'ACTIVE').firstOrNull;
    final scheduled = sessions.where((s) => s.status == 'SCHEDULED').toList()
      ..sort((a, b) => a.activationAt.compareTo(b.activationAt));

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: active != null
          ? heroDecoration // the car you are parked in gets the big blue card
          : BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(kCardRadius)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Plate, type, menu
            Row(
              children: [
                PlateBadge(plate: vehicle.plateNumber, color: vehicle.color, fontSize: 16),
                const SizedBox(width: 10),
                if (vehicle.vehicleType != null)
                  Expanded(child: Text(vehicle.vehicleType!, style: theme.textTheme.bodyMedium))
                else
                  const Spacer(),
                PopupMenuButton<String>(
                  onSelected: (a) => a == 'edit' ? onEdit() : onDelete(),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 4),
                  if (active != null) _ActiveStatus(session: active, onParkAgain: () => onParkAgain(active)),
                  for (final s in scheduled.take(2)) ...[
                    if (active != null || s != scheduled.first) const Divider(height: 20),
                    _ScheduledStatus(session: s),
                  ],
                  if (active == null && scheduled.isEmpty) ...[
                    Row(
                      children: [
                        Icon(Icons.local_parking, size: 18, color: theme.colorScheme.outline),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text('Not parked', style: TextStyle(color: theme.colorScheme.outline)),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: onPark,
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Park'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActiveStatus extends StatelessWidget {
  final ParkingSession session;
  final VoidCallback onParkAgain;
  const _ActiveStatus({required this.session, required this.onParkAgain});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final end = session.plannedEnd;
    final start = session.startTime ?? session.activationAt;
    final left = end.difference(appNow());
    final ending = left.inMinutes < 10;
    final color = ending ? AppColors.warn : AppColors.ink;
    final total = end.difference(start).inSeconds;
    final progress = total <= 0 ? 1.0 : (1 - left.inSeconds / total).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.local_parking, size: 18, color: color),
            const SizedBox(width: 6),
            Expanded(
              child: Text('Parked at ${session.zoneName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Countdown(
              end: end,
              pulseBelow: const Duration(minutes: 10),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 8),
            Text(ending ? 'left · ending soon' : 'left', style: theme.textTheme.bodySmall),
            const Spacer(),
            Text('Ends ${fmtTime(end)}', style: theme.textTheme.bodySmall),
          ],
        ),
        const SizedBox(height: 6),
        AnimatedProgressBar(value: progress, color: color, height: 6),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: onParkAgain,
            icon: const Icon(Icons.more_time, size: 18),
            label: const Text('Park again after this'),
          ),
        ),
      ],
    );
  }
}

class _ScheduledStatus extends StatelessWidget {
  final ParkingSession session;
  const _ScheduledStatus({required this.session});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(Icons.schedule, size: 18, color: theme.colorScheme.primary),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Scheduled · ${session.zoneName}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall),
              Text('${fmtDateTime(session.activationAt)} – ${fmtTime(session.plannedEnd)}',
                  style: theme.textTheme.bodySmall),
            ],
          ),
        ),
        Text(fmtMoney(session.amount), style: const TextStyle(fontWeight: FontWeight.bold)),
      ],
    );
  }
}
