import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/push_service.dart';
import '../../core/shortcut_service.dart';
import '../../providers/auth_provider.dart';
import '../../providers/my_payments_provider.dart';
import '../../providers/demo_provider.dart';
import '../../providers/location_provider.dart';
import '../../providers/my_summons_provider.dart';
import '../../providers/notification_prefs_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/sessions_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/vehicles_provider.dart';
import '../../widgets/account_menu.dart';
import '../../widgets/keep_alive.dart';
import 'home_screen.dart';
import 'my_summons_screen.dart';
import 'notifications_screen.dart';
import 'payments_history_screen.dart';
import 'schedule_screen.dart';
import 'parking_screen.dart';

class DriverHome extends StatefulWidget {
  const DriverHome({super.key});

  @override
  State<DriverHome> createState() => _DriverHomeState();
}

class _DriverHomeState extends State<DriverHome> {
  static const _titles = [
    'Home',
    'Parking',
    'Summonses',
    'Payment history'
  ];

  int _tab = 0;
  final _pages = PageController();
  final _historyKey = GlobalKey<PaymentsHistoryScreenState>();
  Timer? _poll;
  StreamSubscription<void>? _pushSub;

  void _goTo(int i) {
    // Alerts is a page opened from the top-right bell, not a bottom-bar tab
    if (i == DriverTab.alerts) {
      _openAlerts();
      return;
    }
    // Slide to a neighbouring page, jump to a distant one (no flicker through the pages in between)
    if ((i - _tab).abs() == 1) {
      _pages.animateToPage(i, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    } else {
      _pages.jumpToPage(i);
    }
  }

  // Runs for taps on the bottom bar and for swipes alike
  void _onPageShown(int i) {
    setState(() => _tab = i);
    if (i == DriverTab.summons) context.read<MySummonsProvider>().load(silent: true);
    if (i == DriverTab.history) {
      _historyKey.currentState?.reset(); // always open on "All"
      context.read<MyPaymentsProvider>().load(silent: true);
      context.read<MySummonsProvider>().load(silent: true); // for the Unpaid summonses filter
    }
  }

  void _openAlerts() {
    context.read<NotificationsProvider>().load(silent: true);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Notifications')),
          body: const NotificationsScreen(),
        ),
      ),
    );
  }

  // A home-screen shortcut was tapped (or launched the app)
  void _onShortcut() {
    if (!mounted) return;
    final type = ShortcutService.instance.takePending();
    switch (type) {
      case ShortcutService.payParking:
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ScheduleScreen()));
      case ShortcutService.parking:
        _goTo(DriverTab.parking);
      case ShortcutService.summons:
        _goTo(DriverTab.summons);
      case ShortcutService.notifications:
        _openAlerts();
      default:
        break;
    }
  }

  void _openInbox() {
    if (mounted) _openAlerts();
  }

  void _refreshLive() {
    if (!mounted) return;
    context.read<NotificationsProvider>().load(silent: true);
    context.read<SessionsProvider>().load(silent: true);
    context.read<MySummonsProvider>().load(silent: true);
  }

  @override
  void initState() {
    super.initState();
    PushService.instance.openInboxRequests.addListener(_openInbox);
    ShortcutService.instance.pending.addListener(_onShortcut);
    _pushSub = PushService.instance.incoming.listen((_) => _refreshLive());
    // Poll as a backup, so the badges stay current even if a push is delayed or push is off
    _poll = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      context.read<NotificationsProvider>().load(silent: true);
      context.read<MySummonsProvider>().load(silent: true);
      context.read<DemoProvider>().refresh(); // no-op unless the server runs demo mode
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<DemoProvider>().refresh();
      context.read<VehiclesProvider>().load();
      context.read<SessionsProvider>().load();
      context.read<NotificationsProvider>().load();
      context.read<MySummonsProvider>().load();
      context.read<MyPaymentsProvider>().load();
      context.read<LocationProvider>().start(); // ready before any zone page opens
      ShortcutService.instance.setForDriver();
      _onShortcut(); // the app may have been launched from a shortcut
      PushService.instance.register();
    });
  }

  @override
  void dispose() {
    PushService.instance.openInboxRequests.removeListener(_openInbox);
    ShortcutService.instance.pending.removeListener(_onShortcut);
    _pushSub?.cancel();
    _poll?.cancel();
    _pages.dispose();
    super.dispose();
  }

  Future<void> _logout() async {
    // Wipe this driver's data so the next login never sees it
    context.read<VehiclesProvider>().clear();
    context.read<SessionsProvider>().clear();
    context.read<NotificationsProvider>().clear();
    context.read<MySummonsProvider>().clear();
    context.read<MyPaymentsProvider>().clear();
    context.read<NotificationPrefsProvider>().clear();
    context.read<LocationProvider>().stop();
    context.read<DemoProvider>().clear();
    ShortcutService.instance.clear();
    await context.read<AuthProvider>().logout();
  }

  @override
  Widget build(BuildContext context) {
    final unread = context.watch<NotificationsProvider>().unreadCount;
    final unpaid = context.watch<MySummonsProvider>().unpaidCount;
    final swipe = context.watch<SettingsProvider>().swipeBetweenPages;

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_tab]),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: _openAlerts,
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text('$unread'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
          AccountMenu(onLogout: _logout),
        ],
      ),
      body: PageView(
        controller: _pages,
        onPageChanged: _onPageShown,
        // Swiping can be turned off in Settings; the bottom bar always works
        physics: swipe ? const PageScrollPhysics() : const NeverScrollableScrollPhysics(),
        children: [
          KeepAlivePage(child: HomeScreen(onNavigate: _goTo)),
          const KeepAlivePage(child: ParkingScreen()),
          const KeepAlivePage(child: MySummonsScreen()),
          KeepAlivePage(child: PaymentsHistoryScreen(key: _historyKey, onNavigate: _goTo)),
        ],
      ),
      floatingActionButton: _tab == DriverTab.parking
          ? FloatingActionButton.extended(
              icon: const Icon(Icons.add),
              label: const Text('Pay parking'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ScheduleScreen()),
              ),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _goTo,
        destinations: [
          const NavigationDestination(
              icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          const NavigationDestination(
              icon: Icon(Icons.local_parking_outlined),
              selectedIcon: Icon(Icons.local_parking),
              label: 'Parking'),
          NavigationDestination(
              icon: Badge(
                isLabelVisible: unpaid > 0,
                label: Text('$unpaid'),
                child: const Icon(Icons.gavel_outlined),
              ),
              selectedIcon: Badge(
                isLabelVisible: unpaid > 0,
                label: Text('$unpaid'),
                child: const Icon(Icons.gavel),
              ),
              label: 'Summons'),
          const NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long),
              label: 'History'),
        ],
      ),
    );
  }
}