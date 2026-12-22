
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class RouteResult {
  final List<LatLng> points;
  final double distanceKm;
  final double durationMinutes;

  const RouteResult({
    required this.points,
    required this.distanceKm,
    required this.durationMinutes,
  });
}

class RouteService {
  static const String _baseUrl =
      'https://router.project-osrm.org/route/v1/driving/';

  static Future<RouteResult> getRoute({
    required List<LatLng> locations,
  }) async {
    if (locations.length < 2) {
      throw Exception('At least two locations are required.');
    }

    final coordinates = locations
        .map((point) => '${point.longitude},${point.latitude}')
        .join(';');

    final uri = Uri.parse(
      '$_baseUrl$coordinates'
      '?overview=full&geometries=geojson&steps=false',
    );

    final response = await http
        .get(uri, headers: {
          'User-Agent': 'UniCarRide/1.0',
        })
        .timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) {
      throw Exception(
        'Routing request failed: ${response.statusCode}',
      );
    }

    final data = jsonDecode(response.body);

    if (data['code'] != 'Ok' ||
        data['routes'] == null ||
        (data['routes'] as List).isEmpty) {
      throw Exception('No road route was found.');
    }

    final route = data['routes'][0];

    final coordinatesList =
        route['geometry']['coordinates'] as List;

    final points = coordinatesList.map((coordinate) {
      return LatLng(
        (coordinate[1] as num).toDouble(),
        (coordinate[0] as num).toDouble(),
      );
    }).toList();

    return RouteResult(
      points: points,
      distanceKm:
          (route['distance'] as num).toDouble() / 1000,
      durationMinutes:
          (route['duration'] as num).toDouble() / 60,
    );
  }
}
