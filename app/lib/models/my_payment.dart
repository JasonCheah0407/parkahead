class MyPayment {
  final int id;
  final String type; // SESSION or SUMMONS
  final double amount;
  final DateTime paidAt;
  final String? plateNumber;
  final String? zoneName;
  final String? offence;
  final int? durationMinutes;

  const MyPayment({
    required this.id,
    required this.type,
    required this.amount,
    required this.paidAt,
    required this.plateNumber,
    required this.zoneName,
    required this.offence,
    required this.durationMinutes,
  });

  factory MyPayment.fromJson(Map<String, dynamic> j) => MyPayment(
        id: j['id'] as int,
        type: j['type'] as String,
        amount: (j['amount'] as num).toDouble(),
        paidAt: DateTime.parse(j['paid_at'] as String),
        plateNumber: j['plate_number'] as String?,
        zoneName: j['zone_name'] as String?,
        offence: j['offence'] as String?,
        durationMinutes: j['duration_minutes'] as int?,
      );
}