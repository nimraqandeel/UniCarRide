
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/location.dart';
import '../../services/ride_service.dart';
import '../../services/ride_request_service.dart';
import '../../theme/app_theme.dart';
import 'location_picker_screen.dart';

class FindRideScreen extends StatefulWidget {
  const FindRideScreen({super.key});

  @override
  State<FindRideScreen> createState() => _FindRideScreenState();
}

class _FindRideScreenState extends State<FindRideScreen> {
  final SupabaseClient _client = Supabase.instance.client;
  final RideService _rideService = RideService();
  final RideRequestService _requestService = RideRequestService();

  List<Map<String, dynamic>> _results = [];
  final Set<String> _requestingRideIds = {};

  RideLocation? _pickup;
  RideLocation? _destination;
  DateTime? _travelDate;

  bool _searching = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _searchRides();
  }

  // ============================================================
  // LOCATION PICKER
  // ============================================================

  Future<void> _chooseLocation(bool isPickup) async {
    final selected = await Navigator.push<RideLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => const LocationPickerScreen(),
      ),
    );

    if (!mounted || selected == null) return;

    final otherLocation = isPickup ? _destination : _pickup;

    if (otherLocation?.id == selected.id) {
      _showMessage('Pickup and destination cannot be the same.');
      return;
    }

    setState(() {
      if (isPickup) {
        _pickup = selected;
      } else {
        _destination = selected;
      }
    });

    await _searchRides();
  }

  void _clearLocation(bool isPickup) {
    setState(() {
      if (isPickup) {
        _pickup = null;
      } else {
        _destination = null;
      }
    });

    _searchRides();
  }

  // ============================================================
  // DATE PICKER
  // ============================================================

  Future<void> _chooseDate() async {
    final now = DateTime.now();

    final selected = await showDatePicker(
      context: context,
      initialDate: _travelDate ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 1),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppTheme.cyan,
              surface: AppTheme.card,
              onSurface: AppTheme.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (selected != null && mounted) {
      setState(() {
        _travelDate = selected;
      });

      await _searchRides();
    }
  }

  void _clearDate() {
    setState(() {
      _travelDate = null;
    });

    _searchRides();
  }

  // ============================================================
  // SEARCH RIDES
  // ============================================================

  Future<void> _searchRides() async {
    if (_pickup != null &&
        _destination != null &&
        _pickup!.id == _destination!.id) {
      _showMessage('Pickup and destination cannot be the same.');
      return;
    }

    setState(() {
      _searching = true;
      _error = null;
    });

    try {
      final rides = await _rideService.searchAvailableRides();
      final now = DateTime.now();

      final List<Map<String, dynamic>> matches = [];

      for (final ride in rides) {
        final seats =
            (ride['available_seats'] as num?)?.toInt() ?? 0;

        if (seats < 1) continue;

        if (ride['status']?.toString() != 'scheduled') {
          continue;
        }

        final stops = _sortedStops(ride['ride_stops']);

        if (stops.isEmpty) continue;

        final pickupStops = <Map<String, dynamic>>[];
        final dropoffStops = <Map<String, dynamic>>[];

        for (final stop in stops) {
          final type = stop['stop_type']?.toString();

          if (type == 'pickup') {
            pickupStops.add(stop);
          } else if (type == 'dropoff') {
            dropoffStops.add(stop);
          }
        }

        if (pickupStops.isEmpty || dropoffStops.isEmpty) {
          continue;
        }

        Map<String, dynamic>? selectedPickup;

        if (_pickup != null) {
          for (final stop in pickupStops) {
            final location = _locationFromStop(stop);

            if (location?['id']?.toString() == _pickup!.id) {
              selectedPickup = stop;
              break;
            }
          }
        } else {
          selectedPickup = pickupStops.first;
        }

        if (selectedPickup == null) continue;

        final pickupIndex = stops.indexOf(selectedPickup);

        Map<String, dynamic>? selectedDestination;

        if (_destination != null) {
          for (final stop in dropoffStops) {
            final location = _locationFromStop(stop);

            if (location?['id']?.toString() == _destination!.id) {
              final index = stops.indexOf(stop);

              if (index > pickupIndex) {
                selectedDestination = stop;
                break;
              }
            }
          }
        } else {
          for (final stop in dropoffStops) {
            final index = stops.indexOf(stop);

            if (index > pickupIndex) {
              selectedDestination = stop;
            }
          }
        }

        if (selectedDestination == null) continue;

        final pickupTime = DateTime.tryParse(
          selectedPickup['scheduled_at']?.toString() ?? '',
        );

        if (pickupTime == null) continue;

        final localPickupTime = pickupTime.toLocal();

        if (!localPickupTime.isAfter(now)) continue;

        if (_travelDate != null) {
          if (localPickupTime.year != _travelDate!.year ||
              localPickupTime.month != _travelDate!.month ||
              localPickupTime.day != _travelDate!.day) {
            continue;
          }
        }

        matches.add(ride);
      }

      matches.sort((a, b) {
        final aStops = _sortedStops(a['ride_stops']);
        final bStops = _sortedStops(b['ride_stops']);

        final aPickup = _getDefaultPickup(aStops);
        final bPickup = _getDefaultPickup(bStops);

        final aTime = DateTime.tryParse(
          aPickup?['scheduled_at']?.toString() ?? '',
        );

        final bTime = DateTime.tryParse(
          bPickup?['scheduled_at']?.toString() ?? '',
        );

        if (aTime == null && bTime == null) return 0;
        if (aTime == null) return 1;
        if (bTime == null) return -1;

        return aTime.compareTo(bTime);
      });

      if (!mounted) return;

      setState(() {
        _results = matches;
        _searching = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _error = error.toString();
        _searching = false;
        _results = [];
      });
    }
  }

  // ============================================================
  // REQUEST RIDE
  // ============================================================

  Future<void> _requestRide(Map<String, dynamic> ride) async {
    final rideId = ride['id'].toString();

    final availableSeats =
        (ride['available_seats'] as num?)?.toInt() ?? 0;

    if (availableSeats < 1) {
      _showMessage('No seats are available.');
      return;
    }

    final controller = TextEditingController();

    int selectedSeats = 1;
    final maxSeats = availableSeats > 4 ? 4 : availableSeats;

    final requestDetails = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, updateDialog) {
            return AlertDialog(
              backgroundColor: AppTheme.card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
              ),
              title: const Row(
                children: [
                  Icon(
                    Icons.directions_car_rounded,
                    color: AppTheme.cyan,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Request This Ride',
                      style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'How many seats do you need?',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      initialValue: selectedSeats,
                      dropdownColor: AppTheme.card,
                      decoration: InputDecoration(
                        labelText: 'Number of seats',
                        filled: true,
                        fillColor: AppTheme.background,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      items: List.generate(
                        maxSeats,
                        (index) => DropdownMenuItem(
                          value: index + 1,
                          child: Text('${index + 1} seat(s)'),
                        ),
                      ),
                      onChanged: (value) {
                        if (value != null) {
                          updateDialog(() {
                            selectedSeats = value;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Message to driver (optional)',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: controller,
                      maxLines: 3,
                      maxLength: 300,
                      decoration: InputDecoration(
                        hintText: 'Write a short message...',
                        filled: true,
                        fillColor: AppTheme.background,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                  },
                  child: const Text('Cancel'),
                ),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(
                      dialogContext,
                      {
                        'seats': selectedSeats,
                        'message': controller.text.trim(),
                      },
                    );
                  },
                  icon: const Icon(Icons.send_rounded, size: 17),
                  label: const Text('Send Request'),
                ),
              ],
            );
          },
        );
      },
    );

    controller.dispose();

    if (requestDetails == null || !mounted) return;

    setState(() {
      _requestingRideIds.add(rideId);
    });

    try {
      await _requestService.requestRide(
        rideId: rideId,
        seatsRequested: requestDetails['seats'] as int,
        message: (requestDetails['message'] as String).isEmpty
            ? null
            : requestDetails['message'] as String,
      );

      if (!mounted) return;

      _showMessage('Ride request sent successfully!');
      await _searchRides();
    } catch (error) {
      if (!mounted) return;
      _showMessage('Could not send request: $error');
    } finally {
      if (mounted) {
        setState(() {
          _requestingRideIds.remove(rideId);
        });
      }
    }
  }

  // ============================================================
  // STOP HELPERS
  // ============================================================

  List<Map<String, dynamic>> _sortedStops(dynamic rawStops) {
    if (rawStops is! List) return [];

    final stops = rawStops
        .where((item) => item is Map)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();

    stops.sort((a, b) {
      final first = (a['stop_order'] as num?)?.toInt() ?? 0;
      final second = (b['stop_order'] as num?)?.toInt() ?? 0;

      return first.compareTo(second);
    });

    return stops;
  }

  Map<String, dynamic>? _locationFromStop(
    Map<String, dynamic> stop,
  ) {
    final location = stop['locations'];

    if (location is Map) {
      return Map<String, dynamic>.from(location);
    }

    if (location is List && location.isNotEmpty) {
      if (location.first is Map) {
        return Map<String, dynamic>.from(location.first);
      }
    }

    return null;
  }

  Map<String, dynamic>? _getDefaultPickup(
    List<Map<String, dynamic>> stops,
  ) {
    for (final stop in stops) {
      if (stop['stop_type'] == 'pickup') {
        return stop;
      }
    }

    return null;
  }

  Map<String, dynamic>? _getCardPickup(
    List<Map<String, dynamic>> stops,
  ) {
    if (_pickup != null) {
      for (final stop in stops) {
        final location = _locationFromStop(stop);

        if (stop['stop_type'] == 'pickup' &&
            location?['id']?.toString() == _pickup!.id) {
          return stop;
        }
      }
    }

    return _getDefaultPickup(stops);
  }

  Map<String, dynamic>? _getCardDestination(
    List<Map<String, dynamic>> stops,
    Map<String, dynamic>? pickupStop,
  ) {
    if (pickupStop == null) return null;

    final pickupIndex = stops.indexOf(pickupStop);

    if (_destination != null) {
      for (final stop in stops) {
        final location = _locationFromStop(stop);

        if (stop['stop_type'] == 'dropoff' &&
            location?['id']?.toString() == _destination!.id &&
            stops.indexOf(stop) > pickupIndex) {
          return stop;
        }
      }
    }

    Map<String, dynamic>? lastDestination;

    for (final stop in stops) {
      if (stop['stop_type'] == 'dropoff' &&
          stops.indexOf(stop) > pickupIndex) {
        lastDestination = stop;
      }
    }

    return lastDestination;
  }

  // ============================================================
  // FORMATTING
  // ============================================================

  String _formatDate(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String _formatTime(DateTime date) {
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';

    return '$hour:$minute $period';
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppTheme.card,
      ),
    );
  }

  // ============================================================
  // REUSABLE SECTION HEADING
  // ============================================================

  Widget _sectionHeading(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppTheme.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          subtitle,
          style: const TextStyle(
            color: AppTheme.textSecondary,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // LOCATION SELECTOR
  // ============================================================

  Widget _locationSelector({
    required String label,
    required IconData icon,
    required bool isPickup,
    required Color iconColor,
  }) {
    final selected = isPickup ? _pickup : _destination;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: iconColor),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
            if (selected != null)
              const Icon(
                Icons.check_circle_rounded,
                size: 18,
                color: AppTheme.cyan,
              ),
          ],
        ),
        const SizedBox(height: 9),
        InkWell(
          onTap: () => _chooseLocation(isPickup),
          borderRadius: BorderRadius.circular(15),
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 66),
            padding: const EdgeInsets.symmetric(
              horizontal: 13,
              vertical: 12,
            ),
            decoration: BoxDecoration(
              color: AppTheme.background,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: selected == null
                    ? AppTheme.border
                    : iconColor.withValues(alpha: 0.65),
              ),
            ),
            child: Row(
              children: [
                Container(
                  height: 40,
                  width: 40,
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.map_outlined,
                    color: iconColor,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        selected?.name ?? 'Select location on map',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: selected == null
                              ? AppTheme.textSecondary
                              : AppTheme.textPrimary,
                          fontSize: 13,
                          fontWeight: selected == null
                              ? FontWeight.normal
                              : FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        selected?.city ?? 'Tap to open map and choose',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected != null)
                  IconButton(
                    tooltip: 'Clear location',
                    onPressed: () => _clearLocation(isPickup),
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppTheme.textSecondary,
                      size: 19,
                    ),
                  )
                else
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppTheme.textSecondary,
                    size: 23,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // MAIN SCREEN
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF666F9A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF666F9A),
        elevation: 0,
        titleSpacing: 28,
        toolbarHeight: 76,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Find a Ride',
              style: TextStyle(
                color: AppTheme.textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 23,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Discover rides heading your way',
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.normal,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh rides',
            onPressed: _searching ? null : _searchRides,
            icon: const Icon(
              Icons.refresh_rounded,
              color: AppTheme.cyan,
              size: 24,
            ),
          ),
          const SizedBox(width: 20),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _buildContent(),
      ),
    );
  }

  // ============================================================
  // RESPONSIVE CONTENT
  // ============================================================

  Widget _buildContent() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 1050;

        return SingleChildScrollView(
          keyboardDismissBehavior:
              ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.symmetric(
            horizontal: isDesktop ? 30 : 18,
            vertical: 20,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1500),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildIntro(),
                  const SizedBox(height: 25),
                  if (isDesktop)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 330,
                          child: _buildSearchCard(),
                        ),
                        const SizedBox(width: 25),
                        Expanded(
                          child: _buildResultsSection(),
                        ),
                      ],
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionHeading(
                          'Plan your journey',
                          'Filters are optional. All available rides are shown below.',
                        ),
                        const SizedBox(height: 14),
                        _buildSearchCard(),
                        const SizedBox(height: 27),
                        _buildResultsSection(),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // INTRO
  // ============================================================

  Widget _buildIntro() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 25,
        vertical: 22,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(23),
        gradient: const LinearGradient(
          colors: [
            Color(0xFF183C4C),
            Color(0xFF282044),
            AppTheme.card,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: AppTheme.cyan.withValues(alpha: 0.24),
        ),
      ),
      child: Row(
        children: [
          Container(
            height: 64,
            width: 64,
            decoration: BoxDecoration(
              color: AppTheme.cyan.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.directions_car_filled_rounded,
              color: AppTheme.cyan,
              size: 34,
            ),
          ),
          const SizedBox(width: 20),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your next ride is closer.',
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 7),
                Text(
                  'Explore rides published by fellow students, connect and split the fare.',
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 15),
          const Icon(
            Icons.route_rounded,
            color: AppTheme.cyan,
            size: 38,
          ),
        ],
      ),
    );
  }

  // ============================================================
  // SEARCH CARD
  // ============================================================

  Widget _buildSearchCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.filter_alt_outlined,
                color: AppTheme.cyan,
                size: 23,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Ride filters',
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          const Text(
            'Choose your route and travel date. Leave filters empty to see all rides.',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 22),
          _locationSelector(
            label: 'PICKUP LOCATION',
            icon: Icons.radio_button_checked_rounded,
            isPickup: true,
            iconColor: AppTheme.cyan,
          ),
          const SizedBox(height: 17),
          _locationSelector(
            label: 'DESTINATION',
            icon: Icons.location_on_rounded,
            isPickup: false,
            iconColor: AppTheme.purple,
          ),
          const SizedBox(height: 20),
          const Text(
            'TRAVEL DATE',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 9),
          InkWell(
            onTap: _chooseDate,
            borderRadius: BorderRadius.circular(15),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 13,
              ),
              decoration: BoxDecoration(
                color: AppTheme.background,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: AppTheme.border),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_month_rounded,
                    color: AppTheme.purple,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _travelDate == null
                          ? 'All upcoming dates'
                          : _formatDate(_travelDate!),
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  if (_travelDate != null)
                    IconButton(
                      tooltip: 'Clear date',
                      onPressed: _clearDate,
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppTheme.textSecondary,
                      ),
                    )
                  else
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: AppTheme.textSecondary,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 19),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _searching ? null : _searchRides,
              icon: const Icon(Icons.search_rounded),
              label: const Text(
                'Apply Filters',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.cyan,
                foregroundColor: AppTheme.background,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
            ),
          ),
          if (_pickup != null ||
              _destination != null ||
              _travelDate != null) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: () {
                  setState(() {
                    _pickup = null;
                    _destination = null;
                    _travelDate = null;
                  });
                  _searchRides();
                },
                icon: const Icon(Icons.clear_all_rounded, size: 18),
                label: const Text('Clear all filters'),
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.textSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // RESULTS SECTION
  // ============================================================

  Widget _buildResultsSection() {
    if (_error != null) {
      return _errorResult();
    }

    if (_searching) {
      return _loadingResults();
    }

    if (_results.isEmpty) {
      return _emptyResults();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _sectionHeading(
                'Available rides',
                'Upcoming rides published by drivers.',
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 13,
                vertical: 9,
              ),
              decoration: BoxDecoration(
                color: AppTheme.cyan.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${_results.length} found',
                style: const TextStyle(
                  color: AppTheme.cyan,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 17),
        LayoutBuilder(
          builder: (context, constraints) {
            final twoColumns = constraints.maxWidth >= 850;
            final cardWidth = twoColumns
                ? (constraints.maxWidth - 18) / 2
                : constraints.maxWidth;

            return Wrap(
              spacing: 18,
              runSpacing: 18,
              children: _results.map((ride) {
                return SizedBox(
                  width: cardWidth,
                  child: _rideCard(ride),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _loadingResults() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(35),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.border),
      ),
      child: const Column(
        children: [
          SizedBox(
            height: 38,
            width: 38,
            child: CircularProgressIndicator(
              color: AppTheme.cyan,
              strokeWidth: 3,
            ),
          ),
          SizedBox(height: 17),
          Text(
            'Loading available rides...',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Checking rides published by drivers.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // RIDE CARD
  // ============================================================

  Widget _rideCard(Map<String, dynamic> ride) {
    final stops = _sortedStops(ride['ride_stops']);

    final pickupStop = _getCardPickup(stops);
    final destinationStop = _getCardDestination(
      stops,
      pickupStop,
    );

    if (pickupStop == null || destinationStop == null) {
      return const SizedBox.shrink();
    }

    final pickupLocation = _locationFromStop(pickupStop);
    final destinationLocation = _locationFromStop(destinationStop);

    final pickupDate = DateTime.tryParse(
      pickupStop['scheduled_at']?.toString() ?? '',
    );

    final destinationDate = DateTime.tryParse(
      destinationStop['scheduled_at']?.toString() ?? '',
    );

    if (pickupDate == null || destinationDate == null) {
      return const SizedBox.shrink();
    }

    final pickupTime = pickupDate.toLocal();
    final destinationTime = destinationDate.toLocal();

    final seats =
        (ride['available_seats'] as num?)?.toInt() ?? 0;

    final fare =
        (ride['fare_per_seat'] as num?)?.toDouble() ?? 0;

    final rideId = ride['id'].toString();

    final isMyRide =
        ride['driver_id']?.toString() ==
        _client.auth.currentUser?.id;

    final isRequesting = _requestingRideIds.contains(rideId);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(
          color: AppTheme.cyan.withValues(alpha: 0.23),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.13),
            blurRadius: 15,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  height: 43,
                  width: 43,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppTheme.cyan.withValues(alpha: 0.20),
                        AppTheme.purple.withValues(alpha: 0.15),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.directions_car_filled_rounded,
                    color: AppTheme.cyan,
                    size: 23,
                  ),
                ),
                const SizedBox(width: 11),
                const Expanded(
                  child: Text(
                    'Student ride',
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.cyan.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.event_seat_rounded,
                        color: AppTheme.cyan,
                        size: 14,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '$seats left',
                        style: const TextStyle(
                          color: AppTheme.cyan,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            _resultPoint(
              pickupLocation?['name']?.toString() ?? 'Pickup',
              pickupLocation?['city']?.toString() ?? '',
              'PICKUP',
              pickupTime,
              Icons.radio_button_checked_rounded,
              AppTheme.cyan,
            ),
            Padding(
              padding: const EdgeInsets.only(left: 9),
              child: Container(
                height: 28,
                width: 2,
                color: AppTheme.cyan.withValues(alpha: 0.4),
              ),
            ),
            _resultPoint(
              destinationLocation?['name']?.toString() ??
                  'Destination',
              destinationLocation?['city']?.toString() ?? '',
              'DROP-OFF',
              destinationTime,
              Icons.location_on_rounded,
              AppTheme.purple,
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: AppTheme.background,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.payments_outlined,
                              color: AppTheme.purple,
                              size: 16,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'FARE PER SEAT',
                              style: TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'PKR ${fare.toStringAsFixed(0)}',
                          style: const TextStyle(
                            color: AppTheme.textPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 19,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    height: 35,
                    width: 1,
                    color: AppTheme.border,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'SEATS',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.event_seat_rounded,
                              color: AppTheme.cyan,
                              size: 17,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                '$seats available',
                                style: const TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (ride['notes'] != null &&
                ride['notes'].toString().trim().isNotEmpty) ...[
              const SizedBox(height: 13),
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: AppTheme.background,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      color: AppTheme.textSecondary,
                      size: 17,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        ride['notes'].toString(),
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 17),
            if (isMyRide)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.background,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      color: AppTheme.textSecondary,
                      size: 17,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'This is your published ride.',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              )
            else
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: isRequesting || seats < 1
                      ? null
                      : () => _requestRide(ride),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.cyan,
                    foregroundColor: AppTheme.background,
                    disabledBackgroundColor:
                        AppTheme.cyan.withValues(alpha: 0.35),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (isRequesting)
                        const SizedBox(
                          height: 17,
                          width: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppTheme.background,
                          ),
                        )
                      else
                        const Icon(
                          Icons.send_rounded,
                          size: 18,
                        ),
                      const SizedBox(width: 8),
                      Text(
                        isRequesting
                            ? 'Sending request...'
                            : 'Request this ride',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // RESULT TIMELINE
  // ============================================================

  Widget _resultPoint(
    String name,
    String city,
    String label,
    DateTime time,
    IconData icon,
    Color color,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 36,
          width: 36,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            color: color,
            size: 19,
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 9,
                  color: color,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary,
                  fontSize: 14,
                ),
              ),
              if (city.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  city,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 5),
              Row(
                children: [
                  const Icon(
                    Icons.schedule_rounded,
                    color: AppTheme.cyan,
                    size: 13,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      '${_formatDate(time)} • ${_formatTime(time)}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.cyan,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ============================================================
  // EMPTY RESULTS
  // ============================================================

  Widget _emptyResults() {
    final hasFilters =
        _pickup != null ||
        _destination != null ||
        _travelDate != null;

    return _messagePanel(
      icon: Icons.search_off_rounded,
      title: hasFilters
          ? 'No matching rides found'
          : 'No available rides right now',
      description: hasFilters
          ? 'No upcoming rides match your selected filters. Try clearing the pickup, destination or date to see more rides.'
          : 'No upcoming rides with available seats were found. Please check again later or refresh the list.',
      actionLabel: hasFilters ? 'Clear filters' : 'Refresh rides',
      onAction: () {
        if (hasFilters) {
          setState(() {
            _pickup = null;
            _destination = null;
            _travelDate = null;
          });
        }

        _searchRides();
      },
    );
  }

  // ============================================================
  // ERROR STATE
  // ============================================================

  Widget _errorResult() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: Colors.redAccent.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: Colors.redAccent,
            size: 40,
          ),
          const SizedBox(height: 13),
          const Text(
            'Unable to load rides',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            _error ?? 'Something went wrong.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 15),
          OutlinedButton.icon(
            onPressed: _searchRides,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try again'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.cyan,
              side: const BorderSide(color: AppTheme.cyan),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // COMMON MESSAGE PANEL
  // ============================================================

  Widget _messagePanel({
    required IconData icon,
    required String title,
    required String description,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        vertical: 35,
        horizontal: 25,
      ),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        children: [
          Container(
            height: 65,
            width: 65,
            decoration: BoxDecoration(
              color: AppTheme.cyan.withValues(alpha: 0.11),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: AppTheme.cyan,
              size: 32,
            ),
          ),
          const SizedBox(height: 15),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 17),
            OutlinedButton(
              onPressed: onAction,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.cyan,
                side: const BorderSide(color: AppTheme.cyan),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(actionLabel),
            ),
          ],
        ],
      ),
    );
  }
}
