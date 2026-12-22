
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/ride.dart';
import '../models/ride_stop.dart';

class RideService {
  final SupabaseClient _client = Supabase.instance.client;

  String get _userId {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw Exception('Please log in to continue.');
    }

    return user.id;
  }

  // Publish a basic ride.
  Future<Ride> publishRide({
    required String vehicleId,
    required String pickupLocation,
    required String destination,
    required DateTime departureTime,
    required int availableSeats,
    required double farePerSeat,
    String? notes,
  }) async {
    final response = await _client
        .from('rides')
        .insert({
          'driver_id': _userId,
          'vehicle_id': vehicleId,
          'pickup_location': pickupLocation,
          'destination': destination,
          'departure_time': departureTime.toIso8601String(),
          'available_seats': availableSeats,
          'fare_per_seat': farePerSeat,
          'notes': notes,
          'status': 'scheduled',
        })
        .select()
        .single();

    return Ride.fromJson(response);
  }

  // Publish a multi-stop ride using the Supabase RPC.
  Future<Ride> publishMultiStopRide({
    required String vehicleId,
    required String routeDirection,
    required int availableSeats,
    required double farePerSeat,
    String? notes,
    required List<RideStopDraft> stops,
  }) async {
    if (stops.length < 2) {
      throw Exception('A ride must have at least two stops.');
    }

    if (routeDirection != 'to_university' &&
        routeDirection != 'from_university') {
      throw Exception('Invalid route direction.');
    }

    final stopData = stops.asMap().entries.map((entry) {
      final index = entry.key;
      final stop = entry.value;

      return {
        'location_id': stop.location.id,
        'stop_type': stop.stopType,
        'stop_order': index + 1,
        'scheduled_at': stop.scheduledAt.toIso8601String(),
      };
    }).toList();

    final result = await _client.rpc(
      'publish_ride_with_stops',
      params: {
        'p_vehicle_id': vehicleId,
        'p_route_direction': routeDirection,
        'p_available_seats': availableSeats,
        'p_fare_per_seat': farePerSeat,
        'p_notes': notes,
        'p_stops': stopData,
      },
    );

    final rideId = result.toString();

    final rideResponse = await _client
        .from('rides')
        .select()
        .eq('id', rideId)
        .single();

    return Ride.fromJson(rideResponse);
  }

  // Get rides published by the logged-in driver.
  Future<List<Ride>> getMyRides() async {
    final response = await _client
        .from('rides')
        .select()
        .eq('driver_id', _userId)
        .order('departure_time', ascending: true);

    return (response as List)
        .map(
          (item) => Ride.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  // Get driver's rides with their individual stops and locations.
  Future<List<Map<String, dynamic>>> getMyRidesWithStops() async {
    final response = await _client
        .from('rides')
        .select('''
          *,
          ride_stops(
            id,
            location_id,
            stop_type,
            stop_order,
            scheduled_at,
            locations(
              name,
              city
            )
          )
        ''')
        .eq('driver_id', _userId)
        .order('departure_time', ascending: true);

    return (response as List)
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  // Search scheduled rides that still have available seats.
  Future<List<Map<String, dynamic>>> searchAvailableRides() async {
    final response = await _client
        .from('rides')
        .select('''
          *,
          ride_stops(
            id,
            location_id,
            stop_type,
            stop_order,
            scheduled_at,
            locations(
              id,
              name,
              city
            )
          )
        ''')
        .eq('status', 'scheduled')
        .gt('available_seats', 0)
        .gte(
          'departure_time',
          DateTime.now().toIso8601String(),
        )
        .order('departure_time', ascending: true);

    return (response as List)
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  // Update the status of one of the driver's rides.
  Future<void> updateRideStatus({
    required String rideId,
    required String status,
  }) async {
    const allowedStatuses = [
      'scheduled',
      'completed',
      'cancelled',
    ];

    if (!allowedStatuses.contains(status)) {
      throw Exception('Invalid ride status.');
    }

    await _client
        .from('rides')
        .update({
          'status': status,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', rideId)
        .eq('driver_id', _userId);
  }

  // Get accepted passengers of a ride.
  Future<List<Map<String, dynamic>>> getAcceptedPassengers(
    String rideId,
  ) async {
    // First, get accepted passenger IDs.
    final requests = await _client
        .from('ride_requests')
        .select('passenger_id')
        .eq('ride_id', rideId)
        .eq('status', 'accepted');

    final passengerIds = (requests as List)
        .map((item) => item['passenger_id'].toString())
        .toList();

    if (passengerIds.isEmpty) {
      return [];
    }

    // Next, get their profile information.
    final profiles = await _client
        .from('profiles')
        .select('id, full_name, avatar_url')
        .inFilter('id', passengerIds);

    return (profiles as List).map((item) {
      final profile = Map<String, dynamic>.from(item);

      return {
        'passenger_id': profile['id'],
        'profiles': profile,
      };
    }).toList();
  }
}
