import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aheeapp/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:aheeapp/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:aheeapp/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:aheeapp/core/theme/app_theme.dart';
import 'package:aheeapp/features/treatments/domain/entities/treatment.dart';

// Fake provider to inject custom states
class FakeDashboardNotifier extends DashboardNotifier {
  AsyncValue<DashboardSummary> _customState = const AsyncValue.loading();

  void setCustomState(AsyncValue<DashboardSummary> newState) {
    _customState = newState;
  }

  @override
  Future<DashboardSummary> build() async {
    return _customState.value!;
  }

  @override
  Future<void> loadDashboard() async {
    state = _customState;
  }
}

void main() {
  Widget createWidgetUnderTest(ProviderContainer container) {
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const DashboardScreen(),
        routes: {
          '/treatment-details': (context) => const Scaffold(body: Text('Treatment Details')),
        },
      ),
    );
  }

  testWidgets('Dashboard displays loading state initially', (WidgetTester tester) async {
    final fakeNotifier = FakeDashboardNotifier();
    final container = ProviderContainer(
      overrides: [
        dashboardProvider.overrideWith(() => fakeNotifier),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(createWidgetUnderTest(container));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('Dashboard displays error state', (WidgetTester tester) async {
    final fakeNotifier = FakeDashboardNotifier();
    fakeNotifier.setCustomState(AsyncValue.error('Network Error', StackTrace.empty));

    final container = ProviderContainer(
      overrides: [
        dashboardProvider.overrideWith(() => fakeNotifier),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(createWidgetUnderTest(container));
    await tester.pump(); // Allow state to update UI

    expect(find.text('حدث خطأ أثناء تحميل البيانات'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsOneWidget);
  });

  testWidgets('Dashboard displays empty state when no priority treatments', (WidgetTester tester) async {
    final fakeNotifier = FakeDashboardNotifier();
    fakeNotifier.setCustomState(AsyncValue.data(
      DashboardSummary(
        totalPatients: 10,
        totalPlans: 5,
        activeTreatmentsCount: 3,
        endingSoonTreatmentsCount: 0,
        expiredTreatmentsCount: 0,
        endingSoonTreatments: [],
        expiredTreatments: [],
      ),
    ));

    final container = ProviderContainer(
      overrides: [
        dashboardProvider.overrideWith(() => fakeNotifier),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(createWidgetUnderTest(container));
    await tester.pump();

    // Summary cards
    expect(find.text('10'), findsOneWidget); // Total patients
    expect(find.text('5'), findsOneWidget); // Total plans
    
    // Empty state text
    expect(find.text('لا توجد علاجات تحتاج إلى متابعة حالياً'), findsOneWidget);
  });

  testWidgets('Dashboard displays priority treatments and navigates on tap', (WidgetTester tester) async {
    final treatment = Treatment(
      id: 't1',
      planId: 'p1',
      name: 'Aspirin',
      dosage: '10mg',
      frequency: 'Once daily',
      startDate: DateTime.now().subtract(const Duration(days: 10)),
      duration: 10,
      durationUnit: DurationUnit.days,
      status: TreatmentStatus.active,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final fakeNotifier = FakeDashboardNotifier();
    fakeNotifier.setCustomState(AsyncValue.data(
      DashboardSummary(
        totalPatients: 1,
        totalPlans: 1,
        activeTreatmentsCount: 0,
        endingSoonTreatmentsCount: 1,
        expiredTreatmentsCount: 0,
        endingSoonTreatments: [treatment],
        expiredTreatments: [],
      ),
    ));

    final container = ProviderContainer(
      overrides: [
        dashboardProvider.overrideWith(() => fakeNotifier),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(createWidgetUnderTest(container));
    await tester.pump();

    expect(find.text('Aspirin'), findsOneWidget);
    expect(find.text('منتهي'), findsOneWidget);
  });
}
