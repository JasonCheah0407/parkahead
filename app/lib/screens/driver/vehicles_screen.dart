import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/vehicle.dart';
import '../../providers/vehicles_provider.dart';
import '../../widgets/error_view.dart';
import 'vehicle_dialog.dart';

class VehiclesScreen extends StatelessWidget {
  const VehiclesScreen({super.key});

  Future<void> _delete(BuildContext context, Vehicle v) async {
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
    if (ok != true || !context.mounted) return;
    final err = await context.read<VehiclesProvider>().delete(v.id);
    if (!context.mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<VehiclesProvider>(
      builder: (context, p, _) {
        if (p.loading && p.vehicles.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (p.error != null && p.vehicles.isEmpty) {
          return ErrorView(message: p.error!, onRetry: () => p.load());
        }
        return RefreshIndicator(
          onRefresh: () => p.load(silent: true),
          child: p.vehicles.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(height: 120),
                    Icon(Icons.directions_car, size: 64),
                    SizedBox(height: 12),
                    Text('No vehicles yet.\nTap "Add vehicle" to register one.',
                        textAlign: TextAlign.center),
                  ],
                )
              : ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  itemCount: p.vehicles.length,
                  itemBuilder: (_, i) {
                    final v = p.vehicles[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: const Icon(Icons.directions_car),
                        title: Text(v.plateNumber,
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: v.vehicleType == null ? null : Text(v.vehicleType!),
                        trailing: PopupMenuButton<String>(
                          onSelected: (action) {
                            if (action == 'edit') {
                              showDialog<bool>(
                                context: context,
                                builder: (_) => VehicleDialog(existing: v),
                              );
                            } else {
                              _delete(context, v);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('Edit')),
                            PopupMenuItem(value: 'delete', child: Text('Delete')),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}