import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:car_insurance_app/features/accidents/presentation/location_picker.dart';

import 'package:car_insurance_app/core/services/api_client.dart';

import 'package:car_insurance_app/features/accidents/data/report_location.dart';
import 'package:car_insurance_app/features/accidents/data/accident_repository.dart';
import 'package:car_insurance_app/features/accidents/domain/accident.dart';
import 'package:car_insurance_app/features/tracking/data/osrm_service.dart';
import 'package:car_insurance_app/features/tracking/data/truck_location_service.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';

class RecordingApi extends ApiClient {
  Map<String, dynamic>? sent;
  @override
  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) async {
    expect(path, '/api/accidents/create');
    sent = body;
    return {'accidentId': 'mock'};
  }
}

class FakeGps extends DeviceGps {
  bool on = true;
  LocationPermission grant = LocationPermission.whileInUse;
  final fix = Completer<Position>();
  @override
  Future<bool> enabled() async => on;
  @override
  Future<LocationPermission> permission() async => grant;
  @override
  Future<LocationPermission> request() async => grant;
  @override
  Future<Position> position() => fix.future;
  @override
  Future<bool> approximate() async => true;
}

class FakePlaces extends PlaceLookup {
  final searchResult = Completer<List<LatLng>>();
  int calls = 0;
  @override
  Future<List<LatLng>> search(String query) {
    calls++;
    return searchResult.future;
  }

  final pending = Completer<String>();
  @override
  Future<String> address(LatLng p) async {
    if (p.latitude == 30) return pending.future;
    throw Exception('offline');
  }
}

Position fix({int age = 0}) => Position(
  longitude: 31.25,
  latitude: 30.05,
  timestamp: DateTime.now().subtract(Duration(seconds: age)),
  accuracy: 75,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);
