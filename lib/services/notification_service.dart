
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/app_notification.dart';

class NotificationService {
  final SupabaseClient _client = Supabase.instance.client;

  String get _userId {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw const AuthException('Please log in first.');
    }

    return user.id;
  }

  // Get all notifications for the logged-in user.
  Future<List<AppNotification>> getNotifications() async {
    final response = await _client
        .from('notifications')
        .select()
        .eq('user_id', _userId)
        .order('created_at', ascending: false);

    return (response as List)
        .map(
          (item) => AppNotification.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  // Get unread notification count.
  Future<int> getUnreadCount() async {
    final response = await _client
        .from('notifications')
        .select('id')
        .eq('user_id', _userId)
        .eq('is_read', false);

    return (response as List).length;
  }

  // Mark one notification as read.
  Future<void> markAsRead(String notificationId) async {
    await _client
        .from('notifications')
        .update({'is_read': true})
        .eq('id', notificationId)
        .eq('user_id', _userId);
  }

  // Mark all notifications as read.
  Future<void> markAllAsRead() async {
    await _client
        .from('notifications')
        .update({'is_read': true})
        .eq('user_id', _userId)
        .eq('is_read', false);
  }

  // Delete one notification.
  Future<void> deleteNotification(String notificationId) async {
    await _client
        .from('notifications')
        .delete()
        .eq('id', notificationId)
        .eq('user_id', _userId);
  }
}
