import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aheeapp/features/notifications/domain/usecases/notification_scheduling_usecase.dart';
import 'package:aheeapp/features/treatments/domain/entities/treatment.dart';
import 'package:aheeapp/features/patients/domain/entities/patient.dart';
import 'package:aheeapp/features/treatment_plans/domain/entities/treatment_plan.dart';
import 'package:aheeapp/features/settings/data/repositories/settings_repository.dart';
import 'package:aheeapp/features/patients/domain/repositories/patient_repository.dart';
import 'package:aheeapp/features/treatment_plans/domain/repositories/treatment_plan_repository.dart';
import 'package:aheeapp/core/services/local_notification_service.dart';

class MockLocalNotificationService implements LocalNotificationService {
  List<Map<String, dynamic>> scheduledNotifications = [];
  List<int> cancelledNotifications = [];

  @override
  FlutterLocalNotificationsPlugin get flutterLocalNotificationsPlugin => throw UnimplementedError();

  @override
  Future<void> init(GlobalKey<NavigatorState> navigatorKey) async {}

  @override
  Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    required String payload,
    String? sound,
  }) async {
    scheduledNotifications.add({
      'id': id,
      'title': title,
      'body': body,
      'scheduledDate': scheduledDate,
      'payload': payload,
    });
  }

  @override
  Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    required String payload,
    String? sound,
  }) async {
    // We removed this method call from the usecase, but keep it in mock
  }

  @override
  Future<void> cancelNotification(int id) async {
    cancelledNotifications.add(id);
    scheduledNotifications.removeWhere((n) => n['id'] == id);
  }

  @override
  Future<List<PendingNotificationRequest>> getPendingNotifications() async => [];
}

class MockSettingsRepository implements SettingsRepository {
  bool enabled = true;
  int reminderDays = 3;
  int repeatIntervalHours = 6;

  @override
  bool getNotificationsEnabled() => enabled;
  
  @override
  Future<void> setNotificationsEnabled(bool value) async { enabled = value; }
  
  @override
  int getReminderDays() => reminderDays;
  
  @override
  Future<void> setReminderDays(int days) async { reminderDays = days; }

  @override
  int getRepeatIntervalHours() => repeatIntervalHours;

  @override
  Future<void> setRepeatIntervalHours(int hours) async { repeatIntervalHours = hours; }

  String notificationSound = 'tone_01';

  @override
  String getNotificationSound() => notificationSound;

  @override
  Future<void> setNotificationSound(String soundId) async { notificationSound = soundId; }

  String doctorName = 'عاهد الشاوش';

  @override
  String getDoctorName() => doctorName;

  @override
  Future<void> setDoctorName(String name) async { doctorName = name; }

  int alarmHour = 9;

  @override
  int getAlarmHour() => alarmHour;

  @override
  Future<void> setAlarmHour(int hour) async { alarmHour = hour; }

  String clinicLogoBase64 = '';

  @override
  String getClinicLogoBase64() => clinicLogoBase64;

  @override
  Future<void> setClinicLogoBase64(String base64) async {
    clinicLogoBase64 = base64;
  }

  String clinicStampBase64 = '';

  @override
  String getClinicStampBase64() => clinicStampBase64;

  @override
  Future<void> setClinicStampBase64(String base64) async {
    clinicStampBase64 = base64;
  }
}

