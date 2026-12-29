import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:aheeapp/core/constants/notification_sounds.dart';
import 'package:aheeapp/core/localization/app_strings.dart';
import 'package:aheeapp/core/providers/theme_provider.dart';
import 'package:aheeapp/core/services/currency_converter.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/core/widgets/app_user_guide_screen.dart';
import 'package:aheeapp/core/widgets/exit_confirmation_dialog.dart';
import 'package:aheeapp/core/widgets/home_widget_preview_sheet.dart';
import 'package:aheeapp/core/widgets/smart_daily_brief_sheet.dart';
import 'package:aheeapp/core/workspaces/workspace_manager_sheet.dart';
import 'package:aheeapp/core/workspaces/workspace_registry.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';
import 'package:aheeapp/features/settings/presentation/widgets/alarm_sound_test_tile.dart';
import 'package:aheeapp/features/settings/presentation/widgets/app_lock_settings_section.dart';
import 'package:aheeapp/features/settings/presentation/widgets/backup_settings_section.dart';
import 'package:aheeapp/features/settings/presentation/widgets/battery_optimization_tile.dart';
import 'package:aheeapp/features/settings/presentation/widgets/notification_sound_picker_sheet.dart';
import 'package:aheeapp/features/settings/presentation/widgets/settings_section_title.dart';
import 'package:aheeapp/features/time_management/domain/entities/time_management_models.dart';
import 'package:aheeapp/features/time_management/presentation/providers/time_management_provider.dart';

const Color _timeAccent = timeWorkspaceAccent;

class TimeManagementWorkspaceScreen extends ConsumerStatefulWidget {
  const TimeManagementWorkspaceScreen({super.key});

  @override
  ConsumerState<TimeManagementWorkspaceScreen> createState() =>
      _TimeManagementWorkspaceScreenState();
}

