import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:aheeapp/data/database/database_constants.dart';
import 'package:aheeapp/data/database/app_database.dart';
import 'package:aheeapp/core/providers/database_provider.dart';
import 'package:aheeapp/features/patients/domain/entities/patient.dart';
import 'package:aheeapp/features/patients/presentation/providers/patients_provider.dart';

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

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: DatabaseConstants.schemaVersion,
        onCreate: (db, version) async {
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

          // Just Patients needed for this specific state test to verify riverpod flow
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
              ${DatabaseConstants.colUpdatedAt} TEXT NOT NULL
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
              ${DatabaseConstants.colUpdatedAt} TEXT NOT NULL
            )
          ''');
        },
      ),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('Patients Provider integration test', () async {
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(FakeAppDatabase(db)),
      ],
    );

    addTearDown(container.dispose);

    // Initial state is AsyncLoading until build completes
    var state = container.read(patientsProvider);
    expect(state, const AsyncValue<List<Patient>>.loading());

    // Wait for the build method to resolve
    final initialData = await container.read(patientsProvider.future);
    expect(initialData, isEmpty);

    // Add Patient
    final notifier = container.read(patientsProvider.notifier);
    await notifier.addPatient(Patient(
      id: 'p1',
      fullName: 'Riverpod Test',
      gender: Gender.male,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    ));

    final newData = container.read(patientsProvider).value;
    expect(newData, isNotNull);
    expect(newData!.length, 1);
    expect(newData.first.fullName, 'Riverpod Test');

    // Test Validation Error (empty name)
    await notifier.addPatient(Patient(
      id: 'p2',
      fullName: '   ',
      gender: Gender.male,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    ));

    final errorState = container.read(patientsProvider);
    expect(errorState.hasError, isTrue);
    expect(errorState.error.toString(), contains('Patient name cannot be empty'));
  });
}
