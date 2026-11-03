class SessionInfo {
  final int id;
  final String status;
  final DateTime startsAt;
  final DateTime endsAt;

  const SessionInfo({
    required this.id,
    required this.status,
    required this.startsAt,
    required this.endsAt,
  });

  factory SessionInfo.fromJson(Map<String, dynamic> j) => SessionInfo(
        id: j['id'] as int,
        status: j['status'] as String,
        startsAt: DateTime.parse(j['starts_at'] as String),
        endsAt: DateTime.parse(j['ends_at'] as String),
      );

  static SessionInfo? maybe(dynamic j) =>
      j == null ? null : SessionInfo.fromJson(j as Map<String, dynamic>);
}

class LookupResult {
  final String plateNumber;
  final int zoneId;
  final String zoneName;
  final String zoneStart;
  final String zoneEnd;
  final bool registered;
  final String? vehicleType;
  final bool chargingNow;
  final String status; // VALID, NOT_PAID, FREE_PERIOD
  final SessionInfo? activeSession;
  final SessionInfo? upcomingSession;
  final SessionInfo? lastExpiredSession;
  final int unpaidSummonsCount;

  const LookupResult({
    required this.plateNumber,
    required this.zoneId,
    required this.zoneName,
    required this.zoneStart,
    required this.zoneEnd,
    required this.registered,
    required this.vehicleType,
    required this.chargingNow,
    required this.status,
    required this.activeSession,
    required this.upcomingSession,
    required this.lastExpiredSession,
    required this.unpaidSummonsCount,
  });

  factory LookupResult.fromJson(Map<String, dynamic> j) {
    final zone = j['zone'] as Map<String, dynamic>;
    return LookupResult(
      plateNumber: j['plate_number'] as String,
      zoneId: zone['id'] as int,
      zoneName: zone['name'] as String,
      zoneStart: zone['start_time'] as String,
      zoneEnd: zone['end_time'] as String,
      registered: j['registered'] as bool,
      vehicleType: j['vehicle_type'] as String?,
      chargingNow: j['charging_now'] as bool,
      status: j['status'] as String,
      activeSession: SessionInfo.maybe(j['active_session']),
      upcomingSession: SessionInfo.maybe(j['upcoming_session']),
      lastExpiredSession: SessionInfo.maybe(j['last_expired_session']),
      unpaidSummonsCount: j['unpaid_summons_count'] as int,
    );
  }
}