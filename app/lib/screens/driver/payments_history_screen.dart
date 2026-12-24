import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/format.dart';
import '../../models/my_payment.dart';
import '../../models/payment_method.dart';
import '../../models/summons_record.dart';
import '../../providers/my_payments_provider.dart';
import '../../providers/my_summons_provider.dart';
import '../../providers/vehicles_provider.dart';
import '../../widgets/error_view.dart';
import '../../widgets/plate_badge.dart';
import '../../widgets/skeleton.dart';
import 'home_screen.dart' show DriverTab;

/// One line in the list: either a payment, or (Summons > Unpaid) a summons not yet paid
class _Entry {
  final MyPayment? payment;
  final SummonsRecord? unpaid;
  const _Entry.payment(MyPayment p)
      : payment = p,
        unpaid = null;
  const _Entry.unpaid(SummonsRecord s)
      : payment = null,
        unpaid = s;

  DateTime get date => payment?.paidAt ?? unpaid!.issuedAt;
}

class PaymentsHistoryScreen extends StatefulWidget {
  final void Function(int tab) onNavigate;
  const PaymentsHistoryScreen({super.key, required this.onNavigate});

  @override
  State<PaymentsHistoryScreen> createState() => PaymentsHistoryScreenState();
}

class PaymentsHistoryScreenState extends State<PaymentsHistoryScreen> {
  String _group = 'ALL'; // ALL, PARKING, SUMMONS
  String _sub = 'ALL'; // within Parking: ALL, ACTIVE, SCHEDULED, EXPIRED. Within Summons: ALL, PAID, UNPAID

  /// Back to "All": called each time the History page is opened
  void reset() {
    if (_group != 'ALL' || _sub != 'ALL') {
      setState(() {
        _group = 'ALL';
        _sub = 'ALL';
      });
    }
  }

  String _statusLabel(String? s) => switch (s) {
        'ACTIVE' => 'Active',
        'SCHEDULED' => 'Scheduled',
        'EXPIRED' => 'Expired',
        'CANCELLED' => 'Cancelled',
        _ => 'Parking',
      };

