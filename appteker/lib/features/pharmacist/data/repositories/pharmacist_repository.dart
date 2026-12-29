import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'package:aheeapp/data/database/app_database.dart';
import 'package:aheeapp/data/database/database_constants.dart';
import 'package:aheeapp/features/pharmacist/domain/entities/pharmacy_models.dart';

/// SQLite repository for Pharmacist inventory and dispensing logs, scoped per user_id
/// with automatic one-time migration from legacy SharedPreferences storage.
class PharmacistRepository {
  final AppDatabase _appDatabase;

  PharmacistRepository(this._appDatabase);

  static String _legacyPrefsKey(String userId) => 'pharmacist_v1_$userId';

  Future<void> migrateFromPrefsIfNeeded(
    String userId,
    SharedPreferences prefs,
  ) async {
    final key = _legacyPrefsKey(userId);
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;

      final drugs = (decoded['drugs'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(PharmacyDrugItem.fromJson)
          .toList();
      final dispenses = (decoded['dispenses'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(DispenseRecord.fromJson)
          .toList();

      final db = await _appDatabase.database;
      final nowIso = DateTime.now().toIso8601String();
      await db.transaction((txn) async {
        for (final drug in drugs) {
          await txn.insert(
            DatabaseConstants.tablePharmacyDrugs,
            _drugToMap(userId, drug, nowIso, nowIso),
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
        for (final record in dispenses) {
          await txn.insert(
            DatabaseConstants.tablePharmacyDispenses,
            _dispenseToMap(userId, record),
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
      });

      await prefs.remove(key);
    } catch (_) {
      // Leave legacy data untouched if parsing fails so nothing is lost.
    }
  }

  Future<List<PharmacyDrugItem>> getDrugs(String userId) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      DatabaseConstants.tablePharmacyDrugs,
      where: '${DatabaseConstants.colUserId} = ?',
      whereArgs: [userId],
      orderBy: '${DatabaseConstants.colExpiryDate} ASC',
    );
    return rows.map(_mapToDrug).toList();
  }

  Future<List<DispenseRecord>> getDispenses(String userId) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      DatabaseConstants.tablePharmacyDispenses,
      where: '${DatabaseConstants.colUserId} = ?',
      whereArgs: [userId],
      orderBy: '${DatabaseConstants.colDispensedAt} DESC',
    );
    return rows.map(_mapToDispense).toList();
  }

  Future<void> upsertDrug(String userId, PharmacyDrugItem item) async {
    final db = await _appDatabase.database;
    final nowIso = DateTime.now().toIso8601String();
    final existing = await db.query(
      DatabaseConstants.tablePharmacyDrugs,
      columns: [DatabaseConstants.colCreatedAt],
      where:
          '${DatabaseConstants.colId} = ? AND ${DatabaseConstants.colUserId} = ?',
      whereArgs: [item.id, userId],
      limit: 1,
    );
    final createdAt = existing.isNotEmpty
        ? (existing.first[DatabaseConstants.colCreatedAt] as String? ?? nowIso)
        : nowIso;

    await db.insert(
      DatabaseConstants.tablePharmacyDrugs,
      _drugToMap(userId, item, createdAt, nowIso),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> adjustDrugStock(
    String userId,
    String drugId,
    int delta,
  ) async {
    final db = await _appDatabase.database;
    final nowIso = DateTime.now().toIso8601String();
    await db.rawUpdate(
      '''
      UPDATE ${DatabaseConstants.tablePharmacyDrugs}
      SET ${DatabaseConstants.colStockCount} = MAX(0, ${DatabaseConstants.colStockCount} + ?),
          ${DatabaseConstants.colUpdatedAt} = ?
      WHERE ${DatabaseConstants.colId} = ? AND ${DatabaseConstants.colUserId} = ?
      ''',
      [delta, nowIso, drugId, userId],
    );
  }

  Future<void> deleteDrug(String userId, String drugId) async {
    final db = await _appDatabase.database;
    await db.delete(
      DatabaseConstants.tablePharmacyDrugs,
      where:
          '${DatabaseConstants.colId} = ? AND ${DatabaseConstants.colUserId} = ?',
      whereArgs: [drugId, userId],
    );
  }

  Future<void> recordDispense(
    String userId,
    DispenseRecord record, {
    bool deductFromStock = false,
  }) async {
    final db = await _appDatabase.database;
    await db.transaction((txn) async {
      await txn.insert(
        DatabaseConstants.tablePharmacyDispenses,
        _dispenseToMap(userId, record),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      if (deductFromStock) {
        // FEFO deduction: pick earliest-expiring stock row with stock > 0.
        final matching = await txn.query(
          DatabaseConstants.tablePharmacyDrugs,
          columns: [DatabaseConstants.colId, DatabaseConstants.colStockCount],
          where:
              '${DatabaseConstants.colUserId} = ? AND ${DatabaseConstants.colTradeName} = ? AND ${DatabaseConstants.colStockCount} > 0',
          whereArgs: [userId, record.drugName],
          orderBy: '${DatabaseConstants.colExpiryDate} ASC',
          limit: 1,
        );
        if (matching.isNotEmpty) {
          final targetId = matching.first[DatabaseConstants.colId] as String;
          await txn.rawUpdate(
            '''
            UPDATE ${DatabaseConstants.tablePharmacyDrugs}
            SET ${DatabaseConstants.colStockCount} = MAX(0, ${DatabaseConstants.colStockCount} - 1),
                ${DatabaseConstants.colUpdatedAt} = ?
            WHERE ${DatabaseConstants.colId} = ? AND ${DatabaseConstants.colUserId} = ?
            ''',
            [DateTime.now().toIso8601String(), targetId, userId],
          );
        }
      }
    });
  }

  Future<void> upsertDispense(String userId, DispenseRecord record) async {
    final db = await _appDatabase.database;
    await db.insert(
      DatabaseConstants.tablePharmacyDispenses,
      _dispenseToMap(userId, record),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteDispense(String userId, String recordId) async {
    final db = await _appDatabase.database;
    await db.delete(
      DatabaseConstants.tablePharmacyDispenses,
      where:
          '${DatabaseConstants.colId} = ? AND ${DatabaseConstants.colUserId} = ?',
      whereArgs: [recordId, userId],
    );
  }

  Future<List<RepStockDrop>> getRepDrops(String userId) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      DatabaseConstants.tablePharmacyRepDrops,
      where: '${DatabaseConstants.colUserId} = ?',
      whereArgs: [userId],
      orderBy: '${DatabaseConstants.colDroppedAt} DESC, ${DatabaseConstants.colUpdatedAt} DESC',
    );
    return rows.map(_mapToRepDrop).toList();
  }

  Future<void> upsertRepDrop(String userId, RepStockDrop drop) async {
    final db = await _appDatabase.database;
    await db.insert(
      DatabaseConstants.tablePharmacyRepDrops,
      _repDropToMap(userId, drop),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> recordRepDrop(
    String userId,
    RepStockDrop drop, {
    bool deductFromWarehouse = false,
  }) async {
    final db = await _appDatabase.database;
    await db.transaction((txn) async {
      await txn.insert(
        DatabaseConstants.tablePharmacyRepDrops,
        _repDropToMap(userId, drop),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      if (deductFromWarehouse && drop.totalDeliveredWithBonus > 0) {
        int remainingToDeduct = drop.totalDeliveredWithBonus;
        final matching = await txn.query(
          DatabaseConstants.tablePharmacyDrugs,
          columns: [DatabaseConstants.colId, DatabaseConstants.colStockCount],
          where:
              '${DatabaseConstants.colUserId} = ? AND ${DatabaseConstants.colTradeName} = ? AND ${DatabaseConstants.colStockCount} > 0',
          whereArgs: [userId, drop.drugName],
          orderBy: '${DatabaseConstants.colExpiryDate} ASC',
        );
        final nowIso = DateTime.now().toIso8601String();
        for (final row in matching) {
          if (remainingToDeduct <= 0) break;
          final targetId = row[DatabaseConstants.colId] as String;
          final currentStock =
              (row[DatabaseConstants.colStockCount] as num?)?.toInt() ?? 0;
          final deductNow =
              currentStock >= remainingToDeduct ? remainingToDeduct : currentStock;
          if (deductNow > 0) {
            await txn.rawUpdate(
              '''
              UPDATE ${DatabaseConstants.tablePharmacyDrugs}
              SET ${DatabaseConstants.colStockCount} = MAX(0, ${DatabaseConstants.colStockCount} - ?),
                  ${DatabaseConstants.colUpdatedAt} = ?
              WHERE ${DatabaseConstants.colId} = ? AND ${DatabaseConstants.colUserId} = ?
              ''',
              [deductNow, nowIso, targetId, userId],
            );
            remainingToDeduct -= deductNow;
          }
        }
      }
    });
  }

  Future<void> deleteRepDrop(String userId, String dropId) async {
    final db = await _appDatabase.database;
    await db.delete(
      DatabaseConstants.tablePharmacyRepDrops,
      where:
          '${DatabaseConstants.colId} = ? AND ${DatabaseConstants.colUserId} = ?',
      whereArgs: [dropId, userId],
    );
  }

  Future<void> deleteAllForUser(String userId) async {
    final db = await _appDatabase.database;
    await db.transaction((txn) async {
      await txn.delete(
        DatabaseConstants.tablePharmacyRepDrops,
        where: '${DatabaseConstants.colUserId} = ?',
        whereArgs: [userId],
      );
      await txn.delete(
        DatabaseConstants.tablePharmacyDispenses,
        where: '${DatabaseConstants.colUserId} = ?',
        whereArgs: [userId],
      );
      await txn.delete(
        DatabaseConstants.tablePharmacyDrugs,
        where: '${DatabaseConstants.colUserId} = ?',
        whereArgs: [userId],
      );
    });
  }

  Map<String, dynamic> _drugToMap(
    String userId,
    PharmacyDrugItem item,
    String createdAt,
    String updatedAt,
  ) {
    return {
      DatabaseConstants.colId: item.id,
      DatabaseConstants.colUserId: userId,
      DatabaseConstants.colTradeName: item.tradeName,
      DatabaseConstants.colGenericName: item.genericName,
      DatabaseConstants.colBatchNumber: item.batchNumber,
      DatabaseConstants.colStockCount: item.stockCount,
      DatabaseConstants.colMinStockAlert: item.minStockAlert,
      DatabaseConstants.colExpiryDate: item.expiryDate.toIso8601String(),
      DatabaseConstants.colRequiresPrescription:
          item.requiresPrescription ? 1 : 0,
      DatabaseConstants.colSupplier: item.supplier,
      DatabaseConstants.colBarcode: item.barcode,
      DatabaseConstants.colCreatedAt: createdAt,
      DatabaseConstants.colUpdatedAt: updatedAt,
    };
  }

  PharmacyDrugItem _mapToDrug(Map<String, dynamic> row) {
    return PharmacyDrugItem(
      id: row[DatabaseConstants.colId] as String,
      tradeName: row[DatabaseConstants.colTradeName] as String? ?? '',
      genericName: row[DatabaseConstants.colGenericName] as String? ?? '',
      batchNumber: row[DatabaseConstants.colBatchNumber] as String? ?? '',
      stockCount: (row[DatabaseConstants.colStockCount] as num?)?.toInt() ?? 0,
      minStockAlert:
          (row[DatabaseConstants.colMinStockAlert] as num?)?.toInt() ?? 5,
      expiryDate:
          DateTime.tryParse(row[DatabaseConstants.colExpiryDate] as String? ?? '') ??
              DateTime.now().add(const Duration(days: 180)),
      requiresPrescription:
          ((row[DatabaseConstants.colRequiresPrescription] as num?)?.toInt() ??
                  0) ==
              1,
      supplier: row[DatabaseConstants.colSupplier] as String? ?? '',
      barcode: row[DatabaseConstants.colBarcode] as String? ?? '',
    );
  }

  Map<String, dynamic> _dispenseToMap(String userId, DispenseRecord record) {
    return {
      DatabaseConstants.colId: record.id,
      DatabaseConstants.colUserId: userId,
      DatabaseConstants.colPatientName: record.patientName,
      DatabaseConstants.colDrugName: record.drugName,
      DatabaseConstants.colDosageInstruction: record.dosageInstruction,
      DatabaseConstants.colDurationDays: record.durationDays,
      DatabaseConstants.colDispensedAt: record.dispensedAt.toIso8601String(),
    };
  }

  DispenseRecord _mapToDispense(Map<String, dynamic> row) {
    return DispenseRecord(
      id: row[DatabaseConstants.colId] as String,
      patientName: row[DatabaseConstants.colPatientName] as String? ?? '',
      drugName: row[DatabaseConstants.colDrugName] as String? ?? '',
      dosageInstruction:
          row[DatabaseConstants.colDosageInstruction] as String? ?? '',
      durationDays:
          (row[DatabaseConstants.colDurationDays] as num?)?.toInt() ?? 7,
      dispensedAt: DateTime.tryParse(
              row[DatabaseConstants.colDispensedAt] as String? ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> _repDropToMap(String userId, RepStockDrop drop) {
    return {
      DatabaseConstants.colId: drop.id,
      DatabaseConstants.colUserId: userId,
      DatabaseConstants.colPharmacyName: drop.pharmacyName,
      DatabaseConstants.colPharmacyPhone: drop.pharmacyPhone,
      DatabaseConstants.colDrugName: drop.drugName,
      DatabaseConstants.colBatchNumber: drop.batchNumber,
      DatabaseConstants.colExpiryDate: drop.expiryDate?.toIso8601String(),
      DatabaseConstants.colDeliveredQty: drop.deliveredQty,
      DatabaseConstants.colBonusQty: drop.bonusQty,
      DatabaseConstants.colSoldQty: drop.soldQty,
      DatabaseConstants.colReturnedQty: drop.returnedQty,
      DatabaseConstants.colUnitPrice: drop.unitPrice,
      DatabaseConstants.colPaidAmount: drop.paidAmount,
      DatabaseConstants.colNotes: drop.notes,
      DatabaseConstants.colDroppedAt: drop.droppedAt.toIso8601String(),
      DatabaseConstants.colUpdatedAt: drop.updatedAt.toIso8601String(),
    };
  }

  RepStockDrop _mapToRepDrop(Map<String, dynamic> row) {
    final now = DateTime.now();
    return RepStockDrop(
      id: row[DatabaseConstants.colId] as String,
      pharmacyName: row[DatabaseConstants.colPharmacyName] as String? ?? '',
      pharmacyPhone: row[DatabaseConstants.colPharmacyPhone] as String? ?? '',
      drugName: row[DatabaseConstants.colDrugName] as String? ?? '',
      batchNumber: row[DatabaseConstants.colBatchNumber] as String? ?? '',
      expiryDate:
          DateTime.tryParse(row[DatabaseConstants.colExpiryDate] as String? ?? ''),
      deliveredQty: (row[DatabaseConstants.colDeliveredQty] as num?)?.toInt() ?? 0,
      bonusQty: (row[DatabaseConstants.colBonusQty] as num?)?.toInt() ?? 0,
      soldQty: (row[DatabaseConstants.colSoldQty] as num?)?.toInt() ?? 0,
      returnedQty: (row[DatabaseConstants.colReturnedQty] as num?)?.toInt() ?? 0,
      unitPrice: (row[DatabaseConstants.colUnitPrice] as num?)?.toDouble() ?? 0,
      paidAmount: (row[DatabaseConstants.colPaidAmount] as num?)?.toDouble() ?? 0,
      notes: row[DatabaseConstants.colNotes] as String? ?? '',
      droppedAt:
          DateTime.tryParse(row[DatabaseConstants.colDroppedAt] as String? ?? '') ??
              now,
      updatedAt:
          DateTime.tryParse(row[DatabaseConstants.colUpdatedAt] as String? ?? '') ??
              now,
    );
  }
}
