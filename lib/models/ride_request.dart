
class RideRequest {
  final String id;
  final String rideId;
  final String passengerId;
  final int seatsRequested;
  final String status;
  final String? message;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Ride information.
  final String? rideStatus;
  final String? pickupLocation;
  final String? destination;
  final DateTime? departureTime;

  // Driver information.
  final String? driverId;
  final String? driverName;

  const RideRequest({
    required this.id,
    required this.rideId,
    required this.passengerId,
    required this.seatsRequested,
    required this.status,
    this.message,
    required this.createdAt,
    required this.updatedAt,
    this.rideStatus,
    this.pickupLocation,
    this.destination,
    this.departureTime,
    this.driverId,
    this.driverName,
  });

  factory RideRequest.fromJson(Map<String, dynamic> json) {
    final rideData = json['rides'];

    Map<String, dynamic>? ride;

    if (rideData is Map) {
      ride = Map<String, dynamic>.from(rideData);
    } else if (rideData is List && rideData.isNotEmpty) {
      ride = Map<String, dynamic>.from(rideData.first);
    }

    final driverData = ride?['driver'];

    Map<String, dynamic>? driver;

    if (driverData is Map) {
      driver = Map<String, dynamic>.from(driverData);
    } else if (driverData is List && driverData.isNotEmpty) {
      driver = Map<String, dynamic>.from(driverData.first);
    }

    return RideRequest(
      id: json['id'].toString(),
      rideId: json['ride_id'].toString(),
      passengerId: json['passenger_id'].toString(),
      seatsRequested: (json['seats_requested'] as num).toInt(),
      status: json['status']?.toString() ?? 'pending',
      message: json['message']?.toString(),
      createdAt: DateTime.parse(json['created_at'].toString()),
      updatedAt: DateTime.parse(json['updated_at'].toString()),
      rideStatus: ride?['status']?.toString(),
      pickupLocation: ride?['pickup_location']?.toString(),
      destination: ride?['destination']?.toString(),
      departureTime: ride?['departure_time'] == null
          ? null
          : DateTime.tryParse(
              ride!['departure_time'].toString(),
            ),
      driverId: ride?['driver_id']?.toString() ??
          driver?['id']?.toString(),
      driverName: driver?['full_name']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'ride_id': rideId,
      'passenger_id': passengerId,
      'seats_requested': seatsRequested,
      'status': status,
      'message': message,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}
