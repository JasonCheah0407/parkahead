class MyPayment {
  final int id;
  final String type; // SESSION or SUMMONS
  final double amount;
  final DateTime paidAt;
  final String? plateNumber;
  final String? vehicleColor; // palette name chosen by the driver
  final String? zoneName;
  final String? offence;
  final int? durationMinutes;
  final String? method; // payment method code, null for older payments
  final String? reference;
  final String? sessionStatus; // SCHEDULED, ACTIVE, EXPIRED, CANCELLED (parking payments only)
  final DateTime? sessionStart;
  final DateTime? sessionEnd;

  const MyPayment({
    required this.id,
    required this.type,
    required this.amount,
    required this.paidAt,
    required this.plateNumber,
    this.vehicleColor,
    required this.zoneName,
    required this.offence,
    required this.durationMinutes,
    this.method,
    this.reference,
    this.sessionStatus,
    this.sessionStart,
    this.sessionEnd,
  });

  static DateTime? _date(dynamic v) => v == null ? null : DateTime.parse(v as String);

  factory MyPayment.fromJson(Map<String, dynamic> j) => MyPayment(
        id: j['id'] as int,
        type: j['type'] as String,
        amount: (j['amount'] as num).toDouble(),
        paidAt: DateTime.parse(j['paid_at'] as String),
        plateNumber: j['plate_number'] as String?,
        vehicleColor: j['vehicle_color'] as String?,
        zoneName: j['zone_name'] as String?,
        offence: j['offence'] as String?,
        durationMinutes: j['duration_minutes'] as int?,
        method: j['method'] as String?,
        reference: j['reference'] as String?,
        sessionStatus: j['session_status'] as String?,
        sessionStart: _date(j['session_start']),
        sessionEnd: _date(j['session_end']),
      );
}