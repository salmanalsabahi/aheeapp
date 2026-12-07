import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:aheeapp/data/database/database_constants.dart';
import 'package:aheeapp/data/database/app_database.dart';
import 'package:aheeapp/features/patients/domain/entities/patient.dart';
import 'package:aheeapp/features/patients/domain/usecases/patient_usecases.dart';
import 'package:aheeapp/features/treatment_plans/domain/entities/treatment_plan.dart';
import 'package:aheeapp/features/treatment_plans/domain/usecases/treatment_plan_usecases.dart';
import 'package:aheeapp/features/treatments/domain/entities/treatment.dart';
import 'package:aheeapp/features/treatments/domain/usecases/treatment_usecases.dart';
import 'package:aheeapp/features/dashboard/domain/usecases/get_dashboard_summary.dart';
import 'package:aheeapp/features/notifications/domain/usecases/notification_scheduling_usecase.dart';
import 'package:aheeapp/data/repositories/patient_repository_impl.dart';
import 'package:aheeapp/data/repositories/treatment_plan_repository_impl.dart';
import 'package:aheeapp/data/repositories/treatment_repository_impl.dart';

class MockNotificationSchedulingUseCase implements NotificationSchedulingUseCase {
  @override
  Future<void> cancelTreatmentNotification(String treatmentId) async {}
  @override
  Future<void> syncTreatmentNotification(Treatment treatment) async {}
}

class FakeAppDatabase implements AppDatabase {
  final Database _db;
  FakeAppDatabase(this._db);
  
  @override
  Future<Database> get database async => _db;
  
  @override
  Future<void> close() async {}
}

