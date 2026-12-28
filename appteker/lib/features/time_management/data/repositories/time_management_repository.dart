import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'package:aheeapp/data/database/app_database.dart';
import 'package:aheeapp/data/database/database_constants.dart';
import 'package:aheeapp/features/time_management/domain/entities/time_management_models.dart';

/// SQLite repository for Time Management tasks and daily focus stats, scoped
/// per user_id with one-time automatic migration from SharedPreferences.
class TimeManagementRepository {
  final AppDatabase _appDatabase;

  TimeManagementRepository(this._appDatabase);

  static String _legacyPrefsKey(String userId) => 'time_mgmt_v1_$userId';
  static String _statsId(String userId, String statsDate) =>
      '$userId|$statsDate';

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

      final savedDate = decoded['statsDate'] as String? ?? '';
      final completedSessions =
          (decoded['completedSessions'] as num?)?.toInt() ?? 0;
      final focusedMinutes =
          (decoded['focusedMinutes'] as num?)?.toInt() ?? 0;
      final tasks = (decoded['tasks'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(TimeTaskItem.fromJson)
          .toList();

      final db = await _appDatabase.database;
      final nowIso = DateTime.now().toIso8601String();
      await db.transaction((txn) async {
        for (final task in tasks) {
          await txn.insert(
            DatabaseConstants.tableTimeTasks,
            _taskToMap(userId, task, nowIso, nowIso),
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }

        if (savedDate.isNotEmpty &&
            (completedSessions > 0 || focusedMinutes > 0)) {
          await txn.insert(
            DatabaseConstants.tableTimeFocusStats,
            {
              DatabaseConstants.colId: _statsId(userId, savedDate),
              DatabaseConstants.colUserId: userId,
              DatabaseConstants.colStatsDate: savedDate,
              DatabaseConstants.colCompletedSessions: completedSessions,
              DatabaseConstants.colFocusedMinutes: focusedMinutes,
              DatabaseConstants.colUpdatedAt: nowIso,
            },
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
      });

      await prefs.remove(key);
    } catch (_) {
      // Keep legacy data if parsing fails.
    }
  }

  Future<List<TimeTaskItem>> getTasks(String userId) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      DatabaseConstants.tableTimeTasks,
      where: '${DatabaseConstants.colUserId} = ?',
      whereArgs: [userId],
      orderBy:
          '${DatabaseConstants.colIsDone} ASC, ${DatabaseConstants.colScheduledTime} ASC, ${DatabaseConstants.colCreatedAt} DESC',
    );
    return rows.map(_mapToTask).toList();
  }

  Future<TimeFocusStats> getFocusStats(String userId, String statsDate) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      DatabaseConstants.tableTimeFocusStats,
      where:
          '${DatabaseConstants.colUserId} = ? AND ${DatabaseConstants.colStatsDate} = ?',
      whereArgs: [userId, statsDate],
      limit: 1,
    );
    if (rows.isEmpty) {
      return TimeFocusStats(
        statsDate: statsDate,
        completedSessions: 0,
        focusedMinutes: 0,
      );
    }
    final row = rows.first;
    return TimeFocusStats(
      statsDate: statsDate,
      completedSessions:
          (row[DatabaseConstants.colCompletedSessions] as num?)?.toInt() ?? 0,
      focusedMinutes:
          (row[DatabaseConstants.colFocusedMinutes] as num?)?.toInt() ?? 0,
    );
  }

  Future<void> upsertTask(String userId, TimeTaskItem task) async {
    final db = await _appDatabase.database;
    final nowIso = DateTime.now().toIso8601String();
    final existing = await db.query(
      DatabaseConstants.tableTimeTasks,
      columns: [DatabaseConstants.colCreatedAt],
      where:
          '${DatabaseConstants.colId} = ? AND ${DatabaseConstants.colUserId} = ?',
      whereArgs: [task.id, userId],
      limit: 1,
    );
    final createdAt = existing.isNotEmpty
        ? (existing.first[DatabaseConstants.colCreatedAt] as String? ?? nowIso)
        : nowIso;

    await db.insert(
      DatabaseConstants.tableTimeTasks,
      _taskToMap(userId, task, createdAt, nowIso),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> toggleTaskDone(
    String userId,
    String taskId,
    bool isDone,
  ) async {
    final db = await _appDatabase.database;
    await db.update(
      DatabaseConstants.tableTimeTasks,
      {
        DatabaseConstants.colIsDone: isDone ? 1 : 0,
        DatabaseConstants.colUpdatedAt: DateTime.now().toIso8601String(),
      },
      where:
          '${DatabaseConstants.colId} = ? AND ${DatabaseConstants.colUserId} = ?',
      whereArgs: [taskId, userId],
    );
  }

  Future<void> deleteTask(String userId, String taskId) async {
    final db = await _appDatabase.database;
    await db.delete(
      DatabaseConstants.tableTimeTasks,
      where:
          '${DatabaseConstants.colId} = ? AND ${DatabaseConstants.colUserId} = ?',
      whereArgs: [taskId, userId],
    );
  }

  Future<List<TimeFocusStats>> getAllFocusStats(String userId) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      DatabaseConstants.tableTimeFocusStats,
      where: '${DatabaseConstants.colUserId} = ?',
      whereArgs: [userId],
      orderBy: '${DatabaseConstants.colStatsDate} DESC',
    );
    return rows
        .map(
          (row) => TimeFocusStats(
            statsDate: row[DatabaseConstants.colStatsDate] as String? ?? '',
            completedSessions:
                (row[DatabaseConstants.colCompletedSessions] as num?)?.toInt() ??
                    0,
            focusedMinutes:
                (row[DatabaseConstants.colFocusedMinutes] as num?)?.toInt() ??
                    0,
          ),
        )
        .where((s) => s.statsDate.isNotEmpty)
        .toList();
  }

  Future<void> upsertFocusStats(String userId, TimeFocusStats stats) async {
    if (stats.statsDate.isEmpty) return;
    final db = await _appDatabase.database;
    final nowIso = DateTime.now().toIso8601String();
    final id = _statsId(userId, stats.statsDate);
    await db.insert(
      DatabaseConstants.tableTimeFocusStats,
      {
        DatabaseConstants.colId: id,
        DatabaseConstants.colUserId: userId,
        DatabaseConstants.colStatsDate: stats.statsDate,
        DatabaseConstants.colCompletedSessions: stats.completedSessions,
        DatabaseConstants.colFocusedMinutes: stats.focusedMinutes,
        DatabaseConstants.colUpdatedAt: nowIso,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteAllForUser(String userId) async {
    final db = await _appDatabase.database;
    await db.transaction((txn) async {
      await txn.delete(
        DatabaseConstants.tableTimeTasks,
        where: '${DatabaseConstants.colUserId} = ?',
        whereArgs: [userId],
      );
      await txn.delete(
        DatabaseConstants.tableTimeFocusStats,
        where: '${DatabaseConstants.colUserId} = ?',
        whereArgs: [userId],
      );
    });
  }

  Future<void> recordCompletedSession(
    String userId,
    String statsDate,
    int minutes,
  ) async {
    final db = await _appDatabase.database;
    final nowIso = DateTime.now().toIso8601String();
    final id = _statsId(userId, statsDate);

    await db.transaction((txn) async {
      final rows = await txn.query(
        DatabaseConstants.tableTimeFocusStats,
        columns: [
          DatabaseConstants.colCompletedSessions,
          DatabaseConstants.colFocusedMinutes,
        ],
        where: '${DatabaseConstants.colId} = ?',
        whereArgs: [id],
        limit: 1,
      );

      if (rows.isEmpty) {
        await txn.insert(
          DatabaseConstants.tableTimeFocusStats,
          {
            DatabaseConstants.colId: id,
            DatabaseConstants.colUserId: userId,
            DatabaseConstants.colStatsDate: statsDate,
            DatabaseConstants.colCompletedSessions: 1,
            DatabaseConstants.colFocusedMinutes: minutes,
            DatabaseConstants.colUpdatedAt: nowIso,
          },
        );
      } else {
        final prevSessions =
            (rows.first[DatabaseConstants.colCompletedSessions] as num?)
                    ?.toInt() ??
                0;
        final prevMinutes =
            (rows.first[DatabaseConstants.colFocusedMinutes] as num?)
                    ?.toInt() ??
                0;
        await txn.update(
          DatabaseConstants.tableTimeFocusStats,
          {
            DatabaseConstants.colCompletedSessions: prevSessions + 1,
            DatabaseConstants.colFocusedMinutes: prevMinutes + minutes,
            DatabaseConstants.colUpdatedAt: nowIso,
          },
          where: '${DatabaseConstants.colId} = ?',
          whereArgs: [id],
        );
      }
    });
  }

  Map<String, dynamic> _taskToMap(
    String userId,
    TimeTaskItem task,
    String createdAt,
    String updatedAt,
  ) {
    return {
      DatabaseConstants.colId: task.id,
      DatabaseConstants.colUserId: userId,
      DatabaseConstants.colTitle: task.title,
      DatabaseConstants.colScheduledTime: task.scheduledTime,
      DatabaseConstants.colDurationMinutes: task.durationMinutes,
      DatabaseConstants.colPriority: task.priority.name,
      DatabaseConstants.colCategory: task.category,
      DatabaseConstants.colIsDone: task.isDone ? 1 : 0,
      DatabaseConstants.colCreatedAt: createdAt,
      DatabaseConstants.colUpdatedAt: updatedAt,
    };
  }

  TimeTaskItem _mapToTask(Map<String, dynamic> row) {
    final pName = row[DatabaseConstants.colPriority] as String? ?? 'normal';
    final priority = TaskPriority.values.firstWhere(
      (e) => e.name == pName,
      orElse: () => TaskPriority.normal,
    );
    return TimeTaskItem(
      id: row[DatabaseConstants.colId] as String,
      title: row[DatabaseConstants.colTitle] as String? ?? '',
      scheduledTime:
          row[DatabaseConstants.colScheduledTime] as String? ?? '09:00',
      durationMinutes:
          (row[DatabaseConstants.colDurationMinutes] as num?)?.toInt() ?? 25,
      priority: priority,
      category: row[DatabaseConstants.colCategory] as String? ?? 'عمل',
      isDone: ((row[DatabaseConstants.colIsDone] as num?)?.toInt() ?? 0) == 1,
    );
  }
}
