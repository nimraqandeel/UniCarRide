
class AppNotification {
  final String id;
  final String userId;
  final String title;
  final String body;
  final String notificationType;
  final String? relatedRideId;
  final String? relatedRequestId;
  final bool isRead;
  final DateTime createdAt;

  const AppNotification({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.notificationType,
    this.relatedRideId,
    this.relatedRequestId,
    required this.isRead,
    required this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id'].toString(),
      userId: json['user_id'].toString(),
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      notificationType:
          json['notification_type']?.toString() ?? 'general',
      relatedRideId: json['related_ride_id']?.toString(),
      relatedRequestId: json['related_request_id']?.toString(),
      isRead: json['is_read'] as bool? ?? false,
      createdAt: DateTime.parse(json['created_at'].toString()),
    );
  }
}
