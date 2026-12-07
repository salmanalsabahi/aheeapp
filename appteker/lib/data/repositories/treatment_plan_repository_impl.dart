import 'package:sqflite/sqflite.dart';
import '../../features/treatment_plans/domain/entities/treatment_plan.dart';
import '../../features/treatment_plans/domain/repositories/treatment_plan_repository.dart';
import '../database/app_database.dart';
import '../database/database_constants.dart';
import '../models/treatment_plan_mapper.dart';

class TreatmentPlanRepositoryImpl implements TreatmentPlanRepository {
  final AppDatabase _appDatabase;

  TreatmentPlanRepositoryImpl({AppDatabase? appDatabase})
      : _appDatabase = appDatabase ?? AppDatabase.instance;

  @override
  Future<List<TreatmentPlan>> getAllPlans() async {
    final db = await _appDatabase.database;
    final List<Map<String, dynamic>> maps = await db.query(
      DatabaseConstants.tableTreatmentPlans,
      orderBy: '${DatabaseConstants.colCreatedAt} DESC',
    );
    
    return maps.map((map) => TreatmentPlanMapper.fromMap(map)).toList();
  }

  @override
  Future<List<TreatmentPlan>> getPlansByPatientId(String patientId) async {
    final db = await _appDatabase.database;
    final List<Map<String, dynamic>> maps = await db.query(
      DatabaseConstants.tableTreatmentPlans,
      where: '${DatabaseConstants.colPatientId} = ?',
      whereArgs: [patientId],
      orderBy: '${DatabaseConstants.colCreatedAt} DESC',
    );
    
    return maps.map((map) => TreatmentPlanMapper.fromMap(map)).toList();
  }

  @override
  Future<TreatmentPlan?> getPlanById(String id) async {
    final db = await _appDatabase.database;
    final List<Map<String, dynamic>> maps = await db.query(
      DatabaseConstants.tableTreatmentPlans,
      where: '${DatabaseConstants.colId} = ?',
      whereArgs: [id],
    );

    if (maps.isNotEmpty) {
      return TreatmentPlanMapper.fromMap(maps.first);
    }
    return null;
  }

  @override
  Future<void> createPlan(TreatmentPlan plan) async {
    final db = await _appDatabase.database;
    await db.insert(
      DatabaseConstants.tableTreatmentPlans,
      TreatmentPlanMapper.toMap(plan),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  @override
  Future<void> updatePlan(TreatmentPlan plan) async {
    final db = await _appDatabase.database;
    await db.update(
      DatabaseConstants.tableTreatmentPlans,
      TreatmentPlanMapper.toMap(plan),
      where: '${DatabaseConstants.colId} = ?',
      whereArgs: [plan.id],
    );
  }

  @override
  Future<void> deletePlan(String id) async {
    final db = await _appDatabase.database;
    await db.delete(
      DatabaseConstants.tableTreatmentPlans,
      where: '${DatabaseConstants.colId} = ?',
      whereArgs: [id],
    );
  }
}