class _TimeManagementWorkspaceScreenState
    extends ConsumerState<TimeManagementWorkspaceScreen> {
  int _tabIndex = 0; // 0: المهام | 1: التركيز | 2: الإحصائيات | 3: الإعدادات
  String _filter = 'all'; // all | pending | done

  // Focus timer state (preserved across tab switches)
  int _selectedPresetMinutes = 25;
  bool _isBreakPreset = false;
  int _remainingSeconds = 25 * 60;
  bool _isRunning = false;
  String? _activeTaskTitle;
  Timer? _ticker;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _selectPreset(int minutes, {bool isBreak = false, String? taskTitle}) {
    _ticker?.cancel();
    ref
        .read(timeManagementWorkspaceProvider.notifier)
        .cancelFocusTimerCompletion();
    setState(() {
      _isRunning = false;
      _selectedPresetMinutes = minutes;
      _isBreakPreset = isBreak;
      _remainingSeconds = minutes * 60;
      _activeTaskTitle = taskTitle;
    });
  }

  void _toggleTimer() {
    if (_isRunning) {
      _ticker?.cancel();
      ref
          .read(timeManagementWorkspaceProvider.notifier)
          .cancelFocusTimerCompletion();
      setState(() => _isRunning = false);
      return;
    }

    ref
        .read(timeManagementWorkspaceProvider.notifier)
        .scheduleFocusTimerCompletion(
          remaining: Duration(seconds: _remainingSeconds),
          isBreak: _isBreakPreset,
          taskTitle: _activeTaskTitle,
        );
    setState(() => _isRunning = true);
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        timer.cancel();
        final completedMinutes = _selectedPresetMinutes;
        final wasBreak = _isBreakPreset;
        setState(() {
          _isRunning = false;
          _remainingSeconds = _selectedPresetMinutes * 60;
        });
        if (!wasBreak) {
          ref
              .read(timeManagementWorkspaceProvider.notifier)
              .recordCompletedSession(completedMinutes);
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              wasBreak
                  ? 'انتهت الاستراحة! حان وقت جولة تركيز جديدة.'
                  : 'أحسنت! أتممت $completedMinutes دقيقة من التركيز.',
            ),
          ),
        );
      } else {
        setState(() => _remainingSeconds -= 1);
      }
    });
  }

  void _resetTimer() {
    _ticker?.cancel();
    ref
        .read(timeManagementWorkspaceProvider.notifier)
        .cancelFocusTimerCompletion();
    setState(() {
      _isRunning = false;
      _remainingSeconds = _selectedPresetMinutes * 60;
    });
  }

  String _formatClock(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  Future<void> _openTaskDialog({TimeTaskItem? existing}) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _AddEditTaskDialog(existing: existing),
    );

    if (saved == true && mounted) {
      if (_filter == 'done' && existing == null) {
        setState(() => _filter = 'all');
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? 'تم حفظ المهمة في جدول اليوم.'
                : 'تم تحديث المهمة بنجاح.',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _pickTaskForFocus(List<TimeTaskItem> tasks) async {
    final pending = tasks.where((t) => !t.isDone).toList();
    if (pending.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('لا توجد مهام قيد التنفيذ لربطها بالمؤقت حالياً.'),
        ),
      );
      return;
    }

    final chosen = await showModalBottomSheet<TimeTaskItem>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'اختر مهمة للتركيز عليها',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: pending.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final task = pending[i];
                    return ListTile(
                      leading: Icon(
                        Icons.flag_rounded,
                        color: task.priority.color,
                        size: 20,
                      ),
                      title: Text(
                        task.title,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${task.scheduledTime} · ${task.durationMinutes} د · ${task.category}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      onTap: () => Navigator.of(ctx).pop(task),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (chosen != null && mounted) {
      _selectPreset(chosen.durationMinutes, taskTitle: chosen.title);
    }
  }

  String _titleForTab(int index) => switch (index) {
        0 => 'مهام وجدول اليوم',
        1 => 'مؤقت التركيز (بومودورو)',
        2 => 'إحصائيات الإنجاز',
        _ => 'إعدادات إدارة الوقت',
      };

  @override
  Widget build(BuildContext context) {
    final workspaceAsync = ref.watch(timeManagementWorkspaceProvider);
    final data =
        workspaceAsync.asData?.value ?? const TimeManagementWorkspaceData();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_tabIndex != 0) {
          setState(() => _tabIndex = 0);
          return;
        }
        await showExitConfirmationDialog(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_titleForTab(_tabIndex)),
          actions: [
            if (_tabIndex == 0)
              Padding(
                padding: const EdgeInsets.only(left: 10),
                child: FilledButton.icon(
                  onPressed: () => _openTaskDialog(),
                  style: FilledButton.styleFrom(
                    backgroundColor: _timeAccent,
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text(
                    'مهمة جديدة',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            if (_tabIndex == 1 && _isRunning)
              Container(
                margin: const EdgeInsets.only(left: 12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _timeAccent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.circle,
                      size: 8,
                      color: AppColors.statusActive,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _formatClock(_remainingSeconds),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: _timeAccent,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        body: IndexedStack(
          index: _tabIndex,
          children: [
            _buildTasksTab(context, workspaceAsync, data),
            _buildFocusTab(context, data),
            _buildStatsTab(context, data),
            _TimeSettingsTab(data: data),
          ],
        ),
        floatingActionButton: _tabIndex == 0
            ? FloatingActionButton.extended(
                heroTag: 'time_add_task_fab',
                onPressed: () => _openTaskDialog(),
                backgroundColor: _timeAccent,
                foregroundColor: Colors.white,
                icon: const Icon(Icons.add_task_rounded),
                label: const Text('إضافة مهمة'),
              )
            : null,
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _tabIndex,
          onTap: (idx) => setState(() => _tabIndex = idx),
          type: BottomNavigationBarType.fixed,
          selectedItemColor: _timeAccent,
          unselectedItemColor: AppColors.textSecondary,
          selectedFontSize: 11.5,
          unselectedFontSize: 11,
          items: [
            const BottomNavigationBarItem(
              icon: Icon(Icons.checklist_outlined),
              activeIcon: Icon(Icons.checklist_rounded),
              label: 'المهام',
            ),
            BottomNavigationBarItem(
              icon: Badge(
                isLabelVisible: _isRunning,
                backgroundColor: AppColors.statusActive,
                child: const Icon(Icons.timer_outlined),
              ),
              activeIcon: Badge(
                isLabelVisible: _isRunning,
                backgroundColor: AppColors.statusActive,
                child: const Icon(Icons.timer_rounded),
              ),
              label: 'التركيز',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.insights_outlined),
              activeIcon: Icon(Icons.insights_rounded),
              label: 'الإحصائيات',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.settings_outlined),
              activeIcon: Icon(Icons.settings_rounded),
              label: 'الإعدادات',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTasksTab(
    BuildContext context,
    AsyncValue<TimeManagementWorkspaceData> workspaceAsync,
    TimeManagementWorkspaceData data,
  ) {
    final theme = Theme.of(context);
    final tasks = data.tasks;
    final pendingCount = tasks.where((t) => !t.isDone).length;
    final doneCount = tasks.where((t) => t.isDone).length;
    final highCount =
        tasks.where((t) => !t.isDone && t.priority == TaskPriority.high).length;
    final completionRatio = tasks.isEmpty ? 0.0 : doneCount / tasks.length;

    final filteredTasks = tasks.where((t) {
      if (_filter == 'pending') return !t.isDone;
      if (_filter == 'done') return t.isDone;
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 88),
      children: [
        // Clean daily progress banner
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                _timeAccent.withValues(alpha: 0.14),
                _timeAccent.withValues(alpha: 0.04),
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _timeAccent.withValues(alpha: 0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: _timeAccent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.task_alt_rounded,
                      color: _timeAccent,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'إنجاز اليوم: $doneCount من ${tasks.length} مهمة',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          pendingCount == 0
                              ? (tasks.isEmpty
                                  ? 'ابدأ بإضافة مهامك اليومية لتنظيم يومك'
                                  : 'ممتاز! أنجزت جميع مهامك اليوم')
                              : 'متبقي $pendingCount مهام${highCount > 0 ? ' · $highCount ذات أولوية عالية' : ''}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${(completionRatio * 100).round()}%',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: _timeAccent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: completionRatio,
                  minHeight: 7,
                  backgroundColor: _timeAccent.withValues(alpha: 0.14),
                  valueColor: const AlwaysStoppedAnimation<Color>(_timeAccent),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Running focus timer mini-bar if timer is active
        if (_isRunning) ...[
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _tabIndex = 1),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: _timeAccent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.timer_rounded, color: Colors.white, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _activeTaskTitle != null
                          ? 'جلسة تركيز جارية: $_activeTaskTitle'
                          : (_isBreakPreset
                              ? 'استراحة جارية الآن'
                              : 'مؤقت التركيز يعمل الآن'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    _formatClock(_remainingSeconds),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Filter row
        Row(
          children: [
            _FilterPillButton(
              label: 'الكل (${tasks.length})',
              selected: _filter == 'all',
              onTap: () => setState(() => _filter = 'all'),
            ),
            const SizedBox(width: 8),
            _FilterPillButton(
              label: 'قيد التنفيذ ($pendingCount)',
              selected: _filter == 'pending',
              onTap: () => setState(() => _filter = 'pending'),
            ),
            const SizedBox(width: 8),
            _FilterPillButton(
              label: 'مكتملة ($doneCount)',
              selected: _filter == 'done',
              onTap: () => setState(() => _filter = 'done'),
            ),
          ],
        ),
        const SizedBox(height: 12),

        if (workspaceAsync.hasError)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.statusExpired.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.statusExpired.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.error_outline,
                  color: AppColors.statusExpired,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'تعذر تحميل المهام: ${workspaceAsync.error}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.statusExpired,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () =>
                      ref.invalidate(timeManagementWorkspaceProvider),
                  child: const Text('إعادة المحاولة'),
                ),
              ],
            ),
          ),

        if (filteredTasks.isEmpty)
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.grey.withValues(alpha: 0.2),
              ),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.checklist_rounded,
                  size: 44,
                  color: _timeAccent.withValues(alpha: 0.6),
                ),
                const SizedBox(height: 10),
                const Text(
                  'لا توجد مهام في هذه القائمة بعد',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 6),
                const Text(
                  'أضف مهام يومك مع الوقت والمدة لجدولة التنبيهات وربطها بمؤقت التركيز.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: () => _openTaskDialog(),
                  style: FilledButton.styleFrom(backgroundColor: _timeAccent),
                  icon: const Icon(Icons.add),
                  label: const Text('إضافة أول مهمة'),
                ),
              ],
            ),
          )
        else
          ...filteredTasks.map((task) {
            final pColor = task.priority.color;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: task.isDone
                      ? Colors.grey.withValues(alpha: 0.18)
                      : pColor.withValues(alpha: 0.28),
                ),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _openTaskDialog(existing: task),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 4,
                        height: 44,
                        decoration: BoxDecoration(
                          color: task.isDone
                              ? Colors.grey.withValues(alpha: 0.35)
                              : pColor,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Checkbox(
                        value: task.isDone,
                        activeColor: _timeAccent,
                        onChanged: (val) => ref
                            .read(timeManagementWorkspaceProvider.notifier)
                            .toggleTaskDone(task.id, val ?? false),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              task.title,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                decoration: task.isDone
                                    ? TextDecoration.lineThrough
                                    : TextDecoration.none,
                                color: task.isDone
                                    ? AppColors.textSecondary
                                    : null,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                _MiniMetaTag(
                                  icon: Icons.schedule_rounded,
                                  text: task.scheduledTime,
                                ),
                                _MiniMetaTag(
                                  icon: Icons.timelapse_rounded,
                                  text: '${task.durationMinutes} د',
                                ),
                                _MiniMetaTag(
                                  icon: Icons.label_outline_rounded,
                                  text: task.category,
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: pColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    task.priority.label,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      color: pColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (!task.isDone)
                        IconButton(
                          tooltip: 'بدء التركيز على هذه المهمة',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(
                            Icons.play_circle_filled_rounded,
                            color: _timeAccent,
                            size: 24,
                          ),
                          onPressed: () {
                            _selectPreset(
                              task.durationMinutes,
                              taskTitle: task.title,
                            );
                            setState(() => _tabIndex = 1);
                          },
                        ),
                      IconButton(
                        tooltip: 'حذف المهمة',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(
                          Icons.delete_outline,
                          color: AppColors.textSecondary,
                          size: 20,
                        ),
                        onPressed: () => ref
                            .read(timeManagementWorkspaceProvider.notifier)
                            .deleteTask(task.id),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildFocusTab(
    BuildContext context,
    TimeManagementWorkspaceData data,
  ) {
    final theme = Theme.of(context);
    final totalSeconds = _selectedPresetMinutes * 60;
    final progress =
        totalSeconds > 0 ? 1 - (_remainingSeconds / totalSeconds) : 0.0;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Active task selector card
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _timeAccent.withValues(alpha: 0.25),
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.center_focus_strong_rounded,
                color: _timeAccent,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'المهمة الحالية للتركيز',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    Text(
                      _activeTaskTitle ?? 'تركيز حر بدون مهمة محددة',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (_activeTaskTitle != null)
                IconButton(
                  tooltip: 'إلغاء ربط المهمة',
                  onPressed: () => setState(() => _activeTaskTitle = null),
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
              TextButton(
                onPressed: () => _pickTaskForFocus(data.tasks),
                child: const Text('اختر مهمة'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Dedicated Focus Timer Card
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _timeAccent.withValues(alpha: 0.25),
            ),
          ),
          child: Column(
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  _PresetChipButton(
                    label: 'تركيز 25 د',
                    selected:
                        !_isBreakPreset && _selectedPresetMinutes == 25,
                    onTap: () => _selectPreset(
                      25,
                      taskTitle: _activeTaskTitle,
                    ),
                  ),
                  _PresetChipButton(
                    label: 'عميق 45 د',
                    selected:
                        !_isBreakPreset && _selectedPresetMinutes == 45,
                    onTap: () => _selectPreset(
                      45,
                      taskTitle: _activeTaskTitle,
                    ),
                  ),
                  _PresetChipButton(
                    label: 'استراحة 5 د',
                    selected:
                        _isBreakPreset && _selectedPresetMinutes == 5,
                    onTap: () => _selectPreset(5, isBreak: true),
                  ),
                  _PresetChipButton(
                    label: 'طويلة 15 د',
                    selected:
                        _isBreakPreset && _selectedPresetMinutes == 15,
                    onTap: () => _selectPreset(15, isBreak: true),
                  ),
                ],
              ),
              const SizedBox(height: 26),
              SizedBox(
                width: 210,
                height: 210,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 202,
                      height: 202,
                      child: CircularProgressIndicator(
                        value: progress.clamp(0.0, 1.0),
                        strokeWidth: 11,
                        backgroundColor: _timeAccent.withValues(alpha: 0.12),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          _isBreakPreset
                              ? AppColors.statusActive
                              : _timeAccent,
                        ),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _formatClock(_remainingSeconds),
                          style: theme.textTheme.displaySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            fontFeatures: const [
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: (_isBreakPreset
                                    ? AppColors.statusActive
                                    : _timeAccent)
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _isBreakPreset ? 'استراحة قصيرة' : 'جلسة تركيز',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: _isBreakPreset
                                  ? AppColors.statusActive
                                  : _timeAccent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 26),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: _toggleTimer,
                    style: FilledButton.styleFrom(
                      backgroundColor: _isBreakPreset
                          ? AppColors.statusActive
                          : _timeAccent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 28,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: Icon(
                      _isRunning
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                    ),
                    label: Text(
                      _isRunning ? 'إيقاف مؤقت' : 'بدء المؤقت',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: _resetTimer,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('إعادة'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Focus stats strip
        Row(
          children: [
            Expanded(
              child: _SummaryMiniCard(
                label: 'جلسات اليوم',
                value: '${data.completedSessions} جلسة',
                sub: 'مكتملة بنجاح',
                color: _timeAccent,
                icon: Icons.bolt_rounded,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _SummaryMiniCard(
                label: 'إجمالي التركيز',
                value: '${data.focusedMinutes} د',
                sub: 'دقيقة تركيز اليوم',
                color: AppColors.statusActive,
                icon: Icons.hourglass_bottom_rounded,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatsTab(
    BuildContext context,
    TimeManagementWorkspaceData data,
  ) {
    final theme = Theme.of(context);
    final tasks = data.tasks;
    final doneCount = tasks.where((t) => t.isDone).length;
    final pendingCount = tasks.length - doneCount;
    final ratio = tasks.isEmpty ? 0.0 : doneCount / tasks.length;

    // Group by category
    final Map<String, ({int total, int done})> byCategory = {};
    for (final t in tasks) {
      final prev = byCategory[t.category] ?? (total: 0, done: 0);
      byCategory[t.category] = (
        total: prev.total + 1,
        done: prev.done + (t.isDone ? 1 : 0),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Main KPI grid
        Row(
          children: [
            Expanded(
              child: _SummaryMiniCard(
                label: 'جلسات التركيز',
                value: '${data.completedSessions} جلسة',
                sub: '${data.focusedMinutes} دقيقة اليوم',
                color: _timeAccent,
                icon: Icons.bolt_rounded,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _SummaryMiniCard(
                label: 'نسبة الإنجاز',
                value: '${(ratio * 100).round()}%',
                sub: '$doneCount مكتملة · $pendingCount متبقية',
                color: AppColors.statusActive,
                icon: Icons.pie_chart_outline_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Priority breakdown card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'توزيع المهام حسب الأولوية',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const SizedBox(height: 12),
              ...TaskPriority.values.map((p) {
                final total = tasks.where((t) => t.priority == p).length;
                final done =
                    tasks.where((t) => t.priority == p && t.isDone).length;
                final pRatio = total == 0 ? 0.0 : done / total;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'أولوية ${p.label}',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: p.color,
                            ),
                          ),
                          Text(
                            '$done / $total',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: pRatio,
                          minHeight: 6,
                          backgroundColor: p.color.withValues(alpha: 0.12),
                          valueColor: AlwaysStoppedAnimation<Color>(p.color),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Category breakdown card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'التوزيع حسب التصنيف',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const SizedBox(height: 12),
              if (byCategory.isEmpty)
                const Text(
                  'أضف مهامك لعرض إحصائيات التصنيفات هنا.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                )
              else
                ...byCategory.entries.map((entry) {
                  final catRatio = entry.value.total == 0
                      ? 0.0
                      : entry.value.done / entry.value.total;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              entry.key,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              '${entry.value.done} / ${entry.value.total}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: catRatio,
                            minHeight: 6,
                            backgroundColor:
                                _timeAccent.withValues(alpha: 0.12),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              _timeAccent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Quick smart daily brief card
        FilledButton.icon(
          onPressed: () => showSmartDailyBriefSheet(
            context,
            scopeWorkspace: AppWorkspace.timeManagement,
          ),
          style: FilledButton.styleFrom(
            backgroundColor: _timeAccent,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          icon: const Icon(Icons.auto_awesome_rounded),
          label: const Text('فتح ملخص اليوم الذكي وترتيب الأولويات (AI)'),
        ),
      ],
    );
  }
}

/// Dedicated StatefulWidget dialog so TextEditingController is ONLY disposed
/// by Flutter's State.dispose() after the pop transition finishes cleanly,
/// preventing "TextEditingController was used after being disposed" crashes.
class _AddEditTaskDialog extends ConsumerStatefulWidget {
  final TimeTaskItem? existing;

  const _AddEditTaskDialog({this.existing});

  @override
  ConsumerState<_AddEditTaskDialog> createState() => _AddEditTaskDialogState();
}

class _AddEditTaskDialogState extends ConsumerState<_AddEditTaskDialog> {
  static const _uuid = Uuid();
  late final TextEditingController _titleCtrl;
  late TimeOfDay _pickedTime;
  late int _duration;
  late TaskPriority _priority;
  late String _category;
  String? _titleError;
  String? _saveError;
  bool _saving = false;

  static const List<int> _baseDurations = [15, 25, 45, 60];
  static const List<String> _baseCategories = ['عمل', 'شخصي', 'دراسة', 'مراجعة'];

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    _titleCtrl = TextEditingController(text: ex?.title ?? '');
    _pickedTime = _parseTimeOfDay(ex?.scheduledTime) ?? TimeOfDay.now();
    _duration = ex?.durationMinutes ?? 25;
    _priority = ex?.priority ?? TaskPriority.medium;
    _category = (ex?.category.trim().isNotEmpty ?? false)
        ? ex!.category.trim()
        : 'عمل';
  }

  TimeOfDay? _parseTimeOfDay(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final clean = raw.split('·').first.trim();
    final parts = clean.split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0].trim());
    final m = int.tryParse(parts[1].trim());
    if (h == null || m == null) return null;
    return TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final cleanTitle = _titleCtrl.text.trim();
    if (cleanTitle.isEmpty) {
      setState(() {
        _titleError = 'الرجاء كتابة عنوان المهمة أولاً';
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _titleError = null;
      _saveError = null;
    });

    final timeStr =
        '${_pickedTime.hour.toString().padLeft(2, '0')}:${_pickedTime.minute.toString().padLeft(2, '0')}';

    final item = TimeTaskItem(
      id: widget.existing?.id ?? _uuid.v4(),
      title: cleanTitle,
      scheduledTime: timeStr,
      durationMinutes: _duration,
      priority: _priority,
      category: _category,
      isDone: widget.existing?.isDone ?? false,
    );

    try {
      await ref.read(timeManagementWorkspaceProvider.notifier).addTask(item);
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _saveError = 'تعذر حفظ المهمة: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final timeStr =
        '${_pickedTime.hour.toString().padLeft(2, '0')}:${_pickedTime.minute.toString().padLeft(2, '0')}';

    final durationOptions = <int>{..._baseDurations, _duration}.toList()
      ..sort();
    final categoryOptions = <String>{..._baseCategories, _category}.toList();

    return AlertDialog(
      title: Text(
        widget.existing == null ? 'إضافة مهمة لجدول اليوم' : 'تعديل المهمة',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _titleCtrl,
              autofocus: widget.existing == null,
              textInputAction: TextInputAction.done,
              onChanged: (_) {
                if (_titleError != null) {
                  setState(() => _titleError = null);
                }
              },
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: 'عنوان المهمة *',
                hintText: 'مثال: مراجعة التقارير، مكالمة عميل...',
                errorText: _titleError,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _saving
                  ? null
                  : () async {
                      final t = await showTimePicker(
                        context: context,
                        initialTime: _pickedTime,
                      );
                      if (t != null && mounted) {
                        setState(() => _pickedTime = t);
                      }
                    },
              icon: const Icon(Icons.schedule_outlined),
              label: Text('وقت التنفيذ: $timeStr'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _duration,
              decoration: InputDecoration(
                labelText: 'المدة المقدرة',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              items: durationOptions
                  .map(
                    (d) => DropdownMenuItem(
                      value: d,
                      child: Text('$d دقيقة'),
                    ),
                  )
                  .toList(),
              onChanged: _saving
                  ? null
                  : (v) {
                      if (v != null) {
                        setState(() => _duration = v);
                      }
                    },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<TaskPriority>(
              initialValue: _priority,
              decoration: InputDecoration(
                labelText: 'الأولوية',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              items: TaskPriority.values
                  .map(
                    (p) => DropdownMenuItem(
                      value: p,
                      child: Text(p.label),
                    ),
                  )
                  .toList(),
              onChanged: _saving
                  ? null
                  : (v) {
                      if (v != null) {
                        setState(() => _priority = v);
                      }
                    },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: InputDecoration(
                labelText: 'التصنيف',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              items: categoryOptions
                  .map(
                    (c) => DropdownMenuItem(
                      value: c,
                      child: Text(c),
                    ),
                  )
                  .toList(),
              onChanged: _saving
                  ? null
                  : (v) {
                      if (v != null) {
                        setState(() => _category = v);
                      }
                    },
            ),
            if (_saveError != null) ...[
              const SizedBox(height: 10),
              Text(
                _saveError!,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.statusExpired,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving
              ? null
              : () {
                  FocusScope.of(context).unfocus();
                  Navigator.of(context).pop(false);
                },
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          style: FilledButton.styleFrom(backgroundColor: _timeAccent),
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(widget.existing == null ? 'حفظ المهمة' : 'تحديث'),
        ),
      ],
    );
  }
}

class _TimeSettingsTab extends ConsumerWidget {
  final TimeManagementWorkspaceData data;

  const _TimeSettingsTab({required this.data});

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تسجيل الخروج'),
        content: const Text(
          'هل تريد تسجيل الخروج؟ ستبقى مهامك وجلسات تركيزك محفوظة لهذا الحساب.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.statusExpired,
            ),
            child: const Text('تسجيل الخروج'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(authProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).asData?.value;
    final settings = ref.watch(settingsProvider);
    final isDarkMode = ref.watch(themeProvider) == ThemeMode.dark;

    return ListView(
      padding: AppSpacing.edgeInsetsAll16,
      children: [
        const SettingsSectionTitle('الحساب وإدارة الوقت'),
        const SizedBox(height: AppSpacing.s12),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: _timeAccent.withValues(alpha: 0.3)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: _timeAccent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.timer_rounded,
                        color: _timeAccent,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.fullName ?? 'مستخدم مُنظّم',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '${data.tasks.length} مهمة · ${data.completedSessions} جلسة · ${data.focusedMinutes} دقيقة تركيز',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => _confirmLogout(context, ref),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.statusExpired,
                    side: BorderSide(
                      color: AppColors.statusExpired.withValues(alpha: 0.4),
                    ),
                  ),
                  icon: const Icon(Icons.logout),
                  label: const Text('تسجيل الخروج / تبديل الحساب'),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: AppSpacing.s24),
        const Divider(),
        const SizedBox(height: AppSpacing.s16),

        const SettingsSectionTitle('التنبيهات والصوت'),
        const SizedBox(height: AppSpacing.s8),
        ListTile(
          leading: const Icon(Icons.music_note, color: _timeAccent),
          title: const Text('نغمة التنبيه'),
          subtitle: Text(
            '${AppNotificationSounds.getById(settings.notificationSound).title} (تخترق الصامت)',
          ),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          onTap: () => NotificationSoundPickerSheet.show(
            context,
            settings.notificationSound,
            accentColor: _timeAccent,
          ),
        ),
        const BatteryOptimizationTile(accentColor: _timeAccent),
        AlarmSoundTestTile(
          soundId: settings.notificationSound,
          accentColor: _timeAccent,
          enabled: true,
        ),

        const SizedBox(height: AppSpacing.s24),
        const Divider(),
        const SizedBox(height: AppSpacing.s16),

        const SettingsSectionTitle('المظهر واللغة والويدجت'),
        SwitchListTile(
          secondary: Icon(
            isDarkMode ? Icons.dark_mode : Icons.light_mode,
            color: _timeAccent,
          ),
          title: const Text('الوضع الليلي'),
          value: isDarkMode,
          activeThumbColor: _timeAccent,
          onChanged: (val) => ref.read(themeProvider.notifier).toggleTheme(val),
        ),
        ListTile(
          leading: const Icon(Icons.translate_rounded, color: _timeAccent),
          title: const Text('لغة التطبيق'),
          subtitle: const Text('العربية / English / Français'),
          trailing: DropdownButton<AppLanguage>(
            value: ref.watch(appLocaleProvider),
            items: AppLanguage.values
                .map(
                  (l) => DropdownMenuItem(
                    value: l,
                    child: Text(l.nativeLabel),
                  ),
                )
                .toList(),
            onChanged: (lang) {
              if (lang != null) {
                ref.read(appLocaleProvider.notifier).setLanguage(lang);
              }
            },
          ),
        ),
        ListTile(
          leading:
              const Icon(Icons.currency_exchange_rounded, color: _timeAccent),
          title: const Text('محول العملات الذكي'),
          subtitle: const Text('تحويل فوري بين الريال والدولار والدرهم واليورو'),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          onTap: () => showCurrencyConverterSheet(
            context,
            ref,
            currentCurrency: 'YER',
          ),
        ),
        ListTile(
          leading: const Icon(Icons.widgets_outlined, color: _timeAccent),
          title: const Text('ويدجت الشاشة الرئيسية'),
          subtitle: const Text('متابعة المهمة القادمة والمبيعات من خارج التطبيق'),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          onTap: () => showHomeWidgetPreviewSheet(context),
        ),

        const SizedBox(height: AppSpacing.s24),
        const Divider(),
        const SizedBox(height: AppSpacing.s16),

        const BackupSettingsSection(accentColor: _timeAccent),

        const SizedBox(height: AppSpacing.s24),
        const Divider(),
        const SizedBox(height: AppSpacing.s16),

        const AppLockSettingsSection(),

        const SizedBox(height: AppSpacing.s24),
        const Divider(),
        const SizedBox(height: AppSpacing.s16),

        const SettingsSectionTitle('المساحات والدليل والخصوصية'),
        const SizedBox(height: AppSpacing.s8),
        ListTile(
          leading: const Icon(Icons.tune_rounded, color: _timeAccent),
          title: const Text('تخصيص المساحات الظاهرة'),
          subtitle:
              const Text('إظهار أو إخفاء وثائقي والعيادة والصيدلي والتاجر والوقت'),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          onTap: () => showWorkspaceManagerSheet(context, ref),
        ),
        ListTile(
          leading: const Icon(Icons.menu_book_outlined, color: _timeAccent),
          title: const Text('كيف تستخدم التطبيق؟ (الدليل التفاعلي)'),
          subtitle:
              const Text('شرح متحرك وخطوات عملية لاستخدام إدارة الوقت والمساحات'),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          onTap: () => openAppUserGuide(
            context,
            initialWorkspace: AppWorkspace.timeManagement,
          ),
        ),
        ListTile(
          leading: const Icon(Icons.verified_user_outlined, color: _timeAccent),
          title: const Text('عن التطبيق والمطور والخصوصية'),
          subtitle: const Text('تطوير سلمان الصباحي · الخصوصية والحفظ المحلي'),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          onTap: () => showPrivacyAndAboutDialog(context),
        ),
        ListTile(
          leading: const Icon(Icons.share_outlined, color: _timeAccent),
          title: const Text('مشاركة التطبيق'),
          subtitle: const Text('شارك تطبيق مُنظّم مع زملائك وأصدقائك'),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          onTap: shareMunazzamApp,
        ),
        ListTile(
          leading: const Icon(Icons.star_outline_rounded, color: Colors.amber),
          title: const Text('تقييم التطبيق وإرسال رأيك'),
          subtitle: const Text('قيّم تجربتك أو تواصل مباشرة مع المطور'),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          onTap: () => showAppRatingDialog(context),
        ),
      ],
    );
  }
}

class _MiniMetaTag extends StatelessWidget {
  final IconData icon;
  final String text;

  const _MiniMetaTag({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12.5, color: AppColors.textSecondary),
        const SizedBox(width: 3),
        Text(
          text,
          style: const TextStyle(
            fontSize: 11.5,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _SummaryMiniCard extends StatelessWidget {
  final String label;
  final String value;
  final String sub;
  final Color color;
  final IconData icon;

  const _SummaryMiniCard({
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _PresetChipButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PresetChipButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: selected ? Colors.white : null,
        ),
      ),
      selected: selected,
      selectedColor: _timeAccent,
      onSelected: (_) => onTap(),
    );
  }
}

class _FilterPillButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterPillButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: selected ? Colors.white : null,
        ),
      ),
      selected: selected,
      selectedColor: _timeAccent,
      onSelected: (_) => onTap(),
    );
  }
}
