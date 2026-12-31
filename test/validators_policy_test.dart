import 'package:car_insurance_app/core/utils/validators.dart';
import 'package:car_insurance_app/features/auth/domain/app_user.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('registration validates Egyptian mobile numbers and passwords', () {
    expect(Validators.phone('01012345678'), isNull);
    expect(Validators.phone('123'), isNotNull);
    expect(Validators.password('Secure123'), isNull);
    expect(Validators.password('password'), isNotNull);
    expect(Validators.password('12345678'), isNotNull);
  });

  test('policies expire only when an expiry timestamp is present and past', () {
    final expired = AppUser.fromMap('user', {
      'policyExpiresAt': Timestamp.fromDate(
        DateTime.now().subtract(const Duration(days: 1)),
      ),
    });
    final active = AppUser.fromMap('user', {
      'policyExpiresAt': Timestamp.fromDate(
        DateTime.now().add(const Duration(days: 1)),
      ),
    });
    expect(expired.isPolicyExpired, isTrue);
    expect(active.isPolicyExpired, isFalse);
    expect(AppUser.fromMap('user', {}).isPolicyExpired, isFalse);
  });
}
