import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/format.dart';
import '../../core/plate.dart';
import '../../models/payment_method.dart';
import '../../providers/officer_provider.dart';
import '../../widgets/error_view.dart';

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  final _filter = TextEditingController(); // plate filter (asks the server)
  String _type = 'ALL'; // ALL, SESSION (parking), SUMMONS. Filters what the plate filter returned

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  void _apply(OfficerProvider p) {
    final plate = normalizePlate(_filter.text);
    if (plate.isNotEmpty && !isValidPlate(plate)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Enter a valid plate number')));
      return;
    }
    FocusScope.of(context).unfocus();
    p.loadPayments(plate: plate);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<OfficerProvider>(
      builder: (context, p, _) {
        final items = p.payments.where((x) => _type == 'ALL' || x.type == _type).toList();
        final emptyText = p.payments.isEmpty
            ? 'No payments found.'
            : (_type == 'SESSION' ? 'No parking payments found.' : 'No summons payments found.');

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: TextField(
                controller: _filter,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _apply(p),
                decoration: InputDecoration(
                  labelText: 'Filter by plate (leave empty for all)',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(icon: const Icon(Icons.search), onPressed: () => _apply(p)),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'ALL', label: Text('All')),
                  ButtonSegment(value: 'SESSION', label: Text('Parking')),
                  ButtonSegment(value: 'SUMMONS', label: Text('Summons')),
                ],
                selected: {_type},
                onSelectionChanged: (s) => setState(() => _type = s.first),
              ),
            ),
            Expanded(
              child: Builder(builder: (context) {
                if (p.paymentsLoading && p.payments.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (p.paymentsError != null && p.payments.isEmpty) {
                  return ErrorView(message: p.paymentsError!, onRetry: () => p.loadPayments());
                }
                return RefreshIndicator(
                  onRefresh: () => p.loadPayments(silent: true),
                  child: items.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            const SizedBox(height: 100),
                            const Icon(Icons.receipt_long, size: 64),
                            const SizedBox(height: 12),
                            Text(emptyText, textAlign: TextAlign.center),
                          ],
                        )
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          itemCount: items.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final pay = items[i];
                            final isSession = pay.type == 'SESSION';
                            return ListTile(
                              leading: CircleAvatar(
                                child: Icon(isSession ? Icons.local_parking : Icons.gavel),
                              ),
                              title: Text(pay.plateNumber ?? 'Unknown plate'),
                              subtitle: Text(
                                  '${isSession ? 'Parking' : 'Summons'} · ${pay.payerName}\n${fmtDateTime(pay.paidAt)}${paymentMethodLabel(pay.method) == null ? '' : ' · via ${paymentMethodLabel(pay.method)}'}'),
                              isThreeLine: true,
                              trailing: Text(fmtMoney(pay.amount),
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