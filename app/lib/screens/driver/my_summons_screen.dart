import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/format.dart';
import '../../models/payment_flow.dart';
import '../../models/summons_record.dart';
import '../../providers/my_payments_provider.dart';
import '../../providers/my_summons_provider.dart';
import '../../widgets/error_view.dart';
import 'payment_method_screen.dart';

class MySummonsScreen extends StatefulWidget {
  const MySummonsScreen({super.key});

  @override
  State<MySummonsScreen> createState() => _MySummonsScreenState();
}

class _MySummonsScreenState extends State<MySummonsScreen> {
  // Opens the payment pages: choose how to pay, then the summons is paid and confirmed
  void _pay(SummonsRecord s) {
    final summons = context.read<MySummonsProvider>();
    final payments = context.read<MyPaymentsProvider>();

    final request = PaymentRequest(
      title: 'Summons payment',
      amount: s.fineAmount,
      summary: [
        ('Plate', s.plateNumber),
        ('Offence', s.offence),
        ('Zone', s.zoneName),
        ('Issued', fmtDateTime(s.issuedAt)),
      ],
      pay: (method, {required simulateFailure}) async {
        final outcome = await summons.pay(s.id, paymentMethod: method.code, simulateFailure: simulateFailure);
        if (!outcome.ok) return outcome;
        payments.load(silent: true); // History now shows this payment
        return PaymentOutcome.success(
          receipt: outcome.receipt!,
          message: 'This summons is now paid.',
          details: [('Plate', s.plateNumber), ('Offence', s.offence), ('Zone', s.zoneName)],
        );
      },
    );
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => PaymentMethodScreen(request: request)));
  }

  Widget _card(SummonsRecord s) {
    final theme = Theme.of(context);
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
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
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
            if (paid && s.paidAt != null) Text('Paid ${fmtDateTime(s.paidAt!)}'),
            const Divider(height: 24),
            if (paid)
              Align(
                alignment: Alignment.centerRight,
                child: Text(fmtMoney(s.fineAmount),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              )
            else
              FilledButton.icon(
                onPressed: () => _pay(s),
                icon: const Icon(Icons.payment),
                label: Text('Pay ${fmtMoney(s.fineAmount)}'),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<MySummonsProvider>(
      builder: (context, p, _) {
        if (p.loading && p.summons.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (p.error != null && p.summons.isEmpty) {
          return ErrorView(message: p.error!, onRetry: () => p.load());
        }

        final hasBanner = p.unpaidCount > 0;
        return RefreshIndicator(
          onRefresh: () => p.load(silent: true),
          child: p.summons.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(height: 120),
                    Icon(Icons.verified_outlined, size: 64),
                    SizedBox(height: 12),
                    Text('No summonses. Keep it up!', textAlign: TextAlign.center),
                  ],
                )
              : ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: p.summons.length + (hasBanner ? 1 : 0),
                  itemBuilder: (context, i) {
                    if (hasBanner && i == 0) {
                      return Card(
                        color: Theme.of(context).colorScheme.errorContainer,
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            'You have ${p.unpaidCount} unpaid '
                            '${p.unpaidCount == 1 ? 'summons' : 'summonses'} '
                            'totalling ${fmtMoney(p.unpaidTotal)}.',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context).colorScheme.onErrorContainer,
                            ),
                          ),
                        ),
                      );
                    }
                    return _card(p.summons[hasBanner ? i - 1 : i]);
                  },
                ),
        );
      },
    );
  }
}