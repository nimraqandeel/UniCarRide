
import 'package:flutter/material.dart';

import '../../models/app_notification.dart';
import '../../services/notification_service.dart';

import '../rides/ride_tracking_screen.dart';
import '../rides/driver_requests_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final NotificationService _service = NotificationService();

  List<AppNotification> _notifications = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    try {
      final result = await _service.getNotifications();

      if (!mounted) return;

      setState(() {
        _notifications = result;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage('Failed to load notifications: $e');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _markAsRead(
    AppNotification notification,
  ) async {
    if (notification.isRead) return;

    try {
      await _service.markAsRead(notification.id);

      if (!mounted) return;

      setState(() {
        final index = _notifications.indexWhere(
          (item) => item.id == notification.id,
        );

        if (index != -1) {
          _notifications[index] = AppNotification(
            id: notification.id,
            userId: notification.userId,
            title: notification.title,
            body: notification.body,
            notificationType: notification.notificationType,
            relatedRideId: notification.relatedRideId,
            relatedRequestId: notification.relatedRequestId,
            isRead: true,
            createdAt: notification.createdAt,
          );
        }
      });
    } catch (e) {
      _showMessage('Could not mark notification as read.');
    }
  }

  // Open the correct screen based on notification type.
  Future<void> _openNotification(
    AppNotification notification,
  ) async {
    await _markAsRead(notification);

    if (!mounted) return;

    switch (notification.notificationType) {
      // Driver receives a passenger ride request.
      case 'ride_request':
        if (notification.relatedRideId == null ||
            notification.relatedRideId!.isEmpty) {
          _showMessage('Ride information is missing.');
          return;
        }

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => DriverRequestsScreen(
              initialRideId: notification.relatedRideId,
              initialRequestId: notification.relatedRequestId,
            ),
          ),
        );
        break;

      // Passenger opens live tracking after driver accepts.
      case 'request_accepted':
        if (notification.relatedRideId == null ||
            notification.relatedRideId!.isEmpty) {
          _showMessage('Ride information is missing.');
          return;
        }

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => RideTrackingScreen(
              rideId: notification.relatedRideId!,
              isDriver: false,
            ),
          ),
        );
        break;

      // Other notification types currently have no navigation.
      default:
        break;
    }
  }

  Future<void> _markAllAsRead() async {
    try {
      await _service.markAllAsRead();

      if (!mounted) return;

      setState(() {
        _notifications = _notifications.map((notification) {
          return AppNotification(
            id: notification.id,
            userId: notification.userId,
            title: notification.title,
            body: notification.body,
            notificationType: notification.notificationType,
            relatedRideId: notification.relatedRideId,
            relatedRequestId: notification.relatedRequestId,
            isRead: true,
            createdAt: notification.createdAt,
          );
        }).toList();
      });

      _showMessage('All notifications marked as read.');
    } catch (e) {
      _showMessage(
        'Failed to mark all notifications as read.',
      );
    }
  }

  Future<void> _deleteNotification(
    AppNotification notification,
  ) async {
    try {
      await _service.deleteNotification(notification.id);

      if (!mounted) return;

      setState(() {
        _notifications.removeWhere(
          (item) => item.id == notification.id,
        );
      });

      _showMessage('Notification deleted.');
    } catch (e) {
      _showMessage('Failed to delete notification.');
    }
  }

  IconData _getNotificationIcon(String type) {
    switch (type) {
      case 'ride_request':
        return Icons.person_add_alt_1;

      case 'request_accepted':
        return Icons.check_circle_outline;

      case 'request_rejected':
        return Icons.cancel_outlined;

      case 'ride_cancelled':
        return Icons.event_busy;

      case 'ride_started':
        return Icons.directions_car;

      case 'ride_completed':
        return Icons.flag_circle_outlined;

      default:
        return Icons.notifications_active_outlined;
    }
  }

  Color _getNotificationColor(String type) {
    switch (type) {
      case 'ride_request':
        return Colors.orangeAccent;

      case 'request_accepted':
        return Colors.greenAccent;

      case 'request_rejected':
      case 'ride_cancelled':
        return Colors.redAccent;

      case 'ride_started':
        return Colors.cyanAccent;

      case 'ride_completed':
        return Colors.greenAccent;

      default:
        return Colors.purpleAccent;
    }
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inMinutes < 1) {
      return 'Just now';
    }

    if (difference.inHours < 1) {
      return '${difference.inMinutes} min ago';
    }

    if (difference.inDays < 1) {
      return '${difference.inHours} hr ago';
    }

    if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    }

    return '${date.day}/${date.month}/${date.year}';
  }

  Widget _notificationCard(
    AppNotification notification,
  ) {
    final color = _getNotificationColor(
      notification.notificationType,
    );

    final theme = Theme.of(context);

    return Card(
      color: theme.colorScheme.surface,
      margin: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 6,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: notification.isRead
              ? Colors.white10
              : color.withValues(alpha: 0.5),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openNotification(notification),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(
                  alpha: 0.15,
                ),
                child: Icon(
                  _getNotificationIcon(
                    notification.notificationType,
                  ),
                  color: color,
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      notification.title,
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: notification.isRead
                            ? FontWeight.w500
                            : FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      notification.body,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),

                    const SizedBox(height: 8),

                    Text(
                      _formatDate(notification.createdAt),
                      style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),

              if (!notification.isRead)
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(
                    top: 6,
                    right: 6,
                  ),
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),

              IconButton(
                tooltip: 'Delete notification',
                onPressed: () =>
                    _deleteNotification(notification),
                icon: const Icon(
                  Icons.delete_outline,
                  color: Colors.white54,
                  size: 20,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount = _notifications
        .where((notification) => !notification.isRead)
        .length;

    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Notifications'),
        backgroundColor: theme.scaffoldBackgroundColor,
        actions: [
          if (unreadCount > 0)
            TextButton(
              onPressed: _markAllAsRead,
              child: const Text(
                'Mark all read',
                style: TextStyle(
                  color: Colors.cyanAccent,
                ),
              ),
            ),
        ],
      ),

      body: RefreshIndicator(
        onRefresh: _loadNotifications,
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(),
              )
            : _notifications.isEmpty
                ? ListView(
                    physics:
                        const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 150),

                      Icon(
                        Icons.notifications_none,
                        size: 65,
                        color: Colors.white30,
                      ),

                      SizedBox(height: 16),

                      Center(
                        child: Text(
                          'No notifications yet',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    physics:
                        const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                    ),
                    itemCount: _notifications.length,
                    itemBuilder: (context, index) {
                      return _notificationCard(
                        _notifications[index],
                      );
                    },
                  ),
      ),
    );
  }
}
