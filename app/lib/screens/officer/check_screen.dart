import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_theme.dart';
import '../../core/format.dart';
import '../../core/haptics.dart';
import '../../core/plate.dart';
import '../../models/lookup_result.dart';
import '../../providers/officer_provider.dart';
import '../../widgets/error_view.dart';
import '../../widgets/motion.dart';
import '../../widgets/plate_badge.dart';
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
    res.error == null ? Haptics.success() : Haptics.error();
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
              LookupResultCard(
                key: ValueKey(p.result!),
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

/// The verdict for a checked plate: a big coloured header, then the details
class LookupResultCard extends StatefulWidget {
  final LookupResult result;
  final bool issuing;
  final VoidCallback onIssue;

  const LookupResultCard({super.key, required this.result, required this.issuing, required this.onIssue});

  @override
  State<LookupResultCard> createState() => _LookupResultCardState();
}

class _LookupResultCardState extends State<LookupResultCard> {
  @override
  void initState() {
    super.initState();
    // A buzz that matches the verdict: soft for fine, strong for no payment
    switch (widget.result.status) {
      case 'VALID':
        Haptics.success();
      case 'NOT_PAID':
        Haptics.error();
      default:
        Haptics.tap();
    }
  }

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
    final r = widget.result;
    final theme = Theme.of(context);
    final Color color;
    final IconData icon;
    final String title;
    final String subtitle;

    switch (r.status) {
      case 'VALID':
        color = const Color(0xFF2E7D4F);
        icon = Icons.check_rounded;
        title = 'Valid payment';
        subtitle = r.activeSession == null ? '' : 'Paid until ${fmtTime(r.activeSession!.endsAt)}';
      case 'NOT_PAID':
        color = theme.colorScheme.error;
        icon = Icons.close_rounded;
        title = 'No valid payment';
        subtitle = 'No active session for this plate in this zone.';
      default:
        color = AppColors.ink;
        icon = Icons.schedule_rounded;
        title = 'Not chargeable right now';
        subtitle =
            'Charged ${r.zoneStart}–${r.zoneEnd}, except on no-charge days. Payment is not required at this time.';
    }

    return RiseIn(
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [color, Color.lerp(color, Colors.black, 0.22)!],
                ),
              ),
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
              child: Row(
                children: [
                  _StatusBadge(icon: icon, color: color),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
                        if (subtitle.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(subtitle, style: const TextStyle(color: Colors.white, fontSize: 14)),
                          ),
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
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        const SizedBox(width: 130, child: Text('Plate')),
                        PlateBadge(plate: r.plateNumber),
                      ],
                    ),
                  ),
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
                  const SizedBox(height: 14),
                  if (r.status == 'NOT_PAID')
                    FilledButton.icon(
                      onPressed: widget.issuing ? null : widget.onIssue,
                      icon: widget.issuing
                          ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.gavel),
                      label: const Text('Issue summons'),
                    )
                  else
                    FilledButton.tonalIcon(
                      onPressed: widget.issuing ? null : widget.onIssue,
                      icon: widget.issuing
                          ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.gavel),
                      label: const Text('Issue summons'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A white disc with the verdict's icon that pops in, with a ring that spreads out behind it
class _StatusBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  const _StatusBadge({required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduce ? 1 : 0, end: 1),
      duration: reduce ? Duration.zero : const Duration(milliseconds: 1000),
      builder: (context, t, _) {
        final pop = Curves.elasticOut.transform((t * 1.2).clamp(0.0, 1.0));
        final ring = Curves.easeOut.transform(((t - 0.2) / 0.8).clamp(0.0, 1.0));
        return SizedBox(
          width: 76,
          height: 76,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Opacity(
                opacity: (1 - ring) * 0.6,
                child: Container(
                  width: 56 + 20 * ring,
                  height: 56 + 20 * ring,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                ),
              ),
              Transform.scale(
                scale: pop,
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                  child: Icon(icon, size: 38, color: color),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