void main() {
  const first = LatLng(30, 31), second = LatLng(-34, 151);
  late FakeGps gps;
  late FakePlaces places;
  late ReportLocation model;
  setUp(() {
    gps = FakeGps();
    places = FakePlaces();
    model = ReportLocation(gps: gps, lookup: places);
  });
  tearDown(() => model.dispose());

  test('malformed, missing and legacy placeholders cannot become pins', () {
    for (final p in [
      const LatLng(20, 0),
      const LatLng(0, 0),
      const LatLng(30, 181),
      const LatLng(double.nan, 31),
    ]) {
      model.select(p, PinSource.draft);
      model.confirm();
      expect(model.submission, isNull);
    }
    expect(
      AccidentLocation.fromMap({'lat': '30', 'lng': 31}).hasCoordinates,
      isFalse,
    );
  });

  for (final issue in [GpsIssue.disabled, GpsIssue.denied, GpsIssue.blocked]) {
    test('GPS failure $issue leaves manual selection available', () async {
      gps.on = issue != GpsIssue.disabled;
      gps.grant = issue == GpsIssue.blocked
          ? LocationPermission.deniedForever
          : LocationPermission.denied;
      await model.locate();
      expect(model.issue, issue);
      expect(model.locating, isFalse);
      expect(model.pin, isNull);
      model.select(first, PinSource.manual);
      model.confirm();
      expect(model.submission?.lat, 30);
    });
  }
  testWidgets('GPS timeout releases spinner', (tester) async {
    final request = model.locate();
    await tester.pump(const Duration(seconds: 31));
    await request;
    expect(model.issue, GpsIssue.timeout);
    expect(model.locating, isFalse);
    expect(model.pin, isNull);
  });

  test('old GPS is rejected', () async {
    gps.fix.complete(fix(age: 120));
    await model.locate();
    expect(model.issue, GpsIssue.invalid);
    expect(model.pin, isNull);
  });

  test('current fix initializes an unconfirmed pin with accuracy', () async {
    gps.fix.complete(fix());
    await model.locate();
    expect(model.pin, const LatLng(30.05, 31.25));
    expect(model.device?.accuracy, 75);
    expect(model.approximate, isTrue);
    expect(model.submission, isNull);
  });

  for (final source in [PinSource.manual, PinSource.draft, PinSource.search]) {
    test('$source survives delayed GPS and requires confirmation', () async {
      if (source == PinSource.draft) model.select(second, source);
      final request = model.locate();
      if (source != PinSource.draft) model.select(second, source);
      gps.fix.complete(fix());
      await request;
      expect(model.pin, second);
      expect(model.device?.longitude, 31.25);
      expect(model.submission, isNull);
      model.confirm();
      final selected = model.submission!;
      final payload = accidentPayload(
        selected.lat,
        selected.lng,
        selected.address,
      );
      expect(payload, {'lat': -34.0, 'lng': 151.0, 'address': ''});
      final saved = Accident.fromMap('test', {'location': payload});
      expect(saved.location.lat, -34);
      expect(saved.location.lng, 151);
      model.select(first, PinSource.manual);
      expect(model.submission, isNull);
    });
  }
  testWidgets('late address cannot replace new pin, offline still submits', (
    tester,
  ) async {
    model.select(first, PinSource.manual);
    await tester.pump(const Duration(milliseconds: 400));
    model.select(second, PinSource.manual);
    places.pending.complete('Old address');
    await tester.pump(const Duration(milliseconds: 400));
    expect(model.resolving, isFalse);
    model.confirm();
    expect(model.submission?.address, '');
    expect(model.submission?.lng, 151);
    model.dispose();
    await tester.pump(const Duration(seconds: 7));
    model = ReportLocation();
  });
  testWidgets('search waits for submit and ignores results after editing', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LocationPicker(model: model, expanded: false, expand: () {}),
        ),
      ),
    );
    final field = find.byType(TextField);
    await tester.enterText(field, 'First street');
    expect(places.calls, 0);
    await tester.tap(find.byTooltip('Search places'));
    await tester.pump();
    expect(places.calls, 1);
    await tester.enterText(field, 'New street');
    places.searchResult.complete([second]);
    await tester.pump();
    expect(find.text(coordinates(second)), findsNothing);
    expect(model.pin, isNull);
    await tester.pump(const Duration(seconds: 9));
  });
  test('unknown, stale and future truck timestamps are not live', () {
    final now = DateTime.now();
    expect(staleTracking(null, now), isTrue);
    expect(
      staleTracking(now.subtract(const Duration(minutes: 3)), now),
      isTrue,
    );
    expect(staleTracking(now.add(const Duration(minutes: 3)), now), isTrue);
    expect(staleTracking(now, now), isFalse);
  });
  test(
    'report repository posts exactly the confirmed coordinates and address',
    () async {
      final api = RecordingApi();
      final repo = AccidentRepository(apiClient: api);
      model.select(second, PinSource.search, label: 'Selected place');
      model.confirm();
      final point = model.submission!;
      expect(
        await repo.createAccident(
          description: 'testing',
          incidentAt: '2026-12-01',
          lat: point.lat,
          lng: point.lng,
          address: point.address,
        ),
        'mock',
      );
      expect(api.sent?['location'], {
        'lat': -34.0,
        'lng': 151.0,
        'address': 'Selected place',
      });
      await expectLater(
        repo.createAccident(
          description: 'testing',
          incidentAt: '2026-12-01',
          lat: 20,
          lng: 0,
        ),
        throwsArgumentError,
      );
    },
  );

  test('OSRM requests longitude first and decodes road geometry', () async {
    dotenv.loadFromString(envString: 'OSM_USER_AGENT=unit-test');
    Uri? uri;
    final service = OsrmService(
      client: MockClient((r) async {
        uri = r.url;
        return http.Response(
          '{"routes":[{"duration":95,"distance":1234,"geometry":{"coordinates":[[31,30],[151,-34]]}}]}',
          200,
        );
      }),
    );
    addTearDown(service.dispose);
    final route = await service.fetchRoute(origin: first, destination: second);
    expect(uri?.path, endsWith('/31.0,30.0;151.0,-34.0'));
    expect(route?.points, [first, second]);
    expect(route?.distanceLabel, '1.2 km');
    expect(route?.etaLabel, '2 mins');
  });
  test('OSRM errors never produce a straight line', () async {
    dotenv.loadFromString(envString: 'OSM_USER_AGENT=unit-test');
    for (final res in [
      http.Response('', 503),
      http.Response('bad', 200),
      http.Response('{"routes":[]}', 200),
      http.Response(
        '{"routes":[{"geometry":{"coordinates":[[30,31],[30,95]]},"duration":1,"distance":2}]}',
        200,
      ),
    ]) {
      final service = OsrmService(client: MockClient((_) async => res));
      addTearDown(service.dispose);
      expect(
        await service.fetchRoute(origin: first, destination: second),
        isNull,
      );
    }
  });
}
