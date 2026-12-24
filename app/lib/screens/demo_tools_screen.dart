import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../core/format.dart';
import '../providers/auth_provider.dart';
import '../providers/demo_provider.dart';
import '../providers/my_payments_provider.dart';
import '../providers/my_summons_provider.dart';
import '../providers/notifications_provider.dart';
import '../providers/officer_provider.dart';
import '../providers/sessions_provider.dart';

/// Presentation helpers: fake the time and the weather live. Only reachable when the
/// API server runs with DEMO_MODE=true (see Settings).
class DemoToolsScreen extends StatefulWidget {
  const DemoToolsScreen({super.key});

  @override
  State<DemoToolsScreen> createState() => _DemoToolsScreenState();
}

class _DemoToolsScreenState extends State<DemoToolsScreen> {
  bool _busy = false;

  static const _weatherChoices = [
    ('real', 'Real weather'),
    ('clear', 'Sunny'),
    ('cloudy', 'Cloudy'),
    ('rain_now', 'Raining now'),
    ('rain_soon', 'Sunny now, rain soon'),
    ('thunderstorm', 'Thunderstorm'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<DemoProvider>().refresh();
    });
  }

  bool get _isOfficer => context.read<AuthProvider>().user?.isOfficer ?? false;

  // Runs an action, tells the user what happened, then reloads the app's data so screens catch up
  Future<void> _run(Future<(bool, String)> Function() action) async {
    setState(() => _busy = true);
    final (ok, message) = await action();
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok ? message : 'Failed: $message')));
    _reloadApp();
  }

  void _reloadApp() {
    if (_isOfficer) {
      final o = context.read<OfficerProvider>();
      o.loadMine(silent: true);
      o.loadSummons(silent: true);
      o.loadPayments(silent: true);
    } else {
      context.read<SessionsProvider>().load(silent: true);
      context.read<MySummonsProvider>().load(silent: true);
      context.read<MyPaymentsProvider>().load(silent: true);
      context.read<NotificationsProvider>().load(silent: true);
    }
  }

  Future<void> _pickMoment() async {
    final now = nowMy();
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year, now.month, now.day),
      firstDate: DateTime(now.year, now.month, now.day).subtract(const Duration(days: 30)),
      lastDate: DateTime(now.year, now.month, now.day).add(const Duration(days: 30)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay(hour: now.hour, minute: now.minute));
    if (time == null || !mounted) return;
    _run(() => context
        .read<DemoProvider>()
        .setClock(DateTime(date.year, date.month, date.day, time.hour, time.minute)));
  }

  String _offsetText(int minutes) {
    if (minutes == 0) return 'Real time';
    final sign = minutes < 0 ? '-' : '+';
    final m = minutes.abs();
    final h = m ~/ 60;
    final rest = m % 60;
    return '$sign${h > 0 ? '${h}h ' : ''}${rest}m from real time';
  }

  Widget _section(String title, String help, List<Widget> children) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(help, style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final demo = context.watch<DemoProvider>();
    final theme = Theme.of(context);
    final now = nowMy();
    final today = DateTime(now.year, now.month, now.day);
    var nextSunday = today.add(const Duration(days: 1));
    while (nextSunday.weekday != DateTime.sunday) {
      nextSunday = nextSunday.add(const Duration(days: 1));
    }
    final scenario = demo.weatherScenario ?? 'real';

    Widget chip(String label, VoidCallback onTap) =>
        ActionChip(label: Text(label), onPressed: _busy ? null : onTap);

    return Scaffold(
      appBar: AppBar(title: const Text('Demo tools')),
      body: demo.enabled != true
          ? const Center(child: Text('Demo mode is not switched on for this server.'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_busy) const LinearProgressIndicator(),
                Card(
                  color: theme.colorScheme.tertiaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(Icons.science_outlined, color: theme.colorScheme.onTertiaryContainer),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Demo mode is ON for this server. Changes affect everyone using it. '
                            'Never enable it on a server real users depend on.',
                            style: TextStyle(color: theme.colorScheme.onTertiaryContainer),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                // ----- Clock -----
                _section(
                  'Clock',
                  'Parking hours, scheduled starts, expiry warnings and the free-parking notice all follow this clock.',
                  [
                    Text(DateFormat('EEE d MMM, h:mm a').format(now), style: theme.textTheme.headlineSmall),
                    Text(_offsetText(demo.offsetMinutes), style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        chip('Real time', () => _run(() => demo.resetClock())),
                        chip('+10 min', () => _run(() => demo.advanceClock(10))),
                        chip('+30 min', () => _run(() => demo.advanceClock(30))),
                        chip('+1 hour', () => _run(() => demo.advanceClock(60))),
                        chip('Today 8:55 AM', () => _run(() => demo.setClock(today.add(const Duration(hours: 8, minutes: 55))))),
                        chip('Today 6:25 PM', () => _run(() => demo.setClock(today.add(const Duration(hours: 18, minutes: 25))))),
                        chip('Today 8:00 PM (closed)', () => _run(() => demo.setClock(today.add(const Duration(hours: 20))))),
                        chip('Next Sunday 10 AM', () => _run(() => demo.setClock(nextSunday.add(const Duration(hours: 10))))),
                        chip('Pick date and time…', _pickMoment),
                      ],
                    ),
                  ],
                ),

                // ----- Weather -----
                _section(
                  'Weather',
                  'Replaces the real forecast everywhere: the weather cards, and the alert for drivers who are parked.',
                  [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final (key, label) in _weatherChoices)
                          ChoiceChip(
                            label: Text(label),
                            selected: scenario == key,
                            onSelected: _busy ? null : (_) => _run(() => demo.setWeather(key)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(
                      onPressed: _busy ? null : () => _run(() => demo.setWeather(scenario, sendAlert: true)),
                      icon: const Icon(Icons.notifications_active_outlined),
                      label: const Text('Send weather alert now'),
                    ),
                    const SizedBox(height: 4),
                    Text('Sends the rain alert to drivers who are parked now, even if the weather was sent before.',
                        style: theme.textTheme.bodySmall),
                  ],
                ),

                // ----- Driver scenarios -----
                if (!_isOfficer)
                  _section(
                    'Parking scenarios',
                    'Set up your own account for a quick demo. Uses your first vehicle and the first parking zone.',
                    [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          chip('Session ending in 2 min', () => _run(() => demo.scenario('ending_soon', minutes: 2))),
                          chip('Session starting in 2 min', () => _run(() => demo.scenario('starting_soon', minutes: 2))),
                          chip('Clear my demo data', () => _run(() => demo.scenario('reset'))),
                        ],
                      ),
                    ],
                  ),

                // ----- Payments -----
                _section(
                  'Payments',
                  'Payments are simulated. Use this to show the "Payment failed" page in a presentation.',
                  [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Make the next payment fail'),
                      subtitle: const Text('Applies to the next payment on this phone, then switches itself off.'),
                      value: demo.failNextPayment,
                      onChanged: _busy ? null : demo.setFailNextPayment,
                    ),
                  ],
                ),

                // ----- Jobs -----
                _section(
                  'Background jobs',
                  'The server checks sessions every minute. Run it now to see changes straight away.',
                  [
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _run(() => demo.runJobs()),
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Run background jobs now'),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}
