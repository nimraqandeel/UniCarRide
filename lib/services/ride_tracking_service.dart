
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RideTrackingService {
  final SupabaseClient _client = Supabase.instance.client;

  StreamSubscription<Position>? _positionSubscription;

  bool _isSaving = false;

  // Start driver's live GPS tracking.
  Future<void> startTracking(String rideId) async {
    final serviceEnabled =
        await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      throw Exception(
        'Please enable GPS/location services on your device.',
      );
    }

    LocationPermission permission =
        await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception(
        'Location permission is unavailable. '
        'Please enable it in your device settings.',
      );
    }

    await stopTracking();

    const settings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 10,
    );

    _positionSubscription =
        Geolocator.getPositionStream(
      locationSettings: settings,
    ).listen(
      (Position position) async {
        if (_isSaving) return;

        _isSaving = true;

        try {
          final locationData = {
            'ride_id': rideId,
            'latitude': position.latitude,
            'longitude': position.longitude,
            'accuracy': position.accuracy,
            'speed': position.speed,
            'heading': position.heading,
            'recorded_at':
                DateTime.now().toUtc().toIso8601String(),
          };

          await _client
              .from('ride_tracking')
              .upsert(
                locationData,
                onConflict: 'ride_id',
              );

          await _client
              .from('ride_location_history')
              .insert(locationData);
        } catch (error) {
          debugPrint('GPS save error: $error');
        } finally {
          _isSaving = false;
        }
      },
      onError: (error) {
        debugPrint('GPS stream error: $error');
      },
    );
  }

  // Stop GPS tracking.
  Future<void> stopTracking() async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;
  }

  // Update ride status with transition validation.
  Future<void> updateRideStatus(
    String rideId,
    String newStatus,
  ) async {
    const allowedTransitions = {
      'scheduled': [
        'in_progress',
        'completed',
        'cancelled',
      ],
      'in_progress': [
        'completed',
        'scheduled',
      ],
      'completed': <String>[],
      'cancelled': <String>[],
    };

    final ride = await _client
        .from('rides')
        .select('status')
        .eq('id', rideId)
        .single();

    final currentStatus = ride['status']?.toString();

    if (currentStatus == null ||
        !allowedTransitions.containsKey(currentStatus)) {
      throw Exception('Current ride status is invalid.');
    }

    if (!allowedTransitions[currentStatus]!.contains(newStatus)) {
      throw Exception(
        'Cannot change ride status from '
        '$currentStatus to $newStatus.',
      );
    }

    final updatedRide = await _client
        .from('rides')
        .update({
          'status': newStatus,
          'updated_at':
              DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', rideId)
        .eq('status', currentStatus)
        .select('id')
        .maybeSingle();

    if (updatedRide == null) {
      throw Exception(
        'Ride status was not updated. '
        'Please refresh and try again.',
      );
    }
  }

  // Get driver's latest location.
  Future<Map<String, dynamic>?> getLatestLocation(
    String rideId,
  ) async {
    final result = await _client
        .from('ride_tracking')
        .select()
        .eq('ride_id', rideId)
        .maybeSingle();

    if (result == null) return null;

    return Map<String, dynamic>.from(result);
  }

  // Get complete ride location history.
  Future<List<Map<String, dynamic>>> getLocationHistory(
    String rideId,
  ) async {
    final result = await _client
        .from('ride_location_history')
        .select()
        .eq('ride_id', rideId)
        .order('recorded_at', ascending: true);

    return List<Map<String, dynamic>>.from(result);
  }
}
