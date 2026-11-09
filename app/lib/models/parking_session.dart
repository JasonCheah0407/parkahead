class ParkingSession {
  final int id;
  final int vehicleId;
  final String? plateNumber;
  final String? vehicleColor; // palette name chosen by the driver
  final int zoneId;
  final String zoneName;
  final String status; // SCHEDULED, ACTIVE, EXPIRED, CANCELLED
  final DateTime activationAt;
  final DateTime? startTime;
  final DateTime? endTime;
  final int durationMinutes;
  final double amount;

  const ParkingSession({
    required this.id,
    required this.vehicleId,
    required this.plateNumber,
    this.vehicleColor,
    required this.zoneId,
    required this.zoneName,
    required this.status,
    required this.activationAt,
    required this.startTime,
    required this.endTime,
    required this.durationMinutes,
    required this.amount,
  });

  /// When the session ends (or will end, if it has not started yet)
  DateTime get plannedEnd => endTime ?? activationAt.add(Duration(minutes: durationMinutes));

  static DateTime? _date(dynamic v) => v == null ? null : DateTime.parse(v as String);

  factory ParkingSession.fromJson(Map<String, dynamic> j) => ParkingSession(
        id: j['id'] as int,
        vehicleId: j['vehicle_id'] as int,
        plateNumber: j['plate_number'] as String?,
        vehicleColor: j['vehicle_color'] as String?,
        zoneId: j['zone_id'] as int,
        zoneName: (j['zone_name'] ?? '') as String,
        status: j['status'] as String,
        activationAt: DateTime.parse(j['activation_at'] as String),
        startTime: _date(j['start_time']),
        endTime: _date(j['end_time']),
        durationMinutes: j['duration_minutes'] as int,
        amount: (j['amount'] as num).toDouble(),
      );
}