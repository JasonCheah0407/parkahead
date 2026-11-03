import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/format.dart';
import '../../models/summons_record.dart';
import '../../providers/officer_provider.dart';
import '../../widgets/error_view.dart';

class SummonsListScreen extends StatelessWidget {
  const SummonsListScreen({super.key});

  Widget _card(BuildContext context, SummonsRecord s) {
    final paid = s.status == 'PAID';
    final color = paid ? Colors.green.shade700 : Colors.red.shade700;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(s.plateNumber,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold)),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(paid ? 'Paid' : 'Unpaid',
                      style: TextStyle(color: color, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(s.offence),
            const SizedBox(height: 4),
            Text('${s.zoneName} · ${fmtDateTime(s.issuedAt)}'),
            Text('Issued by ${s.officerName}'),
            if (paid && s.paidAt != null) Text('Paid ${fmtDateTime(s.paidAt!)}'),
            const Divider(height: 24),
            Align(
              alignment: Alignment.centerRight,
              child: Text(fmtMoney(s.fineAmount),
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<OfficerProvider>(
      builder: (context, p, _) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'ALL', label: Text('All')),
                  ButtonSegment(value: 'UNPAID', label: Text('Unpaid')),
                  ButtonSegment(value: 'PAID', label: Text('Paid')),
                ],
                selected: {p.summonsFilter},
                onSelectionChanged: (s) => p.loadSummons(status: s.first),
              ),
            ),
            Expanded(
              child: Builder(builder: (context) {
                if (p.summonsLoading && p.summons.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (p.summonsError != null && p.summons.isEmpty) {
                  return ErrorView(message: p.summonsError!, onRetry: () => p.loadSummons());
                }
                return RefreshIndicator(
                  onRefresh: () => p.loadSummons(silent: true),
                  child: p.summons.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: const [
                            SizedBox(height: 100),
                            Icon(Icons.gavel, size: 64),
                            SizedBox(height: 12),
                            Text('No summonses found.', textAlign: TextAlign.center),
                          ],
                        )
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(16),
                          itemCount: p.summons.length,
                          itemBuilder: (_, i) => _card(context, p.summons[i]),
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