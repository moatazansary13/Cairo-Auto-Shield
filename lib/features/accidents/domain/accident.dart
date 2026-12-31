import 'package:cloud_firestore/cloud_firestore.dart';

enum AccidentStatus {
  submitted,
  accepted,
  assigned,
  declined,
  truckOnWay,
  toMechanic,
  beingFixed,
  readyForPickup,
  completed;

  static AccidentStatus fromString(String? value) {
    switch (value) {
      case 'accepted':
        return AccidentStatus.accepted;
      case 'assigned':
        return AccidentStatus.assigned;
      case 'declined':
        return AccidentStatus.declined;
      case 'truck_on_way':
        return AccidentStatus.truckOnWay;
      case 'to_mechanic':
        return AccidentStatus.toMechanic;
      case 'being_fixed':
        return AccidentStatus.beingFixed;
      case 'ready_for_pickup':
        return AccidentStatus.readyForPickup;
      case 'completed':
        return AccidentStatus.completed;
      default:
        return AccidentStatus.submitted;
    }
  }

  String get firestoreValue {
    switch (this) {
      case AccidentStatus.submitted:
        return 'submitted';
      case AccidentStatus.accepted:
        return 'accepted';
      case AccidentStatus.assigned:
        return 'assigned';
      case AccidentStatus.declined:
        return 'declined';
      case AccidentStatus.truckOnWay:
        return 'truck_on_way';
      case AccidentStatus.toMechanic:
        return 'to_mechanic';
      case AccidentStatus.beingFixed:
        return 'being_fixed';
      case AccidentStatus.readyForPickup:
        return 'ready_for_pickup';
      case AccidentStatus.completed:
        return 'completed';
    }
  }

  String get label {
    switch (this) {
      case AccidentStatus.submitted:
        return 'Pending review';
      case AccidentStatus.accepted:
        return 'Accepted';
      case AccidentStatus.assigned:
        return 'Assistance assigned';
      case AccidentStatus.declined:
        return 'Declined';
      case AccidentStatus.truckOnWay:
        return 'Truck On Way';
      case AccidentStatus.toMechanic:
        return 'To Mechanic';
      case AccidentStatus.beingFixed:
        return 'Being Fixed';
      case AccidentStatus.readyForPickup:
        return 'Ready for Pickup';
      case AccidentStatus.completed:
        return 'Completed';
    }
  }

  bool get isLiveTrackingStage => this == AccidentStatus.truckOnWay;

  bool get isTruckActive =>
      this == AccidentStatus.accepted ||
      this == AccidentStatus.assigned ||
      this == AccidentStatus.truckOnWay;

  bool get isTerminal =>
      this == AccidentStatus.declined || this == AccidentStatus.completed;
}

double _number(Object? value) => value is num ? value.toDouble() : double.nan;

bool validPoint(double lat, double lng) =>
    lat.isFinite &&
    lng.isFinite &&
    lat.abs() <= 90 &&
    lng.abs() <= 180 &&
    !(lng == 0 && (lat == 20 || lat == 0));

class AccidentLocation {
  const AccidentLocation({
    required this.lat,
    required this.lng,
    this.address = '',
  });

  final double lat;
  final double lng;
  final String address;

  bool get hasCoordinates => validPoint(lat, lng);

  factory AccidentLocation.fromMap(Map<String, dynamic> map) {
    return AccidentLocation(
      lat: _number(map['lat']),
      lng: _number(map['lng']),
      address: (map['address'] ?? '').toString(),
    );
  }
}

class StatusHistoryEntry {
  const StatusHistoryEntry({
    required this.status,
    required this.byUid,
    required this.byRole,
    required this.note,
    required this.at,
  });

  final AccidentStatus status;
  final String byUid;
  final String byRole;
  final String note;
  final String at;

  factory StatusHistoryEntry.fromMap(Map<String, dynamic> map) {
    return StatusHistoryEntry(
      status: AccidentStatus.fromString(map['status']?.toString()),
      byUid: (map['byUid'] ?? '').toString(),
      byRole: (map['byRole'] ?? '').toString(),
      note: (map['note'] ?? '').toString(),
      at: (map['at'] ?? '').toString(),
    );
  }
}

class MechanicShop {
  const MechanicShop({
    required this.id,
    required this.name,
    required this.address,
    required this.lat,
    required this.lng,
  });

  final String id;
  final String name;
  final String address;
  final double lat;
  final double lng;

  bool get hasCoordinates => validPoint(lat, lng);

  factory MechanicShop.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const {};
    return MechanicShop(
      id: doc.id,
      name: (data['name'] ?? '').toString(),
      address: (data['address'] ?? '').toString(),
      lat: _number(data['lat']),
      lng: _number(data['lng']),
    );
  }
}

class Accident {
  const Accident({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.customerPhone,
    required this.status,
    required this.description,
    required this.incidentAt,
    required this.location,
    this.insuranceId = '',
    this.declineReason,
    this.photoUrls = const [],
    this.assignedTruckId,
    this.assignedTruckName,
    this.mechanicShopId,
    this.mechanicShopName,
    this.mechanicLocation,
    this.statusHistory = const [],
  });

  final String id;
  final String customerId;
  final String customerName;
  final String customerPhone;
  final String insuranceId;
  final AccidentStatus status;
  final String? declineReason;
  final String description;
  final String incidentAt;
  final AccidentLocation location;
  final List<String> photoUrls;
  final String? assignedTruckId;
  final String? assignedTruckName;
  final String? mechanicShopId;
  final String? mechanicShopName;
  final AccidentLocation? mechanicLocation;
  final List<StatusHistoryEntry> statusHistory;

  bool get hasAssignment =>
      assignedTruckId?.isNotEmpty == true && mechanicShopId?.isNotEmpty == true;

  AccidentStatus get displayStatus =>
      status == AccidentStatus.accepted && hasAssignment
      ? AccidentStatus.assigned
      : status;

  factory Accident.fromMap(String id, Map<String, dynamic> map) {
    final locRaw = map['location'];
    final mechLocRaw = map['mechanicLocation'];
    final historyRaw = map['statusHistory'] as List<dynamic>? ?? const [];

    return Accident(
      id: id,
      customerId: (map['customerId'] ?? '').toString(),
      customerName: (map['customerName'] ?? '').toString(),
      customerPhone: (map['customerPhone'] ?? '').toString(),
      insuranceId: (map['insuranceId'] ?? '').toString(),
      status: AccidentStatus.fromString(map['status']?.toString()),
      declineReason: map['declineReason']?.toString(),
      description: (map['description'] ?? '').toString(),
      incidentAt: (map['incidentAt'] ?? '').toString(),
      location: locRaw is Map<String, dynamic>
          ? AccidentLocation.fromMap(locRaw)
          : const AccidentLocation(lat: double.nan, lng: double.nan),
      photoUrls:
          (map['photoUrls'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      assignedTruckId: map['assignedTruckId']?.toString(),
      assignedTruckName: map['assignedTruckName']?.toString(),
      mechanicShopId: map['mechanicShopId']?.toString(),
      mechanicShopName: map['mechanicShopName']?.toString(),
      mechanicLocation: mechLocRaw is Map<String, dynamic>
          ? AccidentLocation.fromMap(mechLocRaw)
          : null,
      statusHistory: historyRaw
          .whereType<Map<String, dynamic>>()
          .map(StatusHistoryEntry.fromMap)
          .toList(),
    );
  }

  factory Accident.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    return Accident.fromMap(doc.id, doc.data() ?? const {});
  }
}
