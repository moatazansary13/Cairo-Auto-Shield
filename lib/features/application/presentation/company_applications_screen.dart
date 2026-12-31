import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/premium.dart';
import '../../../core/widgets/reason_dialog.dart';
import '../../../core/config/app_config.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/domain/app_user.dart';
import 'application_providers.dart';

class CompanyApplicationsScreen extends ConsumerStatefulWidget {
  const CompanyApplicationsScreen({super.key});

  @override
  ConsumerState<CompanyApplicationsScreen> createState() =>
      _CompanyApplicationsScreenState();
}

class _CompanyApplicationsScreenState
    extends ConsumerState<CompanyApplicationsScreen> {
  bool _pendingOnly = true;

  Future<void> _approve(AppUser customer) async {
    if (ref.read(applicationControllerProvider).isLoading) return;
    final ok = await ref
        .read(applicationControllerProvider.notifier)
        .approve(customer.uid);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Approved ${customer.name}.'
              : mapErrorToMessage(
                  ref.read(applicationControllerProvider).error ?? 'Failed',
                ),
        ),
      ),
    );
  }

  Future<void> _reject(AppUser customer) async {
    final reason = await showReasonDialog(
      context,
      title: 'Reject ${customer.name}',
      action: 'Reject',
      label: 'Rejection reason',
    );
    if (reason == null || !mounted) return;

    if (ref.read(applicationControllerProvider).isLoading) return;
    final ok = await ref
        .read(applicationControllerProvider.notifier)
        .reject(customer.uid, reason);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Rejected ${customer.name}.'
              : mapErrorToMessage(
                  ref.read(applicationControllerProvider).error ?? 'Failed',
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appsAsync = ref.watch(customerApplicationsProvider);

    return Column(
      children: [
        SwitchListTile(
          title: Text(
            'Applications',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          subtitle: const Text('Pending only'),
          value: _pendingOnly,
          onChanged: (v) => setState(() => _pendingOnly = v),
        ),
        Expanded(
          child: appsAsync.when(
            loading: () => LoadingView(
              message: 'Loading applications...',
              onRetry: () => ref.invalidate(customerApplicationsProvider),
            ),
            error: (e, _) => ErrorView(
              message: mapErrorToMessage(e),
              onRetry: () => ref.invalidate(customerApplicationsProvider),
            ),
            data: (apps) {
              final filtered = _pendingOnly
                  ? apps
                        .where(
                          (a) =>
                              a.applicationStatus == ApplicationStatus.pending,
                        )
                        .toList()
                  : apps;

              if (filtered.isEmpty) {
                return EmptyView(
                  icon: Icons.assignment_turned_in_outlined,
                  title: _pendingOnly
                      ? 'No pending applications'
                      : 'No customer applications yet',
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final customer = filtered[index];
                  final plan = AppConfig.findPlan(customer.planId);
                  final v = customer.vehicle;
                  return Panel(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => _Review(
                          uid: customer.uid,
                          approve: _approve,
                          reject: _reject,
                        ),
                      ),
                    ),
                    children: [
                      Row(
                        children: [
                          if (v != null && v.photoUrls.isNotEmpty) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.network(
                                v.photoUrls.first,
                                width: 74,
                                height: 84,
                                fit: BoxFit.cover,
                                cacheWidth: 240,
                                errorBuilder: (_, _, _) =>
                                    const Icon(Icons.directions_car_outlined),
                              ),
                            ),
                            const SizedBox(width: 12),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  customer.name,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                                const SizedBox(height: 8),
                                StatusBadge(customer.applicationStatus),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                      if (v != null)
                        DetailLine(
                          Icons.directions_car_outlined,
                          '${v.year} ${v.model}',
                        ),
                      if (plan != null)
                        DetailLine(Icons.layers_outlined, plan.name),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Review extends ConsumerWidget {
  const _Review({
    required this.uid,
    required this.approve,
    required this.reject,
  });
  final String uid;
  final Future<void> Function(AppUser) approve, reject;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loading = ref.watch(applicationControllerProvider).isLoading;
    final type = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Review application')),
      body: SafeArea(
        child: ref
            .watch(customerApplicationsProvider)
            .when(
              loading: () => LoadingView(
                message: 'Loading application...',
                onRetry: () => ref.invalidate(customerApplicationsProvider),
              ),
              error: (e, _) => ErrorView(
                message: mapErrorToMessage(e),
                onRetry: () => ref.invalidate(customerApplicationsProvider),
              ),
              data: (apps) {
                final user = apps.where((a) => a.uid == uid).firstOrNull;
                if (user == null) {
                  return const EmptyView(
                    icon: Icons.person_off_outlined,
                    title: 'Application unavailable',
                  );
                }
                final v = user.vehicle;
                final plan = AppConfig.findPlan(user.planId);
                return ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    StatusBadge(user.applicationStatus),
                    const SizedBox(height: 16),
                    Panel(
                      children: [
                        Text(user.name, style: type.titleLarge),
                        DetailLine(Icons.mail_outline, user.email),
                        DetailLine(Icons.phone_outlined, user.phone),
                      ],
                    ),
                    if (v != null) ...[
                      const SizedBox(height: 16),
                      Panel(
                        children: [
                          Text('Vehicle details', style: type.titleLarge),
                          const Divider(),
                          DetailLine(
                            Icons.directions_car_outlined,
                            '${v.year} ${v.model}',
                          ),
                          DetailLine(Icons.badge_outlined, v.plate),
                          DetailLine(Icons.palette_outlined, v.color),
                          if (v.photoUrls.isNotEmpty)
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final url in v.photoUrls)
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.network(
                                      url,
                                      width: 126,
                                      height: 108,
                                      fit: BoxFit.cover,
                                      cacheWidth: 480,
                                      errorBuilder: (_, _, _) => const Icon(
                                        Icons.broken_image_outlined,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ],
                    if (plan != null) ...[
                      const SizedBox(height: 16),
                      Panel(
                        children: [
                          Text('Plan summary', style: type.titleLarge),
                          DetailLine(Icons.layers_outlined, plan.name),
                          Text(price(user.planPriceEgp ?? plan.priceEgp)),
                        ],
                      ),
                    ],
                    if (user.applicationStatus == ApplicationStatus.rejected &&
                        user.rejectionReason != null)
                      DetailLine(Icons.info_outline, user.rejectionReason!),
                    if (user.applicationStatus ==
                        ApplicationStatus.pending) ...[
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Theme.of(context)
                                    .colorScheme
                                    .error,
                                side: BorderSide(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                              onPressed: loading ? null : () => reject(user),
                              child: const Text('Reject'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: PrimaryAction(
                              'Approve',
                              busy: loading,
                              onTap: () => approve(user),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                );
              },
            ),
      ),
    );
  }
}
