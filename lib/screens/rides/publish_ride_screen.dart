
import 'package:flutter/material.dart';

import '../../models/location.dart';
import '../../models/ride_stop.dart';
import '../../models/vehicle.dart';
import '../../services/location_service.dart';
import '../../services/ride_service.dart';
import '../../services/vehicle_service.dart';
import 'location_picker_screen.dart';

class PublishRideScreen extends StatefulWidget {
  const PublishRideScreen({super.key});

  @override
  State<PublishRideScreen> createState() => _PublishRideScreenState();
}

class _PublishRideScreenState extends State<PublishRideScreen> {
  final VehicleService _vehicleService = VehicleService();
  final LocationService _locationService = LocationService();
  final RideService _rideService = RideService();

  final TextEditingController _totalCostController =
      TextEditingController();
  final TextEditingController _notesController =
      TextEditingController();

  static const Color _background = Color(0xFF666F9A);
  static const Color _cardColor = Color(0xFF1B1E2D);
  static const Color _cyan = Color(0xFF35D6F5);
  static const Color _purple = Color(0xFF9B5CFF);

  List<Vehicle> _vehicles = [];
  List<RideLocation> _locations = [];

  Vehicle? _selectedVehicle;
  int _selectedSeats = 1;
  String _routeDirection = 'to_university';

  List<_StopEntry> _extraStops = [];

  late DateTime _universityTime;

  bool _isLoading = true;
  bool _isPublishing = false;

  int get _maxAvailableSeats {
    if (_selectedVehicle == null) return 1;
    return _selectedVehicle!.totalSeats.clamp(1, 4);
  }

  double get _totalRideCost {
    return double.tryParse(_totalCostController.text.trim()) ?? 0;
  }

  double get _farePerSeat {
    if (_selectedSeats <= 0) return 0;
    return _totalRideCost / _selectedSeats;
  }

  RideLocation? get _airUniversity {
    for (final location in _locations) {
      if (location.name.toLowerCase() == 'air university') {
        return location;
      }
    }
    return null;
  }

  bool get _isToUniversity => _routeDirection == 'to_university';

  @override
  void initState() {
    super.initState();

    final tomorrow = DateTime.now().add(const Duration(days: 1));

    _universityTime = DateTime(
      tomorrow.year,
      tomorrow.month,
      tomorrow.day,
      11,
    );

    _extraStops = [
      _StopEntry(
        scheduledAt: DateTime(
          tomorrow.year,
          tomorrow.month,
          tomorrow.day,
          9,
        ),
      ),
    ];

    _loadData();
  }

  @override
  void dispose() {
    _totalCostController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      final results = await Future.wait([
        _vehicleService.getMyVehicles(),
        _locationService.getActiveLocations(),
      ]);

      if (!mounted) return;

      setState(() {
        _vehicles = results[0] as List<Vehicle>;
        _locations = results[1] as List<RideLocation>;

        if (_vehicles.isNotEmpty) {
          _selectedVehicle = _vehicles.first;
          _selectedSeats = 1;
        }

        _isLoading = false;
      });

      if (_airUniversity == null) {
        _showMessage(
          'Air University was not found in your active locations.',
        );
      }
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage('Could not load data: $error');
    }
  }

 
