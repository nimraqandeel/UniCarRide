
class RideLocation {
  final String id;
  final String name;
  final String city;
  final bool isActive;
  final double? latitude;
  final double? longitude;

  const RideLocation({
    required this.id,
    required this.name,
    required this.city,
    required this.isActive,
    this.latitude,
    this.longitude,
  });

  factory RideLocation.fromJson(Map<String, dynamic> json) {
    return RideLocation(
      id: json['id'].toString(),
      name: json['name'] ?? '',
      city: json['city'] ?? '',
      isActive: json['is_active'] as bool? ?? false,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
    );
  }

  String get displayName => '$name, $city';

  bool get hasCoordinates =>
      latitude != null && longitude != null;
}
