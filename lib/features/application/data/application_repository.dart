import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/services/api_client.dart';
import '../../../core/services/cloudinary_service.dart';
import '../../auth/domain/app_user.dart';

class ApplicationRepository {
  ApplicationRepository({
    ApiClient? apiClient,
    CloudinaryService? cloudinary,
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) : _apiClient = apiClient ?? ApiClient(),
       _cloudinary = cloudinary ?? CloudinaryService(apiClient ?? ApiClient()),
       _firestore = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance;

  final ApiClient _apiClient;
  final CloudinaryService _cloudinary;
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  Future<bool> registerCustomer({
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
    await _apiClient.post(
      '/api/register',
      authenticated: false,
      body: {
        'name': name.trim(),
        'phone': phone.trim(),
        'email': email.trim(),
        'password': password,
        'planId': planId,
        'vehicle': {
          'model': model.trim(),
          'year': year,
          'plate': plate.trim(),
          'color': color.trim(),
        },
      },
    );

    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    if (carPhotos.isEmpty) return true;

    // The account already exists here, so a photo error must not fail sign-up.
    try {
      final urls = <String>[];
      for (final file in carPhotos.take(4)) {
        urls.add(await _cloudinary.uploadImage(file, folder: 'vehicles'));
      }
      await _apiClient.post(
        '/api/applications/photos',
        body: {'photoUrls': urls},
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Stream<List<AppUser>> watchCustomerApplications() {
    return _firestore
        .collection('users')
        .where('role', isEqualTo: 'customer')
        .snapshots()
        .map((snap) {
          final docs = snap.docs.toList()
            ..sort((a, b) {
              final aTime = a.data()['createdAt'] as Timestamp?;
              final bTime = b.data()['createdAt'] as Timestamp?;
              return (bTime?.millisecondsSinceEpoch ?? 0).compareTo(
                aTime?.millisecondsSinceEpoch ?? 0,
              );
            });
          return docs.map(AppUser.fromFirestore).toList();
        });
  }

  Future<void> approveApplication(String customerId) async {
    await _apiClient.post(
      '/api/applications/approve',
      body: {'customerId': customerId},
    );
  }

  Future<void> rejectApplication(String customerId, String reason) async {
    await _apiClient.post(
      '/api/applications/reject',
      body: {'customerId': customerId, 'reason': reason.trim()},
    );
  }
}
