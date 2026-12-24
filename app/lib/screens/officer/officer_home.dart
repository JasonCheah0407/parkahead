import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/shortcut_service.dart';
import '../../providers/auth_provider.dart';
import '../../providers/demo_provider.dart';
import '../../providers/location_provider.dart';
import '../../providers/officer_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/account_menu.dart';
import '../../widgets/floating_nav_bar.dart';
import '../../widgets/keep_alive.dart';
import 'check_screen.dart';
import 'officer_dashboard_screen.dart';
import 'payments_screen.dart';
import 'summons_list_screen.dart';

class OfficerHome extends StatefulWidget {
  const OfficerHome({super.key});

  @override
  State<OfficerHome> createState() => _OfficerHomeState();
}

class _OfficerHomeState extends State<OfficerHome> {
  static const _titles = ['Home', 'Check vehicle', 'Summons', 'Payments'];
  int _tab = OfficerTab.home;
  final _pages = PageController();
  Timer? _demoPoll;
  int? _animatingTo; // the page a tap on the bar is gliding to

  @override
  void initState() {
    super.initState();
    ShortcutService.instance.pending.addListener(_onShortcut); // shortcuts tapped while the app is open
    // Keeps the demo clock in step with the server (does nothing unless the server runs demo mode)
    _demoPoll = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) context.read<DemoProvider>().refresh();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final p = context.read<OfficerProvider>();
      p.loadSetup();
      p.loadMine();
      p.loadSummons();
      p.loadPayments();
      context.read<LocationProvider>().start(); // ready before the patrol zone page opens
      context.read<DemoProvider>().refresh();
      ShortcutService.instance.setForOfficer();
      _onShortcut(); // the app may have been launched from a shortcut
    });
  }

  @override
  void dispose() {
    ShortcutService.instance.pending.removeListener(_onShortcut);
    _demoPoll?.cancel();
    _pages.dispose();
    super.dispose();
  }

  // A home-screen shortcut was tapped (or launched the app)
  void _onShortcut() {
    if (!mounted) return;
    switch (ShortcutService.instance.takePending()) {
      case ShortcutService.check:
        _goTo(OfficerTab.check);
      case ShortcutService.summons:
        _goTo(OfficerTab.summons);
      case ShortcutService.payments:
        _goTo(OfficerTab.payments);
      default:
        break;
    }
  }

  void _goTo(int i) {
    if (i == _tab) return;
    // Always glide, so the bottom bar's chip glides with it. The pages in between pass by
    // without triggering their own reloads (see _onPageShown).
    _animatingTo = i;
    _pages
        .animateToPage(i,
            duration: Duration(milliseconds: 280 + 50 * ((i - _tab).abs() - 1)),
            curve: Curves.easeOutCubic)
        .whenComplete(() {
      if (_animatingTo == i) _animatingTo = null;
    });
  }

  // Runs for taps on the bottom bar and for swipes alike
  void _onPageShown(int i) {
    if (_animatingTo != null && i != _animatingTo) return; // just passing through on the way
    setState(() => _tab = i);
    final p = context.read<OfficerProvider>();
    if (i == OfficerTab.home) p.loadMine(silent: true);
    if (i == OfficerTab.summons) p.loadSummons(silent: true);
    if (i == OfficerTab.payments) p.loadPayments(silent: true);
  }

  Future<void> _logout() async {
    context.read<OfficerProvider>().clear();
    context.read<LocationProvider>().stop();
    context.read<DemoProvider>().clear();
    ShortcutService.instance.clear();
    await context.read<AuthProvider>().logout();
  }

  @override
  Widget build(BuildContext context) {
    final swipe = context.watch<SettingsProvider>().swipeBetweenPages;

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_tab]),
        actions: [AccountMenu(onLogout: _logout)],
      ),
      body: PageView(
        controller: _pages,
        onPageChanged: _onPageShown,
        // Swiping can be turned off in Settings; the bottom bar always works
        physics: swipe ? const PageScrollPhysics() : const NeverScrollableScrollPhysics(),
        children: [
          KeepAlivePage(child: OfficerDashboardScreen(onNavigate: _goTo)),
          const KeepAlivePage(child: CheckScreen()),
          const KeepAlivePage(child: SummonsListScreen()),
          const KeepAlivePage(child: PaymentsScreen()),
        ],
      ),
      bottomNavigationBar: FloatingNavBar(
        controller: _pages,
        currentIndex: _tab,
        onTap: _goTo,
        items: const [
          NavItem(icon: Icons.home_rounded, label: 'Home'),
          NavItem(icon: Icons.search_rounded, label: 'Check'),
          NavItem(icon: Icons.gavel_rounded, label: 'Summons'),
          NavItem(icon: Icons.receipt_long_rounded, label: 'Payments'),
        ],
      ),
    );
  }
}
