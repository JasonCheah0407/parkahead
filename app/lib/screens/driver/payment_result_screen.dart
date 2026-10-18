import 'package:flutter/material.dart';
import '../../core/format.dart';
import '../../models/parking_session.dart';

class PaymentResultScreen extends StatelessWidget {
  final ParkingSession session;
  const PaymentResultScreen({super.key, required this.session});

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label),
            const SizedBox(width: 16),
            Flexible(
              child: Text(value,
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheduled = session.status == 'SCHEDULED';

    return Scaffold(
      appBar: AppBar(title: const Text('Payment'), automaticallyImplyLeading: false),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 16),
            Icon(Icons.check_circle, size: 80, color: Colors.green.shade600),
            const SizedBox(height: 12),
            Text('Payment successful',
                textAlign: TextAlign.center, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              scheduled
                  ? 'Your session will start automatically at ${fmtTime(session.activationAt)}. You do not need to do anything else.'
                  : 'Your session is active now.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _row('Zone', session.zoneName),
                    _row('Starts', fmtDateTime(session.activationAt)),
                    _row('Ends', fmtDateTime(session.plannedEnd)),
                    _row('Duration', fmtDuration(session.durationMinutes)),
                    const Divider(),
                    _row('Paid', fmtMoney(session.amount)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }
}