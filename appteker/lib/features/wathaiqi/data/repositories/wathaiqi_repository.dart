import 'package:sqflite/sqflite.dart';

import 'package:aheeapp/data/database/app_database.dart';
import 'package:aheeapp/data/database/database_constants.dart';
import 'package:aheeapp/features/wathaiqi/domain/entities/wathaiqi_document.dart';

/// SQLite repository for Wathaiqi documents, strictly scoped per user_id
/// with parameterized queries for every operation.
class WathaiqiRepository {
  final AppDatabase _appDatabase;

  WathaiqiRepository(this._appDatabase);

  Future<List<WathaiqiDocument>> getDocumentsByUser(String userId) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      DatabaseConstants.tableWathaiqiDocuments,
      where: '${DatabaseConstants.colUserId} = ?',
      whereArgs: [userId],
      orderBy: '${DatabaseConstants.colExpiryDate} ASC',
    );
    return rows.map(WathaiqiDocument.fromDbMap).toList();
  }

  Future<void> insertDocument(WathaiqiDocument doc) async {
    final db = await _appDatabase.database;
    await db.insert(
      DatabaseConstants.tableWathaiqiDocuments,
      doc.toDbMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateDocument(WathaiqiDocument doc) async {
    final db = await _appDatabase.database;
    await db.update(
      DatabaseConstants.tableWathaiqiDocuments,
      doc.toDbMap(),
      where:
          '${DatabaseConstants.colId} = ? AND ${DatabaseConstants.colUserId} = ?',
      whereArgs: [doc.id, doc.userId],
    );
  }

  Future<void> deleteDocument(String docId, String userId) async {
    final db = await _appDatabase.database;
    await db.delete(
      DatabaseConstants.tableWathaiqiDocuments,
      where:
          '${DatabaseConstants.colId} = ? AND ${DatabaseConstants.colUserId} = ?',
      whereArgs: [docId, userId],
    );
  }

  Future<void> deleteAllForUser(String userId) async {
    final db = await _appDatabase.database;
    await db.delete(
      DatabaseConstants.tableWathaiqiDocuments,
      where: '${DatabaseConstants.colUserId} = ?',
      whereArgs: [userId],
    );
  }

  Future<void> insertBatch(List<WathaiqiDocument> docs) async {
    if (docs.isEmpty) return;
    final db = await _appDatabase.database;
    final batch = db.batch();
    for (final doc in docs) {
      batch.insert(
        DatabaseConstants.tableWathaiqiDocuments,
        doc.toDbMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }
}
