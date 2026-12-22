
class Student {
  final String id;
  final String fullName;
  final String? email;
  final String? phone;
  final String? university;
  final bool isVerified;
  final String verificationStatus;
  final double rating;
  final int completedRides;
  final String? emergencyContactName;
  final String? emergencyContactPhone;
  final DateTime createdAt;

  const Student({
    required this.id,
    required this.fullName,
    this.email,
    this.phone,
    this.university,
    required this.isVerified,
    required this.verificationStatus,
    required this.rating,
    required this.completedRides,
    this.emergencyContactName,
    this.emergencyContactPhone,
    required this.createdAt,
  });

  factory Student.fromJson(Map<String, dynamic> json) {
    return Student(
      id: json['id'] as String,
      fullName: json['full_name'] as String? ?? '',
      email: json['email'] as String?,
      phone: json['phone'] as String?,
      university: json['university'] as String?,
      isVerified: json['is_verified'] as bool? ?? false,
      verificationStatus:
          json['verification_status'] as String? ?? 'pending',
      rating: (json['rating'] as num?)?.toDouble() ?? 0.0,
      completedRides: json['completed_rides'] as int? ?? 0,
      emergencyContactName: json['emergency_contact_name'] as String?,
      emergencyContactPhone: json['emergency_contact_phone'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
