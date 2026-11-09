import 'package:flutter/material.dart';
import '../screens/settings_screen.dart';

/// Three-dot menu for the top bar: Settings and Log out
class AccountMenu extends StatelessWidget {
  final VoidCallback onLogout;
  const AccountMenu({super.key, required this.onLogout});

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'More',
      onSelected: (v) {
        if (v == 'settings') {
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
        } else {
          onLogout();
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(
          value: 'settings',
          child: ListTile(leading: Icon(Icons.settings), title: Text('Settings'), contentPadding: EdgeInsets.zero),
        ),
        PopupMenuItem(
          value: 'logout',
          child: ListTile(leading: Icon(Icons.logout), title: Text('Log out'), contentPadding: EdgeInsets.zero),
        ),
      ],
    );
  }
}
