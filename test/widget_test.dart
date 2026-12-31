import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:car_insurance_app/core/config/app_config.dart';
import 'package:car_insurance_app/features/accidents/domain/accident.dart';
import 'package:car_insurance_app/features/auth/domain/app_user.dart';
import 'package:car_insurance_app/features/auth/presentation/auth_providers.dart';
import 'package:car_insurance_app/features/auth/presentation/login_screen.dart';
import 'package:car_insurance_app/main.dart';

void main() {
  test('AppConfig exposes the three expected yearly plans', () {
    expect(AppConfig.plans.length, 3);
    expect(AppConfig.findPlan('basic')?.priceEgp, 3000);
    expect(AppConfig.findPlan('standard')?.priceEgp, 6000);
    expect(AppConfig.findPlan('premium')?.priceEgp, 10000);
  });

  test('AppUser.fromMap parses role, status, and vehicle details', () {
    final user = AppUser.fromMap('u1', {
      'role': 'customer',
      'name': 'Nour Hassan',
      'phone': '+201001112233',
      'email': 'nour@example.com',
      'applicationStatus': 'approved_awaiting_payment',
      'planId': 'standard',
      'planPriceEgp': 6000,
      'vehicle': {
        'model': 'Corolla',
        'year': 2022,
        'plate': 'ABC 123',
        'color': 'Silver',
      },
    });

    expect(user.role, UserRole.customer);
    expect(user.applicationStatus, ApplicationStatus.approvedAwaitingPayment);
    expect(user.vehicle?.model, 'Corolla');
    expect(user.vehicle?.year, 2022);
  });

  test('Accident.fromMap and AccidentStatus lifecycle helpers behave as expected', () {
    final accident = Accident.fromMap('acc-1', {
      'customerId': 'u1',
      'customerName': 'Nour Hassan',
      'customerPhone': '+201001112233',
      'status': 'truck_on_way',
      'description': 'Rear bumper collision',
      'incidentAt': '2026-12-29T10:00:00Z',
      'location': {'lat': 30.05, 'lng': 31.24, 'address': 'Zamalek'},
    });

    expect(accident.status, AccidentStatus.truckOnWay);
    expect(accident.status.isLiveTrackingStage, isTrue);
    expect(accident.status.isTerminal, isFalse);
    expect(AccidentStatus.completed.isTerminal, isTrue);
    expect(AccidentStatus.declined.isTerminal, isTrue);
  });

  testWidgets('App renders setup notice cleanly when Firebase is not configured',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseReadyProvider.overrideWithValue(false),
        ],
        child: const CarInsuranceApp(),
      ),
    );

    expect(find.text('Firebase Not Configured Yet'), findsOneWidget);
  });

  testWidgets('LoginScreen validates empty Insurance ID and switches to Email mode',
      (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: LoginScreen()),
      ),
    );

    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your Insurance ID'), findsOneWidget);

    await tester.tap(find.text('Email'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your email address'), findsOneWidget);
  });
}
