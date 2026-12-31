import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/premium.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/state_views.dart';
import '../../application/presentation/company_applications_screen.dart';
import '../../auth/domain/app_user.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/accident.dart';
import 'claim_card.dart';
import 'accident_providers.dart';

class CompanyDashboardScreen extends ConsumerStatefulWidget {
  const CompanyDashboardScreen({super.key, required this.user});

  final AppUser user;

  @override
  ConsumerState<CompanyDashboardScreen> createState() =>
      _CompanyDashboardScreenState();
}

class _CompanyDashboardScreenState
    extends ConsumerState<CompanyDashboardScreen> {
  int _tabIndex = 0;
  String _search = '';
  AccidentStatus? _statusFilter;

  @override
  Widget build(BuildContext context) {
    final accidentsAsync = ref.watch(allAccidentsProvider);

    return Scaffold(
      appBar: _tabIndex != 1 && !accidentsAsync.hasValue
          ? AppBar(
              title: const Brand(),
              actions: [
                IconButton(
                  tooltip: 'Sign out',
                  onPressed: () =>
                      ref.read(authControllerProvider.notifier).signOut(),
                  icon: const Icon(Icons.logout),
                ),
              ],
            )
          : null,
      body: SafeArea(
        child: _tabIndex == 1
            ? Column(
                children: [
                  Skyline(trailing: _logout()),
                  const Expanded(child: CompanyApplicationsScreen()),
                ],
              )
            : accidentsAsync.when(
                loading: () => LoadingView(
                  message: 'Loading claims...',
                  onRetry: () => ref.invalidate(allAccidentsProvider),
                ),
                error: (e, _) => ErrorView(
                  message: mapErrorToMessage(e),
                  onRetry: () => ref.invalidate(allAccidentsProvider),
                ),
                data: (accidents) {
                  final incoming = _tabIndex == 0;
                  final pool = accidents
                      .where((a) => !incoming || !a.status.isTerminal)
                      .toList();
                  final filtered = pool.where((a) {
                    final query = _search.toLowerCase();
                    return (_statusFilter == null ||
                            a.status == _statusFilter) &&
                        [
                          a.customerName,
                          a.insuranceId,
                          a.description,
                        ].any((v) => v.toLowerCase().contains(query));
                  }).toList();
                  final fresh = pool
                      .where((a) => a.status == AccidentStatus.submitted)
                      .length;
                  final ready = pool
                      .where((a) => a.status == AccidentStatus.readyForPickup)
                      .length;
                  return CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(
                        child: Skyline(
                          title: incoming ? 'Claims dashboard' : 'All orders',
                          trailing: _logout(),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.all(20),
                        sliver: SliverList.list(
                          children: [
                            if (incoming) ...[
                              Row(
                                children: [
                                  for (final item in [
                                    ('New', fresh, Icons.inbox_outlined),
                                    (
                                      'Active',
                                      pool.length - fresh - ready,
                                      Icons.sync,
                                    ),
                                    ('Ready', ready, Icons.task_alt),
                                  ])
                                    Expanded(
                                      child: Card(
                                        margin: const EdgeInsets.symmetric(
                                          horizontal: 3,
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 12,
                                          ),
                                          child: Column(
                                            children: [
                                              Icon(
                                                item.$3,
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .primary,
                                              ),
                                              Text(
                                                item.$1,
                                                textAlign: TextAlign.center,
                                              ),
                                              Text(
                                                '${item.$2}',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleLarge,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 16),
                            ],
                            TextFormField(
                              key: ValueKey(_tabIndex),
                              initialValue: _search,
                              decoration: const InputDecoration(
                                labelText: 'Search claims',
                                prefixIcon: Icon(Icons.search),
                              ),
                              onChanged: (value) =>
                                  setState(() => _search = value.trim()),
                            ),
                            const SizedBox(height: 12),
                            if (!incoming)
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    for (final status in <AccidentStatus?>[
                                      null,
                                      ...AccidentStatus.values,
                                    ])
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          right: 8,
                                        ),
                                        child: ChoiceChip(
                                          label: Text(status?.label ?? 'All'),
                                          selected: _statusFilter == status,
                                          onSelected: (_) => setState(
                                            () => _statusFilter = status,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              )
                            else
                              Text(
                                'Incoming claims',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            if (filtered.isEmpty)
                              EmptyView(
                                icon: Icons.search_off,
                                title: incoming && _search.isEmpty
                                    ? 'No active accident claims'
                                    : 'No matching orders',
                              ),
                          ],
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                        sliver: SliverList.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (_, i) =>
                              ClaimCard(filtered[i], role: UserRole.company),
                        ),
                      ),
                    ],
                  );
                },
              ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() {
          if (i == _tabIndex) return;
          _tabIndex = i;
          _statusFilter = null;
          _search = "";
        }),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.car_crash_outlined),
            label: 'Incoming',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            label: 'Applications',
          ),
          NavigationDestination(
            icon: Icon(Icons.list_alt_outlined),
            label: 'All Orders',
          ),
        ],
      ),
    );
  }

  Widget _logout() => IconButton(
    tooltip: 'Sign out',
    onPressed: () => ref.read(authControllerProvider.notifier).signOut(),
    icon: const Icon(Icons.logout, color: Colors.white),
  );
}
