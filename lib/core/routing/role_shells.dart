import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/premium.dart';
import '../../features/accidents/presentation/company_dashboard_screen.dart';
import '../../features/accidents/presentation/customer_home_screen.dart';
import '../../features/accidents/presentation/truck_dashboard_screen.dart';
import '../../features/application/presentation/customer_status_screen.dart';
import '../../features/auth/domain/app_user.dart';
import '../../features/auth/presentation/auth_providers.dart';
import '../../features/profile/presentation/customer_profile_screen.dart';

class FirebaseSetupNoticeScreen extends StatelessWidget {
  const FirebaseSetupNoticeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Brand()),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.cloud_off,
                      size: 40,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Firebase Not Configured Yet',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Add android/app/google-services.json from your Firebase Spark project and restart the app to enable authentication and Firestore.',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MissingProfileScreen extends ConsumerWidget {
  const MissingProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile Not Found')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Your user document was not found in Firestore. Run the seed script or complete registration.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () =>
                    ref.read(authControllerProvider.notifier).signOut(),
                child: const Text('Sign Out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CustomerShellScreen extends ConsumerWidget {
  const CustomerShellScreen({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (user.applicationStatus != ApplicationStatus.active) {
      return CustomerStatusScreen(user: user);
    }
    if (user.address == null || user.address!.trim().isEmpty) {
      return CustomerProfileScreen(user: user, forceCompletion: true);
    }
    return CustomerHomeScreen(user: user);
  }
}

class CompanyShellScreen extends ConsumerWidget {
  const CompanyShellScreen({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CompanyDashboardScreen(user: user);
  }
}

class TruckShellScreen extends ConsumerWidget {
  const TruckShellScreen({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return TruckDashboardScreen(user: user);
  }
}
