import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../domain/accident.dart';

enum GpsIssue {
  disabled('Location services are off.'),
  denied('Location permission denied.'),
  blocked('Allow location in app settings.'),
  timeout('GPS timed out. Try again outdoors.'),
  invalid('No recent GPS fix. Retry or choose manually.');

  const GpsIssue(this.message);
  final String message;
}

bool recentFix(Position fix) {
  final age = DateTime.now().difference(fix.timestamp);
  return validPoint(fix.latitude, fix.longitude) &&
      fix.accuracy.isFinite &&
      fix.accuracy >= 0 &&
      age >= const Duration(seconds: -10) &&
      age <= const Duration(seconds: 45);
}

class DeviceGps {
  Future<bool> enabled() => Geolocator.isLocationServiceEnabled();
  Future<LocationPermission> permission() => Geolocator.checkPermission();
  Future<LocationPermission> request() => Geolocator.requestPermission();
  Future<Position> position() => Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.high,
      timeLimit: Duration(seconds: 15),
    ),
  );
  Future<bool> approximate() async {
    try {
      return await Geolocator.getLocationAccuracy().timeout(
            const Duration(seconds: 2),
          ) ==
          LocationAccuracyStatus.reduced;
    } catch (_) {
      return false;
    }
  }

  Future<Position> read() async {
    if (!await enabled()) throw GpsIssue.disabled;
    var p = await permission();
    if (p == LocationPermission.denied) p = await request();
    if (p == LocationPermission.deniedForever) throw GpsIssue.blocked;
    if (p != LocationPermission.always && p != LocationPermission.whileInUse) {
      throw GpsIssue.denied;
    }
    final fix = await position();
    if (!recentFix(fix)) throw GpsIssue.invalid;
    return fix;
  }
}

String coordinates(LatLng p) =>
    '${p.latitude.toStringAsFixed(6)}, ${p.longitude.toStringAsFixed(6)}';

class PlaceLookup {
  Future<List<LatLng>> search(String query) async {
    final results = await Geocoding().locationFromAddress(
      query,
      locale: RegExp(r'[\u0600-\u06FF]').hasMatch(query)
          ? const Locale('ar', 'EG')
          : const Locale('en', 'EG'),
    );
    return results
        .where((r) => validPoint(r.latitude, r.longitude))
        .map((r) => LatLng(r.latitude, r.longitude))
        .toSet()
        .take(4)
        .toList();
  }

  Future<String> address(LatLng p) async {
    final marks = await Geocoding().placemarkFromCoordinates(
      p.latitude,
      p.longitude,
    );
    if (marks.isEmpty) return '';
    final m = marks.first;
    // Android often puts the full formatted address in street.
    final street = m.street?.trim() ?? '';
    if (street.contains(',') || street.contains('\u060c')) return street;
    return [
          m.name,
          m.street,
          m.subLocality,
          m.locality,
          m.subAdministrativeArea,
          m.administrativeArea,
          m.country,
        ]
        .whereType<String>()
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .join(', ');
  }
}

enum PinSource { gps, manual, draft, search }

class ReportLocation extends ChangeNotifier {
  ReportLocation({DeviceGps? gps, PlaceLookup? lookup})
    : gps = gps ?? DeviceGps(),
      lookup = lookup ?? PlaceLookup();
  final DeviceGps gps;
  final PlaceLookup lookup;
  Position? device;
  LatLng? pin;
  PinSource? source;
  GpsIssue? issue;
  bool locating = false,
      approximate = false,
      confirmed = false,
      resolving = false;
  String address = '';
  int _request = 0, _revision = 0;
  Timer? _debounce, _expiry;
  bool _closed = false;

  AccidentLocation? get submission {
    final p = pin;
    if (!confirmed || p == null || !validPoint(p.latitude, p.longitude)) {
      return null;
    }
    return AccidentLocation(
      lat: p.latitude,
      lng: p.longitude,
      address: address,
    );
  }

  Future<void> locate({bool replace = false}) async {
    if (locating || _closed) return;
    final id = ++_request;
    final revision = _revision;
    locating = true;
    issue = null;
    _expiry?.cancel();
    device = null;
    if (replace) confirmed = false;
    notifyListeners();
    try {
      final fix = await gps.read().timeout(const Duration(seconds: 30));
      final reduced = await gps.approximate();
      if (_closed || id != _request) return;
      device = fix;
      _expiry = Timer(const Duration(minutes: 2), () {
        device = null;
        issue = GpsIssue.invalid;
        notifyListeners();
      });
      approximate = reduced;
      if (revision == _revision && !confirmed && (replace || pin == null)) {
        select(LatLng(fix.latitude, fix.longitude), PinSource.gps);
      }
    } catch (e) {
      if (!_closed && id == _request) {
        issue = e is GpsIssue
            ? e
            : e is TimeoutException
            ? GpsIssue.timeout
            : GpsIssue.invalid;
      }
    } finally {
      if (!_closed && id == _request) {
        locating = false;
        notifyListeners();
      }
    }
  }

  void select(
    LatLng p,
    PinSource origin, {
    String label = '',
    bool moving = false,
  }) {
    if (_closed || !validPoint(p.latitude, p.longitude)) return;
    final version = ++_revision;
    _debounce?.cancel();
    pin = p;
    source = origin;
    confirmed = false;
    address = label;
    resolving = label.isEmpty;
    if (resolving) {
      _debounce = Timer(Duration(milliseconds: moving ? 700 : 350), () async {
        String result = '';
        try {
          result = await lookup.address(p).timeout(const Duration(seconds: 6));
        } catch (_) {}
        if (_closed || version != _revision) return;
        address = result;
        resolving = false;
        notifyListeners();
      });
    }
    notifyListeners();
  }

  void confirm() {
    if (pin == null) return;
    confirmed = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    _expiry?.cancel();
    _debounce?.cancel();
    super.dispose();
  }
}
