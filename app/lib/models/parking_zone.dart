class ParkingZone {
  final int id;
  final String name;
  final double latitude;
  final double longitude;
  final double ratePerHour;
  final String startTime; // "08:00"
  final String endTime;   // "18:30"

  const ParkingZone({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.ratePerHour,
    required this.startTime,
    required this.endTime,
  });

  factory ParkingZone.fromJson(Map<String, dynamic> j) => ParkingZone(
        id: j['id'] as int,
        name: j['name'] as String,
        latitude: (j['latitude'] as num).toDouble(),
        longitude: (j['longitude'] as num).toDouble(),
        ratePerHour: (j['rate_per_hour'] as num).toDouble(),
        startTime: j['start_time'] as String,
        endTime: j['end_time'] as String,
      );
}