import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/services/api_client.dart';
import '../data/auth_repository.dart';
import '../domain/app_user.dart';

final firebaseReadyProvider = Provider<bool>((ref) => true);

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(apiClient: ApiClient());
});

final authStateProvider = StreamProvider<User?>((ref) {
  if (!ref.watch(firebaseReadyProvider)) {
    return Stream.value(null);
  }
  return ref.watch(authRepositoryProvider).authStateChanges();
});

final sessionUidProvider = Provider<String?>((ref) {
  return ref.watch(authStateProvider.select((state) => state.value?.uid));
});

final currentAppUserProvider = StreamProvider<AppUser?>((ref) {
  final uid = ref.watch(sessionUidProvider);
  if (uid == null) return Stream.value(null);
  return ref.watch(authRepositoryProvider).watchUser(uid);
});

class AuthController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData(null);
  void clearError() {
    if (state.hasError) state = const AsyncData(null);
  }

  Future<bool> signInWithEmail({
    required String email,
    required String password,
  }) async {
    state = const AsyncLoading();
    try {
      await ref
          .read(authRepositoryProvider)
          .signInWithEmail(email: email, password: password);
      state = const AsyncData(null);
      return true;
    } catch (e, st) {
      state = AsyncError(AppException(mapErrorToMessage(e)), st);
      return false;
    }
  }

  Future<bool> signInWithInsuranceId({
    required String insuranceId,
    required String password,
  }) async {
    state = const AsyncLoading();
    try {
      await ref
          .read(authRepositoryProvider)
          .signInWithInsuranceId(insuranceId: insuranceId, password: password);
      state = const AsyncData(null);
      return true;
    } catch (e, st) {
      state = AsyncError(AppException(mapErrorToMessage(e)), st);
      return false;
    }
  }

  Future<String> resetPassword({
    required bool byInsuranceId,
    required String identifier,
  }) async {
    if (byInsuranceId) {
      return ref
          .read(authRepositoryProvider)
          .requestPasswordResetByInsuranceId(identifier);
    }
    await ref.read(authRepositoryProvider).sendPasswordResetEmail(identifier);
    return 'Password reset email sent if an account exists.';
  }

  Future<void> signOut() async {
    state = const AsyncLoading();
    try {
      await ref.read(authRepositoryProvider).signOut();
      state = const AsyncData(null);
    } catch (e, st) {
      state = AsyncError(AppException(mapErrorToMessage(e)), st);
    }
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AsyncValue<void>>(AuthController.new);
