import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/providers/database_provider.dart';
import 'package:aheeapp/core/services/local_notification_service.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';
import 'package:aheeapp/features/time_management/data/repositories/time_management_repository.dart';
import 'package:aheeapp/features/time_management/domain/entities/time_management_models.dart';

const String _timeTrackedNotifIdsKey = 'time_scheduled_notif_ids';
const int _focusTimerNotifId = 710099;

final timeManagementRepositoryProvider =
    Provider<TimeManagementRepository>((ref) {
  return TimeManagementRepository(ref.watch(databaseProvider));
});

class TimeManagementWorkspaceData {
  final List<TimeTaskItem> tasks;
  final int completedSessions;
  final int focusedMinutes;

  const TimeManagementWorkspaceData({
    this.tasks = const [],
    this.completedSessions = 0,
    this.focusedMinutes = 0,
  });
}

final timeManagementWorkspaceProvider = AsyncNotifierProvider<
    TimeManagementWorkspaceNotifier, TimeManagementWorkspaceData>(
  TimeManagementWorkspaceNotifier.new,
);

class TimeManagementWorkspaceNotifier
    extends AsyncNotifier<TimeManagementWorkspaceData> {
  Future<void> _notifChain = Future.value();

  String get _todayIso {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  Future<String?> _resolveUserId() async {
    final current = ref.read(authProvider).asData?.value?.id;
    if (current != null && current.isNotEmpty) return current;
    final resolved = await ref.read(authProvider.future);
    final id = resolved?.id;
    return (id != null && id.isNotEmpty) ? id : null;
  }

  Future<void> _enqueueNotif(Future<void> Function() fn) {
    final next = _notifChain.then((_) => fn()).catchError((_) {});
    _notifChain = next;
    return next;
  }

  Future<void> _syncTaskNotifications(
    String userId,
    List<TimeTaskItem> tasks,
  ) {
    return _enqueueNotif(() async {
      try {
        final service = LocalNotificationService();
        final prefs = ref.read(sharedPreferencesProvider);

        final oldIds =
            prefs.getStringList(_timeTrackedNotifIdsKey) ?? const [];
        for (final raw in oldIds) {
          final parsed = int.tryParse(raw);
          if (parsed != null) {
            await service.cancelNotification(parsed);
          }
        }

        final pending = await service.getPendingNotifications();
        for (final req in pending) {
          if (req.payload != null && req.payload!.startsWith('time_task:')) {
            await service.cancelNotification(req.id);
          }
        }

        final now = DateTime.now();
        final scheduledIds = <String>[];

        for (final task in tasks) {
          if (task.isDone) continue;
          final parts = task.scheduledTime.split(':');
          if (parts.length != 2) continue;
          final hour = int.tryParse(parts[0].trim());
          final minute = int.tryParse(parts[1].trim());
          if (hour == null || minute == null) continue;

          var scheduledAt = DateTime(
            now.year,
            now.month,
            now.day,
            hour.clamp(0, 23),
            minute.clamp(0, 59),
          );
          if (!scheduledAt.isAfter(now)) {
            scheduledAt = scheduledAt.add(const Duration(days: 1));
          }

          final id = LocalNotificationService.stableHash31(
            'time_task|$userId|${task.id}',
          );
          await service.scheduleNotification(
            id: id,
            title: 'موعد مهمة: ${task.title}',
            body:
                'حان وقت مهمتك (${task.durationMinutes} دقيقة · أولوية ${task.priority.label}).',
            scheduledDate: scheduledAt,
            payload: 'time_task:${task.id}',
          );
          scheduledIds.add(id.toString());
        }

        await prefs.setStringList(_timeTrackedNotifIdsKey, scheduledIds);
      } catch (_) {
        // Ignore on unsupported platforms
      }
    });
  }

  Future<void> scheduleFocusTimerCompletion({
    required Duration remaining,
    required bool isBreak,
    String? taskTitle,
  }) async {
    try {
      final service = LocalNotificationService();
      await service.cancelNotification(_focusTimerNotifId);
      if (remaining.inSeconds <= 2) return;

      final at = DateTime.now().add(remaining);
      await service.scheduleNotification(
        id: _focusTimerNotifId,
        title: isBreak ? 'انتهت الاستراحة!' : 'اكتملت جلسة التركيز!',
        body: isBreak
            ? 'حان وقت العودة لجولة تركيز جديدة في مُنظّم.'
            : (taskTitle != null && taskTitle.isNotEmpty
                ? 'أحسنت! أنهيت وقت التركيز على «$taskTitle».'
                : 'أحسنت! اكتملت جلسة البومودورو بنجاح.'),
        scheduledDate: at,
        payload: 'time_timer',
      );
    } catch (_) {}
  }

  Future<void> cancelFocusTimerCompletion() async {
    try {
      await LocalNotificationService().cancelNotification(_focusTimerNotifId);
    } catch (_) {}
  }

  @override
  Future<TimeManagementWorkspaceData> build() async {
    final user = await ref.watch(authProvider.future);
    final userId = user?.id;
    if (userId == null || userId.isEmpty) {
      return const TimeManagementWorkspaceData();
    }
    final repo = ref.read(timeManagementRepositoryProvider);
    final prefs = ref.read(sharedPreferencesProvider);
    await repo.migrateFromPrefsIfNeeded(userId, prefs);
    final data = await _fetchForUser(userId);
    unawaited(_syncTaskNotifications(userId, data.tasks));
    return data;
  }

  Future<TimeManagementWorkspaceData> _fetchForUser(String userId) async {
    final repo = ref.read(timeManagementRepositoryProvider);
    final tasks = await repo.getTasks(userId);
    final stats = await repo.getFocusStats(userId, _todayIso);
    return TimeManagementWorkspaceData(
      tasks: tasks,
      completedSessions: stats.completedSessions,
      focusedMinutes: stats.focusedMinutes,
    );
  }

  Future<void> _reload(String userId) async {
    final data = await _fetchForUser(userId);
    unawaited(_syncTaskNotifications(userId, data.tasks));
    state = AsyncValue.data(data);
  }

  Future<void> addTask(TimeTaskItem task) async {
    final userId = await _resolveUserId();
    if (userId == null) {
      throw StateError('يرجى تسجيل الدخول أولاً لحفظ المهمة.');
    }
    await ref.read(timeManagementRepositoryProvider).upsertTask(userId, task);
    await _reload(userId);
  }

  Future<void> toggleTaskDone(String taskId, bool isDone) async {
    final userId = await _resolveUserId();
    if (userId == null) return;
    await ref
        .read(timeManagementRepositoryProvider)
        .toggleTaskDone(userId, taskId, isDone);
    await _reload(userId);
  }

  Future<void> deleteTask(String taskId) async {
    final userId = await _resolveUserId();
    if (userId == null) return;
    await ref
        .read(timeManagementRepositoryProvider)
        .deleteTask(userId, taskId);
    await _reload(userId);
  }

  Future<void> recordCompletedSession(int minutes) async {
    final userId = await _resolveUserId();
    if (userId == null) return;
    await ref
        .read(timeManagementRepositoryProvider)
        .recordCompletedSession(userId, _todayIso, minutes);
    await _reload(userId);
  }
}
