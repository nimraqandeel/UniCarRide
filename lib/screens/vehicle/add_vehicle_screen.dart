
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/vehicle_service.dart';
import '../../theme/app_theme.dart';

class AddVehicleScreen extends StatefulWidget {
  const AddVehicleScreen({super.key});

  @override
  State<AddVehicleScreen> createState() => _AddVehicleScreenState();
}

class _AddVehicleScreenState extends State<AddVehicleScreen> {
  final _formKey = GlobalKey<FormState>();
  final VehicleService _vehicleService = VehicleService();

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _modelController = TextEditingController();
  final TextEditingController _registrationController =
      TextEditingController();
  final TextEditingController _typeController =
      TextEditingController(text: 'car');
  final TextEditingController _seatsController =
      TextEditingController(text: '4');

  String? _selectedColor = 'Black';
  bool _isLoading = false;

  final List<String> _vehicleColors = [
    'Black',
    'White',
    'Blue',
    'Silver',
    'Grey',
    'Red',
    'Green',
    'Other',
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _modelController.dispose();
    _registrationController.dispose();
    _typeController.dispose();
    _seatsController.dispose();
    super.dispose();
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
    String? hint,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, color: AppTheme.cyan, size: 21),
      filled: true,
      fillColor: AppTheme.card,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 17,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: AppTheme.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: AppTheme.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: AppTheme.cyan, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
      labelStyle: const TextStyle(color: AppTheme.textSecondary),
      hintStyle: const TextStyle(color: AppTheme.textSecondary),
    );
  }

  String? _requiredValidator(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'This field is required';
    }
    return null;
  }

  Future<void> _saveVehicle() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedColor == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a vehicle color.')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      await _vehicleService.addVehicle(
        vehicleName: _nameController.text.trim(),
        vehicleModel: _modelController.text.trim(),
        vehicleColor: _selectedColor,
        registrationNumber: _registrationController.text.trim(),
        vehicleType: _typeController.text.trim(),
        totalSeats: int.parse(_seatsController.text.trim()),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vehicle registered successfully!'),
        ),
      );

      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;

      String message = 'Could not register vehicle.';
      final errorText = error.toString();

      if (errorText.contains('23505') ||
          errorText.toLowerCase().contains('duplicate key')) {
        message = 'This registration number is already registered.';
      } else if (errorText.contains('42501')) {
        message = 'You do not have permission to register this vehicle.';
      } else {
        message = 'Registration failed: $errorText';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Widget _sectionTitle(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _colorSelector() {
    return DropdownButtonFormField<String>(
      initialValue: _selectedColor,
      isExpanded: true,
      decoration: _inputDecoration(
        label: 'Vehicle Color',
        icon: Icons.palette_outlined,
      ),
      dropdownColor: AppTheme.card,
      style: const TextStyle(color: AppTheme.textPrimary),
      items: _vehicleColors.map((color) {
        return DropdownMenuItem<String>(
          value: color,
          child: Text(
            color,
            style: const TextStyle(color: AppTheme.textPrimary),
          ),
        );
      }).toList(),
      onChanged: (value) {
        setState(() => _selectedColor = value);
      },
      validator: (value) {
        if (value == null) return 'Please select a vehicle color';
        return null;
      },
    );
  }

  Widget _infoCard() {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppTheme.cyan.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: AppTheme.cyan.withValues(alpha: 0.25),
        ),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.verified_user_outlined, color: AppTheme.cyan, size: 22),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Vehicle verification',
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Your vehicle will initially have an unverified status.',
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF666F9A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF666F9A),
        title: const Text(
          'Add Vehicle',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppTheme.cyan.withValues(alpha: 0.15),
                            AppTheme.purple.withValues(alpha: 0.12),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppTheme.border),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.directions_car_filled_rounded,
                            color: AppTheme.cyan,
                            size: 42,
                          ),
                          SizedBox(width: 15),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Register Your Vehicle',
                                  style: TextStyle(
                                    color: AppTheme.textPrimary,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                SizedBox(height: 5),
                                Text(
                                  'Add your vehicle details to publish rides.',
                                  style: TextStyle(
                                    color: AppTheme.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 25),

                    _sectionTitle(
                      'Basic Information',
                      'Enter the name and model of your vehicle.',
                    ),

                    TextFormField(
                      controller: _nameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: _inputDecoration(
                        label: 'Vehicle Name',
                        icon: Icons.directions_car_outlined,
                        hint: 'e.g. Honda Civic',
                      ),
                      validator: _requiredValidator,
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _modelController,
                      decoration: _inputDecoration(
                        label: 'Vehicle Model',
                        icon: Icons.calendar_today_outlined,
                        hint: 'e.g. 2022',
                      ),
                      validator: _requiredValidator,
                    ),

                    const SizedBox(height: 25),

                    _sectionTitle(
                      'Vehicle Details',
                      'Provide your vehicle identification and capacity.',
                    ),

                    _colorSelector(),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _registrationController,
                      textCapitalization: TextCapitalization.characters,
                      decoration: _inputDecoration(
                        label: 'Registration Number',
                        icon: Icons.confirmation_number_outlined,
                        hint: 'e.g. ABC-123',
                      ),
                      validator: _requiredValidator,
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _typeController,
                      decoration: _inputDecoration(
                        label: 'Vehicle Type',
                        icon: Icons.category_outlined,
                        hint: 'e.g. car',
                      ),
                      validator: _requiredValidator,
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _seatsController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      decoration: _inputDecoration(
                        label: 'Total Seats',
                        icon: Icons.event_seat_outlined,
                        hint: 'e.g. 4',
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter total seats';
                        }

                        final seats = int.tryParse(value);
                        if (seats == null || seats < 1) {
                          return 'Enter a valid number of seats';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 22),

                    _infoCard(),

                    const SizedBox(height: 25),

                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _saveVehicle,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.cyan,
                          foregroundColor: Colors.black,
                          disabledBackgroundColor:
                              AppTheme.cyan.withValues(alpha: 0.5),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                          elevation: 0,
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                height: 23,
                                width: 23,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.black,
                                ),
                              )
                            : const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.add_rounded),
                                  SizedBox(width: 9),
                                  Text(
                                    'Register Vehicle',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
