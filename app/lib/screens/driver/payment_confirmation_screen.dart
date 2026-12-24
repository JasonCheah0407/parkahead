import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/format.dart';
import '../../models/payment_flow.dart';
import '../../widgets/motion.dart';
import '../../widgets/success_badge.dart';

/// The last page of a payment: a big tick, the amount, how it was paid and the reference number
class PaymentConfirmationScreen extends StatelessWidget {
  final PaymentReceipt receipt;
  final double amount;
  final String? message; // e.g. "Your session is active now."
  final List<(String, String)> details; // what was paid for

  const PaymentConfirmationScreen({
    super.key,
    required this.receipt,
    required this.amount,
    this.message,
    this.details = const [],
  });

  Widget _row(String label, Widget value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(label),
            const SizedBox(width: 16),
            Flexible(child: value),
          ],
        ),
      );

  Widget _text(String v) =>
      Text(v, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: false, // the payment is done: leave through "Done"
      child: Scaffold(
        appBar: AppBar(title: const Text('Payment'), automaticallyImplyLeading: false),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const SizedBox(height: 8),
              const Center(child: SuccessBadge()),
              const SizedBox(height: 8),
              RiseIn(
                index: 2,
                child: Column(
                  children: [
                    Text('Payment successful',
                        textAlign: TextAlign.center, style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 6),
                    Text(fmtMoney(amount),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w700)),
                    if (message != null) ...[
                      const SizedBox(height: 8),
                      Text(message!, textAlign: TextAlign.center),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),
              RiseIn(
                index: 3,
                child: Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _row('Paid with', _text(receipt.methodLabel ?? 'Not recorded')),
                        _row(
                          'Reference',
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(child: _text(receipt.reference)),
                              IconButton(
                                tooltip: 'Copy reference',
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.copy_rounded, size: 18),
                                onPressed: () {
                                  Clipboard.setData(ClipboardData(text: receipt.reference));
                                  ScaffoldMessenger.of(context)
                                      .showSnackBar(const SnackBar(content: Text('Reference copied')));
                                },
                              ),
                            ],
                          ),
                        ),
                        _row('Date and time', _text(fmtDateTime(receipt.paidAt))),
                        if (details.isNotEmpty) const Divider(height: 24),
                        for (final d in details) _row(d.$1, _text(d.$2)),
                        const Divider(height: 24),
                        _row('Paid', _text(fmtMoney(amount))),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'Demo payment: no real money was charged.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                child: const Text('Done'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