void _showMessage(String message) {
  if (!mounted) return;

  ScaffoldMessenger.of(context).hideCurrentSnackBar();

  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        message,
        style: const TextStyle(
          color: Colors.white, // White message text
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF252A40),
      duration: const Duration(seconds: 4),
      margin: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(
          color: Color(0xFF35D6F5),
          width: 0.7,
        ),
      ),
    ),
  );
}


  void _changeDirection(String direction) {
    if (_routeDirection == direction) return;

    setState(() {
      _routeDirection = direction;

      final first = _extraStops.first.scheduledAt;

      _universityTime = _isToUniversity
          ? first.add(const Duration(hours: 2))
          : first.subtract(const Duration(hours: 1));
    });
  }

  void _addStop() {
    final lastTime = _extraStops.isNotEmpty
        ? _extraStops.last.scheduledAt
        : _universityTime;

    setState(() {
      _extraStops.add(
        _StopEntry(
          scheduledAt: lastTime.add(
            const Duration(minutes: 30),
          ),
        ),
      );
    });
  }

  void _removeStop(int index) {
    if (_extraStops.length <= 1) {
      _showMessage(
        'At least one additional location is required.',
      );
      return;
    }

    setState(() {
      _extraStops.removeAt(index);
    });
  }

  Future<void> _chooseStopLocation(int index) async {
    final selected = await Navigator.push<RideLocation>(
      context,
      MaterialPageRoute(
        builder: (context) => const LocationPickerScreen(),
      ),
    );

    if (selected == null || !mounted) return;

    final alreadySelected = _extraStops.asMap().entries.any(
      (entry) =>
          entry.key != index &&
          entry.value.location?.id == selected.id,
    );

    if (alreadySelected) {
      _showMessage(
        'This location is already selected for another stop.',
      );
      return;
    }

    setState(() {
      _extraStops[index].location = selected;
    });
  }

  Future<void> _chooseStopDateTime(int index) async {
    final current = _extraStops[index].scheduledAt;

    final selectedDate = await showDatePicker(
      context: context,
      initialDate: current.isBefore(DateTime.now())
          ? DateTime.now()
          : current,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: _cyan,
              surface: _cardColor,
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (selectedDate == null || !mounted) return;

    final selectedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: _cyan,
              surface: _cardColor,
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (selectedTime == null || !mounted) return;

    setState(() {
      _extraStops[index].scheduledAt = DateTime(
        selectedDate.year,
        selectedDate.month,
        selectedDate.day,
        selectedTime.hour,
        selectedTime.minute,
      );
    });
  }

  Future<void> _chooseUniversityDateTime() async {
    final current = _universityTime;

    final selectedDate = await showDatePicker(
      context: context,
      initialDate: current.isBefore(DateTime.now())
          ? DateTime.now()
          : current,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: _purple,
              surface: _cardColor,
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (selectedDate == null || !mounted) return;

    final selectedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: _purple,
              surface: _cardColor,
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (selectedTime == null || !mounted) return;

    setState(() {
      _universityTime = DateTime(
        selectedDate.year,
        selectedDate.month,
        selectedDate.day,
        selectedTime.hour,
        selectedTime.minute,
      );
    });
  }

  String _formatDateTime(DateTime dateTime) {
    final date = MaterialLocalizations.of(context)
        .formatMediumDate(dateTime);

    final time = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(dateTime),
    );

    return '$date • $time';
  }

  List<RideStopDraft> _buildStops() {
    final university = _airUniversity!;
    final List<RideStopDraft> stops = [];

    if (_isToUniversity) {
      for (final entry in _extraStops) {
        stops.add(
          RideStopDraft(
            location: entry.location!,
            stopType: 'pickup',
            scheduledAt: entry.scheduledAt,
          ),
        );
      }

      stops.add(
        RideStopDraft(
          location: university,
          stopType: 'dropoff',
          scheduledAt: _universityTime,
        ),
      );
    } else {
      stops.add(
        RideStopDraft(
          location: university,
          stopType: 'pickup',
          scheduledAt: _universityTime,
        ),
      );

      for (final entry in _extraStops) {
        stops.add(
          RideStopDraft(
            location: entry.location!,
            stopType: 'dropoff',
            scheduledAt: entry.scheduledAt,
          ),
        );
      }
    }

    return stops;
  }

  String? _validateStops(List<RideStopDraft> stops) {
    if (stops.length < 2) {
      return 'Add at least one additional location.';
    }

    for (final stop in stops) {
      if (!stop.scheduledAt.isAfter(DateTime.now())) {
        return 'Every stop must have a future date and time.';
      }
    }

    for (int i = 1; i < stops.length; i++) {
      if (!stops[i].scheduledAt.isAfter(
        stops[i - 1].scheduledAt,
      )) {
        return 'Each stop time must be later than the previous stop.';
      }
    }

    return null;
  }

  Future<void> _publishRide() async {
    if (_isPublishing) return;

    if (_vehicles.isEmpty || _selectedVehicle == null) {
      _showMessage(
        'Please add a vehicle before publishing a ride.',
      );
      return;
    }

    if (_airUniversity == null) {
      _showMessage(
        'Air University is missing from the locations list.',
      );
      return;
    }

    if (_extraStops.any((stop) => stop.location == null)) {
      _showMessage('Please select every additional location.');
      return;
    }

    final totalCost = double.tryParse(
      _totalCostController.text.trim(),
    );

    if (totalCost == null ||
        !totalCost.isFinite ||
        totalCost < 0) {
      _showMessage('Enter a valid total ride cost.');
      return;
    }

    final seats = _selectedSeats;

    if (seats < 1 || seats > _maxAvailableSeats) {
      _showMessage('Select valid available seats.');
      return;
    }

    final farePerSeat = totalCost / seats;
    final stops = _buildStops();

    final validationMessage = _validateStops(stops);

    if (validationMessage != null) {
      _showMessage(validationMessage);
      return;
    }

    setState(() {
      _isPublishing = true;
    });

    try {
      await _rideService.publishMultiStopRide(
        vehicleId: _selectedVehicle!.id,
        routeDirection: _routeDirection,
        stops: stops,
        availableSeats: seats,
        farePerSeat: farePerSeat,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
      );

      if (!mounted) return;

      _showMessage(
        'Your ride has been published successfully!',
      );

      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;

      _showMessage('Could not publish ride: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isPublishing = false;
        });
      }
    }
  }

  // ---------------- UI HELPERS ----------------

  InputDecoration _decoration(
    String label, {
    String? hint,
    IconData? icon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(color: Colors.white70),
      hintStyle: const TextStyle(color: Colors.white38),
      prefixIcon: icon == null
          ? null
          : Icon(icon, color: _cyan, size: 21),
      filled: true,
      fillColor: const Color(0xFF141725),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 15,
        vertical: 17,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.white12),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: _cyan,
          width: 1.4,
        ),
      ),
    );
  }

  BoxDecoration _cardDecoration({Color? borderColor}) {
    return BoxDecoration(
      color: _cardColor,
      borderRadius: BorderRadius.circular(17),
      border: Border.all(
        color: borderColor ?? Colors.white10,
      ),
    );
  }

  Widget _sectionHeader(
    String number,
    String title,
    String subtitle,
    IconData icon,
  ) {
    return Padding(
      padding: const EdgeInsets.only(
        top: 24,
        bottom: 13,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: _cyan.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: _cyan, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$number. $title',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Colors.white54,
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

  Widget _buildIntro() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: [
            _cyan.withValues(alpha: 0.20),
            _purple.withValues(alpha: 0.17),
            _cardColor,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: _cyan.withValues(alpha: 0.20),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Share your journey',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 25,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 9),
                const Text(
                  'Offer empty seats to fellow students and make every trip count.',
                  style: TextStyle(
                    color: Colors.white70,
                    height: 1.5,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 15),
                Row(
                  children: [
                    const Icon(
                      Icons.verified_user_outlined,
                      color: _cyan,
                      size: 17,
                    ),
                    const SizedBox(width: 7),
                    const Text(
                      'Campus ride sharing',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          Container(
            height: 82,
            width: 82,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _cyan.withValues(alpha: 0.12),
              border: Border.all(
                color: _cyan.withValues(alpha: 0.35),
              ),
            ),
            child: const Icon(
              Icons.directions_car_filled_rounded,
              color: _cyan,
              size: 42,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDirectionSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          '1',
          'Journey direction',
          'Choose whether you are travelling to or from campus.',
          Icons.alt_route_rounded,
        ),
        Row(
          children: [
            Expanded(
              child: _directionButton(
                title: 'To University',
                subtitle: 'Going to campus',
                icon: Icons.school_outlined,
                selected: _isToUniversity,
                onTap: () => _changeDirection('to_university'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _directionButton(
                title: 'From University',
                subtitle: 'Leaving campus',
                icon: Icons.home_outlined,
                selected: !_isToUniversity,
                onTap: () => _changeDirection('from_university'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 13),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _purple.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _purple.withValues(alpha: 0.20),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.info_outline,
                color: _purple,
                size: 19,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _isToUniversity
                      ? 'Add pickup locations in travel order. Air University will be your final destination.'
                      : 'Air University is your first pickup. Add drop-off locations in travel order.',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _directionButton({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(
          vertical: 17,
          horizontal: 9,
        ),
        decoration: BoxDecoration(
          color: selected
              ? _cyan.withValues(alpha: 0.12)
              : _cardColor,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: selected ? _cyan : Colors.white12,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: selected ? _cyan : Colors.white54,
              size: 28,
            ),
            const SizedBox(height: 9),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: selected ? _cyan : Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 11,
              ),
            ),
            if (selected) ...[
              const SizedBox(height: 8),
              const Icon(
                Icons.check_circle,
                color: _cyan,
                size: 18,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildVehicleSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          '2',
          'Select your vehicle',
          'Choose the vehicle you will be driving.',
          Icons.directions_car_outlined,
        ),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: _cardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _selectedVehicle?.id,
                isExpanded: true,
                dropdownColor: _cardColor,
                decoration: _decoration(
                  'Your vehicle',
                  icon: Icons.directions_car,
                ),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                ),
                items: _vehicles.map((vehicle) {
                  return DropdownMenuItem<String>(
                    value: vehicle.id,
                    child: Text(
                      '${vehicle.vehicleName} - ${vehicle.registrationNumber}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (id) {
                  if (id == null) return;

                  setState(() {
                    _selectedVehicle = _vehicles.firstWhere(
                      (vehicle) => vehicle.id == id,
                    );

                    if (_selectedSeats > _maxAvailableSeats) {
                      _selectedSeats = _maxAvailableSeats;
                    }
                  });
                },
              ),
              if (_selectedVehicle != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _cyan.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.event_seat_outlined,
                        color: _cyan,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Maximum $_maxAvailableSeats available seats',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRouteTimeline() {
    final stopType = _isToUniversity ? 'pickup' : 'dropoff';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          '3',
          'Your route and stops',
          'Choose locations and schedule each stop in travel order.',
          Icons.route_outlined,
        ),
        if (!_isToUniversity) ...[
          _buildUniversityCard(),
          const SizedBox(height: 12),
        ],
        for (int i = 0; i < _extraStops.length; i++)
          _buildStopCard(
            index: i,
            stopType: stopType,
          ),
        if (_isToUniversity) _buildUniversityCard(),
        const SizedBox(height: 7),
        OutlinedButton.icon(
          onPressed: _addStop,
          icon: const Icon(Icons.add_location_alt_outlined),
          label: Text(
            _isToUniversity
                ? 'Add another pickup'
                : 'Add another drop-off',
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: _cyan,
            side: BorderSide(
              color: _cyan.withValues(alpha: 0.55),
            ),
            minimumSize: const Size(double.infinity, 49),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStopCard({
    required int index,
    required String stopType,
  }) {
    final entry = _extraStops[index];

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _cyan.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  stopType == 'pickup'
                      ? Icons.location_on_outlined
                      : Icons.flag_outlined,
                  color: _cyan,
                  size: 19,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${stopType == 'pickup' ? 'Pickup' : 'Drop-off'} ${index + 1}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Additional route stop',
                      style: TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Remove stop',
                onPressed: () => _removeStop(index),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: Colors.redAccent,
                  size: 21,
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          OutlinedButton(
            onPressed: () => _chooseStopLocation(index),
            style: OutlinedButton.styleFrom(
              foregroundColor: _cyan,
              backgroundColor: const Color(0xFF141725),
              side: BorderSide(
                color: entry.location == null
                    ? _cyan.withValues(alpha: 0.5)
                    : _purple.withValues(alpha: 0.7),
              ),
              minimumSize: const Size(double.infinity, 54),
              padding: const EdgeInsets.symmetric(
                horizontal: 13,
                vertical: 10,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  entry.location == null
                      ? Icons.map_outlined
                      : Icons.location_on,
                  size: 19,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    entry.location?.displayName ??
                        'Choose pickup/drop-off location',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                const Icon(Icons.chevron_right, size: 20),
              ],
            ),
          ),
          const SizedBox(height: 11),
          _dateTimeButton(
            label: _formatDateTime(entry.scheduledAt),
            onPressed: () => _chooseStopDateTime(index),
            color: _cyan,
          ),
        ],
      ),
    );
  }

  Widget _buildUniversityCard() {
    final isPickup = !_isToUniversity;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(
        borderColor: _purple.withValues(alpha: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _purple.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  isPickup
                      ? Icons.location_on
                      : Icons.school_outlined,
                  color: _purple,
                  size: 19,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isPickup
                          ? 'Starting point'
                          : 'Final destination',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Fixed university location',
                      style: TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.lock_outline,
                color: Colors.white54,
                size: 17,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(
                Icons.school,
                color: _purple,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _airUniversity?.displayName ?? 'Air University',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          _dateTimeButton(
            label: _formatDateTime(_universityTime),
            onPressed: _chooseUniversityDateTime,
            color: _purple,
          ),
        ],
      ),
    );
  }

  Widget _dateTimeButton({
    required String label,
    required VoidCallback onPressed,
    required Color color,
  }) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(
          color: color.withValues(alpha: 0.4),
        ),
        backgroundColor: color.withValues(alpha: 0.06),
        minimumSize: const Size(double.infinity, 46),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.calendar_month_outlined,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const Icon(
            Icons.edit_calendar_outlined,
            size: 17,
          ),
        ],
      ),
    );
  }

  Widget _buildSeatAndFareDetails() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          '4',
          'Seats and fare',
          'Set available seats and calculate the shared fare.',
          Icons.payments_outlined,
        ),
        Container(
          padding: const EdgeInsets.all(17),
          decoration: _cardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<int>(
                initialValue: _selectedSeats,
                isExpanded: true,
                dropdownColor: _cardColor,
                decoration: _decoration(
                  'Available seats',
                  icon: Icons.event_seat_outlined,
                ),
                style: const TextStyle(color: Colors.white),
                items: List.generate(
                  _maxAvailableSeats,
                  (index) {
                    final seats = index + 1;

                    return DropdownMenuItem<int>(
                      value: seats,
                      child: Text(
                        '$seats seat${seats > 1 ? 's' : ''}',
                      ),
                    );
                  },
                ),
                onChanged: (value) {
                  if (value == null) return;

                  setState(() {
                    _selectedSeats = value;
                  });
                },
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _totalCostController,
                keyboardType:
                    const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                ),
                onChanged: (_) => setState(() {}),
                decoration: _decoration(
                  'Total ride cost (PKR)',
                  hint: 'e.g. 1200',
                  icon: Icons.currency_exchange,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      _cyan.withValues(alpha: 0.15),
                      _purple.withValues(alpha: 0.12),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _cyan.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.calculate_outlined,
                          color: _cyan,
                          size: 19,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Fare per seat',
                            style: TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        Text(
                          'AUTO',
                          style: TextStyle(
                            color: Colors.white54,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 11),
                    Text(
                      'PKR ${_farePerSeat.toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: _cyan,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'PKR ${_totalRideCost.toStringAsFixed(2)} ÷ $_selectedSeats seats',
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _notesController,
                maxLines: 4,
                minLines: 3,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                ),
                decoration: _decoration(
                  'Additional notes (optional)',
                  hint: 'Share useful details with passengers...',
                  icon: Icons.notes_outlined,
                ).copyWith(
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPublishButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton.icon(
        onPressed: _isPublishing ? null : _publishRide,
        icon: _isPublishing
            ? const SizedBox(
                width: 19,
                height: 19,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.black,
                ),
              )
            : const Icon(Icons.rocket_launch_rounded, size: 20),
        label: Text(
          _isPublishing
              ? 'Publishing your ride...'
              : 'Publish Ride',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 15,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: _cyan,
          foregroundColor: Colors.black,
          disabledBackgroundColor: _cyan.withValues(alpha: 0.5),
          disabledForegroundColor: Colors.black54,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
    );
  }

  Widget _buildForm() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 1100;

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1450),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 35 : 18,
                vertical: 22,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildIntro(),
                  const SizedBox(height: 8),
                  if (isDesktop)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 6,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildDirectionSelector(),
                              _buildVehicleSection(),
                              _buildRouteTimeline(),
                            ],
                          ),
                        ),
                        const SizedBox(width: 28),
                        Expanded(
                          flex: 4,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildSeatAndFareDetails(),
                              const SizedBox(height: 25),
                              _buildPublishButton(),
                              const SizedBox(height: 14),
                              const Text(
                                'Please review your route and timings before publishing.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white38,
                                  fontSize: 11,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildDirectionSelector(),
                        _buildVehicleSection(),
                        _buildRouteTimeline(),
                        _buildSeatAndFareDetails(),
                        const SizedBox(height: 25),
                        _buildPublishButton(),
                        const SizedBox(height: 14),
                        const Center(
                          child: Text(
                            'Please review your route and timings before publishing.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white38,
                              fontSize: 11,
                              height: 1.5,
                            ),
                          ),
                        ),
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

  Widget _buildNoVehicleMessage() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 460),
          padding: const EdgeInsets.all(28),
          decoration: _cardDecoration(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 82,
                width: 82,
                decoration: BoxDecoration(
                  color: _cyan.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.directions_car_outlined,
                  color: _cyan,
                  size: 40,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'No vehicle found',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'You need to add a vehicle before publishing a ride.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white60,
                  height: 1.5,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 49,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Go Back'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _cyan,
                    side: const BorderSide(color: _cyan),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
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
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        title: const Text(
          'Publish a Ride',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 19,
          ),
        ),
        backgroundColor: _background,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        leading: IconButton(
          tooltip: 'Go back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: _cyan),
                    SizedBox(height: 15),
                    Text(
                      'Preparing your ride...',
                      style: TextStyle(
                        color: Colors.white60,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              )
            : _vehicles.isEmpty
                ? _buildNoVehicleMessage()
                : _airUniversity == null
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(25),
                          child: Text(
                            'Air University is missing from your active locations.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      )
                    : _buildForm(),
      ),
    );
  }
}

class _StopEntry {
  RideLocation? location;
  DateTime scheduledAt;

  _StopEntry({
    required this.scheduledAt,
  });
}
