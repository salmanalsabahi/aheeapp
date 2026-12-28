import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/providers/database_provider.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';
import 'package:aheeapp/features/time_management/data/repositories/time_management_repository.dart';
import 'package:aheeapp/features/time_management/domain/entities/time_management_models.dart';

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
  String get _todayIso {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  String? get _currentUserId => ref.watch(authProvider).asData?.value?.id;

  @override
  Future<TimeManagementWorkspaceData> build() async {
    final userId = _currentUserId;
    if (userId == null) {
      return const TimeManagementWorkspaceData();
    }
    final repo = ref.read(timeManagementRepositoryProvider);
    final prefs = ref.read(sharedPreferencesProvider);
    await repo.migrateFromPrefsIfNeeded(userId, prefs);
    return _fetchForUser(userId);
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
    state = AsyncValue.data(await _fetchForUser(userId));
  }

  Future<void> addTask(TimeTaskItem task) async {
    final userId = ref.read(authProvider).asData?.value?.id;
    if (userId == null) return;
    await ref.read(timeManagementRepositoryProvider).upsertTask(userId, task);
    await _reload(userId);
  }

  Future<void> toggleTaskDone(String taskId, bool isDone) async {
    final userId = ref.read(authProvider).asData?.value?.id;
    if (userId == null) return;
    await ref
        .read(timeManagementRepositoryProvider)
        .toggleTaskDone(userId, taskId, isDone);
    await _reload(userId);
  }

  Future<void> deleteTask(String taskId) async {
    final userId = ref.read(authProvider).asData?.value?.id;
    if (userId == null) return;
    await ref
        .read(timeManagementRepositoryProvider)
        .deleteTask(userId, taskId);
    await _reload(userId);
  }

  Future<void> recordCompletedSession(int minutes) async {
    final userId = ref.read(authProvider).asData?.value?.id;
    if (userId == null) return;
    await ref
        .read(timeManagementRepositoryProvider)
        .recordCompletedSession(userId, _todayIso, minutes);
    await _reload(userId);
  }
}
