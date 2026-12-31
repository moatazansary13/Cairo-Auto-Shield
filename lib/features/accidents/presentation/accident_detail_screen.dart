import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/premium.dart';
import '../../../core/widgets/reason_dialog.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/domain/app_user.dart';
import '../../tracking/presentation/live_tracking_map.dart';
import '../../tracking/presentation/navigation_map_style.dart';
import '../domain/accident.dart';
import 'accident_providers.dart';

class AccidentDetailScreen extends ConsumerStatefulWidget {
  const AccidentDetailScreen({
    super.key,
    required this.accidentId,
    required this.viewerRole,
  });

  final String accidentId;
  final UserRole viewerRole;

  @override
  ConsumerState<AccidentDetailScreen> createState() =>
      _AccidentDetailScreenState();
}

class _AccidentDetailScreenState extends ConsumerState<AccidentDetailScreen> {
  String? _selectedTruckId;
  String? _selectedShopId;
  bool _editingAssignment = false;

  Future<void> _decline(Accident accident) async {
    final reason = await showReasonDialog(
      context,
      title: 'Decline Accident Claim',
      action: 'Decline',
      label: 'Decline reason',
    );

    if (reason == null || !mounted) return;
    await _moveStatus(accident.id, AccidentStatus.declined, reason: reason);
  }

