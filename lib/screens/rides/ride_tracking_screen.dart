import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/ride_tracking_service.dart';
import '../../services/route_service.dart';

class _RouteStop {
  final int order;
  final String type;
  final String name;
  final String city;
  final DateTime? scheduledAt;
  final LatLng? point;

  const _RouteStop({
    required this.order,
    required this.type,
    required this.name,
    required this.city,
    required this.scheduledAt,
    required this.point,
  });
}

class RideTrackingScreen extends StatefulWidget {
  final String rideId;
  final bool isDriver;

  const RideTrackingScreen({
    super.key,
    required this.rideId,
    required this.isDriver,
  });

  @override
  State<RideTrackingScreen> createState() => _RideTrackingScreenState();
}

class _RideTrackingScreenState extends State<RideTrackingScreen> {
  final RideTrackingService _trackingService = RideTrackingService();
  final SupabaseClient _client = Supabase.instance.client;
  final MapController _mapController = MapController();

  Timer? _refreshTimer;

  Map<String, dynamic>? _latestLocation;
  Map<String, dynamic>? _ride;

  List<_RouteStop> _routeStops = [];
  RouteResult? _roadRoute;

  bool _isLoading = true;
  bool _isTracking = false;
  bool _isCompleting = false;
  bool _mapReady = false;
  bool _isLoadingRide = true;
  bool _isLoadingRoute = false;

  String? _error;
  String? _routeError;

  static const Color _background = Color(0xFF0B1220);
  static const Color _panel = Color(0xFF101522);
  static const Color _card = Color(0xFF1B2435);
  static const Color _cyan = Color(0xFF35D6F5);
  static const Color _purple = Color(0xFF9B5CFF);

