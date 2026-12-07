import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aheeapp/app/routes.dart';
import 'package:aheeapp/core/theme/app_theme.dart';
import 'package:aheeapp/features/patients/domain/entities/patient.dart';
import 'package:aheeapp/features/treatment_plans/domain/entities/treatment_plan.dart';
import 'package:aheeapp/features/patients/presentation/providers/patient_details_provider.dart';
import 'package:aheeapp/features/patients/presentation/screens/patient_details_screen.dart';

void main() {
  final testPatient = Patient(
    id: '1',
    fullName: 'John Doe',
    phone: '123456789',
    gender: Gender.male,
    dateOfBirth: DateTime(1990, 1, 1),
    address: '123 Main St',
    notes: 'Test note',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final testPlan = TreatmentPlan(
    id: 'p1',
    patientId: '1',
    title: 'Plan A',
    description: 'Desc A',
    startDate: DateTime.now(),
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  Widget createWidgetUnderTest(ProviderContainer container) {
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        onGenerateRoute: AppRoutes.generateRoute,
        home: const PatientDetailsScreen(patientId: '1'),
      ),
    );
  }

  testWidgets('PatientDetailsScreen displays loading initially', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(createWidgetUnderTest(container));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('PatientDetailsScreen displays data correctly', (tester) async {
    final mockState = PatientDetailsState(
      patient: testPatient,
      plans: [testPlan],
      activeTreatments: [],
      pastTreatments: [],
    );

    final container = ProviderContainer(
      overrides: [
        patientDetailsProvider('1').overrideWith((ref) => mockState),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(createWidgetUnderTest(container));
    await tester.pumpAndSettle();

    expect(find.text('John Doe'), findsOneWidget);
    expect(find.text('Plan A'), findsOneWidget);
  });
}