  Future<void> _moveStatus(
    String id,
    AccidentStatus next, {
    String reason = '',
  }) async {
    if (ref.read(accidentControllerProvider).isLoading) return;
    final ok = await ref
        .read(accidentControllerProvider.notifier)
        .updateStatus(accidentId: id, nextStatus: next, reason: reason);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            mapErrorToMessage(
              ref.read(accidentControllerProvider).error ?? 'Action failed',
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final accAsync = ref.watch(accidentDetailProvider(widget.accidentId));
    final loading = ref.watch(accidentControllerProvider).isLoading;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Brand()),
      body: accAsync.when(
        loading: () => LoadingView(
          message: 'Loading claim...',
          onRetry: () =>
              ref.invalidate(accidentDetailProvider(widget.accidentId)),
        ),
        error: (e, _) => ErrorView(
          message: mapErrorToMessage(e),
          onRetry: () =>
              ref.invalidate(accidentDetailProvider(widget.accidentId)),
        ),
        data: (accident) {
          if (accident == null) {
            return const EmptyView(
              icon: Icons.car_crash_outlined,
              title: 'Claim not found',
            );
          }

          final point = accident.location.hasCoordinates
              ? LatLng(accident.location.lat, accident.location.lng)
              : null;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StatusBadge(accident.displayStatus),
                const SizedBox(height: 12),
                Text(
                  widget.viewerRole == UserRole.company &&
                          (accident.status == AccidentStatus.accepted ||
                              accident.status == AccidentStatus.assigned)
                      ? 'Assign assistance'
                      : accident.status == AccidentStatus.beingFixed ||
                            accident.status == AccidentStatus.readyForPickup
                      ? 'Repair progress'
                      : 'Claim details',
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 16),
                Panel(
                  children: [
                    DetailLine(Icons.person_outline, accident.customerName),
                    if (accident.insuranceId.isNotEmpty)
                      DetailLine(Icons.badge_outlined, accident.insuranceId),
                    DetailLine(
                      Icons.description_outlined,
                      accident.description,
                    ),
                    if (accident.incidentAt.isNotEmpty)
                      DetailLine(
                        Icons.calendar_today_outlined,
                        displayTime(context, accident.incidentAt),
                      ),
                    if (accident.location.address.isNotEmpty)
                      DetailLine(
                        Icons.place_outlined,
                        accident.location.address,
                      ),
                    if (point != null)
                      SelectableText('${point.latitude}, ${point.longitude}'),
                    if (accident.declineReason?.isNotEmpty == true)
                      Text(
                        'Decline reason: ${accident.declineReason}',
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    if (accident.assignedTruckName != null)
                      DetailLine(
                        Icons.local_shipping_outlined,
                        accident.assignedTruckName!,
                      ),
                    if (accident.mechanicShopName != null)
                      DetailLine(
                        Icons.build_outlined,
                        accident.mechanicShopName!,
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                if (accident.status.isLiveTrackingStage)
                  LiveTrackingMap(accident: accident)
                else if (point == null)
                  const Text('Accident location is unavailable.')
                else
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: SizedBox(
                      height: 180,
                      child: FlutterMap(
                        options: MapOptions(
                          initialCenter: point,
                          initialZoom: 16,
                        ),
                        children: [
                          NavigationMapLayer(
                            children: [
                              MarkerLayer(
                                markers: [
                                  Marker(
                                    point: point,
                                    alignment: Alignment.topCenter,
                                    width: 36,
                                    height: 36,
                                    child: const Icon(
                                      Icons.location_pin,
                                      color: Colors.red,
                                      size: 36,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          Align(
                            alignment: Alignment.bottomRight,
                            child: const NavigationMapAttribution(),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (accident.photoUrls.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 90,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: accident.photoUrls.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) => ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(
                          accident.photoUrls[i],
                          cacheWidth: 480,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.broken_image_outlined),
                          width: 120,
                          height: 90,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                ],
                if (widget.viewerRole == UserRole.company) ...[
                  const SizedBox(height: 16),
                  _buildCompanyActions(accident, loading),
                ],
                const SizedBox(height: 16),
                Panel(
                  children: [
                    Text('Claim timeline', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 12),
                    if (accident.statusHistory.isEmpty)
                      StatusBadge(accident.status),
                    for (final (i, h) in accident.statusHistory.indexed)
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Column(
                              children: [
                                Icon(
                                  i == accident.statusHistory.length - 1
                                      ? Icons.radio_button_checked
                                      : Icons.check_circle,
                                  color: h.status == AccidentStatus.declined
                                      ? theme.colorScheme.error
                                      : theme.colorScheme.primary,
                                ),
                                if (i < accident.statusHistory.length - 1)
                                  Expanded(
                                    child: Container(
                                      width: 2,
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      h.status.label,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    if (h.note.isNotEmpty) Text(h.note),
                                    Text(
                                      displayTime(context, h.at),
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildCompanyActions(Accident accident, bool loading) {
    if (accident.status == AccidentStatus.submitted) {
      return Row(
        children: [
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
                side: BorderSide(color: Theme.of(context).colorScheme.error),
              ),
              onPressed: loading ? null : () => _decline(accident),
              child: const Text('Decline'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton(
              onPressed: loading
                  ? null
                  : () => _moveStatus(accident.id, AccidentStatus.accepted),
              child: const Text('Accept Claim'),
            ),
          ),
        ],
      );
    }

    if (accident.displayStatus == AccidentStatus.assigned &&
        !_editingAssignment) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Assistance assigned',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (accident.assignedTruckName != null)
                DetailLine(
                  Icons.local_shipping_outlined,
                  accident.assignedTruckName!,
                ),
              if (accident.mechanicShopName != null)
                DetailLine(Icons.build_outlined, accident.mechanicShopName!),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: loading
                    ? null
                    : () => setState(() {
                        _selectedTruckId = accident.assignedTruckId;
                        _selectedShopId = accident.mechanicShopId;
                        _editingAssignment = true;
                      }),
                child: const Text('Edit assignment'),
              ),
            ],
          ),
        ),
      );
    }

    if (accident.status == AccidentStatus.accepted ||
        accident.status == AccidentStatus.assigned) {
      final truckState = ref.watch(trucksProvider);
      final shopState = ref.watch(mechanicShopsProvider);
      if (truckState.hasError || shopState.hasError) {
        return ErrorView(
          message: mapErrorToMessage(truckState.error ?? shopState.error!),
          onRetry: () {
            if (truckState.hasError) ref.invalidate(trucksProvider);
            if (shopState.hasError) ref.invalidate(mechanicShopsProvider);
          },
        );
      }
      if (truckState.isLoading || shopState.isLoading) {
        return LoadingView(
          message: 'Loading assistance...',
          onRetry: () {
            if (truckState.isLoading) ref.invalidate(trucksProvider);
            if (shopState.isLoading) ref.invalidate(mechanicShopsProvider);
          },
        );
      }
      final trucks = truckState.value ?? const [];
      final shops = shopState.value ?? const [];
      final busyTruckIds = (ref.watch(allAccidentsProvider).value ?? const [])
          .where((a) => a.id != accident.id && a.status.isTruckActive)
          .map((a) => a.assignedTruckId)
          .whereType<String>()
          .toSet();
      _selectedTruckId ??= accident.assignedTruckId;
      _selectedShopId ??= accident.mechanicShopId;
      if (!trucks.any((t) => t.uid == _selectedTruckId)) {
        _selectedTruckId = trucks
            .where((t) => !busyTruckIds.contains(t.uid))
            .firstOrNull
            ?.uid;
      }
      if (!shops.any((shop) => shop.id == _selectedShopId)) {
        _selectedShopId = shops.firstOrNull?.id;
      }
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Assign Tow Truck & Mechanic Shop',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              if (trucks.isEmpty || shops.isEmpty)
                ErrorView(
                  message: trucks.isEmpty
                      ? 'No tow trucks available.'
                      : 'No mechanic shops available.',
                  onRetry: () {
                    if (trucks.isEmpty) ref.invalidate(trucksProvider);
                    if (shops.isEmpty) ref.invalidate(mechanicShopsProvider);
                  },
                ),
              DropdownButtonFormField<String>(
                key: ValueKey("truck-$_selectedTruckId"),
                isExpanded: true,
                initialValue: _selectedTruckId,
                decoration: const InputDecoration(
                  labelText: 'Tow truck',
                  prefixIcon: Icon(Icons.local_shipping_outlined),
                ),
                items: trucks
                    .map(
                      (t) => DropdownMenuItem(
                        value: t.uid,
                        enabled: !busyTruckIds.contains(t.uid),
                        child: Text(
                          busyTruckIds.contains(t.uid)
                              ? '${t.name} (busy)'
                              : t.name,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _selectedTruckId = v),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey("shop-$_selectedShopId"),
                isExpanded: true,
                initialValue: _selectedShopId,
                decoration: const InputDecoration(
                  labelText: 'Mechanic shop',
                  prefixIcon: Icon(Icons.build_outlined),
                ),
                items: shops
                    .map(
                      (s) => DropdownMenuItem(value: s.id, child: Text(s.name)),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _selectedShopId = v),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed:
                    loading ||
                        busyTruckIds.contains(_selectedTruckId) ||
                        _selectedTruckId == null ||
                        _selectedShopId == null
                    ? null
                    : () async {
                        if (ref.read(accidentControllerProvider).isLoading) {
                          return;
                        }
                        final ok = await ref
                            .read(accidentControllerProvider.notifier)
                            .assignTruckAndMechanic(
                              accidentId: accident.id,
                              truckId: _selectedTruckId!,
                              mechanicShopId: _selectedShopId!,
                            );
                        if (!ok && mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                mapErrorToMessage(
                                  ref.read(accidentControllerProvider).error ??
                                      'Assignment failed',
                                ),
                              ),
                            ),
                          );
                        }
                        if (ok && mounted) {
                          setState(() => _editingAssignment = false);
                          ref.invalidate(accidentDetailProvider(accident.id));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Truck and mechanic assigned.'),
                            ),
                          );
                        }
                      },
                child: Text(loading ? 'Saving...' : 'Save Assignment'),
              ),
              if (accident.displayStatus == AccidentStatus.assigned &&
                  _editingAssignment)
                TextButton(
                  onPressed: loading
                      ? null
                      : () => setState(() => _editingAssignment = false),
                  child: const Text('Cancel edit'),
                ),
            ],
          ),
        ),
      );
    }

    if (accident.status == AccidentStatus.toMechanic) {
      return FilledButton(
        onPressed: loading
            ? null
            : () => _moveStatus(accident.id, AccidentStatus.beingFixed),
        child: const Text('Mark Being Fixed'),
      );
    }
    if (accident.status == AccidentStatus.beingFixed) {
      return FilledButton(
        onPressed: loading
            ? null
            : () => _moveStatus(accident.id, AccidentStatus.readyForPickup),
        child: const Text('Mark Ready for Pickup'),
      );
    }
    if (accident.status == AccidentStatus.readyForPickup) {
      return FilledButton(
        onPressed: loading
            ? null
            : () => _moveStatus(accident.id, AccidentStatus.completed),
        child: const Text('Mark Completed'),
      );
    }
    return const SizedBox.shrink();
  }
}
