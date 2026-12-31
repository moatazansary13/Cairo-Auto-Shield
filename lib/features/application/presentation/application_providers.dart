import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/services/api_client.dart';
import '../../../core/services/cloudinary_service.dart';
import '../../auth/domain/app_user.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/application_repository.dart';

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient());

final cloudinaryServiceProvider = Provider<CloudinaryService>(
  (ref) => CloudinaryService(ref.watch(apiClientProvider)),
);

final applicationRepositoryProvider = Provider<ApplicationRepository>(
  (ref) => ApplicationRepository(
    apiClient: ref.watch(apiClientProvider),
    cloudinary: ref.watch(cloudinaryServiceProvider),
  ),
);

final customerApplicationsProvider = StreamProvider<List<AppUser>>((ref) {
  if (ref.watch(sessionUidProvider) == null) return Stream.value([]);
  return ref.watch(applicationRepositoryProvider).watchCustomerApplications();
});

class ApplicationController extends Notifier<AsyncValue<void>> {
  bool photosUploaded = true;
  void clearError() {
    if (state.hasError) state = const AsyncData(null);
  }
  @override
  AsyncValue<void> build() => const AsyncData(null);

  Future<bool> register({
    required String name,
    required String phone,
    required String email,
    required String password,
    required String model,
    required int year,
    required String plate,
    required String color,
    required String planId,
    List<XFile> carPhotos = const [],
  }) async {
    state = const AsyncLoading();
    try {
      photosUploaded = await ref
          .read(applicationRepositoryProvider)
          .registerCustomer(
            name: name,
            phone: phone,
            email: email,
            password: password,
            model: model,
            year: year,
            plate: plate,
            color: color,
            planId: planId,
            carPhotos: carPhotos,
          );
      state = const AsyncData(null);
      return true;
    } catch (e, st) {
      state = AsyncError(AppException(mapErrorToMessage(e)), st);
      return false;
    }
  }

  Future<bool> approve(String customerId) async {
    state = const AsyncLoading();
    try {
      await ref
          .read(applicationRepositoryProvider)
          .approveApplication(customerId);
      state = const AsyncData(null);
      return true;
    } catch (e, st) {
      state = AsyncError(AppException(mapErrorToMessage(e)), st);
      return false;
    }
  }

  Future<bool> reject(String customerId, String reason) async {
    state = const AsyncLoading();
    try {
      await ref
          .read(applicationRepositoryProvider)
          .rejectApplication(customerId, reason);
      state = const AsyncData(null);
      return true;
    } catch (e, st) {
      state = AsyncError(AppException(mapErrorToMessage(e)), st);
      return false;
    }
  }
}

final applicationControllerProvider =
    NotifierProvider.autoDispose<ApplicationController, AsyncValue<void>>(
      ApplicationController.new,
    );

