import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_mapigrade/flutter_mapigrade.dart';
import 'package:material_ui/material_ui.dart';

class NavigationMapStyle {
  static const routeBlue = Color(0xff3457bb);
  static const routeOutline = Color(0xff253c86);
}

/// A vector basemap with separately styled roads, water, land and labels.
class NavigationMapLayer extends StatefulWidget {
  const NavigationMapLayer({super.key, required this.children});

  final List<Widget> children;

  @override
  State<NavigationMapLayer> createState() => _NavigationMapLayerState();
}

class _NavigationMapLayerState extends State<NavigationMapLayer> {
  bool failed = false;
  int attempt = 0;
  void _error(int generation) {
    if (failed || !mounted || generation != attempt) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !failed && generation == attempt) {
        setState(() => failed = true);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) {
    final generation = attempt;
    return Stack(
      fit: StackFit.expand,
      children: [
        KeyedSubtree(key: ValueKey(attempt), child: _layer(generation)),
        if (failed)
          Align(
            alignment: Alignment.bottomLeft,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 20, left: 6),
              child: FilledButton.tonalIcon(
                onPressed: () => setState(() {
                  failed = false;
                  attempt++;
                }),
                icon: const Icon(Icons.refresh),
                label: const Text('Map offline? Retry'),
              ),
            ),
          ),
      ],
    );
  }

  Widget _layer(int generation) {
    if (!MapigradeLayer.isSupported) {
      return Stack(
        children: [
          TileLayer(
            errorTileCallback: (_, _, _) => _error(generation),
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.carinsurance.demo',
          ),
          ...widget.children,
        ],
      );
    }
    return MapigradeLayer(
      style: StyleSource.url(
        Theme.of(context).brightness == Brightness.dark
            ? 'asset://assets/maps/navigation_night.json'
            : 'asset://assets/maps/navigation.json',
      ),
      defaultUserAgent: 'CarInsurance/1.0 (com.carinsurance.demo)',
      onError: (_) => _error(generation),
      children: widget.children,
    );
  }
}

class NavigationMapAttribution extends StatelessWidget {
  const NavigationMapAttribution({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      color: Theme.of(context).colorScheme.surface,
      child: Text(
        '© OpenStreetMap · © OpenMapTiles · OpenFreeMap',
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurface,
          fontSize: 10,
        ),
      ),
    ),
  );
}
