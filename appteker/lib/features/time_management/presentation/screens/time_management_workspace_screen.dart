import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/widgets/exit_confirmation_dialog.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';

const Color _timeAccent = Color(0xFF4F46E5);

enum TaskPriority {
  high,
  medium,
  normal;

  String get label => switch (this) {
        TaskPriority.high => 'عالية',
        TaskPriority.medium => 'متوسطة',
        TaskPriority.normal => 'عادية',
      };

  Color get color => switch (this) {
        TaskPriority.high => AppColors.statusExpired,
        TaskPriority.medium => AppColors.statusWarning,
        TaskPriority.normal => _timeAccent,
      };
}

class TimeTaskItem {
  final String id;
  final String title;
  final String scheduledTime;
  final int durationMinutes;
  final TaskPriority priority;
  final String category;
  final bool isDone;

  const TimeTaskItem({
    required this.id,
    required this.title,
    required this.scheduledTime,
    required this.durationMinutes,
    required this.priority,
    required this.category,
    required this.isDone,
  });

  TimeTaskItem copyWith({
    String? title,
    String? scheduledTime,
    int? durationMinutes,
    TaskPriority? priority,
    String? category,
    bool? isDone,
  }) {
    return TimeTaskItem(
      id: id,
      title: title ?? this.title,
      scheduledTime: scheduledTime ?? this.scheduledTime,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      priority: priority ?? this.priority,
      category: category ?? this.category,
      isDone: isDone ?? this.isDone,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'scheduledTime': scheduledTime,
        'durationMinutes': durationMinutes,
        'priority': priority.name,
        'category': category,
        'isDone': isDone,
      };

  factory TimeTaskItem.fromJson(Map<String, dynamic> json) {
    final pName = json['priority'] as String? ?? 'normal';
    final priority = TaskPriority.values.firstWhere(
      (e) => e.name == pName,
      orElse: () => TaskPriority.normal,
    );
    return TimeTaskItem(
      id: json['id'] as String? ?? const Uuid().v4(),
      title: json['title'] as String? ?? '',
      scheduledTime: json['scheduledTime'] as String? ?? '09:00',
      durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 25,
      priority: priority,
      category: json['category'] as String? ?? 'عام',
      isDone: json['isDone'] as bool? ?? false,
    );
  }
}

class TimeManagementWorkspaceScreen extends ConsumerStatefulWidget {
  const TimeManagementWorkspaceScreen({super.key});

