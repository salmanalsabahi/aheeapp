import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:aheeapp/features/settings/presentation/screens/settings_screen.dart';
import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';

import 'package:aheeapp/features/treatments/domain/repositories/treatment_repository.dart';
import 'package:aheeapp/core/providers/repository_providers.dart';
import 'package:aheeapp/features/notifications/domain/usecases/notification_scheduling_usecase.dart';
import 'package:aheeapp/features/treatments/domain/entities/treatment.dart';

class MockTreatmentRepository implements TreatmentRepository {
  @override
  Future<void> createTreatment(Treatment treatment) async {}
  @override
  Future<void> deleteTreatment(String id) async {}
  @override
  Future<List<Treatment>> getAllTreatments() async => [];
  @override
  Future<Treatment?> getTreatmentById(String id) async => null;
  @override
  Future<List<Treatment>> getTreatmentsByPlanId(String planId) async => [];
  @override
  Future<void> updateTreatment(Treatment treatment) async {}
}

class MockNotificationSchedulingUseCase implements NotificationSchedulingUseCase {
  @override
  Future<void> cancelTreatmentNotification(String treatmentId) async {}
  @override
  Future<void> syncTreatmentNotification(Treatment treatment) async {}
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget createWidgetUnderTest(ProviderContainer container) {
    return UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(
        home: SettingsScreen(),
      ),
    );
  }

  final overrides = [
    treatmentRepositoryProvider.overrideWithValue(MockTreatmentRepository()),
    notificationSchedulingUseCaseProvider.overrideWithValue(MockNotificationSchedulingUseCase()),
  ];

  testWidgets('SettingsScreen displays default values', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...overrides,
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(createWidgetUnderTest(container));
    await tester.pumpAndSettle();

    expect(find.text('تفعيل التنبيهات'), findsOneWidget);
    expect(find.text('التنبيه قبل'), findsOneWidget);
    expect(find.text('3 أيام'), findsOneWidget);

    final switchTile = tester.widget<SwitchListTile>(find.widgetWithText(SwitchListTile, 'تفعيل التنبيهات'));
    expect(switchTile.value, true); // Default is true
  });

  testWidgets('SettingsScreen updates notifications enabled', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...overrides,
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(createWidgetUnderTest(container));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(SwitchListTile, 'تفعيل التنبيهات'));
    await tester.pumpAndSettle();

    final switchTile = tester.widget<SwitchListTile>(find.widgetWithText(SwitchListTile, 'تفعيل التنبيهات'));
    expect(switchTile.value, false);

    expect(prefs.getBool('notifications_enabled'), false);
  });
}
