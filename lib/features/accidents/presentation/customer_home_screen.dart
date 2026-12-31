import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/premium.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/domain/app_user.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../profile/presentation/customer_profile_screen.dart';
import '../domain/accident.dart';
import 'claim_card.dart';
import 'accident_providers.dart';
import 'report_accident_screen.dart';

class CustomerHomeScreen extends ConsumerStatefulWidget {
  const CustomerHomeScreen({super.key, required this.user});

  final AppUser user;

  @override
  ConsumerState<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends ConsumerState<CustomerHomeScreen> {
  int _tabIndex = 0;

  int filter = 0;
  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final provider = customerAccidentsProvider(user.uid);
    final history = ref.watch(provider);
    final type = Theme.of(context).textTheme;
    final home = _tabIndex == 0;
    final claims = history.value ?? const <Accident>[];
    final shown = claims
        .where(
          (a) => home
              ? !a.status.isTerminal
              : filter == 0 || a.status.isTerminal == (filter == 2),
        )
        .take(home ? 1 : claims.length)
        .toList();
    final report = PrimaryAction(
      'Report an accident',
      icon: Icons.warning_amber_rounded,
      onTap: user.isPolicyExpired
          ? null
          : () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ReportAccidentScreen(customerId: user.uid),
                ),
              );
            },
    );
    return Scaffold(
      appBar: AppBar(
        title: const Brand(),
        actions: [
          if (home)
            IconButton(
              tooltip: 'My profile',
              onPressed: () => setState(() => _tabIndex = 2),
              icon: const Icon(Icons.account_circle_outlined),
            )
          else
            IconButton(
              tooltip: 'Sign out',
              onPressed: () =>
                  ref.read(authControllerProvider.notifier).signOut(),
              icon: const Icon(Icons.logout),
            ),
        ],
      ),
      body: SafeArea(
        child: _tabIndex == 2
            ? CustomerProfileScreen(user: user)
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: CustomScrollView(
                    key: PageStorageKey(_tabIndex),
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                        sliver: SliverList.list(
                          children: [
                            if (home) ...[
                              Text(
                                user.name.trim().isEmpty
                                    ? 'Welcome'
                                    : 'Hi, ${user.name.trim().split(' ').first}',
                                style: type.headlineSmall,
                              ),
                              const SizedBox(height: 16),
                              PolicyCard(user),
                              const SizedBox(height: 16),
                              report,
                            ] else ...[
                              Text('Claim history', style: type.headlineSmall),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                children: [
                                  for (final entry in [
                                    'All',
                                    'Active',
                                    'Closed',
                                  ].indexed)
                                    ChoiceChip(
                                      label: Text(entry.$2),
                                      selected: entry.$1 == filter,
                                      onSelected: (_) =>
                                          setState(() => filter = entry.$1),
                                    ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 16),
                            if (history.hasError)
                              Card(
                                child: ErrorView(
                                  message: mapErrorToMessage(history.error!),
                                  onRetry: () => ref.invalidate(provider),
                                ),
                              )
                            else if (history.isLoading)
                              Card(
                                child: LoadingView(
                                  message: 'Loading claims...',
                                  onRetry: () => ref.invalidate(provider),
                                ),
                              )
                            else if (shown.isEmpty)
                              Card(
                                child: EmptyView(
                                  icon: Icons.assignment_outlined,
                                  title: home
                                      ? 'No active claims'
                                      : filter == 0
                                      ? 'No claims yet'
                                      : 'No matching claims',
                                  subtitle: 'Your reports will appear here.',
                                  action: home ? null : report,
                                ),
                              ),
                            if (home && shown.isNotEmpty)
                              Text('Active claim', style: type.titleLarge),
                          ],
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                        sliver: SliverList.separated(
                          itemCount: shown.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (_, i) =>
                              ClaimCard(shown[i], role: UserRole.customer),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.history), label: 'History'),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
