import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:aheeapp/data/database/database_constants.dart';
import 'package:aheeapp/data/database/app_database.dart';
import 'package:aheeapp/features/patients/domain/entities/patient.dart';
import 'package:aheeapp/features/treatment_plans/domain/entities/treatment_plan.dart';
import 'package:aheeapp/features/treatments/domain/entities/treatment.dart';
import 'package:aheeapp/data/repositories/patient_repository_impl.dart';
import 'package:aheeapp/data/repositories/treatment_plan_repository_impl.dart';
import 'package:aheeapp/data/repositories/treatment_repository_impl.dart';

// Mock version of AppDatabase for injecting into repositories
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
  late PatientRepositoryImpl patientRepo;
  late TreatmentPlanRepositoryImpl planRepo;
  late TreatmentRepositoryImpl treatmentRepo;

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
          // 1. Create Patients Table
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

          // 2. Create TreatmentPlans Table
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

          // 3. Create Treatments Table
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

    final fakeAppDb = FakeAppDatabase(db);
    patientRepo = PatientRepositoryImpl(appDatabase: fakeAppDb);
    planRepo = TreatmentPlanRepositoryImpl(appDatabase: fakeAppDb);
    treatmentRepo = TreatmentRepositoryImpl(appDatabase: fakeAppDb);
  });

  tearDown(() async {
    await db.close();
  });

  group('PatientRepository CRUD', () {
    test('Create and Read Patient', () async {
      final now = DateTime.now();
      final p1 = Patient(
        id: 'p1',
        fullName: 'John Doe',
        phone: '123456789',
        gender: Gender.male,
        dateOfBirth: DateTime(1990, 1, 1),
        address: '123 St',
        notes: 'test',
        createdAt: now,
        updatedAt: now,
      );

      await patientRepo.createPatient(p1);
      final fetched = await patientRepo.getPatientById('p1');
      
      expect(fetched, isNotNull);
      expect(fetched!.fullName, 'John Doe');
      expect(fetched.gender, Gender.male);
      expect(fetched.dateOfBirth, DateTime(1990, 1, 1));
    });

    test('Update and Delete Patient', () async {
      final now = DateTime.now();
      final p1 = Patient(
        id: 'p2',
        fullName: 'Jane Doe',
        gender: Gender.female,
        createdAt: now,
        updatedAt: now,
      );

      await patientRepo.createPatient(p1);
      
      final updatedP1 = Patient(
        id: 'p2',
        fullName: 'Jane Smith',
        gender: Gender.female,
        createdAt: now,
        updatedAt: now,
      );
      
      await patientRepo.updatePatient(updatedP1);
      var fetched = await patientRepo.getPatientById('p2');
      expect(fetched!.fullName, 'Jane Smith');

      await patientRepo.deletePatient('p2');
      fetched = await patientRepo.getPatientById('p2');
      expect(fetched, isNull);
    });
  });

  group('Cascade and Relationships', () {
    test('Cascade Delete Patient deletes Plans and Treatments', () async {
      final now = DateTime.now();
      // 1. Create Patient
      final p1 = Patient(
        id: 'p_cascade',
        fullName: 'Cascade Test',
        gender: Gender.female,
        createdAt: now,
        updatedAt: now,
      );
      await patientRepo.createPatient(p1);

      // 2. Create Plan
      final plan = TreatmentPlan(
        id: 'plan_cascade',
        patientId: 'p_cascade',
        title: 'Plan 1',
        startDate: now,
        createdAt: now,
        updatedAt: now,
      );
      await planRepo.createPlan(plan);

      // 3. Create Treatment
      final treatment = Treatment(
        id: 'treat_cascade',
        planId: 'plan_cascade',
        name: 'Medicine A',
        dosage: '10mg',
        frequency: '1/day',
        startDate: now,
        duration: 30,
        durationUnit: DurationUnit.days,
        status: TreatmentStatus.active,
        createdAt: now,
        updatedAt: now,
      );
      await treatmentRepo.createTreatment(treatment);

      // Verify they exist
      expect(await planRepo.getPlanById('plan_cascade'), isNotNull);
      expect(await treatmentRepo.getTreatmentById('treat_cascade'), isNotNull);

      // 4. Delete Patient
      await patientRepo.deletePatient('p_cascade');

      // 5. Verify Cascade
      expect(await planRepo.getPlanById('plan_cascade'), isNull);
      expect(await treatmentRepo.getTreatmentById('treat_cascade'), isNull);
    });
  });
}
