import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/sessions_provider.dart';
import '../../providers/vehicles_provider.dart';
import 'schedule_screen.dart';
import 'sessions_screen.dart';
import 'vehicle_dialog.dart';
import 'vehicles_screen.dart';

class DriverHome extends StatefulWidget {
  const DriverHome({super.key});

  @override
  State<DriverHome> createState() => _DriverHomeState();
}

class _DriverHomeState extends State<DriverHome> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<VehiclesProvider>().load();
      context.read<SessionsProvider>().load();
    });
  }

  Future<void> _logout() async {
    // Wipe this driver's data so the next login never sees it
    context.read<VehiclesProvider>().clear();
    context.read<SessionsProvider>().clear();
    await context.read<AuthProvider>().logout();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_tab == 0 ? 'My parking' : 'My vehicles'),
        actions: [
          IconButton(icon: const Icon(Icons.logout), tooltip: 'Log out', onPressed: _logout),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: const [SessionsScreen(), VehiclesScreen()],
      ),
      floatingActionButton: _tab == 0
          ? FloatingActionButton.extended(
              icon: const Icon(Icons.add),
              label: const Text('Schedule parking'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ScheduleScreen()),
              ),
            )
          : FloatingActionButton.extended(
              icon: const Icon(Icons.add),
              label: const Text('Add vehicle'),
              onPressed: () => showDialog<bool>(
                context: context,
                builder: (_) => const VehicleDialog(),
              ),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.local_parking_outlined),
              selectedIcon: Icon(Icons.local_parking),
              label: 'Parking'),
          NavigationDestination(
              icon: Icon(Icons.directions_car_outlined),
              selectedIcon: Icon(Icons.directions_car),
              label: 'Vehicles'),
        ],
      ),
    );
  }
}