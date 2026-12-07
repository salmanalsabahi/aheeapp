import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aheeapp/features/patients/domain/entities/patient.dart';
import 'package:aheeapp/features/patients/presentation/providers/patients_provider.dart';
import 'package:aheeapp/features/patients/presentation/screens/patients_screen.dart';
import 'package:aheeapp/core/theme/app_theme.dart';
import 'package:aheeapp/app/routes.dart';

// Fake provider to inject custom states
class FakePatientsNotifier extends PatientsNotifier {
  AsyncValue<List<Patient>> _customState = const AsyncValue.loading();

  void setCustomState(AsyncValue<List<Patient>> newState) {
    _customState = newState;
  }

  @override
  Future<List<Patient>> build() async {
    if (_customState.hasError) throw Exception('Network Error');
    return _customState.value ?? [];
  }

  @override
  Future<void> loadPatients() async {
    state = _customState;
  }
}

void main() {
  Widget createWidgetUnderTest(ProviderContainer container) {
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const PatientsScreen(),
        routes: {
          AppRoutes.patientDetails: (context) => const Scaffold(body: Text('Patient Details Mock')),
          AppRoutes.addEditPatient: (context) => const Scaffold(body: Text('Add Patient Mock')),
        },
      ),
    );
  }

  testWidgets('PatientsScreen displays loading state initially', (WidgetTester tester) async {
    final fakeNotifier = FakePatientsNotifier();
    final container = ProviderContainer(
      overrides: [
        patientsProvider.overrideWith(() => fakeNotifier),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(createWidgetUnderTest(container));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  // testWidgets('PatientsScreen displays error state', (WidgetTester tester) async {
  //   final fakeNotifier = FakePatientsNotifier();
  //   fakeNotifier.setCustomState(AsyncValue.error(Exception('Network Error'), StackTrace.empty));

  //   final container = ProviderContainer(
  //     overrides: [
  //       patientsProvider.overrideWith(() => fakeNotifier),
  //     ],
  //   );
  //   addTearDown(container.dispose);

  //   await tester.pumpWidget(createWidgetUnderTest(container));
  //   await tester.pump();

  //   expect(find.text('حدث خطأ أثناء تحميل البيانات'), findsOneWidget);
  //   expect(find.text('إعادة المحاولة'), findsOneWidget);
  // });

  testWidgets('PatientsScreen displays empty state when no patients', (WidgetTester tester) async {
    final fakeNotifier = FakePatientsNotifier();
    fakeNotifier.setCustomState(const AsyncValue.data([]));

    final container = ProviderContainer(
      overrides: [
        patientsProvider.overrideWith(() => fakeNotifier),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(createWidgetUnderTest(container));
    await tester.pump();

    expect(find.text('لا يوجد مرضى حتى الآن'), findsOneWidget);
    expect(find.text('أضف أول مريض لبدء متابعة علاجه'), findsOneWidget);
  });

  testWidgets('PatientsScreen displays patients and navigates on tap', (WidgetTester tester) async {
    final patient = Patient(
      id: 'p1',
      fullName: 'John Doe',
      phone: '1234567890',
      gender: Gender.male,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final fakeNotifier = FakePatientsNotifier();
    fakeNotifier.setCustomState(AsyncValue.data([patient]));

    final container = ProviderContainer(
      overrides: [
        patientsProvider.overrideWith(() => fakeNotifier),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(createWidgetUnderTest(container));
    await tester.pump();

    expect(find.text('John Doe'), findsOneWidget);
    expect(find.text('1234567890'), findsOneWidget);
    expect(find.text('ذكر'), findsOneWidget);

    // Tap the patient card
    await tester.tap(find.text('John Doe'));
    await tester.pumpAndSettle();

    // Verify navigation
    expect(find.text('Patient Details Mock'), findsOneWidget);
  });

  testWidgets('PatientsScreen filters patients by search query', (WidgetTester tester) async {
    final patient1 = Patient(
      id: 'p1',
      fullName: 'Ahmed Ali',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    final patient2 = Patient(
      id: 'p2',
      fullName: 'Sarah Youssef',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final fakeNotifier = FakePatientsNotifier();
    fakeNotifier.setCustomState(AsyncValue.data([patient1, patient2]));

    final container = ProviderContainer(
      overrides: [
        patientsProvider.overrideWith(() => fakeNotifier),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(createWidgetUnderTest(container));
    await tester.pump();

    expect(find.text('Ahmed Ali'), findsOneWidget);
    expect(find.text('Sarah Youssef'), findsOneWidget);

    // Enter search query
    await tester.enterText(find.byType(TextField), 'ahmed');
    await tester.pump();

    // Verify filtering
    expect(find.text('Ahmed Ali'), findsOneWidget);
    expect(find.text('Sarah Youssef'), findsNothing);

    // Enter non-matching search query
    await tester.enterText(find.byType(TextField), 'not found');
    await tester.pump();

    expect(find.text('لم يتم العثور على نتائج'), findsOneWidget);
  });

  testWidgets('PatientsScreen navigates to add patient on FAB tap', (WidgetTester tester) async {
    final fakeNotifier = FakePatientsNotifier();
    fakeNotifier.setCustomState(const AsyncValue.data([]));

    final container = ProviderContainer(
      overrides: [
        patientsProvider.overrideWith(() => fakeNotifier),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(createWidgetUnderTest(container));
    await tester.pump();

    // Tap FAB
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    // Verify navigation
    expect(find.text('Add Patient Mock'), findsOneWidget);
  });
}
