import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/errors/app_exception.dart';
import '../../application/presentation/application_providers.dart';
import '../../auth/domain/app_user.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/accident_draft_db.dart';
import '../data/accident_repository.dart';
import '../domain/accident.dart';

final accidentDraftDbProvider = Provider<AccidentDraftDb>(
  (ref) => AccidentDraftDb(),
);

final accidentRepositoryProvider = Provider<AccidentRepository>(
  (ref) => AccidentRepository(
    apiClient: ref.watch(apiClientProvider),
    cloudinary: ref.watch(cloudinaryServiceProvider),
  ),
);

final customerAccidentsProvider = StreamProvider.family<List<Accident>, String>(
  (ref, customerId) {
    if (ref.watch(sessionUidProvider) != customerId) return Stream.value([]);
    return ref
        .watch(accidentRepositoryProvider)
        .watchCustomerAccidents(customerId);
  },
);

final allAccidentsProvider = StreamProvider<List<Accident>>((ref) {
  if (ref.watch(sessionUidProvider) == null) return Stream.value([]);
  return ref.watch(accidentRepositoryProvider).watchAllAccidents();
});

final truckAccidentsProvider = StreamProvider.family<List<Accident>, String>((
  ref,
  truckId,
) {
  if (ref.watch(sessionUidProvider) != truckId) return Stream.value([]);
  return ref.watch(accidentRepositoryProvider).watchTruckAccidents(truckId);
});

final accidentDetailProvider = StreamProvider.family<Accident?, String>((
  ref,
  accidentId,
) {
  if (ref.watch(sessionUidProvider) == null) return Stream.value(null);
  return ref.watch(accidentRepositoryProvider).watchAccident(accidentId);
});

final trucksProvider = StreamProvider<List<AppUser>>((ref) {
  if (ref.watch(sessionUidProvider) == null) return Stream.value([]);
  return ref.watch(accidentRepositoryProvider).watchTrucks();
});

final mechanicShopsProvider = StreamProvider<List<MechanicShop>>((ref) {
  if (ref.watch(sessionUidProvider) == null) return Stream.value([]);
  return ref.watch(accidentRepositoryProvider).watchMechanicShops();
});

class AccidentController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  Future<String?> createAccident({
    required String customerId,
    required String description,
    required String incidentAt,
    required double lat,
    required double lng,
    String address = '',
    List<XFile> photos = const [],
  }) async {
    state = const AsyncLoading();
    try {
      final id = await ref
          .read(accidentRepositoryProvider)
          .createAccident(
            description: description,
            incidentAt: incidentAt,
            lat: lat,
            lng: lng,
            address: address,
            photos: photos,
          );
      await ref.read(accidentDraftDbProvider).deleteDraft(customerId);
      state = const AsyncData(null);
      return id;
    } catch (e, st) {
      state = AsyncError(AppException(mapErrorToMessage(e)), st);
      return null;
    }
  }

  Future<bool> assignTruckAndMechanic({
    required String accidentId,
    required String truckId,
    required String mechanicShopId,
  }) async {
    state = const AsyncLoading();
    try {
      await ref
          .read(accidentRepositoryProvider)
          .assignTruckAndMechanic(
            accidentId: accidentId,
            truckId: truckId,
            mechanicShopId: mechanicShopId,
          );
      state = const AsyncData(null);
      return true;
    } catch (e, st) {
      state = AsyncError(AppException(mapErrorToMessage(e)), st);
      return false;
    }
  }

  Future<bool> updateStatus({
    required String accidentId,
    required AccidentStatus nextStatus,
    String reason = '',
  }) async {
    state = const AsyncLoading();
    try {
      await ref
          .read(accidentRepositoryProvider)
          .updateStatus(
            accidentId: accidentId,
            nextStatus: nextStatus,
            reason: reason,
          );
      state = const AsyncData(null);
      return true;
    } catch (e, st) {
      state = AsyncError(AppException(mapErrorToMessage(e)), st);
      return false;
    }
  }
}

final accidentControllerProvider =
    NotifierProvider<AccidentController, AsyncValue<void>>(
      AccidentController.new,
    );
