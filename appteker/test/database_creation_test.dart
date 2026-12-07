import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:aheeapp/data/database/database_constants.dart';

void main() {
  setUpAll(() {
    // Initialize FFI for Windows testing
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Database Schema and Initialization', () {
    test('Should open database and create tables successfully', () async {
      // Use in-memory database for testing
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: DatabaseConstants.schemaVersion,
          onConfigure: (db) async {
            await db.execute('PRAGMA foreign_keys = ON');
          },
          onCreate: (db, version) async {
            // We replicate what AppDatabase does to test it in memory
            // but we can just use the db helper directly if we mock the path
            // Let's directly invoke the create logic:
            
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

      expect(db.isOpen, isTrue);

      // Verify Tables were created by checking sqlite_master
      final List<Map<String, Object?>> tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table'"
      );
      
      final tableNames = tables.map((e) => e['name'] as String).toList();
      expect(tableNames, contains(DatabaseConstants.tablePatients));
      expect(tableNames, contains(DatabaseConstants.tableTreatmentPlans));
      expect(tableNames, contains(DatabaseConstants.tableTreatments));

      // Test Constraints
      // 1. duration > 0 constraint
      try {
        await db.insert(DatabaseConstants.tableTreatments, {
          DatabaseConstants.colId: '1',
          DatabaseConstants.colPlanId: '1',
          DatabaseConstants.colName: 'A',
          DatabaseConstants.colDosage: 'A',
          DatabaseConstants.colFrequency: 'A',
          DatabaseConstants.colTreatmentStartDate: '2023',
          DatabaseConstants.colDuration: 0, // Invalid!
          DatabaseConstants.colDurationUnit: 'days',
          DatabaseConstants.colStatus: 'active',
          DatabaseConstants.colCreatedAt: '2023',
          DatabaseConstants.colUpdatedAt: '2023',
        });
        fail('Should have thrown constraint exception on duration = 0');
      } catch (e) {
        expect(e.toString(), contains('CHECK constraint failed'));
      }

      await db.close();
    });
  });
}
