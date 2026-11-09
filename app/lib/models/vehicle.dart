class Vehicle {
  final int id;
  final String plateNumber;
  final String? vehicleType;
  final String? color; // palette name, e.g. "blue"

  const Vehicle({required this.id, required this.plateNumber, this.vehicleType, this.color});

  factory Vehicle.fromJson(Map<String, dynamic> j) => Vehicle(
        id: j['id'] as int,
        plateNumber: j['plate_number'] as String,
        vehicleType: j['vehicle_type'] as String?,
        color: j['color'] as String?,
      );
}
