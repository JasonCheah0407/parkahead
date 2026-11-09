import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/format.dart';
import '../../core/plate.dart';
import '../../models/lookup_result.dart';
import '../../providers/officer_provider.dart';
import '../../widgets/error_view.dart';
import 'issue_summons_sheet.dart';
import 'patrol_zone_screen.dart';

class CheckScreen extends StatefulWidget {
  const CheckScreen({super.key});

  @override
  State<CheckScreen> createState() => _CheckScreenState();
}

class _CheckScreenState extends State<CheckScreen> {
  final _plate = TextEditingController();
  String? _plateError;
  bool _issuing = false;
  String _syncedQuery = '';

  @override
  void dispose() {
    _plate.dispose();
    super.dispose();
  }

  String? _zoneName(OfficerProvider p) {
    for (final z in p.zones) {
      if (z.id == p.selectedZoneId) return z.name;
    }
    return null;
  }

  Future<void> _pickZone(OfficerProvider p) async {
    final id = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => PatrolZoneScreen(zones: p.zones, selectedId: p.selectedZoneId),
      ),
    );
    if (id != null) p.selectZone(id);
  }

  Future<void> _search() async {
    final plate = normalizePlate(_plate.text);
    if (!isValidPlate(plate)) {
      setState(() => _plateError = 'Enter a valid plate number');
      return;
    }
    setState(() => _plateError = null);
    FocusScope.of(context).unfocus();
    await context.read<OfficerProvider>().lookup(plate);
  }

  Future<void> _issue(LookupResult r) async {
    final provider = context.read<OfficerProvider>();

    final offence = await pickOffence(
      context,
      provider.offences,
      paymentOffenceAllowed: r.status == 'NOT_PAID',
    );
    if (offence == null || !mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Issue summons?'),
        content: Text(
          'Plate: ${r.plateNumber}\n'
          'Zone: ${r.zoneName}\n'
          'Offence: ${offence.label}\n'
          'Fine: ${fmtMoney(offence.fine)}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Issue')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _issuing = true);
    final res = await provider.issue(r.plateNumber, r.zoneId, offence.code);
    if (!mounted) return;
    setState(() => _issuing = false);

    final message = res.error ??
        (res.driverNotified
            ? 'Summons issued. The driver has been notified.'
            : 'Summons issued. No notification was sent: the plate is not registered in ParkAhead, or the driver has turned summons alerts off.');
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<OfficerProvider>(
      builder: (context, p, _) {
        // A plate checked from the Home page: show it in the box too
        if (p.plateQuery != _syncedQuery) {
          _syncedQuery = p.plateQuery;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _plate.text = p.plateQuery;
          });
        }
        if (p.setupLoading && p.zones.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (p.setupError != null && p.zones.isEmpty) {
          return ErrorView(message: p.setupError!, onRetry: p.loadSetup);
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              margin: EdgeInsets.zero,
              child: ListTile(
                leading: const Icon(Icons.location_on),
                title: Text(_zoneName(p) ?? 'Select a zone',
                    maxLines: 2, overflow: TextOverflow.ellipsis),
                subtitle: const Text('Zone you are patrolling'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _pickZone(p),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _plate,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
              decoration: InputDecoration(
                labelText: 'Plate number',
                border: const OutlineInputBorder(),
                errorText: _plateError,
                suffixIcon: IconButton(icon: const Icon(Icons.search), onPressed: _search),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: p.searching ? null : _search,
              icon: p.searching
                  ? const SizedBox(
                      height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.fact_check),
              label: const Text('Check payment'),
            ),
            const SizedBox(height: 20),
            if (p.searchError != null)
              Text(p.searchError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            if (p.result != null)
              _ResultCard(
                result: p.result!,
                issuing: _issuing,
                onIssue: () => _issue(p.result!),
              ),
          ],
        );
      },
    );
  }
}

class _ResultCard extends StatelessWidget {
  final LookupResult result;
  final bool issuing;
  final VoidCallback onIssue;

  const _ResultCard({required this.result, required this.issuing, required this.onIssue});

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 130, child: Text(label)),
            Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600))),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final r = result;
    final Color color;
    final IconData icon;
    final String title;
    final String subtitle;

    switch (r.status) {
      case 'VALID':
        color = Colors.green.shade700;
        icon = Icons.check_circle;
        title = 'Valid payment';
        subtitle = r.activeSession == null ? '' : 'Paid until ${fmtTime(r.activeSession!.endsAt)}';
        break;
      case 'NOT_PAID':
        color = Colors.red.shade700;
        icon = Icons.cancel;
        title = 'No valid payment';
        subtitle = 'No active session for this plate in this zone.';
        break;
      default:
        color = Colors.orange.shade800;
        icon = Icons.info;
        title = 'Not chargeable right now';
        subtitle =
            'Charged ${r.zoneStart}–${r.zoneEnd}, except on no-charge days. Payment is not required at this time.';
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: color,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(icon, color: Colors.white, size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                      if (subtitle.isNotEmpty)
                        Text(subtitle, style: const TextStyle(color: Colors.white)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _row('Plate', r.plateNumber),
                _row('Zone', r.zoneName),
                _row(
                  'In ParkAhead',
                  r.registered
                      ? 'Yes${r.vehicleType == null ? '' : ' (${r.vehicleType})'}'
                      : 'No, not registered',
                ),
                if (r.status != 'VALID' && r.upcomingSession != null)
                  _row('Paid session', 'Starts ${fmtDateTime(r.upcomingSession!.startsAt)}'),
                if (r.status != 'VALID' && r.lastExpiredSession != null)
                  _row('Last session', 'Ended ${fmtDateTime(r.lastExpiredSession!.endsAt)}'),
                _row('Unpaid summonses', '${r.unpaidSummonsCount}'),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: issuing ? null : onIssue,
                  icon: issuing
                      ? const SizedBox(
                          height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.gavel),
                  label: const Text('Issue summons'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}