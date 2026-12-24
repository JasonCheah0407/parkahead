class PaymentRecord {
  final int id;
  final String type; // SESSION, SUMMONS
  final double amount;
  final String status;
  final DateTime paidAt;
  final String? plateNumber;
  final String payerName;
  final String? method; // payment method code, null for older payments

  const PaymentRecord({
    required this.id,
    required this.type,
    required this.amount,
    required this.status,
    required this.paidAt,
    required this.plateNumber,
    required this.payerName,
    this.method,
  });

  factory PaymentRecord.fromJson(Map<String, dynamic> j) => PaymentRecord(
        id: j['id'] as int,
        type: j['type'] as String,
        amount: (j['amount'] as num).toDouble(),
        status: j['status'] as String,
        paidAt: DateTime.parse(j['paid_at'] as String),
        plateNumber: j['plate_number'] as String?,
        payerName: j['payer_name'] as String,
        method: j['method'] as String?,
      );
}