import 'dart:async';

import 'package:car_insurance_app/core/routing/role_shells.dart';
import 'package:car_insurance_app/core/widgets/premium.dart';
import 'package:car_insurance_app/core/widgets/state_views.dart';
import 'package:car_insurance_app/features/accidents/domain/accident.dart';
import 'package:car_insurance_app/features/accidents/presentation/accident_detail_screen.dart';
import 'package:car_insurance_app/features/accidents/presentation/accident_providers.dart';
import 'package:car_insurance_app/features/accidents/presentation/company_dashboard_screen.dart';
import 'package:car_insurance_app/features/accidents/presentation/customer_home_screen.dart';
import 'package:car_insurance_app/features/accidents/presentation/truck_dashboard_screen.dart';
import 'package:car_insurance_app/features/application/presentation/application_providers.dart';
import 'package:car_insurance_app/features/application/presentation/register_wizard_screen.dart';
import 'package:car_insurance_app/features/auth/domain/app_user.dart';
import 'package:car_insurance_app/features/auth/presentation/login_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

AppUser user({
  UserRole role = UserRole.customer,
  ApplicationStatus status = ApplicationStatus.active,
  String? address,
}) => AppUser(
  uid: 'local',
  role: role,
  name: 'Local Test Customer',
  phone: '',
  email: 'example@example.test',
  applicationStatus: status,
  address: address,
  planId: 'standard',
  rejectionReason: 'Check the registration document',
  vehicle: const VehicleDetails(
    model: 'Test vehicle',
    year: 2020,
    plate: 'TEST',
    color: 'Blue',
  ),
);

Accident claim(AccidentStatus status) => Accident.fromMap('claim', {
  'customerName': 'Local Test Customer',
  'status': status.firestoreValue,
  'description': 'Rear door damage',
  'assignedTruckId': 'local',
});

Widget shell(Widget page, {double scale = 1}) => MaterialApp(
  theme: ThemeData(brightness: Brightness.dark),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: page,
);

Future<void> narrow(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(320, 640));
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

