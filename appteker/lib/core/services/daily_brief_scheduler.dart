import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/services/local_notification_service.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';

class DailyBriefReminderSettings {
  final bool enabled;
  final int hour;
  final int minute;

  const DailyBriefReminderSettings({
    this.enabled = false,
    this.hour = 8,
    this.minute = 30,
  });

  String get formattedTime {
    final period = hour >= 12 ? 'م' : 'ص';
    final displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
    return '$displayHour:${minute.toString().padLeft(2, '0')} $period';
  }

  DailyBriefReminderSettings copyWith({
    bool? enabled,
    int? hour,
    int? minute,
  }) {
    return DailyBriefReminderSettings(
      enabled: enabled ?? this.enabled,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
    );
  }
}

class DailyBriefReminderNotifier extends Notifier<DailyBriefReminderSettings> {
  static const int _baseNotifId = 710200;

  String get _prefix {
    final userId = ref.watch(authProvider).asData?.value?.id ?? 'default';
    return 'daily_brief_$userId';
  }

  @override
  DailyBriefReminderSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final p = _prefix;
    return DailyBriefReminderSettings(
      enabled: prefs.getBool('${p}_enabled') ?? false,
      hour: prefs.getInt('${p}_hour') ?? 8,
      minute: prefs.getInt('${p}_minute') ?? 30,
    );
  }

  Future<void> setEnabled(bool enabled) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool('${_prefix}_enabled', enabled);
    state = state.copyWith(enabled: enabled);
    await syncSchedule();
  }

  Future<void> setTime(TimeOfDay time) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt('${_prefix}_hour', time.hour);
    await prefs.setInt('${_prefix}_minute', time.minute);
    state = state.copyWith(hour: time.hour, minute: time.minute);
    await syncSchedule();
  }

  Future<void> syncSchedule() async {
    try {
      final service = LocalNotificationService();
      for (int i = 0; i < 7; i++) {
        await service.cancelNotification(_baseNotifId + i);
      }
      if (!state.enabled) return;

      final now = DateTime.now();
      for (int i = 0; i < 7; i++) {
        final day = DateTime(now.year, now.month, now.day).add(Duration(days: i));
        final at = DateTime(
          day.year,
          day.month,
          day.day,
          state.hour,
          state.minute,
        );
        if (at.isAfter(now)) {
          await service.scheduleNotification(
            id: _baseNotifId + i,
            title: 'ملخص يومك الذكي جاهز — مُنظّم',
            body: 'اضغط لمراجعة مهامك وأدويتك والوثائق العاجلة وترتيب أولويات اليوم.',
            scheduledDate: at,
            payload: 'daily_brief',
          );
        }
      }
    } catch (_) {
      // Ignore on unsupported platforms
    }
  }
}

final dailyBriefReminderProvider =
    NotifierProvider<DailyBriefReminderNotifier, DailyBriefReminderSettings>(
  DailyBriefReminderNotifier.new,
);
