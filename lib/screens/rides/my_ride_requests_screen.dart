
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/ride_request.dart';
import '../../services/ride_request_service.dart';
import '../../services/review_service.dart';
import '../chat/chat_screen.dart';
import '../profile/review_screen.dart';
import 'ride_tracking_screen.dart';

class MyRideRequestsScreen extends StatefulWidget {
  const MyRideRequestsScreen({super.key});

  @override
  State<MyRideRequestsScreen> createState() =>
      _MyRideRequestsScreenState();
}

class _MyRideRequestsScreenState extends State<MyRideRequestsScreen> {
  final RideRequestService _service = RideRequestService();
  final ReviewService _reviewService = ReviewService();

  RealtimeChannel? _ridesChannel;
  RealtimeChannel? _requestsChannel;

  List<RideRequest> _requests = [];

  bool _isLoading = true;
  String? _error;
  String _selectedFilter = 'All';

  final Color cyan = const Color(0xFF35D6F5);
  final Color purple = const Color(0xFF9B5CFF);

  // Main screen background.
  final Color pageBackground = const Color(0xFF666F9A);

  // Keep inner cards and panels dark.
  final Color background = const Color(0xFF0B1220);
  final Color cardColor = const Color(0xFF172033);
  final Color mutedColor = Colors.white54;

  final List<String> _filters = [
    'All',
    'Pending',
    'Accepted',
    'In Progress',
    'Completed',
    'Rejected',
  ];

  @override
  void initState() {
    super.initState();
    _loadRequests();
    _subscribeToUpdates();
  }

  @override
  void dispose() {
    if (_ridesChannel != null) {
      unawaited(
        Supabase.instance.client.removeChannel(_ridesChannel!),
      );
    }

    if (_requestsChannel != null) {
      unawaited(
        Supabase.instance.client.removeChannel(_requestsChannel!),
      );
    }

    super.dispose();
  }

  void _subscribeToUpdates() {
    final client = Supabase.instance.client;

    _ridesChannel = client
        .channel('passenger-ride-status-updates')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'rides',
          callback: (_) {
            _loadRequests(showLoading: false);
          },
        )
        .subscribe();

