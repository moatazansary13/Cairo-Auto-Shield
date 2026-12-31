import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/services/api_client.dart';
import '../../notifications/data/push_notification_service.dart';
import '../domain/app_user.dart';

class AuthRepository {
  AuthRepository({
    ApiClient? apiClient,
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _apiClient = apiClient ?? ApiClient(),
        _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final ApiClient _apiClient;
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  Stream<AppUser?> watchUser(String uid) {
    return _firestore.collection('users').doc(uid).snapshots().map((doc) {
      if (!doc.exists) return null;
      return AppUser.fromFirestore(doc);
    });
  }

  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> signInWithCustomToken(String token) async {
    await _auth.signInWithCustomToken(token);
  }

  Future<void> signInWithInsuranceId({
    required String insuranceId,
    required String password,
  }) async {
    final res = await _apiClient.post(
      '/api/login',
      authenticated: false,
      body: {
        'insuranceId': insuranceId.trim().toUpperCase(),
        'password': password,
      },
    );

    final token = res['customToken']?.toString();
    if (token == null || token.isEmpty) {
      throw const AppException('Invalid insurance ID or password.');
    }
    await _auth.signInWithCustomToken(token);
  }

  Future<String> requestPasswordResetByInsuranceId(String insuranceId) async {
    final res = await _apiClient.post(
      '/api/password-reset',
      authenticated: false,
      body: {'insuranceId': insuranceId.trim().toUpperCase()},
    );
    return res['message']?.toString() ??
        'If this Insurance ID exists, a reset link has been sent.';
  }

  Future<void> sendPasswordResetEmail(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<void> signOut() async {
    await PushNotificationService.unbindOnSignOut(_auth.currentUser?.uid);
    await _auth.signOut();
  }
}
