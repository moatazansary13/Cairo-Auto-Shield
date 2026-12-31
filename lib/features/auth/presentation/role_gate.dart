import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/premium.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/routing/role_shells.dart';
import '../../../core/widgets/state_views.dart';
import '../../notifications/data/push_notification_service.dart';
import '../domain/app_user.dart';
import 'auth_providers.dart';
import 'login_screen.dart';

class RoleGate extends ConsumerWidget {
  const RoleGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final firebaseReady = ref.watch(firebaseReadyProvider);
    if (!firebaseReady) {
      return const FirebaseSetupNoticeScreen();
    }

    final authAsync = ref.watch(authStateProvider);
    return authAsync.when(
      loading: () => LaunchView(
        message: 'Checking session...',
        onRetry: () => ref.invalidate(authStateProvider),
      ),
      error: (err, _) => Scaffold(
        body: ErrorView(
          message: mapErrorToMessage(err),
          onRetry: () => ref.invalidate(authStateProvider),
        ),
      ),
      data: (firebaseUser) {
        if (firebaseUser == null) {
          return const LoginScreen();
        }
        final userAsync = ref.watch(currentAppUserProvider);
        return userAsync.when(
          loading: () => LaunchView(
            message: 'Loading your profile...',
            onRetry: () => ref.invalidate(currentAppUserProvider),
          ),
          error: (err, _) => Scaffold(
            body: ErrorView(
              message: mapErrorToMessage(err),
              onRetry: () => ref.invalidate(currentAppUserProvider),
            ),
          ),
          data: (appUser) {
            if (appUser == null) {
              return const MissingProfileScreen();
            }
            PushNotificationService.bindUser(appUser);
            switch (appUser.role) {
              case UserRole.company:
                return CompanyShellScreen(user: appUser);
              case UserRole.truck:
                return TruckShellScreen(user: appUser);
              case UserRole.customer:
                return CustomerShellScreen(user: appUser);
            }
          },
        );
      },
    );
  }
}