class MockPatientRepository implements PatientRepository {
  @override
  Future<List<Patient>> getAllPatients() async => [];
  @override
  Future<Patient?> getPatientById(String id) async {
    if (id == 'patient_1') {
      return Patient(
        id: 'patient_1',
        fullName: 'Test Patient',
        gender: Gender.male,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
    }
    return null;
  }
  @override
  Future<void> createPatient(Patient patient) async {}
  @override
  Future<void> updatePatient(Patient patient) async {}
  @override
  Future<void> deletePatient(String id) async {}
}

class MockPlanRepository implements TreatmentPlanRepository {
  @override
  Future<List<TreatmentPlan>> getAllPlans() async => [];
  @override
  Future<List<TreatmentPlan>> getPlansByPatientId(String patientId) async => [];
  @override
  Future<TreatmentPlan?> getPlanById(String id) async {
    if (id == 'plan_1') {
      return TreatmentPlan(
        id: 'plan_1',
        patientId: 'patient_1',
        title: 'Test Plan',
        startDate: DateTime.now(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
    }
    return null;
  }
  @override
  Future<void> createPlan(TreatmentPlan plan) async {}
  @override
  Future<void> updatePlan(TreatmentPlan plan) async {}
  @override
  Future<void> deletePlan(String id) async {}
}

void main() {
  late MockLocalNotificationService mockNotificationService;
  late MockSettingsRepository mockSettings;
  late MockPatientRepository mockPatientRepo;
  late MockPlanRepository mockPlanRepo;
  late NotificationSchedulingUseCase usecase;

  setUp(() {
    mockNotificationService = MockLocalNotificationService();
    mockSettings = MockSettingsRepository();
    mockPatientRepo = MockPatientRepository();
    mockPlanRepo = MockPlanRepository();
    usecase = NotificationSchedulingUseCase(
      mockNotificationService,
      mockSettings,
      mockPatientRepo,
      mockPlanRepo,
    );
  });

  test('cancelTreatmentNotification calls cancel on service with deterministic ID', () async {
    await usecase.cancelTreatmentNotification('treatment_123');
    expect(mockNotificationService.cancelledNotifications, contains('treatment_123'.hashCode));
  });

  test('syncTreatmentNotification cancels existing notification first', () async {
    final treatment = Treatment(
      id: 'treatment_123',
      planId: 'plan_1',
      name: 'Panadol',
      dosage: '1',
      frequency: 'daily',
      startDate: DateTime.now(),
      duration: 10,
      durationUnit: DurationUnit.days,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      status: TreatmentStatus.active,
    );
    await usecase.syncTreatmentNotification(treatment);
    expect(mockNotificationService.cancelledNotifications, contains(treatment.id.hashCode));
  });

  test('syncTreatmentNotification does not schedule if notifications are disabled', () async {
    mockSettings.enabled = false;
    final treatment = Treatment(
      id: 'treatment_123',
      planId: 'plan_1',
      name: 'Panadol',
      dosage: '1',
      frequency: 'daily',
      startDate: DateTime.now().add(const Duration(days: 1)),
      duration: 10,
      durationUnit: DurationUnit.days,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      status: TreatmentStatus.active,
    );
    await usecase.syncTreatmentNotification(treatment);
    expect(mockNotificationService.scheduledNotifications, isEmpty);
  });

  test('syncTreatmentNotification does not schedule if status is paused or completed', () async {
    final treatmentPaused = Treatment(
      id: 't_paused', planId: 'plan_1', name: 'Med', dosage: '1', frequency: 'daily',
      startDate: DateTime.now().add(const Duration(days: 1)), duration: 10, durationUnit: DurationUnit.days,
      createdAt: DateTime.now(), updatedAt: DateTime.now(), status: TreatmentStatus.paused,
    );
    await usecase.syncTreatmentNotification(treatmentPaused);
    expect(mockNotificationService.scheduledNotifications, isEmpty);

    final treatmentCompleted = Treatment(
      id: 't_completed', planId: 'plan_1', name: 'Med', dosage: '1', frequency: 'daily',
      startDate: DateTime.now().add(const Duration(days: 1)), duration: 10, durationUnit: DurationUnit.days,
      createdAt: DateTime.now(), updatedAt: DateTime.now(), status: TreatmentStatus.completed,
    );
    await usecase.syncTreatmentNotification(treatmentCompleted);
    expect(mockNotificationService.scheduledNotifications, isEmpty);
  });

  test('syncTreatmentNotification schedules correctly based on reminderDaysBefore', () async {
    mockSettings.reminderDays = 2; // 2 days before
    final startDate = DateTime.now().add(const Duration(days: 1)); // tomorrow
    final duration = 5; // ends in 6 days from today
    final treatment = Treatment(
      id: 'treatment_future',
      planId: 'plan_1',
      name: 'Aspirin',
      dosage: '1',
      frequency: 'daily',
      startDate: startDate,
      duration: duration,
      durationUnit: DurationUnit.days,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      status: TreatmentStatus.active,
    );
    
    // endDate = startDate + 5 days
    // targetDate = endDate - 2 days
    
    await usecase.syncTreatmentNotification(treatment);
    
    expect(mockNotificationService.scheduledNotifications, isNotEmpty);
    final scheduled = mockNotificationService.scheduledNotifications.first;
    expect(scheduled['id'], treatment.id.hashCode);
    expect(scheduled['payload'], treatment.id);
    expect(scheduled['title'], 'تذكير بانتهاء علاج (التذكير الأول)');
    // Ensure the payload matches the expected values
    
    final scheduledDate = scheduled['scheduledDate'] as DateTime;
    expect(scheduledDate.hour, 9);
    expect(scheduledDate.minute, 0);
  });

  test('syncTreatmentNotification does not schedule if target date is in the past', () async {
    mockSettings.reminderDays = 3;
    final startDate = DateTime.now().subtract(const Duration(days: 10));
    final duration = 5; // already expired
    final treatment = Treatment(
      id: 'treatment_past',
      planId: 'plan_1',
      name: 'Aspirin',
      dosage: '1',
      frequency: 'daily',
      startDate: startDate,
      duration: duration,
      durationUnit: DurationUnit.days,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      status: TreatmentStatus.active,
    );
    
    await usecase.syncTreatmentNotification(treatment);
    // Should cancel but NOT schedule anything
    expect(mockNotificationService.cancelledNotifications, contains(treatment.id.hashCode));
    expect(mockNotificationService.scheduledNotifications, isEmpty);
  });

  Treatment buildFutureTreatment(String id) {
    // Ends far enough in the future that the whole reminder day is upcoming.
    final startDate = DateTime.now().add(const Duration(days: 10));
    return Treatment(
      id: id,
      planId: 'plan_1',
      name: 'Aspirin',
      dosage: '1',
      frequency: 'daily',
      startDate: startDate,
      duration: 10,
      durationUnit: DurationUnit.days,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      status: TreatmentStatus.active,
    );
  }

  test('syncTreatmentNotification schedules follow-up reminders every 6 hours on the same day', () async {
    mockSettings.reminderDays = 2;
    mockSettings.repeatIntervalHours = 6;
    final treatment = buildFutureTreatment('treatment_repeat_6');

    await usecase.syncTreatmentNotification(treatment);

    final scheduled = mockNotificationService.scheduledNotifications;
    expect(scheduled.length, 3);

    final hours = scheduled.map((n) => (n['scheduledDate'] as DateTime).hour).toList();
    expect(hours, [9, 15, 21]);

    // All reminders stay on the same calendar day.
    final days = scheduled.map((n) => (n['scheduledDate'] as DateTime).day).toSet();
    expect(days.length, 1);

    // Every reminder carries the treatment id as payload so tapping opens it.
    expect(scheduled.every((n) => n['payload'] == treatment.id), isTrue);
  });

  test('syncTreatmentNotification respects a 12 hour repeat interval', () async {
    mockSettings.reminderDays = 2;
    mockSettings.repeatIntervalHours = 12;
    final treatment = buildFutureTreatment('treatment_repeat_12');

    await usecase.syncTreatmentNotification(treatment);

    final scheduled = mockNotificationService.scheduledNotifications;
    final hours = scheduled.map((n) => (n['scheduledDate'] as DateTime).hour).toList();
    expect(hours, [9, 21]);
  });

  test('syncTreatmentNotification marks only follow-up reminders as repeated', () async {
    mockSettings.reminderDays = 2;
    mockSettings.repeatIntervalHours = 6;
    final treatment = buildFutureTreatment('treatment_repeat_body');

    await usecase.syncTreatmentNotification(treatment);

    final bodies = mockNotificationService.scheduledNotifications
        .map((n) => n['body'] as String)
        .toList();

    expect(bodies.first, isNot(contains('تذكير متكرر')));
    expect(bodies.sublist(1).every((b) => b.contains('تذكير متكرر')), isTrue);
  });

  test('syncTreatmentNotification uses a distinct id per reminder slot', () async {
    mockSettings.reminderDays = 2;
    mockSettings.repeatIntervalHours = 6;
    final treatment = buildFutureTreatment('treatment_repeat_ids');

    await usecase.syncTreatmentNotification(treatment);

    final ids = mockNotificationService.scheduledNotifications.map((n) => n['id'] as int).toList();
    expect(ids.toSet().length, ids.length);
    expect(ids.first, treatment.id.hashCode);
  });

  test('syncTreatmentNotification cancels stale slots when the interval shrinks the schedule', () async {
    mockSettings.reminderDays = 2;
    mockSettings.repeatIntervalHours = 4;
    final treatment = buildFutureTreatment('treatment_repeat_shrink');

    await usecase.syncTreatmentNotification(treatment);
    final wideSchedule = mockNotificationService.scheduledNotifications.length;
    expect(wideSchedule, 4); // 9, 13, 17, 21

    mockNotificationService.scheduledNotifications.clear();
    mockNotificationService.cancelledNotifications.clear();

    mockSettings.repeatIntervalHours = 12;
    await usecase.syncTreatmentNotification(treatment);

    expect(mockNotificationService.scheduledNotifications.length, 2);
    // Every slot is cancelled up front, including the ones no longer used.
    expect(mockNotificationService.cancelledNotifications.toSet().length, 8);
  });

  test('cancelTreatmentNotification cancels every reminder slot', () async {
    final treatment = buildFutureTreatment('treatment_cancel_all');
    await usecase.syncTreatmentNotification(treatment);
    mockNotificationService.cancelledNotifications.clear();

    await usecase.cancelTreatmentNotification(treatment.id);

    expect(mockNotificationService.cancelledNotifications.length, 8);
    expect(mockNotificationService.scheduledNotifications, isEmpty);
  });
}


