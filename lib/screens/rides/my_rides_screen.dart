
import 'package:flutter/material.dart';

import '../../models/ride.dart';
import '../../services/ride_service.dart';
import '../../services/review_service.dart';
import '../../theme/app_theme.dart';
import '../chat/chat_screen.dart';
import '../profile/review_screen.dart';
import 'publish_ride_screen.dart';
import 'ride_tracking_screen.dart';

class MyRidesScreen extends StatefulWidget {
  const MyRidesScreen({super.key});

  @override
  State<MyRidesScreen> createState() => _MyRidesScreenState();
}

class _MyRidesScreenState extends State<MyRidesScreen>
    with SingleTickerProviderStateMixin {
  final RideService _rideService = RideService();
  final ReviewService _reviewService = ReviewService();

  late TabController _tabController;

  bool _isLoading = true;
  String? _errorMessage;

  List<Map<String, dynamic>> _rides = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadRides();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadRides() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await _rideService.getMyRidesWithStops();

      if (!mounted) return;

      setState(() {
        _rides = response;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _errorMessage = error.toString();
        _isLoading = false;
      });
    }
  }

  List<Map<String, dynamic>> _ridesForTab(int index) {
    if (index == 1) {
      return _rides
          .where((ride) => ride['status'] == 'completed')
          .toList();
    }

    if (index == 2) {
      return _rides
          .where((ride) => ride['status'] == 'cancelled')
          .toList();
    }

    return _rides
        .where(
          (ride) =>
              ride['status'] != 'completed' &&
              ride['status'] != 'cancelled',
        )
        .toList();
  }

  Future<void> _cancelRide(Ride ride) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppTheme.card,
          title: const Text(
            'Cancel Ride?',
            style: TextStyle(color: AppTheme.textPrimary),
          ),
          content: const Text(
            'Are you sure you want to cancel this ride?',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep Ride'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white,
              ),
              child: const Text('Cancel Ride'),
            ),
          ],
        );
      },
    );

    if (confirm != true || !mounted) return;

    try {
      await _rideService.updateRideStatus(
        rideId: ride.id,
        status: 'cancelled',
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ride cancelled successfully.'),
        ),
      );

      await _loadRides();
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Cancellation failed: $error'),
        ),
      );
    }
  }

  void _openLiveMap(Ride ride) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RideTrackingScreen(
          rideId: ride.id,
          isDriver: true,
        ),
      ),
    ).then((_) {
      if (mounted) _loadRides();
    });
  }

  void _openPublishRide() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const PublishRideScreen(),
      ),
    ).then((_) {
      if (mounted) _loadRides();
    });
  }

  Map<String, dynamic> _getPassengerProfile(
    Map<String, dynamic> passenger,
  ) {
    final profileData = passenger['profiles'];

    if (profileData is Map) {
      return Map<String, dynamic>.from(profileData);
    }

    if (profileData is List && profileData.isNotEmpty) {
      return Map<String, dynamic>.from(profileData.first);
    }

    return {};
  }

  void _openPassengerChat({
    required String rideId,
    required String passengerId,
    required String passengerName,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          rideId: rideId,
          passengerId: passengerId,
          otherUserName: passengerName,
        ),
      ),
    );
  }

  Future<void> _openPassengerChats(Ride ride) async {
    try {
      final passengers =
          await _rideService.getAcceptedPassengers(ride.id);

      if (!mounted) return;

      if (passengers.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No accepted passengers found for this ride.',
            ),
          ),
        );
        return;
      }

      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: AppTheme.card,
        isScrollControlled: true,
        builder: (sheetContext) {
          return SafeArea(
            child: FractionallySizedBox(
              heightFactor: 0.72,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.groups_outlined,
                          color: AppTheme.cyan,
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Chat with Passengers',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: const Icon(
                            Icons.close,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(color: Colors.white12, height: 1),
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: passengers.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final passenger = passengers[index];
                        final profile =
                            _getPassengerProfile(passenger);

                        final passengerId =
                            passenger['passenger_id']?.toString() ??
                                profile['id']?.toString() ??
                                '';

                        final passengerName =
                            profile['full_name']?.toString() ??
                                'Student';

                        if (passengerId.isEmpty) {
                          return const ListTile(
                            leading: Icon(
                              Icons.person_outline,
                              color: AppTheme.cyan,
                            ),
                            title: Text(
                              'Passenger information unavailable',
                              style: TextStyle(
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          );
                        }

                        return Container(
                          decoration: BoxDecoration(
                            color: AppTheme.background,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 5,
                            ),
                            leading: const CircleAvatar(
                              backgroundColor: Color(0xFF29243A),
                              child: Icon(
                                Icons.person,
                                color: AppTheme.cyan,
                              ),
                            ),
                            title: Text(
                              passengerName,
                              style: const TextStyle(
                                color: AppTheme.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: const Text(
                              'Accepted passenger',
                              style: TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                            trailing: const Icon(
                              Icons.chat_bubble_outline,
                              color: AppTheme.cyan,
                            ),
                            onTap: () {
                              Navigator.pop(sheetContext);
                              _openPassengerChat(
                                rideId: ride.id,
                                passengerId: passengerId,
                                passengerName: passengerName,
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not load passengers: $error'),
        ),
      );
    }
  }

  Future<void> _reviewPassengers(Ride ride) async {
    try {
      final passengers =
          await _rideService.getAcceptedPassengers(ride.id);

      if (!mounted) return;

      if (passengers.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No accepted passengers found for this ride.',
            ),
          ),
        );
        return;
      }

      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: AppTheme.card,
        isScrollControlled: true,
        builder: (sheetContext) {
          return SafeArea(
            child: FractionallySizedBox(
              heightFactor: 0.75,
              child: ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.star_outline,
                        color: AppTheme.cyan,
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Review Passengers',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: const Icon(
                          Icons.close,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ...passengers.map((passenger) {
                    final profile =
                        _getPassengerProfile(passenger);

                    final passengerId =
                        passenger['passenger_id']?.toString() ??
                            profile['id']?.toString() ??
                            '';

                    final passengerName =
                        profile['full_name']?.toString() ??
                            'Student';

                    if (passengerId.isEmpty) {
                      return const ListTile(
                        title: Text(
                          'Passenger information unavailable',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      );
                    }

                    return FutureBuilder<bool>(
                      future: _reviewService.hasReviewed(
                        rideId: ride.id,
                        revieweeId: passengerId,
                      ),
                      builder: (context, snapshot) {
                        final isWaiting =
                            snapshot.connectionState ==
                                ConnectionState.waiting;

                        final hasReviewed = snapshot.data == true;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: AppTheme.background,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: ListTile(
                            leading: const CircleAvatar(
                              backgroundColor: Color(0xFF29243A),
                              child: Icon(
                                Icons.person,
                                color: AppTheme.cyan,
                              ),
                            ),
                            title: Text(
                              passengerName,
                              style: const TextStyle(
                                color: AppTheme.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              snapshot.hasError
                                  ? 'Could not check review status'
                                  : hasReviewed
                                      ? 'Already reviewed'
                                      : 'Accepted passenger',
                              style: const TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                            trailing: isWaiting
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppTheme.cyan,
                                    ),
                                  )
                                : Icon(
                                    hasReviewed
                                        ? Icons.check_circle
                                        : Icons.star,
                                    color: hasReviewed
                                        ? Colors.green
                                        : AppTheme.cyan,
                                  ),
                            onTap: isWaiting ||
                                    hasReviewed ||
                                    snapshot.hasError
                                ? null
                                : () async {
                                    Navigator.pop(sheetContext);

                                    final result =
                                        await Navigator.push<bool>(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => ReviewScreen(
                                          rideId: ride.id,
                                          revieweeId: passengerId,
                                          revieweeName: passengerName,
                                        ),
                                      ),
                                    );

                                    if (result == true && mounted) {
                                      _reviewPassengers(ride);
                                    }
                                  },
                          ),
                        );
                      },
                    );
                  }),
                ],
              ),
            ),
          );
        },
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not load passengers: $error'),
        ),
      );
    }
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String _formatTime(DateTime date) {
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';

    return '$hour:$minute $period';
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return Colors.greenAccent;
      case 'cancelled':
        return Colors.redAccent;
      case 'in_progress':
        return Colors.orangeAccent;
      default:
        return AppTheme.cyan;
    }
  }

  String _statusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return 'Completed';
      case 'cancelled':
        return 'Cancelled';
      case 'scheduled':
        return 'Scheduled';
      case 'in_progress':
        return 'In Progress';
      default:
        return status.isEmpty ? 'Scheduled' : status;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'My Rides',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh rides',
            onPressed: _isLoading ? null : _loadRides,
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 8),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppTheme.cyan,
          indicatorWeight: 3,
          labelColor: AppTheme.cyan,
          unselectedLabelColor: AppTheme.textSecondary,
          labelStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
          tabs: const [
            Tab(text: 'Upcoming'),
            Tab(text: 'Completed'),
            Tab(text: 'Cancelled'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openPublishRide,
        backgroundColor: AppTheme.cyan,
        foregroundColor: Colors.black,
        icon: const Icon(Icons.add),
        label: const Text(
          'Publish Ride',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          color: AppTheme.cyan,
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline,
                  color: Colors.redAccent,
                  size: 48,
                ),
                const SizedBox(height: 14),
                const Text(
                  'Could Not Load Rides',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: _loadRides,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try Again'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 1000;

        return TabBarView(
          controller: _tabController,
          children: List.generate(3, (index) {
            final rides = _ridesForTab(index);

            if (rides.isEmpty) {
              return _emptyState(index);
            }

            return RefreshIndicator(
              color: AppTheme.cyan,
              onRefresh: _loadRides,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  isDesktop ? 28 : 14,
                  22,
                  isDesktop ? 28 : 14,
                  110,
                ),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 1450,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildTabHeading(index, rides.length),
                          const SizedBox(height: 20),
                          LayoutBuilder(
                            builder: (context, cardConstraints) {
                              final twoColumns =
                                  cardConstraints.maxWidth >= 950;

                              final cardWidth = twoColumns
                                  ? (cardConstraints.maxWidth - 20) / 2
                                  : cardConstraints.maxWidth;

                              return Wrap(
                                spacing: 20,
                                runSpacing: 20,
                                children: rides.map((rideData) {
                                  return SizedBox(
                                    width: cardWidth,
                                    child: _rideCard(rideData),
                                  );
                                }).toList(),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        );
      },
    );
  }

  Widget _buildTabHeading(int index, int count) {
    const titles = [
      'Upcoming rides',
      'Completed rides',
      'Cancelled rides',
    ];

    const descriptions = [
      'Manage your scheduled trips and passenger bookings.',
      'Review your previous trips and passenger feedback.',
      'View your cancelled ride history.',
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppTheme.cyan.withValues(alpha: 0.12),
            AppTheme.purple.withValues(alpha: 0.10),
            AppTheme.card,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppTheme.cyan.withValues(alpha: 0.18),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppTheme.cyan.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(
              Icons.directions_car_rounded,
              color: AppTheme.cyan,
              size: 28,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titles[index],
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  descriptions[index],
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 15,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: AppTheme.background,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Column(
              children: [
                Text(
                  '$count',
                  style: const TextStyle(
                    color: AppTheme.cyan,
                    fontWeight: FontWeight.w800,
                    fontSize: 21,
                  ),
                ),
                const Text(
                  'RIDES',
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(int index) {
    const messages = [
      'Your upcoming published rides will appear here.',
      'Your completed rides will be saved here.',
      'Your cancelled rides will appear here.',
    ];

    return RefreshIndicator(
      color: AppTheme.cyan,
      onRefresh: _loadRides,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        children: [
          const SizedBox(height: 85),
          Icon(
            Icons.directions_car_outlined,
            size: 72,
            color: AppTheme.cyan.withValues(alpha: 0.7),
          ),
          const SizedBox(height: 20),
          const Text(
            'No Rides Found',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 9),
          Text(
            messages[index],
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              height: 1.5,
            ),
          ),
          if (index == 0) ...[
            const SizedBox(height: 24),
            Center(
              child: ElevatedButton.icon(
                onPressed: _openPublishRide,
                icon: const Icon(Icons.add),
                label: const Text('Publish Your First Ride'),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(220, 48),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _rideCard(Map<String, dynamic> rideData) {
    final ride = Ride.fromJson(rideData);
    final stops = _getStops(rideData);

    final canCancel =
        ride.status != 'completed' && ride.status != 'cancelled';

    final canOpenMap =
        ride.status == 'scheduled' || ride.status == 'in_progress';

    final canChat = ride.status != 'cancelled';

    return Card(
      color: AppTheme.card,
      margin: EdgeInsets.zero,
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: AppTheme.cyan.withValues(alpha: 0.18),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: AppTheme.cyan.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(
                    Icons.route,
                    color: AppTheme.cyan,
                  ),
                ),
                const SizedBox(width: 13),
                const Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Published Ride',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Your ride details',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: _statusBadge(ride.status),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 13,
              ),
              decoration: BoxDecoration(
                color: AppTheme.background,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_month_outlined,
                    color: AppTheme.purple,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _formatDate(ride.departureTime.toLocal()),
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.access_time,
                    color: AppTheme.cyan,
                    size: 18,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    _formatTime(ride.departureTime.toLocal()),
                    style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'YOUR ROUTE',
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 1.2,
                fontWeight: FontWeight.bold,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 15),
            if (stops.isEmpty)
              _fallbackRoute(ride)
            else
              ...List.generate(stops.length, (index) {
                return _stopTile(
                  stops[index],
                  index == stops.length - 1,
                );
              }),
            const SizedBox(height: 8),
            const Divider(color: Colors.white12),
            const SizedBox(height: 15),
            Row(
              children: [
                Expanded(
                  child: _infoItem(
                    Icons.event_seat_outlined,
                    '${ride.availableSeats}',
                    'Seats available',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _infoItem(
                    Icons.payments_outlined,
                    'PKR ${ride.farePerSeat.toStringAsFixed(0)}',
                    'Fare per seat',
                  ),
                ),
              ],
            ),
            if (ride.notes != null &&
                ride.notes!.trim().isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: AppTheme.background,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.notes,
                      color: AppTheme.purple,
                      size: 19,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        ride.notes!,
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (canChat) ...[
              const SizedBox(height: 18),
              _actionButton(
                label: 'Chat with Passengers',
                icon: Icons.chat_bubble_outline,
                color: AppTheme.purple,
                foreground: Colors.white,
                onPressed: () => _openPassengerChats(ride),
              ),
            ],
            if (canOpenMap) ...[
              const SizedBox(height: 10),
              _actionButton(
                label: 'Open Live Map',
                icon: Icons.map_outlined,
                color: AppTheme.cyan,
                foreground: Colors.black,
                onPressed: () => _openLiveMap(ride),
              ),
            ],
            if (ride.status == 'completed') ...[
              const SizedBox(height: 10),
              _actionButton(
                label: 'Review Passengers',
                icon: Icons.star_outline,
                color: AppTheme.purple,
                foreground: Colors.white,
                onPressed: () => _reviewPassengers(ride),
              ),
            ],
            if (canCancel) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _cancelRide(ride),
                  icon: const Icon(
                    Icons.cancel_outlined,
                    color: Colors.redAccent,
                  ),
                  label: const Text(
                    'Cancel Ride',
                    style: TextStyle(
                      color: Colors.redAccent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    side: const BorderSide(
                      color: Colors.redAccent,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _actionButton({
    required String label,
    required IconData icon,
    required Color color,
    required Color foreground,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 19),
        label: Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: foreground,
          minimumSize: const Size.fromHeight(48),
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  List<Map<String, dynamic>> _getStops(
    Map<String, dynamic> rideData,
  ) {
    final rawStops = rideData['ride_stops'];

    if (rawStops is! List) return [];

    final stops = rawStops
        .map(
          (item) => Map<String, dynamic>.from(item as Map),
        )
        .toList();

    stops.sort((a, b) {
      final first = (a['stop_order'] as num?)?.toInt() ?? 0;
      final second = (b['stop_order'] as num?)?.toInt() ?? 0;

      return first.compareTo(second);
    });

    return stops;
  }

  Widget _stopTile(
    Map<String, dynamic> stop,
    bool isLast,
  ) {
    final locationData = stop['locations'];

    Map<String, dynamic>? location;

    if (locationData is Map) {
      location = Map<String, dynamic>.from(locationData);
    } else if (locationData is List && locationData.isNotEmpty) {
      location = Map<String, dynamic>.from(locationData.first);
    }

    final name =
        location?['name']?.toString() ?? 'Unknown location';
    final city = location?['city']?.toString() ?? '';
    final stopType = stop['stop_type']?.toString() ?? 'stop';

    final scheduledAt = DateTime.tryParse(
      stop['scheduled_at']?.toString() ?? '',
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 25,
          child: Column(
            children: [
              Icon(
                stopType == 'pickup'
                    ? Icons.trip_origin
                    : Icons.location_on,
                size: 20,
                color: stopType == 'pickup'
                    ? AppTheme.cyan
                    : AppTheme.purple,
              ),
              if (!isLast)
                Container(
                  width: 2,
                  height: 42,
                  color: AppTheme.cyan.withValues(alpha: 0.3),
                ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
                if (city.isNotEmpty)
                  Text(
                    city,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                Text(
                  stopType == 'pickup' ? 'Pickup' : 'Drop-off',
                  style: TextStyle(
                    fontSize: 12,
                    color: stopType == 'pickup'
                        ? AppTheme.cyan
                        : AppTheme.purple,
                  ),
                ),
                if (scheduledAt != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      '${_formatDate(scheduledAt.toLocal())} • '
                      '${_formatTime(scheduledAt.toLocal())}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _fallbackRoute(Ride ride) {
    return Column(
      children: [
        _routePoint(
          ride.pickupLocation,
          'Pickup',
          Icons.trip_origin,
          AppTheme.cyan,
        ),
        _routePoint(
          ride.destination,
          'Destination',
          Icons.location_on,
          AppTheme.purple,
        ),
      ],
    );
  }

  Widget _routePoint(
    String location,
    String label,
    IconData icon,
    Color color,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  location,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusBadge(String status) {
    final color = _statusColor(status);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: color.withValues(alpha: 0.5),
        ),
      ),
      child: Text(
        _statusLabel(status),
        textAlign: TextAlign.center,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _infoItem(
    IconData icon,
    String value,
    String label,
  ) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: AppTheme.purple,
            size: 21,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
