
class Vehicle {
  final String id;
  final String ownerId;
  final String vehicleName;
  final String vehicleModel;
  final String? vehicleColor;
  final String registrationNumber;
  final String vehicleType;
  final int totalSeats;
  final bool isVerified;
  final DateTime createdAt;

  const Vehicle({
    required this.id,
    required this.ownerId,
    required this.vehicleName,
    required this.vehicleModel,
    this.vehicleColor,
    required this.registrationNumber,
    required this.vehicleType,
    required this.totalSeats,
    required this.isVerified,
    required this.createdAt,
  });

  factory Vehicle.fromJson(Map<String, dynamic> json) {
    return Vehicle(
      id: json['id'].toString(),
      ownerId: json['owner_id'].toString(),
      vehicleName: json['vehicle_name'] ?? '',
      vehicleModel: json['vehicle_model'] ?? '',
      vehicleColor: json['vehicle_color'],
      registrationNumber: json['registration_number'] ?? '',
      vehicleType: json['vehicle_type'] ?? 'car',
      totalSeats: (json['total_seats'] as num).toInt(),
      isVerified: json['is_verified'] as bool? ?? false,
      createdAt: DateTime.parse(json['created_at'].toString()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'owner_id': ownerId,
      'vehicle_name': vehicleName,
      'vehicle_model': vehicleModel,
      'vehicle_color': vehicleColor,
      'registration_number': registrationNumber,
      'vehicle_type': vehicleType,
      'total_seats': totalSeats,
      'is_verified': isVerified,
      'created_at': createdAt.toIso8601String(),
    };
  }
}
