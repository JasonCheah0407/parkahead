class Vehicle {
  final int id;
  final String plateNumber;
  final String? vehicleType;

  const Vehicle({required this.id, required this.plateNumber, this.vehicleType});

  factory Vehicle.fromJson(Map<String, dynamic> j) => Vehicle(
        id: j['id'] as int,
        plateNumber: j['plate_number'] as String,
        vehicleType: j['vehicle_type'] as String?,
      );
}