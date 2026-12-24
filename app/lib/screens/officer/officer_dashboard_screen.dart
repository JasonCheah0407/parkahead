import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/plate.dart';
import '../../models/parking_zone.dart';
import '../../models/summons_record.dart';
import '../../providers/auth_provider.dart';
import '../../providers/officer_provider.dart';
import '../../widgets/clock_header.dart';
import '../../widgets/motion.dart';
import '../../widgets/zone_weather_card.dart';
import 'patrol_zone_screen.dart';

/// Tab indexes in OfficerHome, so shortcuts here can switch tabs
class OfficerTab {
  static const home = 0;
  static const check = 1;
  static const summons = 2;
  static const payments = 3;
}

class OfficerDashboardScreen extends StatefulWidget {
  final void Function(int tab) onNavigate;
  const OfficerDashboardScreen({super.key, required this.onNavigate});

  @override
  State<OfficerDashboardScreen> createState() => _OfficerDashboardScreenState();
}

class _OfficerDashboardScreenState extends State<OfficerDashboardScreen> {
  final _plate = TextEditingController();
  String? _plateError;

  @override
  void dispose() {
    _plate.dispose();
    super.dispose();
  }

  String _greeting() {
    final h = nowMy().hour;
    return h < 12
        ? 'Good morning'
        : (h < 18 ? 'Good afternoon' : 'Good evening');
  }

  ParkingZone? _zone(OfficerProvider p) {
    for (final z in p.zones) {
      if (z.id == p.selectedZoneId) return z;
    }
    return null;
  }

  Future<void> _pickZone(OfficerProvider p) async {
    final id = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) =>
            PatrolZoneScreen(zones: p.zones, selectedId: p.selectedZoneId),
      ),
    );
    if (id != null) p.selectZone(id);
  }

  Future<void> _quickCheck(OfficerProvider p) async {
    final plate = normalizePlate(_plate.text);
    if (!isValidPlate(plate)) {
      setState(() => _plateError = 'Enter a valid plate number');
      return;
    }
    if (p.selectedZoneId == null) {
      setState(() => _plateError = 'Choose the zone you are patrolling first');
      return;
    }
    setState(() => _plateError = null);
    FocusScope.of(context).unfocus();
    _plate.clear();
    final lookup = p.lookup(plate); // runs while we switch to the Check tab
    widget.onNavigate(OfficerTab.check);
    await lookup;
  }

  Future<void> _refresh(OfficerProvider p) =>
      Future.wait([p.loadMine(silent: true), p.loadSummons(silent: true)]);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = context.watch<OfficerProvider>();
    final user = context.watch<AuthProvider>().user;
    final zone = _zone(p);
    final firstName = (user?.name ?? '').split(' ').first;

    final today = DateFormat('yyyy-MM-dd').format(nowMy());
    final todays = p.mySummons
        .where(
          (s) => DateFormat('yyyy-MM-dd').format(toMy(s.issuedAt)) == today,
        )
        .toList();
    final unpaidToday = todays.where((s) => s.status == 'UNPAID').length;
    final fineTotal = todays.fold<double>(0, (sum, s) => sum + s.fineAmount);

    return RefreshIndicator(
      onRefresh: () => _refresh(p),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          RiseIn(
            index: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  firstName.isEmpty
                      ? _greeting()
                      : '${_greeting()}, $firstName',
                  style: theme.textTheme.titleMedium,
                ),
                ClockHeader(zone: zone),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Patrol zone
          RiseIn(
            index: 1,
            child: Card(
              margin: EdgeInsets.zero,
              child: ListTile(
                leading: const Icon(Icons.location_on),
                title: Text(
                  zone?.name ??
                      (p.setupLoading ? 'Loading zones…' : 'Select a zone'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: const Text('Zone you are patrolling'),
                trailing: TextButton(
                  onPressed: p.zones.isEmpty ? null : () => _pickZone(p),
                  child: const Text('Change'),
                ),
              ),
            ),
          ),

          // Quick plate check
          const SizedBox(height: 16),
          RiseIn(
            index: 2,
            child: TextField(
              controller: _plate,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _quickCheck(p),
              decoration: InputDecoration(
                labelText: 'Quick check: plate number',
                border: const OutlineInputBorder(),
                errorText: _plateError,
                suffixIcon: IconButton(
                  icon: const Icon(Icons.search),
                  tooltip: 'Check payment',
                  onPressed: () => _quickCheck(p),
                ),
              ),
            ),
          ),

          // Today's numbers
          const SizedBox(height: 20),
          Text('Your summonses today', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          RiseIn(
            index: 3,
            child: Row(
              children: [
                _StatTile(
                  label: 'Issued',
                  number: todays.length.toDouble(),
                  icon: Icons.gavel,
                ),
                _StatTile(
                  label: 'Unpaid',
                  number: unpaidToday.toDouble(),
                  icon: Icons.hourglass_bottom,
                  highlight: unpaidToday > 0,
                ),
                _StatTile(
                  label: 'Fines',
                  number: fineTotal,
                  money: true,
                  icon: Icons.payments_outlined,
                ),
              ],
            ),
          ),

          // Weather at the patrol zone
          if (zone != null) ...[
            const SizedBox(height: 12),
            RiseIn(
              index: 4,
              child: ZoneWeatherCard(
                key: ValueKey(zone.id),
                zoneId: zone.id,
                zoneName: zone.name,
                title: 'Weather at your patrol zone',
              ),
            ),
          ],

          // Recent summonses
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Recent summonses',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              TextButton(
                onPressed: () => widget.onNavigate(OfficerTab.summons),
                child: const Text('See all'),
              ),
            ],
          ),
          if (p.mySummons.isEmpty)
            RiseIn(
              index: 5,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    p.mineLoading
                        ? 'Loading…'
                        : 'You have not issued any summonses yet.',
                  ),
                ),
              ),
            )
          else
            RiseIn(
              index: 5,
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (var i = 0; i < p.mySummons.take(3).length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _SummonsTile(summons: p.mySummons[i]),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final double number;
  final bool money;
  final IconData icon;
  final bool highlight;
  const _StatTile({
    required this.label,
    required this.number,
    required this.icon,
    this.money = false,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        color: highlight ? theme.colorScheme.errorContainer : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          child: Column(
            children: [
              Icon(icon, size: 20),
              const SizedBox(height: 6),
              FittedBox(
                child: AnimatedNumber(
                  value: number,
                  format: money ? fmtMoney : (v) => v.round().toString(),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(label, style: theme.textTheme.labelMedium),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummonsTile extends StatelessWidget {
  final SummonsRecord summons;
  const _SummonsTile({required this.summons});

  @override
  Widget build(BuildContext context) {
    final paid = summons.status == 'PAID';
    final color = paid ? Colors.green.shade700 : Colors.red.shade700;
    return ListTile(
      dense: true,
      leading: const CircleAvatar(
        radius: 18,
        child: Icon(Icons.gavel, size: 18),
      ),
      title: Text(summons.plateNumber),
      subtitle: Text(
        '${summons.offence}\n${summons.zoneName} · ${fmtDateTime(summons.issuedAt)}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      isThreeLine: true,
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            fmtMoney(summons.fineAmount),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(
            paid ? 'PAID' : 'UNPAID',
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