  @override
  Widget build(BuildContext context) {
    final pay = context.watch<MyPaymentsProvider>();
    final sum = context.watch<MySummonsProvider>();
    final vehicles = context.watch<VehiclesProvider>().vehicles;

    final parking = pay.payments.where((x) => x.type == 'SESSION').toList();
    final paidSummons = pay.payments.where((x) => x.type == 'SUMMONS').toList();
    final unpaidSummons = sum.summons.where((s) => s.status == 'UNPAID').toList();

    int parkingCount(String status) =>
        status == 'ALL' ? parking.length : parking.where((x) => x.sessionStatus == status).length;

    // Chips under the chosen group, with how many entries each holds
    final Map<String, int> subCounts = switch (_group) {
      'PARKING' => {
          'ALL': parkingCount('ALL'),
          'ACTIVE': parkingCount('ACTIVE'),
          'SCHEDULED': parkingCount('SCHEDULED'),
          'EXPIRED': parkingCount('EXPIRED'),
        },
      'SUMMONS' => {
          'ALL': paidSummons.length + unpaidSummons.length,
          'PAID': paidSummons.length,
          'UNPAID': unpaidSummons.length,
        },
      _ => {},
    };
    const subLabels = {
      'ALL': 'All',
      'ACTIVE': 'Active',
      'SCHEDULED': 'Scheduled',
      'EXPIRED': 'Expired',
      'PAID': 'Paid',
      'UNPAID': 'Unpaid',
    };

    // What to list. "All" is the payment history: money paid for parking and summonses.
    final List<_Entry> items = switch (_group) {
      'PARKING' => [
          for (final x in parking)
            if (_sub == 'ALL' || x.sessionStatus == _sub) _Entry.payment(x),
        ],
      'SUMMONS' => [
          if (_sub != 'UNPAID') for (final x in paidSummons) _Entry.payment(x),
          if (_sub != 'PAID') for (final s in unpaidSummons) _Entry.unpaid(s),
        ],
      _ => [for (final x in pay.payments) _Entry.payment(x)],
    }
      ..sort((a, b) => b.date.compareTo(a.date));

    String emptyText() {
      if (_group == 'PARKING') {
        return _sub == 'ALL' ? 'No parking payments yet.' : 'No ${subLabels[_sub]!.toLowerCase()} parking.';
      }
      if (_group == 'SUMMONS') {
        return _sub == 'ALL' ? 'No summonses.' : 'No ${subLabels[_sub]!.toLowerCase()} summonses.';
      }
      return 'No payments yet.';
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'ALL', label: Text('All')),
              ButtonSegment(value: 'PARKING', label: Text('Parking')),
              ButtonSegment(value: 'SUMMONS', label: Text('Summons')),
            ],
            selected: {_group},
            onSelectionChanged: (s) => setState(() {
              _group = s.first;
              _sub = 'ALL'; // each group starts on its "All"
            }),
          ),
        ),
        if (subCounts.isNotEmpty)
          // The chips share the full width equally, so they always fit without scrolling
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Row(
              children: [
                for (final e in subCounts.entries)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(left: e.key == subCounts.keys.first ? 0 : 6),
                      child: ChoiceChip(
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        labelPadding: const EdgeInsets.symmetric(horizontal: 2),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        // Shrinks the text a little if a label is too long for its share
                        label: SizedBox(
                          width: double.infinity,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(subLabels[e.key]!),
                          ),
                        ),
                        selected: _sub == e.key,
                        onSelected: (_) => setState(() => _sub = e.key),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: Builder(builder: (context) {
            if (pay.loading && pay.payments.isEmpty) {
              return const SingleChildScrollView(child: SkeletonRows(count: 6));
            }
            if (pay.error != null && pay.payments.isEmpty) {
              return ErrorView(message: pay.error!, onRetry: () => pay.load());
            }
            return RefreshIndicator(
              onRefresh: () => Future.wait([pay.load(silent: true), sum.load(silent: true)]),
              child: items.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 100),
                        const Icon(Icons.receipt_long, size: 64),
                        const SizedBox(height: 12),
                        Text(emptyText(), textAlign: TextAlign.center),
                      ],
                    )
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final e = items[i];
                        if (e.unpaid != null) return _unpaidTile(context, e.unpaid!, vehicles);
                        return _paymentTile(e.payment!);
                      },
                    ),
            );
          }),
        ),
      ],
    );
  }

  Widget _paymentTile(MyPayment x) {
    final isSession = x.type == 'SESSION';
    final detail = isSession
        ? '${x.zoneName ?? 'Parking'}'
            '${x.durationMinutes == null ? '' : ' · ${fmtDuration(x.durationMinutes!)}'}'
        : (x.offence ?? 'Summons');
    // Parking: show the status and the time it covered, so past (expired) sessions are
    // readable here. Summons: when it was paid.
    final when = isSession && x.sessionStart != null && x.sessionEnd != null
        ? '${_statusLabel(x.sessionStatus)} · ${fmtDateTime(x.sessionStart!)} – ${fmtTime(x.sessionEnd!)}'
        : 'Paid ${fmtDateTime(x.paidAt)}';
    final via = paymentMethodLabel(x.method);
    final line2 = via == null ? when : '$when · via $via';
    return ListTile(
      leading: CircleAvatar(child: Icon(isSession ? Icons.local_parking : Icons.gavel)),
      title: x.plateNumber == null
          ? const Text('Removed vehicle')
          : Align(
              alignment: Alignment.centerLeft,
              child: PlateBadge(plate: x.plateNumber!, color: x.vehicleColor),
            ),
      subtitle: Text('$detail\n$line2'),
      isThreeLine: true,
      trailing: Text(fmtMoney(x.amount), style: const TextStyle(fontWeight: FontWeight.bold)),
    );
  }

  // A summons that has not been paid yet: tap to go and pay it
  Widget _unpaidTile(BuildContext context, SummonsRecord s, List vehicles) {
    final red = Colors.red.shade700;
    String? color;
    for (final v in vehicles) {
      if (v.plateNumber == s.plateNumber) color = v.color as String?;
    }
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: Colors.red.shade50,
        child: Icon(Icons.gavel, color: red),
      ),
      title: Align(
        alignment: Alignment.centerLeft,
        child: PlateBadge(plate: s.plateNumber, color: color),
      ),
      subtitle: Text('${s.offence}\n${s.zoneName} · Issued ${fmtDateTime(s.issuedAt)} · Tap to pay'),
      isThreeLine: true,
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(fmtMoney(s.fineAmount), style: const TextStyle(fontWeight: FontWeight.bold)),
          Text('UNPAID', style: TextStyle(color: red, fontSize: 12, fontWeight: FontWeight.w600)),
        ],
      ),
      onTap: () => widget.onNavigate(DriverTab.summons),
    );
  }
}
