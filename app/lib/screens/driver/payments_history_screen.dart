import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/format.dart';
import '../../providers/my_payments_provider.dart';
import '../../widgets/error_view.dart';

class PaymentsHistoryScreen extends StatefulWidget {
  const PaymentsHistoryScreen({super.key});

  @override
  State<PaymentsHistoryScreen> createState() => _PaymentsHistoryScreenState();
}

class _PaymentsHistoryScreenState extends State<PaymentsHistoryScreen> {
  String _filter = 'ALL'; // ALL, SESSION, SUMMONS

  @override
  Widget build(BuildContext context) {
    return Consumer<MyPaymentsProvider>(
      builder: (context, p, _) {
        final items =
            p.payments.where((x) => _filter == 'ALL' || x.type == _filter).toList();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'ALL', label: Text('All')),
                  ButtonSegment(value: 'SESSION', label: Text('Parking')),
                  ButtonSegment(value: 'SUMMONS', label: Text('Summons')),
                ],
                selected: {_filter},
                onSelectionChanged: (s) => setState(() => _filter = s.first),
              ),
            ),
            Expanded(
              child: Builder(builder: (context) {
                if (p.loading && p.payments.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (p.error != null && p.payments.isEmpty) {
                  return ErrorView(message: p.error!, onRetry: () => p.load());
                }
                return RefreshIndicator(
                  onRefresh: () => p.load(silent: true),
                  child: items.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: const [
                            SizedBox(height: 100),
                            Icon(Icons.receipt_long, size: 64),
                            SizedBox(height: 12),
                            Text('No payments yet.', textAlign: TextAlign.center),
                          ],
                        )
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          itemCount: items.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final x = items[i];
                            final isSession = x.type == 'SESSION';
                            final detail = isSession
                                ? '${x.zoneName ?? 'Parking'}'
                                    '${x.durationMinutes == null ? '' : ' · ${fmtDuration(x.durationMinutes!)}'}'
                                : (x.offence ?? 'Summons');
                            return ListTile(
                              leading: CircleAvatar(
                                child: Icon(isSession ? Icons.local_parking : Icons.gavel),
                              ),
                              title: Text(x.plateNumber ?? 'Removed vehicle'),
                              subtitle: Text('$detail\n${fmtDateTime(x.paidAt)}'),
                              isThreeLine: true,
                              trailing: Text(fmtMoney(x.amount),
                                  style: const TextStyle(fontWeight: FontWeight.bold)),
                            );
                          },
                        ),
                );
              }),
            ),
          ],
        );
      },
    );
  }
}