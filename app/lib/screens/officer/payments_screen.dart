import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/format.dart';
import '../../core/plate.dart';
import '../../providers/officer_provider.dart';
import '../../widgets/error_view.dart';

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  final _filter = TextEditingController();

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
                  child: p.payments.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: const [
                            SizedBox(height: 100),
                            Icon(Icons.receipt_long, size: 64),
                            SizedBox(height: 12),
                            Text('No payments found.', textAlign: TextAlign.center),
                          ],
                        )
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          itemCount: p.payments.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final pay = p.payments[i];
                            final isSession = pay.type == 'SESSION';
                            return ListTile(
                              leading: CircleAvatar(
                                child: Icon(isSession ? Icons.local_parking : Icons.gavel),
                              ),
                              title: Text(pay.plateNumber ?? 'Unknown plate'),
                              subtitle: Text(
                                  '${isSession ? 'Parking' : 'Summons'} · ${pay.payerName}\n${fmtDateTime(pay.paidAt)}'),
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