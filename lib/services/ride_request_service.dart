
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/ride_request.dart';

class RideRequestService {
  final SupabaseClient _client = Supabase.instance.client;

  String get _userId {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw Exception('Please log in first.');
    }

    return user.id;
  }

  // Passenger sends a ride request.
  Future<String> requestRide({
    required String rideId,
    required int seatsRequested,
    String? message,
  }) async {
    final result = await _client.rpc(
      'request_ride',
      params: {
        'p_ride_id': rideId,
        'p_seats_requested': seatsRequested,
        'p_message': message,
      },
    );

    return result.toString();
  }

  // Driver accepts or rejects a passenger request.
  Future<String> respondToRequest({
    required String requestId,
    required bool accept,
  }) async {
    final result = await _client.rpc(
      'respond_to_ride_request',
      params: {
        'p_request_id': requestId,
        'p_accept': accept,
      },
    );

    return result.toString();
  }

  // Passenger cancels their request.
  Future<String> cancelRequest({
    required String requestId,
  }) async {
    final result = await _client.rpc(
      'cancel_ride_request',
      params: {
        'p_request_id': requestId,
      },
    );

    return result.toString();
  }

  // Get passenger requests with ride and driver details.
  Future<List<RideRequest>> getMyRequests() async {
    final response = await _client
        .from('ride_requests')
        .select('''
          *,
          rides!ride_requests_ride_id_fkey(
            status,
            pickup_location,
            destination,
            departure_time,
            driver_id,
            driver:profiles!rides_driver_id_fkey(
              id,
              full_name
            )
          )
        ''')
        .eq('passenger_id', _userId)
        .order('created_at', ascending: false);

    return (response as List)
        .map(
          (item) => RideRequest.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  // Get requests for rides published by the logged-in driver.
  Future<List<RideRequest>> getRequestsForMyRides() async {
    final ridesResponse = await _client
        .from('rides')
        .select('id')
        .eq('driver_id', _userId);

    final rideIds = (ridesResponse as List)
        .map((ride) => ride['id'].toString())
        .toList();

    if (rideIds.isEmpty) {
      return [];
    }

    final requestsResponse = await _client
        .from('ride_requests')
        .select()
        .inFilter('ride_id', rideIds)
        .order('created_at', ascending: false);

    return (requestsResponse as List)
        .map(
          (item) => RideRequest.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  // Get requests for one specific ride.
  Future<List<RideRequest>> getRequestsForRide(
    String rideId,
  ) async {
    final response = await _client
        .from('ride_requests')
        .select()
        .eq('ride_id', rideId)
        .order('created_at', ascending: false);

    return (response as List)
        .map(
          (item) => RideRequest.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }
}
