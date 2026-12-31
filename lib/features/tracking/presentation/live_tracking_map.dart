import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/premium.dart';
import '../../../core/widgets/state_views.dart';
import '../../accidents/domain/accident.dart';

import '../../accidents/presentation/accident_providers.dart';
import '../data/truck_location_service.dart';
import '../data/osrm_service.dart';
import 'navigation_map_style.dart';

class LiveTrackingMap extends StatelessWidget {
  const LiveTrackingMap({
    super.key,
    required this.accident,
    this.expanded = false,
    this.deviceLocation = false,
  });

  final Accident accident;
  final bool expanded;
  final bool deviceLocation;

  @override
  Widget build(BuildContext context) {
    final destination = accident.status == AccidentStatus.toMechanic
        ? accident.mechanicLocation
        : accident.location;
    if (destination == null || !destination.hasCoordinates) {
      return const Center(child: Text('Destination location is unavailable.'));
    }
    final map = _TrackingMapView(
      key: ValueKey(
        '${accident.id}-$deviceLocation-${accident.assignedTruckId}-${accident.status}-${destination.lat}-${destination.lng}',
      ),
      accident: accident,
      expanded: expanded,
      deviceLocation: deviceLocation,
    );
    return expanded ? map : SizedBox(height: 320, child: map);
  }
}

class _TrackingMapView extends StatefulWidget {
  const _TrackingMapView({
    super.key,
    required this.accident,
    required this.expanded,
    required this.deviceLocation,
  });

  final Accident accident;
  final bool expanded;
  final bool deviceLocation;

  @override
  State<_TrackingMapView> createState() => _TrackingMapViewState();
}