void main() {
  late Database db;
  late PatientUseCases patientUseCases;
  late TreatmentPlanUseCases planUseCases;
  late TreatmentUseCases treatmentUseCases;
  late GetDashboardSummary getDashboardSummary;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: DatabaseConstants.schemaVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          // Schema replication for testing
          await db.execute('''
            CREATE TABLE ${DatabaseConstants.tablePatients} (
              ${DatabaseConstants.colId} TEXT PRIMARY KEY,
              ${DatabaseConstants.colFullName} TEXT NOT NULL,
              ${DatabaseConstants.colPhone} TEXT,
              ${DatabaseConstants.colGender} TEXT NOT NULL CHECK (${DatabaseConstants.colGender} IN ('male', 'female', 'other')),
              ${DatabaseConstants.colDateOfBirth} TEXT,
              ${DatabaseConstants.colAddress} TEXT,
              ${DatabaseConstants.colNotes} TEXT,
              ${DatabaseConstants.colCreatedAt} TEXT NOT NULL,
              ${DatabaseConstants.colUpdatedAt} TEXT NOT NULL
            )
          ''');

          await db.execute('''
            CREATE TABLE ${DatabaseConstants.tableTreatmentPlans} (
              ${DatabaseConstants.colId} TEXT PRIMARY KEY,
              ${DatabaseConstants.colPatientId} TEXT NOT NULL,
              ${DatabaseConstants.colTitle} TEXT NOT NULL,
              ${DatabaseConstants.colDescription} TEXT,
              ${DatabaseConstants.colPlanStartDate} TEXT NOT NULL,
              ${DatabaseConstants.colPlanEndDate} TEXT,
              ${DatabaseConstants.colNotes} TEXT,
              ${DatabaseConstants.colCreatedAt} TEXT NOT NULL,
              ${DatabaseConstants.colUpdatedAt} TEXT NOT NULL,
              FOREIGN KEY (${DatabaseConstants.colPatientId}) REFERENCES ${DatabaseConstants.tablePatients} (${DatabaseConstants.colId}) ON DELETE CASCADE
            )
          ''');

          await db.execute('''
            CREATE TABLE ${DatabaseConstants.tableTreatments} (
              ${DatabaseConstants.colId} TEXT PRIMARY KEY,
              ${DatabaseConstants.colPlanId} TEXT NOT NULL,
              ${DatabaseConstants.colName} TEXT NOT NULL,
              ${DatabaseConstants.colDosage} TEXT NOT NULL,
              ${DatabaseConstants.colFrequency} TEXT NOT NULL,
              ${DatabaseConstants.colTreatmentStartDate} TEXT NOT NULL,
              ${DatabaseConstants.colDuration} INTEGER NOT NULL CHECK (${DatabaseConstants.colDuration} > 0),
              ${DatabaseConstants.colDurationUnit} TEXT NOT NULL CHECK (${DatabaseConstants.colDurationUnit} IN ('days', 'weeks', 'months', 'years')),
              ${DatabaseConstants.colStatus} TEXT NOT NULL CHECK (${DatabaseConstants.colStatus} IN ('active', 'paused', 'completed')),
              ${DatabaseConstants.colLastDispensedAt} TEXT,
              ${DatabaseConstants.colNotes} TEXT,
              ${DatabaseConstants.colCreatedAt} TEXT NOT NULL,
              ${DatabaseConstants.colUpdatedAt} TEXT NOT NULL,
              FOREIGN KEY (${DatabaseConstants.colPlanId}) REFERENCES ${DatabaseConstants.tableTreatmentPlans} (${DatabaseConstants.colId}) ON DELETE CASCADE
            )
          ''');
        },
      ),
    );

    final fakeDb = FakeAppDatabase(db);
    final patientRepo = PatientRepositoryImpl(appDatabase: fakeDb);
    final planRepo = TreatmentPlanRepositoryImpl(appDatabase: fakeDb);
    final treatmentRepo = TreatmentRepositoryImpl(appDatabase: fakeDb);

    patientUseCases = PatientUseCases(patientRepo);
    planUseCases = TreatmentPlanUseCases(planRepo);
    treatmentUseCases = TreatmentUseCases(treatmentRepo, MockNotificationSchedulingUseCase());
    
    getDashboardSummary = GetDashboardSummary(
      patientRepository: patientRepo,
      planRepository: planRepo,
      treatmentRepository: treatmentRepo,
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('Patient Use Cases', () {
    test('Validation on create', () async {
      final invalidPatient = Patient(
        id: '1',
        fullName: '   ', // Invalid empty name
        gender: Gender.male,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      expect(() => patientUseCases.createPatient(invalidPatient), throwsException);
    });
  });

  group('Treatment Business Logic & Dashboard', () {
    test('Correctly identifies Active, Ending Soon, and Expired based on Domain logic', () async {
      final now = DateTime.now();

      // Create Patient & Plan
      await patientUseCases.createPatient(Patient(
        id: 'p1', fullName: 'John', gender: Gender.male, createdAt: now, updatedAt: now
      ));
      await planUseCases.createPlan(TreatmentPlan(
        id: 'pl1', patientId: 'p1', title: 'Plan', startDate: now, createdAt: now, updatedAt: now
      ));

      // 1. Expired Treatment (Ended 2 days ago) -> 1 day duration starting 3 days ago.
      // start: today - 3 days. end: today - 3 days.
      await treatmentUseCases.createTreatment(Treatment(
        id: 't_expired',
        planId: 'pl1',
        name: 'T1',
        dosage: '1',
        frequency: '1',
        startDate: now.subtract(const Duration(days: 3)),
        duration: 1,
        durationUnit: DurationUnit.days,
        status: TreatmentStatus.active,
        createdAt: now,
        updatedAt: now,
      ));

      // 2. Ending Soon Treatment (Ends tomorrow -> 1 day left)
      // duration 2 days starting today -> ends tomorrow
      await treatmentUseCases.createTreatment(Treatment(
        id: 't_ending_soon',
        planId: 'pl1',
        name: 'T2',
        dosage: '1',
        frequency: '1',
        startDate: now,
        duration: 2,
        durationUnit: DurationUnit.days,
        status: TreatmentStatus.active,
        createdAt: now,
        updatedAt: now,
      ));

      // 3. Active Treatment (Ends in 10 days) -> > 3 threshold
      // duration 11 days starting today -> ends in 10 days
      await treatmentUseCases.createTreatment(Treatment(
        id: 't_active',
        planId: 'pl1',
        name: 'T3',
        dosage: '1',
        frequency: '1',
        startDate: now,
        duration: 11,
        durationUnit: DurationUnit.days,
        status: TreatmentStatus.active,
        createdAt: now,
        updatedAt: now,
      ));

      // Test Filters in Use Cases
      final active = await treatmentUseCases.getActiveTreatments();
      final endingSoon = await treatmentUseCases.getEndingSoonTreatments();
      final expired = await treatmentUseCases.getExpiredTreatments();

      expect(active.length, 1);
      expect(active.first.id, 't_active');

      expect(endingSoon.length, 1);
      expect(endingSoon.first.id, 't_ending_soon');

      expect(expired.length, 1);
      expect(expired.first.id, 't_expired');

      // Test Dashboard Summary
      final summary = await getDashboardSummary.execute();
      expect(summary.totalPatients, 1);
      expect(summary.totalPlans, 1);
      expect(summary.activeTreatmentsCount, 1);
      expect(summary.endingSoonTreatmentsCount, 1);
      expect(summary.expiredTreatmentsCount, 1);
    });

    test('Validation on Treatment duration', () async {
      final invalidTreatment = Treatment(
        id: '1',
        planId: '1',
        name: 'A',
        dosage: '1',
        frequency: '1',
        startDate: DateTime.now(),
        duration: 0, // Invalid
        durationUnit: DurationUnit.days,
        status: TreatmentStatus.active,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      expect(() => treatmentUseCases.createTreatment(invalidTreatment), throwsException);
    });
  });
}
