
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/vehicle.dart';

class VehicleService {
  final SupabaseClient _client = Supabase.instance.client;

  String get _userId {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw Exception('Please log in to manage your vehicles.');
    }

    return user.id;
  }

  // Get vehicles belonging to the logged-in student.
  Future<List<Vehicle>> getMyVehicles() async {
    final response = await _client
        .from('vehicles')
        .select()
        .eq('owner_id', _userId)
        .order('created_at', ascending: false);

    return (response as List)
        .map(
          (item) => Vehicle.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  // Register a new vehicle.
  Future<Vehicle> addVehicle({
    required String vehicleName,
    required String vehicleModel,
    String? vehicleColor,
    required String registrationNumber,
    required String vehicleType,
    required int totalSeats,
  }) async {
    final response = await _client
        .from('vehicles')
        .insert({
          'owner_id': _userId,
          'vehicle_name': vehicleName.trim(),
          'vehicle_model': vehicleModel.trim(),
          'vehicle_color': vehicleColor?.trim().isEmpty == true
              ? null
              : vehicleColor?.trim(),
          'registration_number': registrationNumber.trim(),
          'vehicle_type': vehicleType.trim().toLowerCase(),
          'total_seats': totalSeats,
        })
        .select()
        .single();

    return Vehicle.fromJson(response);
  }

  // Update an existing vehicle.
  Future<Vehicle> updateVehicle({
    required String vehicleId,
    required String vehicleName,
    required String vehicleModel,
    String? vehicleColor,
    required String registrationNumber,
    required String vehicleType,
    required int totalSeats,
  }) async {
    final response = await _client
        .from('vehicles')
        .update({
          'vehicle_name': vehicleName.trim(),
          'vehicle_model': vehicleModel.trim(),
          'vehicle_color': vehicleColor?.trim().isEmpty == true
              ? null
              : vehicleColor?.trim(),
          'registration_number': registrationNumber.trim(),
          'vehicle_type': vehicleType.trim().toLowerCase(),
          'total_seats': totalSeats,
        })
        .eq('id', vehicleId)
        .eq('owner_id', _userId)
        .select()
        .single();

    return Vehicle.fromJson(response);
  }

  // Delete a vehicle belonging to the logged-in student.
  Future<void> deleteVehicle(String vehicleId) async {
    await _client
        .from('vehicles')
        .delete()
        .eq('id', vehicleId)
        .eq('owner_id', _userId);
  }
}