  @override
  ConsumerState<TimeManagementWorkspaceScreen> createState() =>
      _TimeManagementWorkspaceScreenState();
}

class _TimeManagementWorkspaceScreenState
    extends ConsumerState<TimeManagementWorkspaceScreen> {
  static const _uuid = Uuid();
  final ScrollController _scrollController = ScrollController();

  List<TimeTaskItem> _tasks = [];
  int _completedSessions = 0;
  int _focusedMinutes = 0;
  String _statsDate = '';
  String _filter = 'all'; // all | pending | done

  // Timer state
  int _selectedPresetMinutes = 25;
  bool _isBreakPreset = false;
  int _remainingSeconds = 25 * 60;
  bool _isRunning = false;
  String? _activeTaskTitle;
  Timer? _ticker;

  String get _todayIso {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  String _storageKey(String? userId) => 'time_mgmt_v1_${userId ?? 'default'}';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  void _loadData() {
    final user = ref.read(authProvider).asData?.value;
    final prefs = ref.read(sharedPreferencesProvider);
    final raw = prefs.getString(_storageKey(user?.id));
    final today = _todayIso;

    if (raw == null || raw.isEmpty) {
      setState(() {
        _tasks = [];
        _completedSessions = 0;
        _focusedMinutes = 0;
        _statsDate = today;
      });
      return;
    }

    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final savedDate = decoded['statsDate'] as String? ?? today;
      final tasksList = (decoded['tasks'] as List<dynamic>? ?? [])
          .map((e) => TimeTaskItem.fromJson(e as Map<String, dynamic>))
          .toList();

      setState(() {
        _tasks = tasksList;
        _statsDate = today;
        if (savedDate == today) {
          _completedSessions =
              (decoded['completedSessions'] as num?)?.toInt() ?? 0;
          _focusedMinutes = (decoded['focusedMinutes'] as num?)?.toInt() ?? 0;
        } else {
          _completedSessions = 0;
          _focusedMinutes = 0;
        }
      });
    } catch (_) {
      setState(() {
        _tasks = [];
        _completedSessions = 0;
        _focusedMinutes = 0;
        _statsDate = today;
      });
    }
  }

  Future<void> _saveData() async {
    final user = ref.read(authProvider).asData?.value;
    final prefs = ref.read(sharedPreferencesProvider);
    final payload = jsonEncode({
      'statsDate': _statsDate.isEmpty ? _todayIso : _statsDate,
      'completedSessions': _completedSessions,
      'focusedMinutes': _focusedMinutes,
      'tasks': _tasks.map((t) => t.toJson()).toList(),
    });
    await prefs.setString(_storageKey(user?.id), payload);
  }

  void _selectPreset(int minutes, {bool isBreak = false, String? taskTitle}) {
    _ticker?.cancel();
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
      setState(() => _isRunning = false);
      return;
    }

    setState(() => _isRunning = true);
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        timer.cancel();
        setState(() {
          _isRunning = false;
          _remainingSeconds = _selectedPresetMinutes * 60;
          if (!_isBreakPreset) {
            _completedSessions += 1;
            _focusedMinutes += _selectedPresetMinutes;
          }
        });
        _saveData();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isBreakPreset
                  ? 'انتهت الاستراحة! حان وقت جولة تركيز جديدة.'
                  : 'أحسنت! أتممت $_selectedPresetMinutes دقيقة من التركيز.',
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

  Future<void> _showAddTaskDialog() async {
    final titleCtrl = TextEditingController();
    TimeOfDay pickedTime = TimeOfDay.now();
    int duration = 25;
    TaskPriority priority = TaskPriority.medium;
    String category = 'عمل';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final timeStr =
                '${pickedTime.hour.toString().padLeft(2, '0')}:${pickedTime.minute.toString().padLeft(2, '0')}';
            return AlertDialog(
              title: const Text('إضافة مهمة لجدول اليوم'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: titleCtrl,
                      decoration: InputDecoration(
                        labelText: 'عنوان المهمة *',
                        hintText: 'مثال: مراجعة التقارير، مكالمة عميل...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final t = await showTimePicker(
                          context: ctx,
                          initialTime: pickedTime,
                        );
                        if (t != null) {
                          setDialogState(() => pickedTime = t);
                        }
                      },
                      icon: const Icon(Icons.schedule_outlined),
                      label: Text('وقت التنفيذ: $timeStr'),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      initialValue: duration,
                      decoration: InputDecoration(
                        labelText: 'المدة المقدرة',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(value: 15, child: Text('15 دقيقة')),
                        DropdownMenuItem(value: 25, child: Text('25 دقيقة')),
                        DropdownMenuItem(value: 45, child: Text('45 دقيقة')),
                        DropdownMenuItem(value: 60, child: Text('60 دقيقة')),
                      ],
                      onChanged: (v) {
                        if (v != null) setDialogState(() => duration = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<TaskPriority>(
                      initialValue: priority,
                      decoration: InputDecoration(
                        labelText: 'الأولوية',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      items: TaskPriority.values
                          .map((p) => DropdownMenuItem(
                                value: p,
                                child: Text(p.label),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setDialogState(() => priority = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: category,
                      decoration: InputDecoration(
                        labelText: 'التصنيف',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'عمل', child: Text('عمل')),
                        DropdownMenuItem(value: 'شخصي', child: Text('شخصي')),
                        DropdownMenuItem(value: 'دراسة', child: Text('دراسة')),
                        DropdownMenuItem(value: 'مراجعة', child: Text('مراجعة')),
                      ],
                      onChanged: (v) {
                        if (v != null) setDialogState(() => category = v);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('إلغاء'),
                ),
                FilledButton(
                  onPressed: () {
                    if (titleCtrl.text.trim().isEmpty) return;
                    Navigator.of(ctx).pop(true);
                  },
                  style: FilledButton.styleFrom(backgroundColor: _timeAccent),
                  child: const Text('حفظ المهمة'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed == true && titleCtrl.text.trim().isNotEmpty) {
      final timeStr =
          '${pickedTime.hour.toString().padLeft(2, '0')}:${pickedTime.minute.toString().padLeft(2, '0')}';
      final newItem = TimeTaskItem(
        id: _uuid.v4(),
        title: titleCtrl.text.trim(),
        scheduledTime: timeStr,
        durationMinutes: duration,
        priority: priority,
        category: category,
        isDone: false,
      );
      setState(() {
        _tasks = [newItem, ..._tasks];
      });
      await _saveData();
    }
    titleCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totalSeconds = _selectedPresetMinutes * 60;
    final progress = totalSeconds > 0 ? 1 - (_remainingSeconds / totalSeconds) : 0.0;
    final pendingCount = _tasks.where((t) => !t.isDone).length;
    final doneCount = _tasks.where((t) => t.isDone).length;

    final filteredTasks = _tasks.where((t) {
      if (_filter == 'pending') return !t.isDone;
      if (_filter == 'done') return t.isDone;
      return true;
    }).toList();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop) await showExitConfirmationDialog(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('إدارة الوقت والتركيز'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(left: 10),
              child: FilledButton.icon(
                onPressed: _showAddTaskDialog,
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
          ],
        ),
        body: ListView(
          controller: _scrollController,
          padding: const EdgeInsets.all(16),
          children: [
            // Daily stats strip (2-card row)
            Row(
              children: [
                Expanded(
                  child: _SummaryMiniCard(
                    label: 'جلسات التركيز اليوم',
                    value: '$_completedSessions جلسة',
                    sub: '$_focusedMinutes دقيقة تركيز',
                    color: _timeAccent,
                    icon: Icons.bolt_rounded,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _SummaryMiniCard(
                    label: 'مهام اليوم',
                    value: '$doneCount / ${_tasks.length}',
                    sub: '$pendingCount مهام قيد التنفيذ',
                    color: AppColors.statusActive,
                    icon: Icons.checklist_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Focus Timer Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _timeAccent.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _PresetChipButton(
                          label: 'تركيز 25 د',
                          selected:
                              !_isBreakPreset && _selectedPresetMinutes == 25,
                          onTap: () => _selectPreset(25),
                        ),
                        const SizedBox(width: 8),
                        _PresetChipButton(
                          label: 'عميق 45 د',
                          selected:
                              !_isBreakPreset && _selectedPresetMinutes == 45,
                          onTap: () => _selectPreset(45),
                        ),
                        const SizedBox(width: 8),
                        _PresetChipButton(
                          label: 'استراحة 5 د',
                          selected:
                              _isBreakPreset && _selectedPresetMinutes == 5,
                          onTap: () => _selectPreset(5, isBreak: true),
                        ),
                        const SizedBox(width: 8),
                        _PresetChipButton(
                          label: 'طويلة 15 د',
                          selected:
                              _isBreakPreset && _selectedPresetMinutes == 15,
                          onTap: () => _selectPreset(15, isBreak: true),
                        ),
                      ],
                    ),
                  ),
                  if (_activeTaskTitle != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      'تعمل الآن على: $_activeTaskTitle',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _timeAccent,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 18),
                  SizedBox(
                    width: 156,
                    height: 156,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 150,
                          height: 150,
                          child: CircularProgressIndicator(
                            value: progress.clamp(0.0, 1.0),
                            strokeWidth: 9,
                            backgroundColor:
                                _timeAccent.withValues(alpha: 0.12),
                            valueColor:
                                AlwaysStoppedAnimation<Color>(_timeAccent),
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _formatClock(_remainingSeconds),
                              style: theme.textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            Text(
                              _isBreakPreset ? 'استراحة' : 'وقت تركيز',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FilledButton.icon(
                        onPressed: _toggleTimer,
                        style: FilledButton.styleFrom(
                          backgroundColor: _timeAccent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 12,
                          ),
                        ),
                        icon: Icon(
                          _isRunning
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                        ),
                        label: Text(_isRunning ? 'إيقاف مؤقت' : 'بدء المؤقت'),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: _resetTimer,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('إعادة'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Tasks section header + filter
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'مهام وجدول اليوم',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${filteredTasks.length} مهمة',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _FilterPillButton(
                  label: 'الكل',
                  selected: _filter == 'all',
                  onTap: () => setState(() => _filter = 'all'),
                ),
                const SizedBox(width: 8),
                _FilterPillButton(
                  label: 'قيد التنفيذ',
                  selected: _filter == 'pending',
                  onTap: () => setState(() => _filter = 'pending'),
                ),
                const SizedBox(width: 8),
                _FilterPillButton(
                  label: 'مكتملة',
                  selected: _filter == 'done',
                  onTap: () => setState(() => _filter = 'done'),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (filteredTasks.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.grey.withValues(alpha: 0.2),
                  ),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.task_alt_rounded,
                      size: 38,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'لا توجد مهام في هذه القائمة بعد',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'أضف مهام يومك مع الوقت والمدة لبدء متابعتها أو ربطها بمؤقت التركيز.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _showAddTaskDialog,
                      icon: const Icon(Icons.add),
                      label: const Text('إضافة أول مهمة'),
                    ),
                  ],
                ),
              )
            else
              ...filteredTasks.map((task) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.grey.withValues(alpha: 0.22),
                    ),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    leading: Checkbox(
                      value: task.isDone,
                      activeColor: _timeAccent,
                      onChanged: (val) {
                        setState(() {
                          _tasks = _tasks
                              .map((t) => t.id == task.id
                                  ? t.copyWith(isDone: val ?? false)
                                  : t)
                              .toList();
                        });
                        _saveData();
                      },
                    ),
                    title: Text(
                      task.title,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        decoration: task.isDone
                            ? TextDecoration.lineThrough
                            : TextDecoration.none,
                        color: task.isDone ? AppColors.textSecondary : null,
                      ),
                    ),
                    subtitle: Text(
                      '${task.scheduledTime} · ${task.durationMinutes} د · ${task.category} · أولوية ${task.priority.label}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!task.isDone)
                          IconButton(
                            tooltip: 'بدء التركيز على هذه المهمة',
                            icon: const Icon(
                              Icons.play_circle_outline_rounded,
                              color: _timeAccent,
                            ),
                            onPressed: () {
                              _selectPreset(
                                task.durationMinutes,
                                taskTitle: task.title,
                              );
                              _scrollController.animateTo(
                                0,
                                duration: const Duration(milliseconds: 250),
                                curve: Curves.easeOut,
                              );
                            },
                          ),
                        IconButton(
                          tooltip: 'حذف المهمة',
                          icon: const Icon(
                            Icons.delete_outline,
                            color: AppColors.textSecondary,
                            size: 20,
                          ),
                          onPressed: () {
                            setState(() {
                              _tasks = _tasks
                                  .where((t) => t.id != task.id)
                                  .toList();
                            });
                            _saveData();
                          },
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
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
