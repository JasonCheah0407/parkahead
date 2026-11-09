import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/demo_provider.dart';
import '../providers/settings_provider.dart';
import 'demo_tools_screen.dart';
import 'notification_settings_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool get _isDriver => !(context.read<AuthProvider>().user?.isOfficer ?? false);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<DemoProvider>().refresh(); // is demo mode on for this server?
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          SwitchListTile(
            secondary: const Icon(Icons.swipe),
            title: const Text('Swipe between pages'),
            subtitle: const Text(
                'Swipe left or right to move between the main pages. The bottom bar always works.'),
            value: settings.swipeBetweenPages,
            onChanged: settings.setSwipeBetweenPages,
          ),
          // Drivers choose which notifications they get, on a page of its own
          if (_isDriver)
            ListTile(
              leading: const Icon(Icons.notifications_outlined),
              title: const Text('Notifications'),
              subtitle: const Text('Choose which notifications you receive'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const NotificationSettingsScreen())),
            ),
          // Only when the server runs with DEMO_MODE=true
          if (context.watch<DemoProvider>().enabled == true) ...[
            const Divider(),
            ListTile(
              leading: const Icon(Icons.science_outlined),
              title: const Text('Demo tools'),
              subtitle: const Text('Fake the time and the weather for a presentation'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const DemoToolsScreen())),
            ),
          ],
        ],
      ),
    );
  }
}
