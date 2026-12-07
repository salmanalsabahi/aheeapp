import 'package:sqflite/sqflite.dart';
import '../../features/treatments/domain/entities/treatment.dart';
import '../../features/treatments/domain/repositories/treatment_repository.dart';
import '../database/app_database.dart';
import '../database/database_constants.dart';
import '../models/treatment_mapper.dart';

class TreatmentRepositoryImpl implements TreatmentRepository {
  final AppDatabase _appDatabase;

  TreatmentRepositoryImpl({AppDatabase? appDatabase})
      : _appDatabase = appDatabase ?? AppDatabase.instance;

  @override
  Future<List<Treatment>> getAllTreatments() async {
    final db = await _appDatabase.database;
    final List<Map<String, dynamic>> maps = await db.query(
      DatabaseConstants.tableTreatments,
      orderBy: '${DatabaseConstants.colTreatmentStartDate} DESC',
    );
    
    return maps.map((map) => TreatmentMapper.fromMap(map)).toList();
  }

  @override
  Future<List<Treatment>> getTreatmentsByPlanId(String planId) async {
    final db = await _appDatabase.database;
    final List<Map<String, dynamic>> maps = await db.query(
      DatabaseConstants.tableTreatments,
      where: '${DatabaseConstants.colPlanId} = ?',
      whereArgs: [planId],
      orderBy: '${DatabaseConstants.colTreatmentStartDate} DESC',
    );
    
    return maps.map((map) => TreatmentMapper.fromMap(map)).toList();
  }

  @override
  Future<Treatment?> getTreatmentById(String id) async {
    final db = await _appDatabase.database;
    final List<Map<String, dynamic>> maps = await db.query(
      DatabaseConstants.tableTreatments,
      where: '${DatabaseConstants.colId} = ?',
      whereArgs: [id],
    );

    if (maps.isNotEmpty) {
      return TreatmentMapper.fromMap(maps.first);
    }
    return null;
  }

  @override
  Future<void> createTreatment(Treatment treatment) async {
    final db = await _appDatabase.database;
    await db.insert(
      DatabaseConstants.tableTreatments,
      TreatmentMapper.toMap(treatment),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  @override
  Future<void> updateTreatment(Treatment treatment) async {
    final db = await _appDatabase.database;
    await db.update(
      DatabaseConstants.tableTreatments,
      TreatmentMapper.toMap(treatment),
      where: '${DatabaseConstants.colId} = ?',
      whereArgs: [treatment.id],
    );
  }

  @override
  Future<void> deleteTreatment(String id) async {
    final db = await _appDatabase.database;
    await db.delete(
      DatabaseConstants.tableTreatments,
      where: '${DatabaseConstants.colId} = ?',
      whereArgs: [id],
    );
  }
}
