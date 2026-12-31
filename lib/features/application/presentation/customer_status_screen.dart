import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/premium.dart';
import '../../../core/config/app_config.dart';
import '../../../core/errors/app_exception.dart';
import '../../auth/domain/app_user.dart';
import '../../auth/presentation/auth_providers.dart';
import 'application_providers.dart';

class CustomerStatusScreen extends ConsumerStatefulWidget {
  const CustomerStatusScreen({super.key, required this.user});

  final AppUser user;

  @override
  ConsumerState<CustomerStatusScreen> createState() =>
      _CustomerStatusScreenState();
}

class _CustomerStatusScreenState extends ConsumerState<CustomerStatusScreen> {
  bool _openingPayment = false;

  Future<void> _openPayment() async {
    if (_openingPayment) return;
    setState(() => _openingPayment = true);
    try {
      final response = await ref
          .read(apiClientProvider)
          .post('/api/payments/create');
      final url = Uri.tryParse(response['paymentUrl']?.toString() ?? '');
      if (url == null || url.scheme != 'https' || url.host.isEmpty) {
        throw const AppException(
          'The server returned an invalid payment link.',
        );
      }
      await const MethodChannel('car_insurance_app/open_url')
          .invokeMethod<bool>('open', url.toString());
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(mapErrorToMessage(error))));
      }
    } finally {
      if (mounted) setState(() => _openingPayment = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final theme = Theme.of(context);
    final plan = AppConfig.findPlan(user.planId);
    final status = user.applicationStatus;

    IconData icon;
    Color accent;
    String headline;
    String message;

    switch (status) {
      case ApplicationStatus.pending:
        icon = Icons.hourglass_top_rounded;
        accent = theme.colorScheme.primary;
        headline = 'Under review';
        message =
            'Our team is reviewing your vehicle details. Once approved, we will email your payment link to ${user.email}.';
        break;
      case ApplicationStatus.approvedAwaitingPayment:
        icon = Icons.check_circle_outline;
        accent = theme.colorScheme.primary;
        headline = 'Approved — Awaiting Payment';
        message = 'Your application is approved. Open a fresh payment link below to activate your policy.';
        break;
      case ApplicationStatus.rejected:
        icon = Icons.cancel_outlined;
        accent = theme.colorScheme.error;
        headline = 'Application Rejected';
        message = user.rejectionReason?.isNotEmpty == true
            ? 'Reason: ${user.rejectionReason}'
            : 'Your application was not approved.';
        break;
      case ApplicationStatus.active:
        icon = Icons.verified_outlined;
        accent = Colors.green;
        headline = 'Policy Active';
        message = 'Your policy is active.';
        break;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Application Status'),
        actions: [
          IconButton(
            tooltip: 'Sign Out',
            onPressed: () =>
                ref.read(authControllerProvider.notifier).signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: ListView(
              children: [
                const Skyline(),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: CircleAvatar(
                          radius: 38,
                          backgroundColor: accent.withValues(alpha: .12),
                          child: Icon(icon, size: 48, color: accent),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        headline,
                        style: theme.textTheme.headlineSmall,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      if (status ==
                          ApplicationStatus.approvedAwaitingPayment) ...[
                        StatusBadge(status),
                        const SizedBox(height: 12),
                      ],
                      if (status == ApplicationStatus.rejected)
                        Panel(
                          children: [
                            Text(
                              message,
                              style: TextStyle(color: theme.colorScheme.error),
                            ),
                          ],
                        )
                      else
                        Text(message, textAlign: TextAlign.center),
                      if (status == ApplicationStatus.pending) ...[
                        const SizedBox(height: 16),
                        const DetailLine(Icons.check_circle, 'Submitted'),
                        const DetailLine(
                          Icons.radio_button_checked,
                          'In review',
                        ),
                        const DetailLine(
                          Icons.radio_button_off,
                          'Payment after approval',
                        ),
                      ],
                      const SizedBox(height: 20),
                      Panel(
                        children: [
                          Text(user.name, style: theme.textTheme.titleLarge),
                          if (user.vehicle case final v?) ...[
                            DetailLine(
                              Icons.directions_car_outlined,
                              '${v.year} ${v.model}',
                            ),
                            DetailLine(
                              Icons.badge_outlined,
                              '${v.plate}  /  ${v.color}',
                            ),
                          ],
                          if (plan != null) ...[
                            DetailLine(Icons.layers_outlined, plan.name),
                            DetailLine(
                              Icons.payments_outlined,
                              price(user.planPriceEgp ?? plan.priceEgp),
                            ),
                          ],
                        ],
                      ),
                      if (status ==
                          ApplicationStatus.approvedAwaitingPayment) ...[
                        const SizedBox(height: 20),
                        PrimaryAction(
                          'Open payment',
                          icon: Icons.open_in_new,
                          busy: _openingPayment,
                          onTap: _openPayment,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Payment opens in your browser. Your policy activates after verification.',
                          textAlign: TextAlign.center,
                        ),
                      ],
                      if (status == ApplicationStatus.rejected) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'Contact your insurer if you have questions.',
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton(
                          onPressed: () => ref
                              .read(authControllerProvider.notifier)
                              .signOut(),
                          child: const Text('Sign out'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
