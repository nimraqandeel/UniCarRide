
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/location.dart';

class LocationService {
  final SupabaseClient _client = Supabase.instance.client;

  // Get all active locations, including their map coordinates.
  Future<List<RideLocation>> getActiveLocations() async {
    final response = await _client
        .from('locations')
        .select('id, name, city, is_active, latitude, longitude')
        .eq('is_active', true)
        .order('city')
        .order('name');

    return (response as List)
        .map(
          (item) => RideLocation.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  // Search existing active locations by name.
  Future<List<RideLocation>> searchLocations(String query) async {
    final searchText = query.trim();

    if (searchText.isEmpty) {
      return [];
    }

    final response = await _client
        .from('locations')
        .select('id, name, city, is_active, latitude, longitude')
        .eq('is_active', true)
        .ilike('name', '%$searchText%')
        .order('name')
        .limit(20);

    return (response as List)
        .map(
          (item) => RideLocation.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  // Save a custom map location or reuse an existing location.
  Future<RideLocation> saveOrGetLocation({
    required String name,
    required String city,
    required double latitude,
    required double longitude,
  }) async {
    final response = await _client.rpc(
      'save_or_get_location',
      params: {
        'p_name': name.trim(),
        'p_city': city.trim(),
        'p_latitude': latitude,
        'p_longitude': longitude,
      },
    );

    dynamic locationData = response;

    // Support either a single returned row or a one-row list.
    if (locationData is List) {
      if (locationData.isEmpty) {
        throw Exception('The location could not be saved.');
      }

      locationData = locationData.first;
    }

    if (locationData is! Map) {
      throw Exception('Unexpected location response from Supabase.');
    }

    return RideLocation.fromJson(
      Map<String, dynamic>.from(locationData),
    );
  }
}
