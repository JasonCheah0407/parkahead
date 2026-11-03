import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/push_service.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/sessions_provider.dart';
import '../../providers/vehicles_provider.dart';
import 'notifications_screen.dart';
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
  static const _titles = ['My parking', 'My vehicles', 'Notifications'];

  int _tab = 0;
  Timer? _poll;
  StreamSubscription<void>? _pushSub;

  void _openInbox() {
    if (mounted) setState(() => _tab = 2);
  }

  void _refreshLive() {
    if (!mounted) return;
    context.read<NotificationsProvider>().load(silent: true);
    context.read<SessionsProvider>().load(silent: true);
  }

  @override
  void initState() {
    super.initState();
    PushService.instance.openInboxRequests.addListener(_openInbox);
    _pushSub = PushService.instance.incoming.listen((_) => _refreshLive());
    // Also poll, so the badge and statuses stay current even if a push is delayed or push is off
    _poll = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) context.read<NotificationsProvider>().load(silent: true);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<VehiclesProvider>().load();
      context.read<SessionsProvider>().load();
      context.read<NotificationsProvider>().load();
      PushService.instance.register();
    });
  }

  @override
  void dispose() {
    PushService.instance.openInboxRequests.removeListener(_openInbox);
    _pushSub?.cancel();
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _logout() async {
    // Wipe this driver's data so the next login never sees it
    context.read<VehiclesProvider>().clear();
    context.read<SessionsProvider>().clear();
    context.read<NotificationsProvider>().clear();
    await context.read<AuthProvider>().logout();
  }

  @override
  Widget build(BuildContext context) {
    final unread = context.watch<NotificationsProvider>().unreadCount;

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_tab]),
        actions: [
          IconButton(icon: const Icon(Icons.logout), tooltip: 'Log out', onPressed: _logout),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: const [SessionsScreen(), VehiclesScreen(), NotificationsScreen()],
      ),
      floatingActionButton: _tab == 0
          ? FloatingActionButton.extended(
              icon: const Icon(Icons.add),
              label: const Text('Schedule parking'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ScheduleScreen()),
              ),
            )
          : _tab == 1
              ? FloatingActionButton.extended(
                  icon: const Icon(Icons.add),
                  label: const Text('Add vehicle'),
                  onPressed: () => showDialog<bool>(
                    context: context,
                    builder: (_) => const VehicleDialog(),
                  ),
                )
              : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          const NavigationDestination(
              icon: Icon(Icons.local_parking_outlined),
              selectedIcon: Icon(Icons.local_parking),
              label: 'Parking'),
          const NavigationDestination(
              icon: Icon(Icons.directions_car_outlined),
              selectedIcon: Icon(Icons.directions_car),
              label: 'Vehicles'),
          NavigationDestination(
              icon: Badge(
                isLabelVisible: unread > 0,
                label: Text('$unread'),
                child: const Icon(Icons.notifications_outlined),
              ),
              selectedIcon: Badge(
                isLabelVisible: unread > 0,
                label: Text('$unread'),
                child: const Icon(Icons.notifications),
              ),
              label: 'Alerts'),
        ],
      ),
    );
  }
}