Future<void> press(WidgetTester tester, String text) async {
  final f = find.text(text);
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a slow section offers a scoped retry and stops spinning', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      shell(Scaffold(body: LoadingView(onRetry: () => calls++))),
    );
    await tester.pump(const Duration(seconds: 13));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(calls, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('small keyboard viewport can reach login and return from reset', (
    tester,
  ) async {
    await narrow(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 800);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpWidget(
      ProviderScope(child: shell(const LoginScreen(), scale: 1.5)),
    );
    await press(tester, 'Forgot Password?');
    expect(find.text('Reset password'), findsOneWidget);
    await press(tester, 'Back to sign in');
    expect(find.text('Welcome back'), findsOneWidget);
  });
  testWidgets('assignment requires both truck and shop', (tester) async {
    await narrow(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accidentDetailProvider(
            'claim',
          ).overrideWith((_) => Stream.value(claim(AccidentStatus.accepted))),
          trucksProvider.overrideWith(
            (_) => Stream.value([user(role: UserRole.truck)]),
          ),
          mechanicShopsProvider.overrideWith((_) => Stream.value([])),
        ],
        child: shell(
          const AccidentDetailScreen(
            accidentId: 'claim',
            viewerRole: UserRole.company,
          ),
          scale: 1.3,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No mechanic shops available.'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.ancestor(
              of: find.text('Save Assignment'),
              matching: find.byType(FilledButton),
            ),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets(
    'wizard validates each step, keeps entries, plan and photo count on Back',
    (tester) async {
      await narrow(tester);
      await tester.pumpWidget(
        ProviderScope(child: shell(const RegisterWizardScreen(), scale: 1.35)),
      );
      await press(tester, 'Continue');
      expect(find.text('Enter a valid name (letters only)'), findsOneWidget);
      Future<void> fill(List<String> values) async {
        for (final (i, v) in values.indexed) {
          await tester.enterText(find.byType(TextFormField).at(i), v);
        }
      }

      await fill([
        'Local Tester',
        '01000000000',
        'tester@example.test',
        'example123',
      ]);
      await press(tester, 'Continue');
      expect(find.text('Vehicle details'), findsOneWidget);
      expect(find.text('0/4'), findsOneWidget);
      await fill(['Test vehicle', '1800', 'TEST', 'Blue']);
      await press(tester, 'Continue');
      expect(
        find.textContaining('Enter a year between 1950 and'),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextFormField).at(1), '2021');
      await press(tester, 'Continue');
      for (final amount in ['3,000', '6,000', '10,000']) {
        expect(find.text('EGP $amount / year'), findsOneWidget);
      }
      await press(tester, 'Premium');
      await press(tester, 'Back');
      expect(find.text('Test vehicle'), findsOneWidget);
      expect(find.text('2021'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Local Tester'), findsOneWidget);
      await press(tester, 'Continue');
      await press(tester, 'Continue');
      final selected = find.ancestor(
        of: find.text('Premium'),
        matching: find.byType(Semantics),
      );
      expect(
        tester
            .widgetList<Semantics>(selected)
            .any((s) => s.properties.selected == true),
        isTrue,
      );
    },
  );

  testWidgets(
    'report stays enabled through loading, history failure and retry to empty',
    (tester) async {
      await narrow(tester);
      final stream = StreamController<List<Accident>>();
      addTearDown(stream.close);
      var reads = 0;
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            customerAccidentsProvider('local').overrideWith(
              (_) => ++reads == 1 ? stream.stream : Stream.value([]),
            ),
          ],
          child: shell(
            CustomerHomeScreen(user: user(address: 'Local')),
            scale: 1.4,
          ),
        ),
      );
      await tester.pump();
      void available() {
        final button = find.ancestor(
          of: find.text('Report an accident'),
          matching: find.byType(FilledButton),
        );
        expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
      }

      available();
      expect(find.byType(LoadingView), findsOneWidget);
      stream.addError(Exception('A long error message. ' * 15));
      await tester.pumpAndSettle();
      available();
      expect(find.byType(ErrorView), findsOneWidget);
      await press(tester, 'Retry');
      expect(find.text('No active claims'), findsOneWidget);
      available();
      await press(tester, 'History');
      expect(find.text('No claims yet'), findsOneWidget);
      available();
    },
  );

  for (final status in ApplicationStatus.values) {
    testWidgets('customer gate shows eligible actions for $status', (
      tester,
    ) async {
      await narrow(tester);
      await tester.pumpWidget(
        ProviderScope(
          child: shell(
            CustomerShellScreen(user: user(status: status)),
            scale: 1.4,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Open payment'),
        status == ApplicationStatus.approvedAwaitingPayment
            ? findsOneWidget
            : findsNothing,
      );
      if (status == ApplicationStatus.rejected) {
        expect(find.textContaining('Check the registration'), findsOneWidget);
      }
      if (status == ApplicationStatus.active) {
        expect(find.text('Complete your profile'), findsOneWidget);
        await tester.drag(find.byType(ListView), const Offset(0, -380));
        await tester.pumpAndSettle();
        expect(find.byType(TextFormField), findsOneWidget);
      }
    });
  }
  for (final role in [UserRole.customer, UserRole.company]) {
    testWidgets('claim review actions are restricted to company - $role', (
      tester,
    ) async {
      await narrow(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            accidentDetailProvider('claim').overrideWith(
              (_) => Stream.value(claim(AccidentStatus.submitted)),
            ),
          ],
          child: shell(
            AccidentDetailScreen(accidentId: 'claim', viewerRole: role),
            scale: 1.5,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Accept Claim'),
        role == UserRole.company ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('Decline'),
        role == UserRole.company ? findsOneWidget : findsNothing,
      );
      expect(find.text('Mark Completed'), findsNothing);
    });
  }
  testWidgets(
    'application review allows approval and required reason for pending only',
    (tester) async {
      await narrow(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            allAccidentsProvider.overrideWith((_) => Stream.value([])),
            customerApplicationsProvider.overrideWith(
              (_) => Stream.value([user(status: ApplicationStatus.pending)]),
            ),
          ],
          child: shell(
            CompanyDashboardScreen(user: user(role: UserRole.company)),
            scale: 1.3,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await press(tester, 'Applications');
      await press(tester, 'Local Test Customer');
      await tester.drag(find.byType(ListView).last, const Offset(0, -560));
      await tester.pumpAndSettle();
      expect(find.text('Approve'), findsOneWidget);
      await press(tester, 'Reject');
      expect(find.text('Rejection reason'), findsOneWidget);
      await tester.tap(find.text('Reject').last);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
    },
  );
  testWidgets(
    'driver sees only current jobs and driving action for accepted job',
    (tester) async {
      await narrow(tester);
      final job = claim(AccidentStatus.accepted);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            truckAccidentsProvider('local').overrideWith(
              (_) => Stream.value([job, claim(AccidentStatus.completed)]),
            ),
            accidentDetailProvider('claim')
                .overrideWith((_) => Stream.value(job)),
          ],
          child: shell(
            TruckDashboardScreen(user: user(role: UserRole.truck)),
            scale: 1.3,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('View job'), findsOneWidget);
      await press(tester, 'View job');
      expect(find.text('Start Driving to Accident'), findsOneWidget);
      expect(find.text('Accept Claim'), findsNothing);
    },
  );
  testWidgets('busy primary action ignores repeated taps', (tester) async {
    final work = Completer<void>();
    var calls = 0;
    await tester.pumpWidget(
      shell(
        Scaffold(
          body: PrimaryAction(
            'Save',
            onTap: () {
              calls++;
              return work.future;
            },
          ),
        ),
      ),
    );
    await tester.tap(find.byType(FilledButton));
    await tester.tap(find.byType(FilledButton));
    expect(calls, 1);
    work.complete();
    await tester.pumpAndSettle();
  });
}
