import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/officer_provider.dart';
import 'check_screen.dart';
import 'payments_screen.dart';
import 'summons_list_screen.dart';

class OfficerHome extends StatefulWidget {
  const OfficerHome({super.key});

  @override
  State<OfficerHome> createState() => _OfficerHomeState();
}

class _OfficerHomeState extends State<OfficerHome> {
  static const _titles = ['Check vehicle', 'Summons', 'Payments'];
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final p = context.read<OfficerProvider>();
      p.loadSetup();
      p.loadSummons();
      p.loadPayments();
    });
  }

  Future<void> _logout() async {
    context.read<OfficerProvider>().clear();
    await context.read<AuthProvider>().logout();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_tab]),
        actions: [
          IconButton(icon: const Icon(Icons.logout), tooltip: 'Log out', onPressed: _logout),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: const [CheckScreen(), SummonsListScreen(), PaymentsScreen()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          setState(() => _tab = i);
          final p = context.read<OfficerProvider>();
          if (i == 1) p.loadSummons(silent: true);
          if (i == 2) p.loadPayments(silent: true);
        },
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.search), selectedIcon: Icon(Icons.search), label: 'Check'),
          NavigationDestination(
              icon: Icon(Icons.gavel_outlined), selectedIcon: Icon(Icons.gavel), label: 'Summons'),
          NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long),
              label: 'Payments'),
        ],
      ),
    );
  }
}