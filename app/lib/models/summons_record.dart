class SummonsRecord {
  final int id;
  final String plateNumber;
  final String offence;
  final double fineAmount;
  final String status; // UNPAID, PAID
  final DateTime issuedAt;
  final DateTime? paidAt;
  final String zoneName;
  final String officerName;

  const SummonsRecord({
    required this.id,
    required this.plateNumber,
    required this.offence,
    required this.fineAmount,
    required this.status,
    required this.issuedAt,
    required this.paidAt,
    required this.zoneName,
    required this.officerName,
  });

  factory SummonsRecord.fromJson(Map<String, dynamic> j) => SummonsRecord(
        id: j['id'] as int,
        plateNumber: j['plate_number'] as String,
        offence: j['offence'] as String,
        fineAmount: (j['fine_amount'] as num).toDouble(),
        status: j['status'] as String,
        issuedAt: DateTime.parse(j['issued_at'] as String),
        paidAt: j['paid_at'] == null ? null : DateTime.parse(j['paid_at'] as String),
        zoneName: j['zone_name'] as String,
        officerName: j['officer_name'] as String,
      );
}