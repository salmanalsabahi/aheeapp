import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aheeapp/app/routes.dart';
import 'package:aheeapp/core/theme/app_theme.dart';
import 'package:aheeapp/features/treatments/domain/entities/treatment.dart';
import 'package:aheeapp/features/treatments/presentation/providers/treatment_details_provider.dart';
import 'package:aheeapp/features/treatments/presentation/screens/treatment_details_screen.dart';

void main() {
  final testTreatment = Treatment(
    id: 't1',
    planId: 'p1',
    name: 'Braces Adjustment',
    dosage: 'N/A',
    frequency: 'Monthly',
    startDate: DateTime(2023, 1, 1),
    duration: 6,
    durationUnit: DurationUnit.months,
    status: TreatmentStatus.active,
    notes: 'Test note',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  Widget createWidgetUnderTest(ProviderContainer container, Widget screen) {
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        onGenerateRoute: AppRoutes.generateRoute,
        home: screen,
      ),
    );
  }

  testWidgets('TreatmentDetailsScreen displays loading initially', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(createWidgetUnderTest(container, const TreatmentDetailsScreen(treatmentId: 't1')));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('TreatmentDetailsScreen displays data correctly', (tester) async {
    final container = ProviderContainer(
      overrides: [
        treatmentDetailsProvider('t1').overrideWith((ref) => testTreatment),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(createWidgetUnderTest(container, const TreatmentDetailsScreen(treatmentId: 't1')));
    await tester.pumpAndSettle();

    expect(find.text('Braces Adjustment'), findsOneWidget);
    expect(find.text('Monthly'), findsOneWidget);
    expect(find.text('6 أشهر'), findsOneWidget);
    expect(find.text('منتهي'), findsOneWidget);
  });
}
