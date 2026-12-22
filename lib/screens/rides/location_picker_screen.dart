
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../models/location.dart';
import '../../services/location_service.dart';

class LocationPickerScreen extends StatefulWidget {
  const LocationPickerScreen({super.key});

  @override
  State<LocationPickerScreen> createState() =>
      _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  final MapController _mapController = MapController();
  final TextEditingController _searchController =
      TextEditingController();
  final LocationService _locationService = LocationService();

  final Color _background = const Color(0xFF10121D);
  final Color _cardColor = const Color(0xFF1B1E2D);
  final Color _cyan = const Color(0xFF35D6F5);
  final Color _purple = const Color(0xFF9B7BFF);

  LatLng _selectedPoint = const LatLng(33.6844, 73.0479);

  String _selectedAddress = '';
  String _selectedCity = '';

  bool _isSearching = false;
  bool _isLocating = false;
  bool _isSaving = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ============================================================
  // ADDRESS SEARCH
  // ============================================================

  Future<void> _searchAddress() async {
    final query = _searchController.text.trim();

    if (query.isEmpty) {
      _showMessage('Enter an address to search.');
      return;
    }

    setState(() => _isSearching = true);

    try {
      final uri = Uri.https(
        'photon.komoot.io',
        '/api/',
        {
          'q': query,
          'lat': _selectedPoint.latitude.toString(),
          'lon': _selectedPoint.longitude.toString(),
          'limit': '8',
        },
      );

      final response = await http.get(
        uri,
        headers: {'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception(
          'Address search failed (${response.statusCode}).',
        );
      }

      final data = jsonDecode(response.body);
      final features = data['features'] as List? ?? [];

      final results = features
          .map((feature) => _PhotonPlace.fromJson(feature))
          .whereType<_PhotonPlace>()
          .toList();

      if (!mounted) return;

      if (results.isEmpty) {
        _showMessage('No matching locations found.');
        return;
      }

      await _showSearchResults(results);
    } catch (error) {
      _showMessage('Could not search addresses: $error');
    } finally {
      if (mounted) {
        setState(() => _isSearching = false);
      }
    }
  }

