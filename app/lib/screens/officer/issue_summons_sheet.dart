import 'package:flutter/material.dart';
import '../../core/format.dart';
import '../../models/offence.dart';

/// Bottom sheet listing offences. The server still re-checks the payment rule.
Future<Offence?> pickOffence(
  BuildContext context,
  List<Offence> offences, {
  required bool paymentOffenceAllowed,
}) {
  return showModalBottomSheet<Offence>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Select offence', style: Theme.of(ctx).textTheme.titleMedium),
            ),
          ),
          for (final o in offences)
            ListTile(
              enabled: !o.requiresNoPayment || paymentOffenceAllowed,
              title: Text(o.label),
              subtitle: (o.requiresNoPayment && !paymentOffenceAllowed)
                  ? const Text('Only when no valid payment is found')
                  : null,
              trailing: Text(fmtMoney(o.fine), style: const TextStyle(fontWeight: FontWeight.bold)),
              onTap: () => Navigator.pop(ctx, o),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}