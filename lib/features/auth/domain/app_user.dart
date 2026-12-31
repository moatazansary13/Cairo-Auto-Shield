import 'package:cloud_firestore/cloud_firestore.dart';

enum UserRole {
  customer,
  company,
  truck;

  static UserRole fromString(String? value) {
    switch (value) {
      case 'company':
        return UserRole.company;
      case 'truck':
        return UserRole.truck;
      default:
        return UserRole.customer;
    }
  }
}

enum ApplicationStatus {
  pending,
  approvedAwaitingPayment,
  active,
  rejected;

  static ApplicationStatus fromString(String? value) {
    switch (value) {
      case 'approved_awaiting_payment':
        return ApplicationStatus.approvedAwaitingPayment;
      case 'active':
        return ApplicationStatus.active;
      case 'rejected':
        return ApplicationStatus.rejected;
      default:
        return ApplicationStatus.pending;
    }
  }

  String get firestoreValue {
    switch (this) {
      case ApplicationStatus.pending:
        return 'pending';
      case ApplicationStatus.approvedAwaitingPayment:
        return 'approved_awaiting_payment';
      case ApplicationStatus.active:
        return 'active';
      case ApplicationStatus.rejected:
        return 'rejected';
    }
  }

  String get label {
    switch (this) {
      case ApplicationStatus.pending:
        return 'Pending Review';
      case ApplicationStatus.approvedAwaitingPayment:
        return 'Approved — Awaiting Payment';
      case ApplicationStatus.active:
        return 'Active';
      case ApplicationStatus.rejected:
        return 'Rejected';
    }
  }
}

class VehicleDetails {
  const VehicleDetails({
    required this.model,
    required this.year,
    required this.plate,
    required this.color,
    this.photoUrls = const [],
  });

  final String model;
  final int year;
  final String plate;
  final String color;
  final List<String> photoUrls;

  factory VehicleDetails.fromMap(Map<String, dynamic> map) {
    return VehicleDetails(
      model: (map['model'] ?? '').toString(),
      year: (map['year'] is int)
          ? map['year'] as int
          : int.tryParse((map['year'] ?? '').toString()) ?? 0,
      plate: (map['plate'] ?? '').toString(),
      color: (map['color'] ?? '').toString(),
      photoUrls: (map['photoUrls'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
  }

  Map<String, dynamic> toMap() => {
        'model': model,
        'year': year,
        'plate': plate,
        'color': color,
        'photoUrls': photoUrls,
      };
}

class AppUser {
  const AppUser({
    required this.uid,
    required this.role,
    required this.name,
    required this.phone,
    required this.email,
    required this.applicationStatus,
    this.insuranceId,
    this.policyExpiresAt,
    this.address,
    this.rejectionReason,
    this.planId,
    this.planPriceEgp,
    this.vehicle,
    this.fcmTokens = const [],
  });

  final String uid;
  final UserRole role;
  final String name;
  final String phone;
  final String email;
  final ApplicationStatus applicationStatus;
  final String? insuranceId;
  final DateTime? policyExpiresAt;
  final String? address;
  final String? rejectionReason;
  final String? planId;
  final int? planPriceEgp;
  final VehicleDetails? vehicle;
  final List<String> fcmTokens;
  bool get isPolicyExpired =>
      policyExpiresAt != null && policyExpiresAt!.isBefore(DateTime.now());

  factory AppUser.fromMap(String uid, Map<String, dynamic> map) {
    final vehicleRaw = map['vehicle'];
    return AppUser(
      uid: uid,
      role: UserRole.fromString(map['role']?.toString()),
      name: (map['name'] ?? '').toString(),
      phone: (map['phone'] ?? '').toString(),
      email: (map['email'] ?? '').toString(),
      applicationStatus: ApplicationStatus.fromString(
        map['applicationStatus']?.toString(),
      ),
      insuranceId: map['insuranceId']?.toString(),
      policyExpiresAt: (map['policyExpiresAt'] as Timestamp?)?.toDate(),
      address: map['address']?.toString(),
      rejectionReason: map['rejectionReason']?.toString(),
      planId: map['planId']?.toString(),
      planPriceEgp: map['planPriceEgp'] is int
          ? map['planPriceEgp'] as int
          : int.tryParse(map['planPriceEgp']?.toString() ?? ''),
      vehicle: vehicleRaw is Map<String, dynamic>
          ? VehicleDetails.fromMap(vehicleRaw)
          : null,
      fcmTokens: (map['fcmTokens'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
  }

  factory AppUser.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    return AppUser.fromMap(doc.id, doc.data() ?? const {});
  }
}
