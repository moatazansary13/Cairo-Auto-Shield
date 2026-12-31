import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/services/api_client.dart';
import '../../../core/services/cloudinary_service.dart';
import '../../auth/domain/app_user.dart';
import '../domain/accident.dart';

class AccidentRepository {
  AccidentRepository({
    ApiClient? apiClient,
    CloudinaryService? cloudinary,
    FirebaseFirestore? firestore,
  }) : _apiClient = apiClient ?? ApiClient(),
       _cloudinary = cloudinary ?? CloudinaryService(apiClient ?? ApiClient()),
       _store = firestore;

  final ApiClient _apiClient;
  final CloudinaryService _cloudinary;
  final FirebaseFirestore? _store;
  FirebaseFirestore get _firestore => _store ?? FirebaseFirestore.instance;

  Future<String> createAccident({
    required String description,
    required String incidentAt,
    required double lat,
    required double lng,
    String address = '',
    List<XFile> photos = const [],
  }) async {
    if (!validPoint(lat, lng)) throw ArgumentError('Invalid accident location');
    final photoUrls = <String>[];
    for (final file in photos.take(4)) {
      final url = await _cloudinary.uploadImage(file, folder: 'accidents');
      photoUrls.add(url);
    }

    final res = await _apiClient.post(
      '/api/accidents/create',
      body: {
        'description': description.trim(),
        'incidentAt': incidentAt,
        'location': accidentPayload(lat, lng, address),
        'photoUrls': photoUrls,
      },
    );

    return res['accidentId']?.toString() ?? '';
  }

  Stream<List<Accident>> watchCustomerAccidents(String customerId) {
    return _firestore
        .collection('accidents')
        .where('customerId', isEqualTo: customerId)
        .snapshots()
        .map(_sortedAccidents);
  }

  Stream<List<Accident>> watchAllAccidents() {
    return _firestore
        .collection('accidents')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(Accident.fromFirestore).toList());
  }

  Stream<List<Accident>> watchTruckAccidents(String truckId) {
    return _firestore
        .collection('accidents')
        .where('assignedTruckId', isEqualTo: truckId)
        .snapshots()
        .map(_sortedAccidents);
  }

  List<Accident> _sortedAccidents(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    final docs = snapshot.docs.toList()
      ..sort((a, b) {
        final aTime = a.data()['createdAt'] as Timestamp?;
        final bTime = b.data()['createdAt'] as Timestamp?;
        return (bTime?.millisecondsSinceEpoch ?? 0).compareTo(
          aTime?.millisecondsSinceEpoch ?? 0,
        );
      });
    return docs.map(Accident.fromFirestore).toList();
  }

  Stream<Accident?> watchAccident(String accidentId) {
    return _firestore
        .collection('accidents')
        .doc(accidentId)
        .snapshots()
        .map((doc) => doc.exists ? Accident.fromFirestore(doc) : null);
  }

  Stream<List<AppUser>> watchTrucks() {
    return _firestore
        .collection('users')
        .where('role', isEqualTo: 'truck')
        .snapshots()
        .map((snap) => snap.docs.map(AppUser.fromFirestore).toList());
  }

  Stream<List<MechanicShop>> watchMechanicShops() {
    return _firestore
        .collection('mechanicShops')
        .snapshots()
        .map((snap) => snap.docs.map(MechanicShop.fromFirestore).toList());
  }

  Future<void> assignTruckAndMechanic({
    required String accidentId,
    required String truckId,
    required String mechanicShopId,
  }) async {
    await _apiClient.post(
      '/api/accidents/assign',
      body: {
        'accidentId': accidentId,
        'truckId': truckId,
        'mechanicShopId': mechanicShopId,
      },
    );
  }

  Future<void> updateStatus({
    required String accidentId,
    required AccidentStatus nextStatus,
    String reason = '',
  }) async {
    await _apiClient.post(
      '/api/accidents/status',
      body: {
        'accidentId': accidentId,
        'nextStatus': nextStatus.firestoreValue,
        'reason': reason.trim(),
      },
    );
  }
}

Map<String, dynamic> accidentPayload(double lat, double lng, String address) =>
    {'lat': lat, 'lng': lng, 'address': address.trim()};
