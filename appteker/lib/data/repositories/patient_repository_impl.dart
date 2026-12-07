import 'package:sqflite/sqflite.dart';
import '../../features/patients/domain/entities/patient.dart';
import '../../features/patients/domain/repositories/patient_repository.dart';
import '../database/app_database.dart';
import '../database/database_constants.dart';
import '../models/patient_mapper.dart';

class PatientRepositoryImpl implements PatientRepository {
  final AppDatabase _appDatabase;

  PatientRepositoryImpl({AppDatabase? appDatabase})
      : _appDatabase = appDatabase ?? AppDatabase.instance;

  @override
  Future<List<Patient>> getAllPatients() async {
    final db = await _appDatabase.database;
    final List<Map<String, dynamic>> maps = await db.query(
      DatabaseConstants.tablePatients,
      orderBy: '${DatabaseConstants.colCreatedAt} DESC',
    );
    
    return maps.map((map) => PatientMapper.fromMap(map)).toList();
  }

  @override
  Future<Patient?> getPatientById(String id) async {
    final db = await _appDatabase.database;
    final List<Map<String, dynamic>> maps = await db.query(
      DatabaseConstants.tablePatients,
      where: '${DatabaseConstants.colId} = ?',
      whereArgs: [id],
    );

    if (maps.isNotEmpty) {
      return PatientMapper.fromMap(maps.first);
    }
    return null;
  }

  @override
  Future<void> createPatient(Patient patient) async {
    final db = await _appDatabase.database;
    await db.insert(
      DatabaseConstants.tablePatients,
      PatientMapper.toMap(patient),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  @override
  Future<void> updatePatient(Patient patient) async {
    final db = await _appDatabase.database;
    await db.update(
      DatabaseConstants.tablePatients,
      PatientMapper.toMap(patient),
      where: '${DatabaseConstants.colId} = ?',
      whereArgs: [patient.id],
    );
  }

  @override
  Future<void> deletePatient(String id) async {
    final db = await _appDatabase.database;
    await db.delete(
      DatabaseConstants.tablePatients,
      where: '${DatabaseConstants.colId} = ?',
      whereArgs: [id],
    );
  }
}
