import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aheeapp/app/routes.dart';
import 'package:aheeapp/features/notifications/presentation/screens/notifications_screen.dart';
import 'package:aheeapp/features/notifications/presentation/providers/notifications_provider.dart';
import 'package:aheeapp/features/treatments/domain/entities/treatment.dart';

void main() {
  Widget createWidgetUnderTest(ProviderContainer container) {
    return UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(
        onGenerateRoute: AppRoutes.generateRoute,
        home: NotificationsScreen(),
      ),
    );
  }

  testWidgets('NotificationsScreen displays empty state when no notifications', (tester) async {
    final container = ProviderContainer(
      overrides: [
        notificationsProvider.overrideWith((ref) => Future.value([])),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(createWidgetUnderTest(container));
    await tester.pumpAndSettle();

    expect(find.text('لا توجد تنبيهات حالية'), findsOneWidget);
  });

  testWidgets('NotificationsScreen displays ending soon and expired notifications', (tester) async {
    final t1 = Treatment(
      id: 't1',
      planId: 'p1',
      name: 'Braces',
      dosage: '',
      frequency: '',
      startDate: DateTime.now().subtract(const Duration(days: 30)),
      duration: 32,
      durationUnit: DurationUnit.days,
      status: TreatmentStatus.active,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final t2 = Treatment(
      id: 't2',
      planId: 'p2',
      name: 'Cleaning',
      dosage: '',
      frequency: '',
      startDate: DateTime.now().subtract(const Duration(days: 30)),
      duration: 25,
      durationUnit: DurationUnit.days,
      status: TreatmentStatus.active,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final notifications = [
      NotificationItem(treatment: t1, patientName: 'Ahmed', planTitle: 'Plan 1'),
      NotificationItem(treatment: t2, patientName: 'Sara', planTitle: 'Plan 2'),
    ];

    final container = ProviderContainer(
      overrides: [
        notificationsProvider.overrideWith((ref) => Future.value(notifications)),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(createWidgetUnderTest(container));
    await tester.pumpAndSettle();

    expect(find.text('Braces'), findsOneWidget);
    expect(find.text('Ahmed'), findsOneWidget);
    expect(find.text('Cleaning'), findsOneWidget);
    expect(find.text('Sara'), findsOneWidget);
    expect(find.text('منتهي'), findsWidgets); // t2 is expired (25 days vs 30 days ago)
    expect(find.text('ينتهي قريباً'), findsWidgets); // t1 is ending soon (31 days vs 30 days ago = 1 day remaining)
  });
}
