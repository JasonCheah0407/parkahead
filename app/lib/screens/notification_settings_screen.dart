import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/notification_prefs_provider.dart';

/// Settings > Notifications: which notifications the driver wants to receive
class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() => _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends State<NotificationSettingsScreen> {
  @override
  void initState() {
    super.initState();
    // The choices live on the server, so fetch the latest when this page opens
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<NotificationPrefsProvider>().load();
    });
  }

  void _toast(String? error) {
    if (error != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save: $error')));
    }
  }

  // Turning summons alerts off can cost the driver money, so ask first
  Future<void> _toggleSummons(NotificationPrefsProvider p, bool on) async {
    if (!on) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Turn off summons alerts?'),
          content: const Text(
              'You may miss a summons. You can still see every summons, and pay it, in the Summons tab.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep on')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Turn off')),
          ],
        ),
      );
      if (ok != true) return;
    }
    _toast(await p.setFlag(NotificationPrefsProvider.summons, on));
  }

  Widget _body(BuildContext context) {
    final p = context.watch<NotificationPrefsProvider>();
    final theme = Theme.of(context);

    if (p.loading && !p.loaded) {
      return const Center(child: CircularProgressIndicator());
    }
    if (p.error != null && !p.loaded) {
      return ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.error_outline),
            title: const Text('Could not load notification settings'),
            subtitle: Text(p.error!),
            trailing: TextButton(onPressed: p.load, child: const Text('Retry')),
          ),
        ],
      );
    }

    Widget tile(String key, IconData icon, String title, String subtitle, {ValueChanged<bool>? onChanged}) =>
        SwitchListTile(
          secondary: Icon(icon),
          title: Text(title),
          subtitle: Text(subtitle),
          value: p.flags[key] ?? true,
          onChanged: onChanged ?? (v) async => _toast(await p.setFlag(key, v)),
        );

    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text('Choose which notifications you want to receive.', style: theme.textTheme.bodyMedium),
        ),
        tile(NotificationPrefsProvider.sessionStarted, Icons.play_circle_outline, 'Parking started',
            'When your parking session begins'),
        tile(NotificationPrefsProvider.sessionExpiring, Icons.hourglass_bottom, 'Parking ending soon',
            'A warning shortly before your session ends'),
        if (p.flags[NotificationPrefsProvider.sessionExpiring] ?? true)
          Padding(
            padding: const EdgeInsets.fromLTRB(72, 0, 16, 12),
            child: Row(
              children: [
                Text('Warn me', style: theme.textTheme.bodyMedium),
                const SizedBox(width: 12),
                Expanded(
                  child: SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: [
                      for (final m in NotificationPrefsProvider.warnChoices)
                        ButtonSegment(value: m, label: Text('$m min')),
                    ],
                    selected: {p.warnMinutes},
                    onSelectionChanged: (s) async => _toast(await p.setWarnMinutes(s.first)),
                  ),
                ),
              ],
            ),
          ),
        tile(NotificationPrefsProvider.sessionExpired, Icons.timer_off_outlined, 'Parking expired',
            'When your session has ended'),
        tile(NotificationPrefsProvider.summons, Icons.gavel, 'Summons issued',
            'When a summons is issued to one of your vehicles',
            onChanged: (v) => _toggleSummons(p, v)),
        tile(NotificationPrefsProvider.weather, Icons.thunderstorm_outlined, 'Weather alerts',
            'Rain or storm warnings where you are parked'),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: _body(context),
    );
  }
}
