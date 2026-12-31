import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../accidents/domain/accident.dart';
import '../../../core/config/app_config.dart';

class OsrmRoute {
  const OsrmRoute({
    required this.points,
    required this.durationSeconds,
    required this.distanceMeters,
  });

  final List<LatLng> points;
  final double durationSeconds;
  final double distanceMeters;

  String get distanceLabel => distanceMeters < 1000
      ? '${distanceMeters.round()} m'
      : '${(distanceMeters / 1000).toStringAsFixed(1)} km';

  String get etaLabel {
    final mins = (durationSeconds / 60).ceil();
    if (mins <= 1) return '1 min';
    return '$mins mins';
  }
}

class OsrmService {
  OsrmService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  DateTime? _lastRequestAt;
  void dispose() => _client.close();

  Future<OsrmRoute?> fetchRoute({
    required LatLng origin,
    required LatLng destination,
  }) async {
    if (!validPoint(origin.latitude, origin.longitude) ||
        !validPoint(destination.latitude, destination.longitude)) {
      return null;
    }
    final now = DateTime.now();
    if (_lastRequestAt != null &&
        now.difference(_lastRequestAt!) < const Duration(seconds: 1)) {
      return null;
    }
    _lastRequestAt = now;

    final uri = Uri.parse(
      'https://router.project-osrm.org/route/v1/driving/'
      '${origin.longitude},${origin.latitude};'
      '${destination.longitude},${destination.latitude}'
      '?overview=full&geometries=geojson',
    );

    try {
      final res = await _client
          .get(uri, headers: {'User-Agent': AppConfig.osmUserAgent})
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;

      final json = jsonDecode(res.body) as Map<String, dynamic>;
      final routes = json['routes'] as List<dynamic>?;
      if (routes == null || routes.isEmpty) return null;

      final first = routes.first as Map<String, dynamic>;
      final geometry = first['geometry'] as Map<String, dynamic>?;
      final coords = geometry?['coordinates'] as List<dynamic>? ?? const [];

      final points = coords
          .whereType<List<dynamic>>()
          .where((c) => c.length >= 2)
          .map(
            (c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
          )
          .toList();

      final duration = first['duration'];
      final distance = first['distance'];
      if (points.length < 2 ||
          points.length != coords.length ||
          points.any((p) => !validPoint(p.latitude, p.longitude)) ||
          duration is! num ||
          !duration.isFinite ||
          duration < 0 ||
          distance is! num ||
          !distance.isFinite ||
          distance < 0) {
        return null;
      }
      return OsrmRoute(
        points: points,
        durationSeconds: duration.toDouble(),
        distanceMeters: distance.toDouble(),
      );
    } catch (_) {
      return null;
    }
  }
}