class _TrackingMapViewState extends State<_TrackingMapView>
    with SingleTickerProviderStateMixin {
  final _map = MapController();
  final _osrm = OsrmService();
  late final AnimationController _animation;
  StreamSubscription<dynamic>? _subscription;
  LatLng? _from;
  LatLng? _truck;
  OsrmRoute? _route;
  DateTime? _lastRouteFetch;
  DateTime? _updated;
  double _heading = 0;
  String? _locationError;
  bool _fetching = false, _failed = false, _expanded = false;
  int _generation = 0;
  Timer? _expiry;
  LatLng? _routeOrigin;
  bool get _stale => staleTracking(_updated, DateTime.now());
  bool get _active =>
      widget.accident.status.isLiveTrackingStage ||
      (widget.deviceLocation &&
          (widget.accident.status == AccidentStatus.accepted ||
              widget.accident.status == AccidentStatus.assigned));
  void _clear([String? message]) {
    _generation++;
    _expiry?.cancel();
    _truck = null;
    _updated = null;
    _route = null;
    _routeOrigin = null;
    _failed = false;
    _fetching = false;
    _lastRouteFetch = null;
    _locationError = message;
  }

  bool _follow = true;
  bool _mapReady = false;

  LatLng get _destination {
    final mechanic = widget.accident.mechanicLocation;
    if (widget.accident.status == AccidentStatus.toMechanic &&
        mechanic != null) {
      return LatLng(mechanic.lat, mechanic.lng);
    }
    return LatLng(widget.accident.location.lat, widget.accident.location.lng);
  }

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..value = 1;
    _subscribe();
  }

  Future<void> _subscribe() async {
    final previous = _subscription;
    _subscription = null;
    final request = ++_generation;
    await previous?.cancel();
    if (!mounted || request != _generation || _expanded) return;
    setState(_clear);
    if (!_active) return;
    final generation = _generation;
    if (!widget.deviceLocation) {
      _subscription = FirebaseFirestore.instance
          .collection('liveLocations')
          .doc(widget.accident.id)
          .snapshots()
          .listen(
            (snapshot) {
              final data = snapshot.data();
              if (!mounted || _expanded) return;
              if (data == null ||
                  widget.accident.assignedTruckId == null ||
                  data['truckId'] != widget.accident.assignedTruckId) {
                setState(_clear);
                return;
              }
              _receiveLocation(data);
            },
            onError: (Object error) {
              if (mounted) {
                setState(() => _clear('Live GPS is unavailable.'));
              }
            },
          );
      return;
    }
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const _DeviceGpsException('Turn on location services.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw const _DeviceGpsException('Location permission is required.');
      }
      if (!mounted || generation != _generation || _expanded) return;
      _subscription =
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.bestForNavigation,
              distanceFilter: 8,
            ),
          ).listen(
            (Position position) {
              _receiveLocation({
                'lat': position.latitude,
                'lng': position.longitude,
                'heading': position.heading,
                'updatedAt': Timestamp.fromDate(position.timestamp),
              });
            },
            onError: (Object error) {
              if (mounted) {
                setState(() => _clear('Could not read device GPS.'));
              }
            },
          );
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _locationError = error is _DeviceGpsException
            ? error.message
            : 'Could not read device GPS.',
      );
    }
  }

  LatLng? get _animatedPosition {
    if (_truck == null) return null;
    final from = _from ?? _truck!;
    final t = Curves.easeInOut.transform(_animation.value);
    return LatLng(
      from.latitude + (_truck!.latitude - from.latitude) * t,
      from.longitude + (_truck!.longitude - from.longitude) * t,
    );
  }

  void _receiveLocation(Map<String, dynamic> data) {
    if (!mounted || _expanded) return;
    final location = AccidentLocation.fromMap(data);
    if (!location.hasCoordinates) {
      setState(() => _clear('Invalid GPS position'));
      return;
    }
    final next = LatLng(location.lat, location.lng);
    final timestamp = data['recordedAt'] ?? data['updatedAt'];
    final time = timestamp is Timestamp ? timestamp.toDate() : null;
    if (_updated != null &&
        time != null &&
        time.isBefore(_updated!) &&
        !staleTracking(_updated, DateTime.now())) {
      return;
    }
    _expiry?.cancel();
    if (!staleTracking(time, DateTime.now())) {
      _expiry = Timer(
        time!
            .add(const Duration(minutes: 2, seconds: 1))
            .difference(DateTime.now()),
        () {
          if (mounted) {
            setState(() {
              _route = null;
              _lastRouteFetch = null;
            });
          }
        },
      );
    }
    final heading = data['heading'];
    final first = _truck == null;
    final changed = _truck != next;
    if (heading is num && heading.isFinite && heading >= 0) {
      _heading = heading.toDouble() % 360;
    } else if (!first && changed) {
      _heading = Geolocator.bearingBetween(
        _truck!.latitude,
        _truck!.longitude,
        next.latitude,
        next.longitude,
      );
    }
    final from = _animatedPosition ?? next;
    setState(() {
      _updated = time;
      if (_stale) _route = null;
      _locationError = null;
      if (changed) {
        _from = from;
        _truck = next;
      }
    });
    if (changed) {
      _animation.forward(from: 0);
      if (_mapReady && _follow) {
        if (first) {
          _fitJourney();
        } else {
          if (const Distance().as(LengthUnit.Meter, _map.camera.center, next) >
              20) {
            _map.move(next, _map.camera.zoom);
          }
        }
      }
    }
    _updateRoute(next);
  }

  Future<void> _updateRoute(LatLng position) async {
    final now = DateTime.now();
    if (_stale ||
        !_active ||
        _fetching ||
        (_route != null &&
            _routeOrigin != null &&
            const Distance().as(LengthUnit.Meter, _routeOrigin!, position) <
                50) ||
        (_lastRouteFetch != null &&
            now.difference(_lastRouteFetch!) < const Duration(seconds: 30))) {
      return;
    }
    _lastRouteFetch = now;
    _fetching = true;
    final generation = _generation;
    _routeOrigin = position;
    final destination = _destination;
    final route = await _osrm.fetchRoute(
      origin: position,
      destination: destination,
    );
    if (!mounted || generation != _generation) return;
    setState(() {
      _fetching = false;
      _failed = route == null;
      _route = _stale ? null : route;
    });
  }

  Future<void> _expand() async {
    final id = widget.accident.id;
    setState(() {
      _expanded = true;
      _clear();
    });
    await _subscription?.cancel();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Live tracking')),
          body: Consumer(
            builder: (context, ref, _) {
              final current = ref.watch(accidentDetailProvider(id));
              return current.when(
                loading: () => LoadingView(
                  message: 'Loading tracking...',
                  onRetry: () => ref.invalidate(accidentDetailProvider(id)),
                ),
                error: (_, _) => ErrorView(
                  message: 'Tracking unavailable',
                  onRetry: () => ref.invalidate(accidentDetailProvider(id)),
                ),
                data: (job) => job == null || !job.status.isLiveTrackingStage
                    ? const Center(child: Text('Tracking ended'))
                    : SafeArea(
                        child: Column(
                          children: [
                            Expanded(
                              child: LiveTrackingMap(
                                accident: job,
                                expanded: true,
                              ),
                            ),
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxHeight:
                                    MediaQuery.sizeOf(context).height * .32,
                              ),
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  children: [
                                    StatusBadge(job.status),
                                    const SizedBox(height: 8),
                                    if (job.status == AccidentStatus.toMechanic)
                                      DetailLine(
                                        Icons.build_outlined,
                                        job.mechanicShopName ?? 'Mechanic shop',
                                      )
                                    else
                                      DetailLine(
                                        Icons.place_outlined,
                                        job.location.address.isEmpty
                                            ? 'Accident pickup'
                                            : job.location.address,
                                      ),
                                    if (job.assignedTruckName != null)
                                      DetailLine(
                                        Icons.local_shipping_outlined,
                                        job.assignedTruckName!,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
              );
            },
          ),
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _expanded = false);
    _subscribe();
  }

  void _fitJourney() {
    if (!_mapReady) return;
    final truck = _truck;
    if (truck == null || truck == _destination) {
      _map.move(truck ?? _destination, 16);
      return;
    }
    _map.fitCamera(
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints([truck, _destination]),
        padding: const EdgeInsets.all(55),
        maxZoom: 16,
      ),
    );
  }

  void _zoom(double delta) {
    if (!_mapReady) return;
    final camera = _map.camera;
    _map.move(camera.center, (camera.zoom + delta).clamp(3.0, 19.0));
  }

  @override
  void dispose() {
    _expiry?.cancel();
    _osrm.dispose();
    _subscription?.cancel();
    _animation.dispose();
    _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stale = _stale;

    final accident = widget.accident.location;
    final shop = widget.accident.mechanicLocation;
    final status =
        _locationError ??
        (!_active
            ? 'Tracking ended'
            : _truck == null
            ? (widget.deviceLocation
                  ? 'Waiting for device GPS'
                  : 'Waiting for truck GPS')
            : stale
            ? 'Last known location - GPS stale'
            : _failed
            ? 'Driving route unavailable'
            : _route != null
            ? '${_route!.distanceLabel} | ETA ${_route!.etaLabel}'
            : widget.deviceLocation
            ? 'Device GPS'
            : 'Truck location live');
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.expanded ? 0 : 16),
      child: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: _destination,
              initialZoom: 16,
              minZoom: 3,
              maxZoom: 19,
              onMapReady: () {
                _mapReady = true;
                if (_truck != null && _follow) _fitJourney();
              },
              onPositionChanged: (camera, hasGesture) {
                if (hasGesture && _follow) setState(() => _follow = false);
              },
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all,
              ),
            ),
            children: [
              NavigationMapLayer(
                children: [
                  if (_route != null)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: _route!.points,
                          strokeWidth: 9,
                          color: Colors.white,
                        ),
                        Polyline(
                          points: _route!.points,
                          strokeWidth: 7,
                          color: NavigationMapStyle.routeOutline,
                        ),
                        Polyline(
                          points: _route!.points,
                          strokeWidth: 5,
                          color: theme.brightness == Brightness.dark
                              ? theme.colorScheme.primary
                              : NavigationMapStyle.routeBlue,
                        ),
                      ],
                    ),
                  MarkerLayer(
                    markers: [
                      if (accident.hasCoordinates)
                        Marker(
                          point: LatLng(accident.lat, accident.lng),
                          width: 42,
                          height: 42,
                          alignment: Alignment.topCenter,
                          child: const Icon(
                            Icons.location_pin,
                            color: Colors.red,
                            size: 42,
                            semanticLabel: 'Accident',
                          ),
                        ),
                      if (shop != null && shop.hasCoordinates)
                        Marker(
                          point: LatLng(shop.lat, shop.lng),
                          width: 34,
                          height: 34,
                          child: const CircleAvatar(
                            backgroundColor: Colors.teal,
                            child: Icon(
                              Icons.build,
                              color: Colors.white,
                              size: 20,
                              semanticLabel: 'Mechanic',
                            ),
                          ),
                        ),
                    ],
                  ),
                  AnimatedBuilder(
                    animation: _animation,
                    builder: (context, _) {
                      final point = _animatedPosition;
                      return MarkerLayer(
                        markers: [
                          if (point != null)
                            Marker(
                              point: point,
                              width: 42,
                              height: 42,
                              child: Transform.rotate(
                                angle: _heading * math.pi / 180,
                                child: const CustomPaint(
                                  painter: _NavigationArrowPainter(),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          Positioned(
            left: 10,
            top: 10,
            right: 64,
            child: Align(
              alignment: Alignment.topLeft,
              child: Material(
                color: theme.colorScheme.surface,
                elevation: 2,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      status,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color:
                            _failed ||
                                stale && _truck != null ||
                                _locationError != null
                            ? theme.colorScheme.error
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 10,
            top: 10,
            bottom: 28,
            child: SingleChildScrollView(
              child: Material(
                color: theme.colorScheme.surface,
                elevation: 2,
                borderRadius: BorderRadius.circular(12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Zoom in',
                      onPressed: () => _zoom(1),
                      icon: const Icon(Icons.add),
                    ),
                    IconButton(
                      tooltip: 'Zoom out',
                      onPressed: () => _zoom(-1),
                      icon: const Icon(Icons.remove),
                    ),
                    IconButton(
                      tooltip: 'Show journey',
                      onPressed: () {
                        setState(() => _follow = true);
                        _fitJourney();
                      },
                      icon: Icon(_follow ? Icons.my_location : Icons.gps_fixed),
                    ),
                    if (!widget.expanded)
                      IconButton(
                        tooltip: 'Expand map',
                        onPressed: _expand,
                        icon: const Icon(Icons.fullscreen),
                      ),
                    if (_failed && _truck != null && !_stale)
                      IconButton(
                        tooltip: 'Retry route',
                        onPressed: () {
                          _lastRouteFetch = null;
                          _updateRoute(_truck!);
                        },
                        icon: const Icon(Icons.route),
                      ),
                    if (_locationError != null)
                      IconButton(
                        tooltip: 'Retry GPS',
                        onPressed: _subscribe,
                        icon: const Icon(Icons.refresh),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const Positioned(
            bottom: 4,
            right: 4,
            child: NavigationMapAttribution(),
          ),
        ],
      ),
    );
  }
}

class _DeviceGpsException implements Exception {
  const _DeviceGpsException(this.message);
  final String message;
}

class _NavigationArrowPainter extends CustomPainter {
  const _NavigationArrowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = ui.Path()
      ..moveTo(w * .5, h * .08)
      ..lineTo(w * .91, h * .88)
      ..lineTo(w * .5, h * .68)
      ..lineTo(w * .09, h * .88)
      ..close();
    canvas.drawShadow(path, Colors.black54, 4, true);
    canvas.drawPath(path, Paint()..color = Colors.white);
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(path, Paint()..color = NavigationMapStyle.routeBlue);
  }

  @override
  bool shouldRepaint(covariant _NavigationArrowPainter oldDelegate) => false;
}
