
class Ride {
  final String id;
  final String driverId;
  final String vehicleId;

  final String pickupLocation;
  final String destination;

  final double? pickupLatitude;
  final double? pickupLongitude;
  final double? destinationLatitude;
  final double? destinationLongitude;

  final DateTime departureTime;
  final int availableSeats;
  final double farePerSeat;

  final String? notes;
  final String status;

  final DateTime createdAt;
  final DateTime updatedAt;

  const Ride({
    required this.id,
    required this.driverId,
    required this.vehicleId,
    required this.pickupLocation,
    required this.destination,
    this.pickupLatitude,
    this.pickupLongitude,
    this.destinationLatitude,
    this.destinationLongitude,
    required this.departureTime,
    required this.availableSeats,
    required this.farePerSeat,
    this.notes,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Ride.fromJson(Map<String, dynamic> json) {
    return Ride(
      id: json['id'].toString(),
      driverId: json['driver_id'].toString(),
      vehicleId: json['vehicle_id'].toString(),

      pickupLocation: json['pickup_location'] ?? '',
      destination: json['destination'] ?? '',

      pickupLatitude:
          (json['pickup_latitude'] as num?)?.toDouble(),
      pickupLongitude:
          (json['pickup_longitude'] as num?)?.toDouble(),
      destinationLatitude:
          (json['destination_latitude'] as num?)?.toDouble(),
      destinationLongitude:
          (json['destination_longitude'] as num?)?.toDouble(),

      departureTime:
          DateTime.parse(json['departure_time'].toString()),

      availableSeats:
          (json['available_seats'] as num).toInt(),

      farePerSeat:
          (json['fare_per_seat'] as num).toDouble(),

      notes: json['notes'] as String?,
      status: json['status'] ?? 'scheduled',

      createdAt:
          DateTime.parse(json['created_at'].toString()),

      updatedAt:
          DateTime.parse(json['updated_at'].toString()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'driver_id': driverId,
      'vehicle_id': vehicleId,
      'pickup_location': pickupLocation,
      'destination': destination,
      'pickup_latitude': pickupLatitude,
      'pickup_longitude': pickupLongitude,
      'destination_latitude': destinationLatitude,
      'destination_longitude': destinationLongitude,
      'departure_time': departureTime.toIso8601String(),
      'available_seats': availableSeats,
      'fare_per_seat': farePerSeat,
      'notes': notes,
      'status': status,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}