  @override
  void initState() {
    super.initState();

    _loadRide();
    _loadLatestLocation();

    _refreshTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _loadLatestLocation(),
    );
  }

  Future<void> _loadRide() async {
    try {
      final result = await _client
          .from('rides')
          .select(
            'pickup_location, destination, '
            'pickup_latitude, pickup_longitude, '
            'destination_latitude, destination_longitude, '
            'status',
          )
          .eq('id', widget.rideId)
          .single();

      final stopsResult = await _client
          .from('ride_stops')
          .select(
            'stop_order, stop_type, scheduled_at, '
            'locations(name, city, latitude, longitude)',
          )
          .eq('ride_id', widget.rideId)
          .order('stop_order', ascending: true);

      final loadedStops = <_RouteStop>[];

      for (final row in stopsResult) {
        final locationData = row['locations'];

        if (locationData == null || locationData is! Map) {
          continue;
        }

        final location = Map<String, dynamic>.from(locationData);

        final point = _getCoordinate(
          location['latitude'],
          location['longitude'],
        );

        DateTime? scheduledAt;

        if (row['scheduled_at'] != null) {
          scheduledAt = DateTime.tryParse(
            row['scheduled_at'].toString(),
          );
        }

        loadedStops.add(
          _RouteStop(
            order: (row['stop_order'] as num).toInt(),
            type: row['stop_type'].toString(),
            name: location['name']?.toString() ?? 'Unknown',
            city: location['city']?.toString() ?? '',
            scheduledAt: scheduledAt,
            point: point,
          ),
        );
      }

      if (!mounted) return;

      setState(() {
        _ride = Map<String, dynamic>.from(result);
        _routeStops = loadedStops;
        _isLoadingRide = false;
      });

      await _loadRoadRoute();

      if (!mounted) return;
      _fitRouteOnMap();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoadingRide = false;
        _error = 'Could not load ride details: $e';
      });
    }
  }

  LatLng? _getCoordinate(dynamic latitude, dynamic longitude) {
    if (latitude == null || longitude == null) return null;
    if (latitude is! num || longitude is! num) return null;

    final lat = latitude.toDouble();
    final lng = longitude.toDouble();

    if (lat < -90 || lat > 90 || lng < -180 || lng > 180) {
      return null;
    }

    return LatLng(lat, lng);
  }

  LatLng? get _driverPoint {
    return _getCoordinate(
      _latestLocation?['latitude'],
      _latestLocation?['longitude'],
    );
  }

  LatLng? get _pickupPoint {
    if (_ride == null) return null;

    return _getCoordinate(
      _ride!['pickup_latitude'],
      _ride!['pickup_longitude'],
    );
  }

  LatLng? get _destinationPoint {
    if (_ride == null) return null;

    return _getCoordinate(
      _ride!['destination_latitude'],
      _ride!['destination_longitude'],
    );
  }

  List<_RouteStop> get _mappedStops {
    return _routeStops.where((stop) => stop.point != null).toList();
  }

  List<LatLng> get _routePoints {
    if (_mappedStops.length >= 2) {
      return _mappedStops.map((stop) => stop.point!).toList();
    }

    if (_pickupPoint != null && _destinationPoint != null) {
      return [_pickupPoint!, _destinationPoint!];
    }

    return [];
  }

  List<LatLng> get _displayRoutePoints {
    if (_roadRoute != null) return _roadRoute!.points;
    return _routePoints;
  }

  Future<void> _loadRoadRoute() async {
    final points = _routePoints;

    if (points.length < 2) {
      if (!mounted) return;

      setState(() {
        _roadRoute = null;
        _isLoadingRoute = false;
        _routeError =
            'At least two stops with coordinates are required.';
      });

      return;
    }

    if (!mounted) return;

    setState(() {
      _isLoadingRoute = true;
      _routeError = null;
      _roadRoute = null;
    });

    try {
      final result = await RouteService.getRoute(
        locations: points,
      );

      if (!mounted) return;

      setState(() {
        _roadRoute = result;
        _isLoadingRoute = false;
        _routeError = null;
      });

      _fitRouteOnMap();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _roadRoute = null;
        _isLoadingRoute = false;
        _routeError =
            'Road routing unavailable. Showing direct route instead.';
      });

      debugPrint('Road routing error: $e');
      _fitRouteOnMap();
    }
  }

  void _fitRouteOnMap() {
    if (!_mapReady) return;

    final points = <LatLng>[
      ..._displayRoutePoints,
      if (_driverPoint != null) _driverPoint!,
    ];

    if (points.isEmpty) return;

    if (points.length == 1) {
      _mapController.move(points.first, 14);
      return;
    }

    _mapController.fitCamera(
      CameraFit.coordinates(
        coordinates: points,
        padding: const EdgeInsets.all(65),
        maxZoom: 15,
      ),
    );
  }

  Future<void> _loadLatestLocation() async {
    try {
      final location = await _trackingService.getLatestLocation(
        widget.rideId,
      );

      if (!mounted) return;

      setState(() {
        _latestLocation = location;
        _isLoading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _error = 'Could not refresh driver location: $e';
      });
    }
  }

  Future<void> _startTrip() async {
    try {
      await _trackingService.updateRideStatus(
        widget.rideId,
        'in_progress',
      );

      await _trackingService.startTracking(widget.rideId);

      if (!mounted) return;

      setState(() {
        _isTracking = true;
        _error = null;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Trip started. GPS sharing is active.'),
          behavior: SnackBarBehavior.floating,
        ),
      );

      await _loadLatestLocation();
      await _loadRide();
    } catch (e) {
      try {
        await _trackingService.stopTracking();

        await _trackingService.updateRideStatus(
          widget.rideId,
          'scheduled',
        );
      } catch (_) {}

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not start trip: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _completeTrip() async {
    setState(() => _isCompleting = true);

    try {
      await _trackingService.stopTracking();

      await _trackingService.updateRideStatus(
        widget.rideId,
        'completed',
      );

      if (!mounted) return;

      setState(() {
        _isTracking = false;
        _isCompleting = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Trip completed successfully.'),
          behavior: SnackBarBehavior.floating,
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;

      setState(() => _isCompleting = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not complete trip: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Widget _buildMarker({
    required IconData icon,
    required Color color,
  }) {
    return Icon(
      icon,
      color: color,
      size: 40,
      shadows: const [
        Shadow(color: Colors.black54, blurRadius: 8),
      ],
    );
  }

  List<Marker> _buildMarkers() {
    final markers = <Marker>[];
    final driver = _driverPoint;

    if (driver != null) {
      markers.add(
        Marker(
          point: driver,
          width: 55,
          height: 55,
          child: _buildMarker(
            icon: Icons.directions_car,
            color: _cyan,
          ),
        ),
      );
    }

    if (_mappedStops.isNotEmpty) {
      for (final stop in _mappedStops) {
        final isPickup = stop.type == 'pickup';

        markers.add(
          Marker(
            point: stop.point!,
            width: 45,
            height: 45,
            child: Tooltip(
              message: '${stop.order}. ${stop.name}',
              child: _buildMarker(
                icon: isPickup ? Icons.trip_origin : Icons.flag,
                color: isPickup
                    ? Colors.greenAccent
                    : Colors.redAccent,
              ),
            ),
          ),
        );
      }
    } else {
      if (_pickupPoint != null) {
        markers.add(
          Marker(
            point: _pickupPoint!,
            width: 45,
            height: 45,
            child: _buildMarker(
              icon: Icons.trip_origin,
              color: Colors.greenAccent,
            ),
          ),
        );
      }

      if (_destinationPoint != null) {
        markers.add(
          Marker(
            point: _destinationPoint!,
            width: 45,
            height: 45,
            child: _buildMarker(
              icon: Icons.flag,
              color: Colors.redAccent,
            ),
          ),
        );
      }
    }

    return markers;
  }

  String _formatTime(DateTime? dateTime) {
    if (dateTime == null) return 'Time unavailable';

    final localTime = dateTime.toLocal();

    final hour = localTime.hour % 12 == 0
        ? 12
        : localTime.hour % 12;

    final minute = localTime.minute.toString().padLeft(2, '0');
    final period = localTime.hour >= 12 ? 'PM' : 'AM';

    return '$hour:$minute $period';
  }

  Widget _buildStopList() {
    if (_routeStops.isEmpty) {
      return const Text(
        'No multi-stop route details found.',
        style: TextStyle(color: Colors.white54, fontSize: 13),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'YOUR ROUTE',
          style: TextStyle(
            color: _cyan,
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 14),
        for (int i = 0; i < _routeStops.length; i++)
          _buildStopItem(
            _routeStops[i],
            i == _routeStops.length - 1,
          ),
      ],
    );
  }

  Widget _buildStopItem(_RouteStop stop, bool isLast) {
    final isPickup = stop.type == 'pickup';
    final color = isPickup ? Colors.greenAccent : Colors.redAccent;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 30,
            child: Column(
              children: [
                Icon(
                  isPickup ? Icons.trip_origin : Icons.location_on,
                  color: color,
                  size: 22,
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      color: Colors.white24,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 17),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    stop.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${stop.city} • ${stop.type.toUpperCase()}',
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _formatTime(stop.scheduledAt),
                    style: const TextStyle(
                      color: _cyan,
                      fontSize: 11,
                    ),
                  ),
                  if (stop.point == null)
                    const Padding(
                      padding: EdgeInsets.only(top: 3),
                      child: Text(
                        'Coordinates not available',
                        style: TextStyle(
                          color: Colors.orangeAccent,
                          fontSize: 11,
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
  }

  Widget _buildRoadInfo() {
    if (_isLoadingRoute) {
      return const Row(
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: _cyan,
            ),
          ),
          SizedBox(width: 10),
          Text(
            'Calculating road route...',
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      );
    }

    if (_roadRoute == null) {
      if (_routeError == null) return const SizedBox.shrink();

      return Text(
        _routeError!,
        style: const TextStyle(
          color: Colors.orangeAccent,
          fontSize: 12,
        ),
      );
    }

    final route = _roadRoute!;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF192638),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _cyan.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildMetric(
              icon: Icons.route,
              value: '${route.distanceKm.toStringAsFixed(1)} km',
              label: 'Road distance',
            ),
          ),
          Container(
            height: 48,
            width: 1,
            color: Colors.white12,
          ),
          Expanded(
            child: _buildMetric(
              icon: Icons.access_time,
              value: '${route.durationMinutes.ceil()} min',
              label: 'Estimated time',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetric({
    required IconData icon,
    required String value,
    required String label,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: _cyan, size: 20),
          const SizedBox(height: 7),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatus() {
    final status = _ride?['status']?.toString() ?? 'scheduled';

    final isInProgress = status == 'in_progress';
    final isCompleted = status == 'completed';

    final color = isCompleted
        ? Colors.greenAccent
        : isInProgress
            ? _cyan
            : Colors.orangeAccent;

    final label = isCompleted
        ? 'COMPLETED'
        : isInProgress
            ? 'TRIP IN PROGRESS'
            : status.toUpperCase().replaceAll('_', ' ');

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 11,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: color.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDriverLocation() {
    final driver = _driverPoint;

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: _cyan.withValues(alpha: 0.13),
            child: const Icon(
              Icons.directions_car,
              color: _cyan,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Driver location',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  driver != null
                      ? '${driver.latitude.toStringAsFixed(5)}, '
                          '${driver.longitude.toStringAsFixed(5)}'
                      : 'Waiting for driver location...',
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Refresh driver location',
            onPressed: _isLoading ? null : _loadLatestLocation,
            icon: const Icon(Icons.refresh, color: _cyan),
          ),
        ],
      ),
    );
  }

  Widget _buildDriverAction() {
    if (!widget.isDriver) {
      return const Padding(
        padding: EdgeInsets.only(top: 12),
        child: Text(
          'Driver location refreshes every 5 seconds.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white54,
            fontSize: 11,
          ),
        ),
      );
    }

    if (_isTracking) {
      return SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton.icon(
          onPressed: _isCompleting ? null : _completeTrip,
          icon: _isCompleting
              ? const SizedBox(
                  width: 19,
                  height: 19,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.flag_outlined),
          label: Text(
            _isCompleting ? 'Completing trip...' : 'Complete Trip',
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green.shade700,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton.icon(
        onPressed: _startTrip,
        icon: const Icon(Icons.play_arrow_rounded),
        label: const Text(
          'Start Trip & Share GPS',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: _cyan,
          foregroundColor: Colors.black,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  Widget _buildInformationPanel({required bool desktop}) {
    return Container(
      width: desktop ? 390 : double.infinity,
      constraints: desktop
          ? const BoxConstraints(maxWidth: 430)
          : const BoxConstraints(maxHeight: 390),
      decoration: BoxDecoration(
        color: _panel,
        border: desktop
            ? const Border(
                left: BorderSide(color: Colors.white12),
              )
            : null,
        borderRadius: desktop
            ? BorderRadius.zero
            : const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
      ),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!desktop)
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 17),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Live Ride Tracking',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (_isLoading || _isLoadingRide)
                  const SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _cyan,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            _buildStatus(),
            const SizedBox(height: 18),
            _buildRoadInfo(),
            const SizedBox(height: 20),
            _buildStopList(),
            const SizedBox(height: 10),
            _buildDriverLocation(),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.redAccent.withValues(alpha: 0.2),
                  ),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    color: Colors.redAccent,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            _buildDriverAction(),
          ],
        ),
      ),
    );
  }

  Widget _buildMap() {
    final driver = _driverPoint;

    final firstRoutePoint = _mappedStops.isNotEmpty
        ? _mappedStops.first.point
        : _pickupPoint;

    final mapCenter = driver ??
        firstRoutePoint ??
        _destinationPoint ??
        const LatLng(33.6844, 73.0479);

    final routePoints = _displayRoutePoints;

    return Stack(
      children: [
        Positioned.fill(
          child: FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: mapCenter,
              initialZoom: 12,
              onMapReady: () {
                _mapReady = true;
                _fitRouteOnMap();
              },
            ),
            children: [
              TileLayer(
                urlTemplate:
                    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.unicarride',
              ),
              if (routePoints.length >= 2)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: routePoints,
                      strokeWidth: 5,
                      color: _purple,
                    ),
                  ],
                ),
              MarkerLayer(markers: _buildMarkers()),
              RichAttributionWidget(
                attributions: [
                  TextSourceAttribution(
                    'OpenStreetMap contributors',
                  ),
                ],
              ),
            ],
          ),
        ),

        // Map overlay
        Positioned(
          top: 16,
          left: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: _panel.withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: _driverPoint == null
                        ? Colors.orangeAccent
                        : Colors.greenAccent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 9),
                Text(
                  _driverPoint == null
                      ? 'Waiting for GPS'
                      : 'Driver location active',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),

        Positioned(
          top: 16,
          right: 16,
          child: Material(
            color: _panel.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(12),
            child: IconButton(
              tooltip: 'Fit route on map',
              onPressed: _fitRouteOnMap,
              icon: const Icon(
                Icons.center_focus_strong,
                color: _cyan,
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();

    if (widget.isDriver) {
      _trackingService.stopTracking();
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _panel,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Live Ride Map',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'Track your journey in real time',
              style: TextStyle(
                fontSize: 11,
                color: Colors.white54,
                fontWeight: FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop = constraints.maxWidth >= 950;

            if (isDesktop) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: _buildMap(),
                      ),
                    ),
                  ),
                  _buildInformationPanel(desktop: true),
                ],
              );
            }

            return Column(
              children: [
                Expanded(
                  child: _buildMap(),
                ),
                _buildInformationPanel(desktop: false),
              ],
            );
          },
        ),
      ),
    );
  }
}