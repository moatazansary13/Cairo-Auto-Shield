import 'package:flutter_test/flutter_test.dart';
import 'package:car_insurance_app/features/accidents/domain/accident.dart';

void main() {
  test('missing coordinates never resolve to a default city', () {
    expect(AccidentLocation.fromMap({}).hasCoordinates, isFalse);
    expect(Accident.fromMap('id', {}).location.hasCoordinates, isFalse);
  });

  test('coordinates must be finite and within geographic bounds', () {
    expect(
      AccidentLocation.fromMap({'lat': 30.05, 'lng': 31.23}).hasCoordinates,
      isTrue,
    );
    expect(
      AccidentLocation.fromMap({'lat': 91, 'lng': 31}).hasCoordinates,
      isFalse,
    );
    expect(
      AccidentLocation.fromMap({'lat': double.nan, 'lng': 31}).hasCoordinates,
      isFalse,
    );
  });
}
