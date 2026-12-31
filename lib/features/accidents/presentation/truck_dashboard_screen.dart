import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/premium.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/domain/app_user.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../tracking/data/truck_location_service.dart';
import '../../tracking/presentation/live_tracking_map.dart';
import '../domain/accident.dart';
import 'accident_providers.dart';

class TruckDashboardScreen extends ConsumerStatefulWidget {
  const TruckDashboardScreen({super.key, required this.user});

  final AppUser user;

  @override
  ConsumerState<TruckDashboardScreen> createState() =>
      _TruckDashboardScreenState();
}

class _TruckDashboardScreenState extends ConsumerState<TruckDashboardScreen> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final jobsAsync = ref.watch(truckAccidentsProvider(widget.user.uid));

    return Scaffold(
      appBar: AppBar(
        title: const Brand(),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: () async {
              try {
                await TruckLocationService.stopSharing();
              } finally {
                if (context.mounted) {
                  ref.read(authControllerProvider.notifier).signOut();
                }
              }
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        child: jobsAsync.when(
          loading: () => LoadingView(
            message: 'Loading jobs...',
            onRetry: () =>
                ref.invalidate(truckAccidentsProvider(widget.user.uid)),
          ),
          error: (e, _) => ErrorView(
            message: mapErrorToMessage(e),
            onRetry: () =>
                ref.invalidate(truckAccidentsProvider(widget.user.uid)),
          ),
          data: (jobs) {
            final filtered = jobs
                .where((job) => job.status.isTruckActive == (_tabIndex == 0))
                .toList();

            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: const Skyline(title: 'Driver dashboard'),
                ),
                SliverPadding(
                  padding: const EdgeInsets.all(20),
                  sliver: SliverList.list(
                    children: [
                      Text(
                        'Hi, ${widget.user.name}',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _tabIndex == 0 ? 'Assigned jobs' : 'Past jobs',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      if (filtered.isEmpty)
                        EmptyView(
                          icon: Icons.local_shipping_outlined,
                          title: _tabIndex == 0
                              ? 'No assigned jobs'
                              : 'No past jobs yet',
                        ),
                    ],
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  sliver: SliverList.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, i) {
                      final job = filtered[i];
                      return Panel(
                        children: [
                          Text(
                            job.customerName,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          StatusBadge(job.displayStatus),
                          if (job.location.address.isNotEmpty)
                            DetailLine(
                              Icons.place_outlined,
                              job.location.address,
                            ),
                          DetailLine(
                            Icons.build_outlined,
                            job.mechanicShopName ?? 'Mechanic pending',
                          ),
                          const SizedBox(height: 12),
                          PrimaryAction(
                            'View job',
                            onTap: () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      TruckJobDetailScreen(accidentId: job.id),
                                ),
                              );
                            },
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.local_shipping_outlined),
            label: 'Assigned',
          ),
          NavigationDestination(icon: Icon(Icons.history), label: 'Past Jobs'),
        ],
      ),
    );
  }
}

class TruckJobDetailScreen extends ConsumerWidget {
  const TruckJobDetailScreen({super.key, required this.accidentId});

  final String accidentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accAsync = ref.watch(accidentDetailProvider(accidentId));
    final loading = ref.watch(accidentControllerProvider).isLoading;

    return Scaffold(
      appBar: AppBar(title: const Text('Job Details')),
      body: accAsync.when(
        loading: () => LoadingView(
          message: 'Loading job...',
          onRetry: () => ref.invalidate(accidentDetailProvider(accidentId)),
        ),
        error: (e, _) => ErrorView(
          message: mapErrorToMessage(e),
          onRetry: () => ref.invalidate(accidentDetailProvider(accidentId)),
        ),
        data: (job) {
          if (job == null) {
            return const EmptyView(
              icon: Icons.local_shipping_outlined,
              title: 'Job not found',
            );
          }

          AccidentStatus? nextStatus;
          String? buttonLabel;
          if (job.status == AccidentStatus.accepted ||
              job.status == AccidentStatus.assigned) {
            nextStatus = AccidentStatus.truckOnWay;
            buttonLabel = 'Start Driving to Accident';
          } else if (job.status == AccidentStatus.truckOnWay) {
            nextStatus = AccidentStatus.toMechanic;
            buttonLabel = 'Sent to Mechanic — Finish Tow Job';
          }

          return SafeArea(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  SizedBox(
                    height: (MediaQuery.sizeOf(context).height * .46)
                        .clamp(300, 650)
                        .toDouble(),
                    child: LiveTrackingMap(
                      accident: job,
                      expanded: true,
                      deviceLocation: job.status.isTruckActive,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Panel(
                          children: [
                            Text(
                              job.status == AccidentStatus.toMechanic
                                  ? 'To mechanic'
                                  : !job.status.isTruckActive
                                  ? 'Job summary'
                                  : 'Accident pickup',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 10),
                            StatusBadge(job.displayStatus),
                            if (job.location.address.isNotEmpty)
                              DetailLine(
                                Icons.place_outlined,
                                job.location.address,
                              ),
                            DetailLine(Icons.person_outline, job.customerName),
                            if (job.customerPhone.isNotEmpty)
                              DetailLine(
                                Icons.phone_outlined,
                                job.customerPhone,
                              ),
                            if (job.mechanicShopName != null)
                              DetailLine(
                                Icons.build_outlined,
                                job.mechanicShopName!,
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (job.status == AccidentStatus.truckOnWay &&
                            job.assignedTruckId != null)
                          PrimaryAction(
                            'Start or resume GPS sharing',
                            icon: Icons.my_location,
                            busy: loading,
                            onTap: () async {
                              final warning =
                                  await TruckLocationService.startSharing(
                                    accidentId: job.id,
                                    truckId: job.assignedTruckId!,
                                  );
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    warning ?? 'GPS sharing started.',
                                  ),
                                ),
                              );
                            },
                          ),
                        if (nextStatus != null && buttonLabel != null) ...[
                          const SizedBox(height: 16),
                          PrimaryAction(
                            buttonLabel,
                            busy: loading,
                            icon: Icons.navigation_outlined,
                            onTap: loading
                                ? null
                                : () async {
                                    final ok = await ref
                                        .read(
                                          accidentControllerProvider.notifier,
                                        )
                                        .updateStatus(
                                          accidentId: job.id,
                                          nextStatus: nextStatus!,
                                        );
                                    if (ok) {
                                      if (nextStatus!.isTruckActive &&
                                          job.assignedTruckId != null) {
                                        final warn =
                                            await TruckLocationService.startSharing(
                                              accidentId: job.id,
                                              truckId: job.assignedTruckId!,
                                            );
                                        if (warn != null && context.mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                                SnackBar(content: Text(warn)),
                                              );
                                        }
                                      } else {
                                        await TruckLocationService.stopSharing();
                                      }
                                    } else if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            mapErrorToMessage(
                                              ref
                                                      .read(
                                                        accidentControllerProvider,
                                                      )
                                                      .error ??
                                                  'Failed',
                                            ),
                                          ),
                                        ),
                                      );
                                    }
                                  },
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
