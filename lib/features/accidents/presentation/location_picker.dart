import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/premium.dart';

import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../tracking/presentation/navigation_map_style.dart';
import '../data/report_location.dart';

class LocationPicker extends StatefulWidget {
  const LocationPicker({
    super.key,
    required this.model,
    required this.expanded,
    required this.expand,
  });
  final ReportLocation model;
  final bool expanded;
  final VoidCallback expand;
  @override
  State<LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends State<LocationPicker>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final map = MapController();
  late final AnimationController camera = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  )..addListener(_frame);
  late LatLng start, end;
  late double zoom;
  bool ready = false, manual = false, settings = false, dragging = false;
  LatLng? previous;
  ReportLocation get model => widget.model;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    previous = model.pin;
    model.addListener(_changed);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && settings) {
      settings = false;
      model.locate(replace: model.source == PinSource.gps);
    }
  }

  void _changed() {
    final p = model.pin;
    if (p != null && p != previous && ready && !dragging) {
      start = map.camera.center;
      zoom = map.camera.zoom;
      end = p;
      // Avoid requesting street tiles along a cross-city or international jump.
      if (const Distance().as(LengthUnit.Meter, start, end) > 2000) {
        camera.stop();
        map.move(end, 16);
        start = end;
        zoom = 16;
      }
      camera.forward(from: 0);
    }
    previous = p;
    setState(() {});
  }

  void _frame() {
    final t = Curves.easeOutCubic.transform(camera.value);
    map.move(
      LatLng(
        start.latitude + (end.latitude - start.latitude) * t,
        start.longitude + (end.longitude - start.longitude) * t,
      ),
      zoom + (17 - zoom) * t,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    model.removeListener(_changed);
    camera.dispose();
    map.dispose();
    super.dispose();
  }

  Future<void> _settings(bool app) async {
    settings = true;
    try {
      if (await (app
          ? Geolocator.openAppSettings()
          : Geolocator.openLocationSettings())) {
        return;
      }
    } catch (_) {}
    settings = false;
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Open Location in Android Settings.')),
      );
    }
  }

  Widget _map() {
    final fix = model.device;
    final p = model.pin;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        fit: StackFit.expand,
        children: [
          FlutterMap(
            mapController: map,
            options: MapOptions(
              initialCenter:
                  p ??
                  LatLngBounds(
                    const LatLng(-80, -180),
                    const LatLng(80, 180),
                  ).center, // Unmarked world overview.
              initialZoom: p == null ? 1 : 17,
              minZoom: 1,
              maxZoom: 19,
              interactionOptions: const InteractionOptions(
                keyboardOptions: KeyboardOptions.disabled(),
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
              onMapReady: () {
                ready = true;
                final latest = model.pin;
                if (latest != null && latest != p) map.move(latest, 17);
              },
              onTap: (_, point) {
                camera.stop();
                model.select(point, PinSource.manual);
              },
              onMapEvent: (event) {
                if (event is! MapEventWithMove ||
                    !const {
                      MapEventSource.onDrag,
                      MapEventSource.onMultiFinger,
                      MapEventSource.flingAnimationController,
                      MapEventSource.doubleTapZoomAnimationController,
                      MapEventSource.scrollWheel,
                      MapEventSource.doubleTapHold,
                    }.contains(event.source)) {
                  return;
                }
                final c = event.camera;
                if (c.center == model.pin) return;
                camera.stop();
                dragging = true;
                model.select(c.center, PinSource.manual, moving: true);
                dragging = false;
              },
            ),
            children: [
              NavigationMapLayer(
                children: [
                  if (fix != null)
                    CircleLayer(
                      circles: [
                        CircleMarker(
                          point: LatLng(fix.latitude, fix.longitude),
                          radius: fix.accuracy,
                          useRadiusInMeter: true,
                          color: Colors.blue.withValues(alpha: .13),
                          borderColor: Colors.blueAccent,
                          borderStrokeWidth: 1,
                        ),
                        CircleMarker(
                          point: LatLng(fix.latitude, fix.longitude),
                          radius: 9,
                          color: Colors.blue,
                          borderColor: Colors.white,
                          borderStrokeWidth: 3,
                        ),
                      ],
                    ),
                  if (p != null)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: p,
                          alignment: Alignment.topCenter,
                          width: 44,
                          height: 44,
                          child: const Icon(
                            Icons.location_pin,
                            color: Color(0xffd52b32),
                            size: 44,
                            semanticLabel: 'Accident location',
                            shadows: [
                              Shadow(color: Colors.white, blurRadius: 4),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              const Align(
                alignment: Alignment.bottomRight,
                child: NavigationMapAttribution(),
              ),
            ],
          ),
          Positioned(
            top: 8,
            right: 8,
            child: Material(
              elevation: 3,
              borderRadius: BorderRadius.circular(16),
              child: Column(
                children: [
                  IconButton(
                    tooltip: widget.expanded ? 'Collapse map' : 'Expand map',
                    onPressed: widget.expand,
                    icon: Icon(
                      widget.expanded
                          ? Icons.fullscreen_exit
                          : Icons.fullscreen,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Use current GPS location',
                    onPressed: model.locating
                        ? null
                        : () => model.locate(replace: true),
                    icon: const Icon(Icons.my_location),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = model.pin;
    final issue = model.issue;
    final fix = model.device;
    final showMap = manual || p != null;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PlaceSearch(model: model),
        const SizedBox(height: 8),
        if (showMap) ...[
          SizedBox(
            height: widget.expanded
                ? (MediaQuery.sizeOf(context).height - 350)
                      .clamp(260, 1200)
                      .toDouble()
                : 260,
            child: _map(),
          ),
          const SizedBox(height: 6),
          Text(
            'Tap or pan to adjust the red accident pin.',
            style: theme.textTheme.bodySmall,
          ),
        ],
        if (model.locating) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('Detecting your current location...'),
          ),
        ],
        if (issue != null) ...[
          Text(issue.message, style: TextStyle(color: theme.colorScheme.error)),
          Wrap(
            children: [
              TextButton(
                onPressed: () =>
                    model.locate(replace: model.source == PinSource.gps),
                child: const Text('Retry GPS'),
              ),
              if (issue == GpsIssue.disabled ||
                  issue == GpsIssue.blocked ||
                  issue == GpsIssue.denied)
                TextButton(
                  onPressed: () => _settings(issue != GpsIssue.disabled),
                  child: Text(
                    issue == GpsIssue.disabled
                        ? 'Enable Location Services'
                        : 'Open App Settings',
                  ),
                ),
            ],
          ),
        ],
        if (!showMap)
          OutlinedButton.icon(
            onPressed: () => setState(() => manual = true),
            icon: const Icon(Icons.map_outlined),
            label: const Text('Choose Location Manually'),
          ),
        if (fix != null)
          Text(
            '${model.approximate || fix.accuracy > 75 ? "Approximate GPS - check pin" : "GPS fix"}  +/- ${fix.accuracy.ceil()} m',
            style: theme.textTheme.bodySmall,
          ),
        if (p != null)
          Card(
            margin: const EdgeInsets.only(top: 8),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(switch (model.source) {
                    PinSource.draft => 'Restored draft location',
                    PinSource.gps => 'Selected GPS location',
                    _ => 'Accident location',
                  }, style: theme.textTheme.titleMedium),
                  if (model.resolving) const Text('Looking up address...'),
                  if (model.address.isNotEmpty)
                    DetailLine(Icons.place_outlined, model.address),
                  Text(coordinates(p), style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 8),
                  if (model.confirmed)
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_circle,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 6),
                            const Flexible(child: Text('Location confirmed')),
                          ],
                        ),
                        if (!widget.expanded)
                          TextButton(
                            onPressed: widget.expand,
                            child: const Text('Edit'),
                          ),
                      ],
                    )
                  else
                    FilledButton.icon(
                      onPressed: () {
                        camera.stop();
                        map.move(p, map.camera.zoom);
                        model.confirm();
                        if (widget.expanded) widget.expand();
                      },
                      icon: const Icon(Icons.place_outlined),
                      label: const Text('Confirm Location'),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _PlaceSearch extends StatefulWidget {
  const _PlaceSearch({required this.model});
  final ReportLocation model;
  @override
  State<_PlaceSearch> createState() => _PlaceSearchState();
}

class _PlaceSearchState extends State<_PlaceSearch> {
  final query = TextEditingController();
  int version = 0;
  bool busy = false;
  String? message;
  final results = <LatLng, String>{};
  LatLng? last;
  @override
  void initState() {
    super.initState();
    last = widget.model.pin;
    widget.model.addListener(_pinChange);
  }

  void _pinChange() {
    if (last != widget.model.pin) {
      last = widget.model.pin;
      if (widget.model.source != PinSource.gps &&
          (busy || results.isNotEmpty || message != null)) {
        _reset();
      }
    }
  }

  void _reset() {
    version++;
    setState(() {
      busy = false;
      message = null;
      results.clear();
    });
  }

  @override
  void dispose() {
    version++;
    widget.model.removeListener(_pinChange);
    query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = query.text.trim();
    if (q.isEmpty || busy) return;
    FocusScope.of(context).unfocus();
    _reset();
    final id = version;
    setState(() => busy = true);
    try {
      final points = await widget.model.lookup
          .search(q)
          .timeout(const Duration(seconds: 8));
      if (id != version) return;
      if (points.isEmpty) {
        message = 'No results. Add a city or try another spelling.';
      }
      for (final p in points) {
        if (id != version) return;
        String label = '';
        try {
          label = await widget.model.lookup
              .address(p)
              .timeout(const Duration(seconds: 4));
        } catch (_) {}
        if (id != version) return;
        setState(() => results[p] = label);
      }
    } catch (_) {
      if (id == version) {
        message = 'Search unavailable. Check your connection or use the map.';
      }
    } finally {
      if (id == version) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      TextField(
        controller: query,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _search(),
        onChanged: (_) => _reset(),
        decoration: InputDecoration(
          hintText: 'Street, district or landmark',
          prefixIcon: IconButton(
            tooltip: 'Search places',
            onPressed: busy ? null : _search,
            icon: const Icon(Icons.search),
          ),
          suffixIcon: query.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: () {
                    query.clear();
                    _reset();
                  },
                  icon: const Icon(Icons.close),
                ),
        ),
      ),
      if (busy) const LinearProgressIndicator(),
      if (message != null) Text(message!),
      for (final entry in results.entries)
        ListTile(
          leading: const Icon(Icons.place_outlined),
          title: Text(entry.value.isEmpty ? query.text : entry.value),
          subtitle: Text(coordinates(entry.key)),
          onTap: () {
            final point = entry.key, label = entry.value;
            query.clear();
            _reset();
            widget.model.select(point, PinSource.search, label: label);
          },
        ),
    ],
  );
}
