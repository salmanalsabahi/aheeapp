import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import 'package:aheeapp/core/theme/app_colors.dart';

const Color timeWorkspaceAccent = Color(0xFF4F46E5);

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
        TaskPriority.normal => timeWorkspaceAccent,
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

class TimeFocusStats {
  final String statsDate;
  final int completedSessions;
  final int focusedMinutes;

  const TimeFocusStats({
    required this.statsDate,
    required this.completedSessions,
    required this.focusedMinutes,
  });
}
