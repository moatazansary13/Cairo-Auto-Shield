import 'package:car_insurance_app/features/accidents/domain/accident.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('legacy accepted claims show their saved assignment', () {
    final claim = Accident.fromMap('claim', {
      'status': 'accepted',
      'assignedTruckId': 'truck-1',
      'mechanicShopId': 'shop-1',
    });
    expect(claim.displayStatus, AccidentStatus.assigned);
    expect(AccidentStatus.fromString('assigned'), AccidentStatus.assigned);
  });

  test('delivery moves a tow job into past jobs', () {
    for (final status in [
      AccidentStatus.accepted,
      AccidentStatus.assigned,
      AccidentStatus.truckOnWay,
    ]) {
      expect(status.isTruckActive, isTrue);
    }
    for (final status in [
      AccidentStatus.toMechanic,
      AccidentStatus.beingFixed,
      AccidentStatus.readyForPickup,
      AccidentStatus.completed,
    ]) {
      expect(status.isTruckActive, isFalse);
      expect(status.isLiveTrackingStage, isFalse);
    }
  });
}