    _requestsChannel = client
        .channel('passenger-request-status-updates')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'ride_requests',
          callback: (_) {
            _loadRequests(showLoading: false);
          },
        )
        .subscribe();
  }

  Future<void> _loadRequests({bool showLoading = true}) async {
    if (showLoading && mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final requests = await _service.getMyRequests();

      if (!mounted) return;

      setState(() {
        _requests = requests;
        _isLoading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _error = e.toString();
      });
    }
  }

  String _requestStatus(RideRequest request) =>
      request.status.toLowerCase();

  String _rideStatus(RideRequest request) =>
      (request.rideStatus ?? '').toLowerCase();

  String _filterFor(RideRequest request) {
    final requestStatus = _requestStatus(request);
    final rideStatus = _rideStatus(request);

    if (requestStatus == 'rejected') return 'Rejected';

    if (requestStatus == 'cancelled' || rideStatus == 'cancelled') {
      return 'Rejected';
    }

    if (requestStatus == 'pending') return 'Pending';

    if (requestStatus == 'accepted' && rideStatus == 'completed') {
      return 'Completed';
    }

    if (requestStatus == 'accepted' && rideStatus == 'in_progress') {
      return 'In Progress';
    }

    if (requestStatus == 'accepted') return 'Accepted';

    return 'Pending';
  }

  List<RideRequest> get _filteredRequests {
    if (_selectedFilter == 'All') return _requests;

    return _requests
        .where((request) => _filterFor(request) == _selectedFilter)
        .toList();
  }

  int _countFor(String filter) {
    if (filter == 'All') return _requests.length;

    return _requests
        .where((request) => _filterFor(request) == filter)
        .length;
  }

  int get _activeCount {
    return _requests.where((request) {
      final status = _requestStatus(request);
      final rideStatus = _rideStatus(request);

      return status == 'pending' ||
          (status == 'accepted' &&
              rideStatus != 'completed' &&
              rideStatus != 'cancelled');
    }).length;
  }

  Future<void> _cancelRequest(RideRequest request) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        title: const Text(
          'Cancel ride request?',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'Are you sure you want to cancel this request?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep Request'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Cancel Request'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await _service.cancelRequest(requestId: request.id);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ride request cancelled successfully.'),
        ),
      );

      await _loadRequests();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to cancel request: $e')),
      );
    }
  }

  Future<void> _openLiveMap(RideRequest request) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RideTrackingScreen(
          rideId: request.rideId,
          isDriver: false,
        ),
      ),
    );

    if (mounted) {
      await _loadRequests(showLoading: false);
    }
  }

  Future<void> _openDriverChat(RideRequest request) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          rideId: request.rideId,
          passengerId: request.passengerId,
          otherUserName: request.driverName ?? 'Driver',
        ),
      ),
    );
  }

  Future<void> _openDriverReview(RideRequest request) async {
    final driverId = request.driverId;

    if (driverId == null || driverId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Driver information is unavailable.'),
        ),
      );
      return;
    }

    try {
      final alreadyReviewed = await _reviewService.hasReviewed(
        rideId: request.rideId,
        revieweeId: driverId,
      );

      if (!mounted) return;

      if (alreadyReviewed) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('You have already reviewed this driver.'),
          ),
        );
        await _loadRequests(showLoading: false);
        return;
      }

      final result = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => ReviewScreen(
            rideId: request.rideId,
            revieweeId: driverId,
            revieweeName: request.driverName ?? 'Driver',
          ),
        ),
      );

      if (result == true && mounted) {
        await _loadRequests(showLoading: false);
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to open review: $e')),
      );
    }
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'accepted':
      case 'completed':
        return Colors.greenAccent;
      case 'rejected':
      case 'cancelled':
        return Colors.redAccent;
      case 'in_progress':
      case 'in progress':
        return cyan;
      default:
        return Colors.orangeAccent;
    }
  }

  String _statusText(RideRequest request) {
    final requestStatus = _requestStatus(request);
    final rideStatus = _rideStatus(request);

    if (requestStatus == 'rejected') return 'Rejected';
    if (requestStatus == 'cancelled') return 'Cancelled';
    if (rideStatus == 'cancelled') return 'Ride Cancelled';
    if (requestStatus == 'pending') return 'Waiting for Driver';

    if (requestStatus != 'accepted') return request.status;

    switch (rideStatus) {
      case 'in_progress':
        return 'Trip In Progress';
      case 'completed':
        return 'Trip Completed';
      default:
        return 'Accepted';
    }
  }

  String _formatDateTime(DateTime? dateTime) {
    if (dateTime == null) return 'Not available';

    final local = dateTime.toLocal();

    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];

    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';

    return '${local.day} ${months[local.month - 1]} '
        '${local.year} · $hour:$minute $period';
  }

  Widget _buildSummary() {
    return Container(
      margin: const EdgeInsets.only(bottom: 22),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFF17334A),
            Color(0xFF252044),
            Color(0xFF172033),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: cyan.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: cyan.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.directions_car_rounded,
                  color: cyan,
                  size: 27,
                ),
              ),
              const SizedBox(width: 15),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'My ride activity',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                      ),
                    ),
                    SizedBox(height: 5),
                    Text(
                      'Manage your bookings and follow your ride progress.',
                      style: TextStyle(
                        color: Colors.white60,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: () => _loadRequests(),
                icon: Icon(Icons.refresh_rounded, color: cyan, size: 24),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              _summaryItem(
                'Total requests',
                '${_requests.length}',
                Icons.receipt_long_outlined,
              ),
              const SizedBox(width: 14),
              _summaryItem(
                'Active requests',
                '$_activeCount',
                Icons.hourglass_top_rounded,
              ),
              const SizedBox(width: 14),
              _summaryItem(
                'Completed',
                '${_countFor('Completed')}',
                Icons.check_circle_outline,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryItem(String title, String value, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 17,
          vertical: 17,
        ),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        ),
        child: Row(
          children: [
            Icon(icon, color: cyan, size: 25),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 23,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: mutedColor,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilters() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'FILTER YOUR REQUESTS',
          style: TextStyle(
            color: Colors.white70,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.3,
          ),
        ),
        const SizedBox(height: 13),
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _filters.length,
            separatorBuilder: (_, __) => const SizedBox(width: 9),
            itemBuilder: (context, index) {
              final filter = _filters[index];
              final selected = _selectedFilter == filter;
              final count = _countFor(filter);

              return InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: () {
                  setState(() => _selectedFilter = filter);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? cyan.withValues(alpha: 0.17)
                        : cardColor,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: selected
                          ? cyan.withValues(alpha: 0.7)
                          : Colors.white12,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        filter,
                        style: TextStyle(
                          color: selected ? cyan : Colors.white70,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? cyan.withValues(alpha: 0.2)
                              : Colors.white10,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$count',
                          style: TextStyle(
                            color: selected ? cyan : Colors.white60,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTimeline(RideRequest request) {
    final requestStatus = _requestStatus(request);
    final rideStatus = _rideStatus(request);

    if (requestStatus == 'rejected' ||
        requestStatus == 'cancelled' ||
        rideStatus == 'cancelled') {
      return _messagePanel(
        'This request is no longer active.',
        Icons.info_outline,
        Colors.redAccent,
      );
    }

    final currentStep = requestStatus == 'pending'
        ? 0
        : rideStatus == 'completed'
            ? 3
            : rideStatus == 'in_progress'
                ? 2
                : 1;

    const titles = [
      'Request submitted',
      'Driver accepted',
      'Trip started',
      'Trip completed',
    ];

    const descriptions = [
      'Your request has been sent to the driver.',
      'The driver has accepted your request.',
      'Your journey is now in progress.',
      'You have reached your destination.',
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.timeline_rounded, color: cyan, size: 19),
              const SizedBox(width: 9),
              const Text(
                'Ride progress',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          ...List.generate(4, (index) {
            final completed = index < currentStep ||
                (currentStep == 3 && index == 3);
            final active = index == currentStep && currentStep != 3;

            final color = completed
                ? Colors.greenAccent
                : active
                    ? cyan
                    : Colors.white24;

            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 25,
                    child: Column(
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: color.withValues(alpha: 0.12),
                            border: Border.all(color: color, width: 1.5),
                          ),
                          child: Icon(
                            completed ? Icons.check : Icons.circle,
                            color: color,
                            size: completed ? 14 : 7,
                          ),
                        ),
                        if (index != 3)
                          Expanded(
                            child: Container(
                              width: 2,
                              margin: const EdgeInsets.symmetric(vertical: 3),
                              color: completed
                                  ? Colors.greenAccent.withValues(alpha: 0.5)
                                  : Colors.white12,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 17),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            titles[index],
                            style: TextStyle(
                              color: completed || active
                                  ? Colors.white
                                  : Colors.white54,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            descriptions[index],
                            style: TextStyle(
                              color: mutedColor,
                              fontSize: 10,
                            ),
                          ),
                          if (active)
                            Padding(
                              padding: const EdgeInsets.only(top: 5),
                              child: Text(
                                'CURRENT STAGE',
                                style: TextStyle(
                                  color: cyan,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _messagePanel(String message, IconData icon, Color color) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: cyan, size: 18),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: mutedColor,
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  ButtonStyle _primaryButtonStyle(Color color) {
    return ElevatedButton.styleFrom(
      backgroundColor: color,
      foregroundColor: Colors.white,
      minimumSize: const Size(double.infinity, 46),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
      ),
    );
  }

  Widget _buildReviewButton(RideRequest request) {
    final driverId = request.driverId;

    if (driverId == null || driverId.isEmpty) {
      return const SizedBox.shrink();
    }

    return FutureBuilder<bool>(
      future: _reviewService.hasReviewed(
        rideId: request.rideId,
        revieweeId: driverId,
      ),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(10),
            child: Center(
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }

        final reviewed = snapshot.data == true;

        return OutlinedButton.icon(
          onPressed: reviewed ? null : () => _openDriverReview(request),
          icon: Icon(
            reviewed ? Icons.check_circle_outline : Icons.star_outline,
          ),
          label: Text(reviewed ? 'Driver Reviewed' : 'Review Driver'),
          style: OutlinedButton.styleFrom(
            foregroundColor:
                reviewed ? Colors.greenAccent : Colors.amberAccent,
            disabledForegroundColor: Colors.greenAccent,
            minimumSize: const Size(double.infinity, 45),
            side: BorderSide(
              color: reviewed ? Colors.greenAccent : Colors.amberAccent,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
            ),
          ),
        );
      },
    );
  }

  Widget _buildRequestCard(RideRequest request) {
    final requestStatus = _requestStatus(request);
    final rideStatus = _rideStatus(request);

    final canOpenMap = requestStatus == 'accepted' &&
        rideStatus != 'cancelled' &&
        rideStatus != 'completed';

    final canChat =
        requestStatus == 'accepted' && rideStatus != 'cancelled';

    final canCancel =
        requestStatus == 'pending' || requestStatus == 'accepted';

    final isCompleted =
        requestStatus == 'accepted' && rideStatus == 'completed';

    final statusColor = _statusColor(
      requestStatus == 'accepted' && rideStatus == 'in_progress'
          ? 'in_progress'
          : requestStatus == 'accepted' && rideStatus == 'completed'
              ? 'completed'
              : requestStatus,
    );

    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: statusColor.withValues(alpha: 0.17),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 13,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(19),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: cyan.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.directions_car_rounded,
                    color: cyan,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Ride booking',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        request.driverName ?? 'Driver details unavailable',
                        style: TextStyle(
                          color: mutedColor,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: statusColor.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      _statusText(request),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (request.pickupLocation != null ||
                request.destination != null)
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    if (request.pickupLocation != null)
                      _routePoint(
                        Icons.trip_origin,
                        'PICKUP',
                        request.pickupLocation!,
                        cyan,
                      ),
                    if (request.pickupLocation != null &&
                        request.destination != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            width: 2,
                            height: 15,
                            color: Colors.white24,
                          ),
                        ),
                      ),
                    if (request.destination != null)
                      _routePoint(
                        Icons.location_on_rounded,
                        'DESTINATION',
                        request.destination!,
                        purple,
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 13),
            Row(
              children: [
                Expanded(
                  child: _smallInfo(
                    Icons.event_seat_outlined,
                    'Seats',
                    '${request.seatsRequested}',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _smallInfo(
                    Icons.calendar_month_outlined,
                    'Departure',
                    _formatDateTime(request.departureTime),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            _infoRow(
              Icons.access_time_rounded,
              'Request sent',
              _formatDateTime(request.createdAt),
            ),
            if (request.message != null &&
                request.message!.trim().isNotEmpty)
              _infoRow(
                Icons.message_outlined,
                'Your message',
                request.message!,
              ),
            const SizedBox(height: 12),
            _buildTimeline(request),
            const SizedBox(height: 15),
            if (canOpenMap) ...[
              ElevatedButton.icon(
                onPressed: () => _openLiveMap(request),
                icon: const Icon(Icons.map_outlined),
                label: const Text('Track Driver Live'),
                style: _primaryButtonStyle(cyan),
              ),
              const SizedBox(height: 9),
            ],
            if (canChat) ...[
              ElevatedButton.icon(
                onPressed: () => _openDriverChat(request),
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('Chat with Driver'),
                style: _primaryButtonStyle(purple),
              ),
              const SizedBox(height: 9),
            ],
            if (canCancel)
              OutlinedButton.icon(
                onPressed: () => _cancelRequest(request),
                icon: const Icon(Icons.close_rounded),
                label: const Text('Cancel Request'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                  minimumSize: const Size(double.infinity, 45),
                  side: BorderSide(
                    color: Colors.redAccent.withValues(alpha: 0.5),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
              ),
            if (isCompleted) ...[
              _messagePanel(
                'Your ride has been completed. You can now review your driver.',
                Icons.check_circle_outline,
                Colors.greenAccent,
              ),
              const SizedBox(height: 10),
              _buildReviewButton(request),
            ],
          ],
        ),
      ),
    );
  }

  Widget _routePoint(
    IconData icon,
    String label,
    String location,
    Color color,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 19),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: mutedColor,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                location,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _smallInfo(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: background.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: cyan, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: mutedColor,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 30,
          vertical: 40,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                color: cyan.withValues(alpha: 0.10),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.directions_car_outlined,
                color: cyan,
                size: 43,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              _selectedFilter == 'All'
                  ? 'No ride requests yet'
                  : 'No $_selectedFilter requests',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 19,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _selectedFilter == 'All'
                  ? 'When you request a ride, your bookings and driver updates will appear here.'
                  : 'There are no requests in this category right now.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: mutedColor,
                height: 1.5,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: () {
                setState(() => _selectedFilter = 'All');
                _loadRequests();
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Show all requests'),
              style: OutlinedButton.styleFrom(
                foregroundColor: cyan,
                side: BorderSide(color: cyan),
                minimumSize: const Size(180, 45),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              color: Colors.redAccent,
              size: 48,
            ),
            const SizedBox(height: 15),
            const Text(
              'Could not load ride requests',
              style: TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 9),
            Text(
              _error ?? 'Something went wrong.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: mutedColor,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _loadRequests,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
              style: _primaryButtonStyle(cyan),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPageContent(
    double availableWidth,
    List<RideRequest> filtered,
  ) {
    final contentWidth = availableWidth > 1450 ? 1450.0 : availableWidth;
    final twoColumns = contentWidth >= 1050;
    final cardWidth = twoColumns
        ? (contentWidth - 18) / 2
        : contentWidth;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1450),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: availableWidth < 650 ? 16 : 28,
            vertical: 22,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSummary(),
              _buildFilters(),
              const SizedBox(height: 25),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _selectedFilter == 'All'
                          ? 'Your bookings'
                          : '$_selectedFilter bookings',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 19,
                      ),
                    ),
                  ),
                  Text(
                    '${filtered.length} found',
                    style: TextStyle(
                      color: mutedColor,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 17),
              if (filtered.isEmpty)
                SizedBox(
                  height: 350,
                  child: _buildEmptyState(),
                )
              else
                Wrap(
                  spacing: 18,
                  runSpacing: 18,
                  children: filtered.map((request) {
                    return SizedBox(
                      width: cardWidth,
                      child: _buildRequestCard(request),
                    );
                  }).toList(),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredRequests;

    return Scaffold(
      backgroundColor: pageBackground,
      appBar: AppBar(
        backgroundColor: pageBackground,
        elevation: 0,
        centerTitle: false,
        title: const Text(
          'My Ride Requests',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 19,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh requests',
            onPressed: () => _loadRequests(),
            icon: Icon(Icons.refresh_rounded, color: cyan),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? Center(
                child: CircularProgressIndicator(color: cyan),
              )
            : _error != null
                ? _buildErrorState()
                : LayoutBuilder(
                    builder: (context, constraints) {
                      return RefreshIndicator(
                        color: cyan,
                        onRefresh: _loadRequests,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.only(bottom: 35),
                          children: [
                            _buildPageContent(
                              constraints.maxWidth,
                              filtered,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