  Future<void> _showSearchResults(
    List<_PhotonPlace> results,
  ) async {
    final selected = await showModalBottomSheet<_PhotonPlace>(
      context: context,
      backgroundColor: _cardColor,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (sheetContext) {
        return SizedBox(
          height: MediaQuery.of(sheetContext).size.height * 0.65,
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Row(
                  children: [
                    Icon(Icons.search, color: _cyan),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Search results',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Text(
                      '${results.length} found',
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(color: Colors.white12),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.all(14),
                  itemCount: results.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final place = results[index];

                    return Material(
                      color: const Color(0xFF252A3B),
                      borderRadius: BorderRadius.circular(14),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        leading: CircleAvatar(
                          backgroundColor:
                              _cyan.withValues(alpha: 0.13),
                          child: Icon(
                            Icons.location_on_outlined,
                            color: _cyan,
                          ),
                        ),
                        title: Text(
                          place.address,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            place.city,
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        trailing: Icon(
                          Icons.chevron_right,
                          color: _cyan,
                        ),
                        onTap: () {
                          Navigator.pop(sheetContext, place);
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );

    if (selected == null || !mounted) return;

    setState(() {
      _selectedPoint = selected.point;
      _selectedAddress = selected.address;
      _selectedCity = selected.city;
    });

    _mapController.move(_selectedPoint, 16);
  }

  // ============================================================
  // REVERSE GEOCODING
  // ============================================================

  Future<void> _reverseGeocode(LatLng point) async {
    setState(() {
      _selectedPoint = point;
      _selectedAddress = 'Finding address...';
      _selectedCity = '';
    });

    try {
      final uri = Uri.https(
        'photon.komoot.io',
        '/reverse',
        {
          'lat': point.latitude.toString(),
          'lon': point.longitude.toString(),
        },
      );

      final response = await http.get(
        uri,
        headers: {'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception('Could not identify this location.');
      }

      final data = jsonDecode(response.body);
      final features = data['features'] as List? ?? [];

      if (!mounted) return;

      if (features.isEmpty) {
        setState(() {
          _selectedAddress = 'Selected map location';
          _selectedCity = 'Pakistan';
        });
        return;
      }

      final place = _PhotonPlace.fromJson(features.first);

      if (place == null) {
        setState(() {
          _selectedAddress = 'Selected map location';
          _selectedCity = 'Pakistan';
        });
        return;
      }

      setState(() {
        _selectedAddress = place.address;
        _selectedCity = place.city;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _selectedAddress = 'Selected map location';
        _selectedCity = 'Pakistan';
      });

      _showMessage(
        'Could not find the address. Coordinates are selected.',
      );
    }
  }

  // ============================================================
  // CURRENT LOCATION
  // ============================================================

  Future<void> _useCurrentLocation() async {
    setState(() => _isLocating = true);

    try {
      final serviceEnabled =
          await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        throw Exception(
          'Please enable your device location service.',
        );
      }

      LocationPermission permission =
          await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        throw Exception('Location permission was denied.');
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception(
          'Location permission is permanently denied. '
          'Enable it in your device settings.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      if (!mounted) return;

      final point = LatLng(
        position.latitude,
        position.longitude,
      );

      _mapController.move(point, 17);
      await _reverseGeocode(point);
    } catch (error) {
      _showMessage('Could not get current location: $error');
    } finally {
      if (mounted) {
        setState(() => _isLocating = false);
      }
    }
  }

  // ============================================================
  // SAVE LOCATION
  // ============================================================

  Future<void> _saveLocation() async {
    if (_isSaving) return;

    if (_selectedAddress.isEmpty ||
        _selectedAddress == 'Finding address...') {
      _showMessage('Select a valid address first.');
      return;
    }

    setState(() => _isSaving = true);

    try {
      final location = await _locationService.saveOrGetLocation(
        name: _selectedAddress,
        city: _selectedCity.isEmpty
            ? 'Pakistan'
            : _selectedCity,
        latitude: _selectedPoint.latitude,
        longitude: _selectedPoint.longitude,
      );

      if (!mounted) return;

      Navigator.pop<RideLocation>(context, location);
    } catch (error) {
      _showMessage('Could not save location: $error');
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  // ============================================================
  // MESSAGES AND STYLES
  // ============================================================

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: _cardColor,
      ),
    );
  }

  InputDecoration _searchDecoration() {
    return InputDecoration(
      hintText: 'Search address, area or place',
      hintStyle: const TextStyle(
        color: Colors.white38,
        fontSize: 13,
      ),
      prefixIcon: Icon(Icons.search, color: _cyan),
      filled: true,
      fillColor: _background,
      contentPadding: const EdgeInsets.symmetric(vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(
          color: Colors.white.withValues(alpha: 0.06),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: _cyan, width: 1.2),
      ),
    );
  }

  // ============================================================
  // SEARCH BAR
  // ============================================================

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
              ),
              decoration: _searchDecoration(),
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _searchAddress(),
            ),
          ),
          const SizedBox(width: 9),
          SizedBox(
            height: 52,
            width: 52,
            child: IconButton(
              onPressed: _isSearching ? null : _searchAddress,
              style: IconButton.styleFrom(
                backgroundColor: _cyan,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
              icon: _isSearching
                  ? const SizedBox(
                      width: 21,
                      height: 21,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.black,
                      ),
                    )
                  : const Icon(Icons.search),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // MAP
  // ============================================================

  Widget _buildMap() {
    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _selectedPoint,
            initialZoom: 13,
            onTap: (_, point) => _reverseGeocode(point),
          ),
          children: [
            TileLayer(
              urlTemplate:
                  'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.unicarride.app',
            ),
            MarkerLayer(
              markers: [
                Marker(
                  point: _selectedPoint,
                  width: 52,
                  height: 58,
                  child: Icon(
                    Icons.location_pin,
                    color: _cyan,
                    size: 48,
                    shadows: const [
                      Shadow(
                        color: Colors.black54,
                        blurRadius: 8,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),

        // Current location button.
        Positioned(
          top: 16,
          right: 16,
          child: Material(
            color: _cardColor,
            borderRadius: BorderRadius.circular(14),
            elevation: 5,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _isLocating ? null : _useCurrentLocation,
              child: SizedBox(
                width: 50,
                height: 50,
                child: Center(
                  child: _isLocating
                      ? SizedBox(
                          width: 21,
                          height: 21,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: _cyan,
                          ),
                        )
                      : Icon(
                          Icons.my_location,
                          color: _cyan,
                        ),
                ),
              ),
            ),
          ),
        ),

        // Map instruction.
        Positioned(
          top: 16,
          left: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 13,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: _cardColor.withValues(alpha: 0.95),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.touch_app_outlined,
                  color: _cyan,
                  size: 17,
                ),
                const SizedBox(width: 8),
                const Text(
                  'Click anywhere on the map to select',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),

        // OpenStreetMap attribution.
        const Positioned(
          right: 8,
          bottom: 8,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.all(Radius.circular(4)),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 3,
              ),
              child: Text(
                '© OpenStreetMap contributors',
                style: TextStyle(
                  color: Colors.black,
                  fontSize: 10,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // SELECTED LOCATION PANEL
  // ============================================================

  Widget _buildSelectedLocation({bool desktop = false}) {
    final hasAddress = _selectedAddress.isNotEmpty;
    final isFinding = _selectedAddress == 'Finding address...';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(desktop ? 18 : 23),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.07),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                Icons.location_on,
                color: _cyan,
                size: 20,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'SELECTED LOCATION',
                  style: TextStyle(
                    color: Colors.white60,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
              ),
              if (hasAddress && !isFinding)
                const Icon(
                  Icons.check_circle,
                  color: Color(0xFF42DCA5),
                  size: 19,
                ),
            ],
          ),
          const SizedBox(height: 13),
          Text(
            hasAddress
                ? _selectedAddress
                : 'Search or click anywhere on the map',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
          if (_selectedCity.isNotEmpty) ...[
            const SizedBox(height: 7),
            Row(
              children: [
                Icon(
                  Icons.location_city_outlined,
                  color: _purple,
                  size: 15,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _selectedCity,
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 17),
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: _background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.gps_fixed,
                  color: _cyan,
                  size: 17,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    '${_selectedPoint.latitude.toStringAsFixed(5)}, '
                    '${_selectedPoint.longitude.toStringAsFixed(5)}',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 17),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _isSaving || !hasAddress || isFinding
                  ? null
                  : _saveLocation,
              style: ElevatedButton.styleFrom(
                backgroundColor: _cyan,
                foregroundColor: Colors.black,
                disabledBackgroundColor: Colors.white12,
                disabledForegroundColor: Colors.white38,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
              child: _isSaving
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 19,
                          height: 19,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.black,
                          ),
                        ),
                        SizedBox(width: 10),
                        Text('Saving location...'),
                      ],
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle_outline),
                        SizedBox(width: 9),
                        Text(
                          'Use this location',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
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

  // ============================================================
  // DESKTOP LAYOUT
  // ============================================================

  Widget _buildDesktopLayout() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Left control panel.
          SizedBox(
            width: 370,
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                  decoration: BoxDecoration(
                    color: _cardColor,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.search_rounded,
                            color: _cyan,
                            size: 21,
                          ),
                          const SizedBox(width: 9),
                          const Text(
                            'Find an address',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      const Text(
                        'Search for a place or select a point directly on the map.',
                        style: TextStyle(
                          color: Colors.white54,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildSearchBar(),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: SingleChildScrollView(
                    child: _buildSelectedLocation(desktop: true),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 20),

          // Large map area.
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: _buildMap(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // MOBILE / NARROW LAYOUT
  // ============================================================

  Widget _buildMobileLayout() {
    return Column(
      children: [
        _buildSearchBar(),
        Expanded(
          child: _buildMap(),
        ),
        _buildSelectedLocation(),
      ],
    );
  }

  // ============================================================
  // MAIN SCREEN
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 22,
        toolbarHeight: 72,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Choose Location',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 3),
            Text(
              'Select your pickup or drop-off point',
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
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 950) {
              return _buildDesktopLayout();
            }

            return _buildMobileLayout();
          },
        ),
      ),
    );
  }
}

// ============================================================
// PHOTON SEARCH RESULT MODEL
// ============================================================

class _PhotonPlace {
  final String address;
  final String city;
  final LatLng point;

  const _PhotonPlace({
    required this.address,
    required this.city,
    required this.point,
  });

  static _PhotonPlace? fromJson(dynamic feature) {
    if (feature is! Map) return null;

    final geometry = feature['geometry'];
    final properties = feature['properties'];

    if (geometry is! Map || properties is! Map) {
      return null;
    }

    final coordinates = geometry['coordinates'];

    if (coordinates is! List || coordinates.length < 2) {
      return null;
    }

    if (coordinates[0] is! num || coordinates[1] is! num) {
      return null;
    }

    final longitude = (coordinates[0] as num).toDouble();
    final latitude = (coordinates[1] as num).toDouble();

    final parts = <String>[];

    void addPart(dynamic value) {
      if (value == null) return;

      final part = value.toString().trim();

      if (part.isNotEmpty && !parts.contains(part)) {
        parts.add(part);
      }
    }

    addPart(properties['name']);
    addPart(properties['street']);
    addPart(properties['district']);
    addPart(properties['city']);
    addPart(properties['state']);

    final address = parts.join(', ');

    final city = properties['city']?.toString() ??
        properties['town']?.toString() ??
        properties['village']?.toString() ??
        properties['county']?.toString() ??
        properties['state']?.toString() ??
        'Pakistan';

    if (address.isEmpty) return null;

    return _PhotonPlace(
      address: address,
      city: city,
      point: LatLng(latitude, longitude),
    );
  }
}
