import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/local_notification_service.dart';
import '../../../treatments/domain/entities/treatment.dart';
import '../../../settings/data/repositories/settings_repository.dart';
import '../../../settings/presentation/providers/settings_provider.dart';
import '../../../patients/domain/repositories/patient_repository.dart';
import '../../../treatment_plans/domain/repositories/treatment_plan_repository.dart';
import '../../../../core/providers/repository_providers.dart';

class NotificationSchedulingUseCase {
  final LocalNotificationService _notificationService;
  final SettingsRepository _settingsRepository;
  final PatientRepository _patientRepository;
  final TreatmentPlanRepository _planRepository;

  NotificationSchedulingUseCase(
    this._notificationService,
    this._settingsRepository,
    this._patientRepository,
    this._planRepository,
  );

  /// Safety cap so a very small interval can never flood the alarm manager.
  static const int maxReminderSlots = 8;

  int _notificationIdForSlot(String treatmentId, int slot) {
    return LocalNotificationService.stableHash31('clinic|$treatmentId|$slot');
  }

  Future<void> syncTreatmentNotification(Treatment treatment) async {
    await cancelTreatmentNotification(treatment.id);

    // Check if notifications are enabled
    if (!_settingsRepository.getNotificationsEnabled()) {
      return;
    }

    // Check status
    if (treatment.status == TreatmentStatus.paused || 
        treatment.status == TreatmentStatus.completed) {
      return;
    }
    
    if (treatment.computedStatus == TreatmentComputedStatus.expired) {
      return;
    }

    final reminderDays = _settingsRepository.getReminderDays();
    final intervalHours = _settingsRepository.getRepeatIntervalHours();
    final alarmHour = _settingsRepository.getAlarmHour();

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final endDate = treatment.endDate;
    final targetDate = endDate.subtract(Duration(days: reminderDays));
    final rawReminderDay = DateTime(targetDate.year, targetDate.month, targetDate.day);

    // If the reminder target date has already passed but the treatment is still
    // active and within the reminder window, remind starting today.
    final reminderDay = rawReminderDay.isBefore(today) ? today : rawReminderDay;

    final scheduleDateTimes = _buildReminderSchedule(reminderDay, intervalHours, alarmHour);
    if (scheduleDateTimes.isEmpty) {
      return;
    }

    final plan = await _planRepository.getPlanById(treatment.planId);
    String patientName = 'مريض';
    if (plan != null) {
      final patient = await _patientRepository.getPatientById(plan.patientId);
      if (patient != null) {
        patientName = patient.fullName;
      }
    }

    final String bodyText = treatment.remainingDays == 0 
        ? 'علاج "${treatment.name}" للمريض $patientName ينتهي اليوم!'
        : 'علاج "${treatment.name}" للمريض $patientName ينتهي خلال ${treatment.remainingDays} أيام.';

    const reminderOrdinalLabels = [
      'التذكير الأول',
      'التذكير الثاني',
      'التذكير الثالث',
      'التذكير الرابع',
      'التذكير الخامس',
      'التذكير السادس',
      'التذكير السابع',
      'التذكير الثامن',
    ];

    final scheduleNow = DateTime.now();
    final seenMillis = <int>{};
    for (var slot = 0; slot < scheduleDateTimes.length; slot++) {
      final scheduleDateTime = scheduleDateTimes[slot];
      if (!scheduleDateTime.isAfter(scheduleNow)) {
        continue;
      }
      if (!seenMillis.add(scheduleDateTime.millisecondsSinceEpoch)) {
        continue;
      }

      final ordinal = slot < reminderOrdinalLabels.length
          ? reminderOrdinalLabels[slot]
          : 'التذكير رقم ${slot + 1}';

      final title = 'تذكير بانتهاء علاج ($ordinal)';
      final body = slot == 0
          ? '$bodyText ($ordinal)'
          : '$bodyText ($ordinal - تذكير متكرر)';

      await _notificationService.scheduleNotification(
        id: _notificationIdForSlot(treatment.id, slot),
        title: title,
        body: body,
        scheduledDate: scheduleDateTime,
        payload: treatment.id,
        sound: _settingsRepository.getNotificationSound(),
      );
    }
  }

  /// Builds the reminder times for the reminder day: the first one at
  /// [alarmHour], then one every [intervalHours] as long as we stay
  /// on the same calendar day.
  List<DateTime> _buildReminderSchedule(DateTime reminderDay, int intervalHours, int alarmHour) {
    if (intervalHours <= 0) {
      return [DateTime(reminderDay.year, reminderDay.month, reminderDay.day, alarmHour)];
    }

    final schedule = <DateTime>[];
    var hourOffset = 0;

    while (schedule.length < maxReminderSlots) {
      final hour = alarmHour + hourOffset;
      if (hour >= 24) {
        break;
      }

      schedule.add(DateTime(reminderDay.year, reminderDay.month, reminderDay.day, hour));
      hourOffset += intervalHours;
    }

    return schedule;
  }

  Future<void> cancelTreatmentNotification(String treatmentId) async {
    for (var slot = 0; slot < maxReminderSlots; slot++) {
      await _notificationService.cancelNotification(_notificationIdForSlot(treatmentId, slot));
    }
    try {
      final pending = await _notificationService.getPendingNotifications();
      for (final req in pending) {
        if (req.payload == treatmentId) {
          await _notificationService.cancelNotification(req.id);
        }
      }
    } catch (_) {
      // Ignore if platform doesn't support pending requests query
    }
  }
}

final notificationSchedulingUseCaseProvider = Provider<NotificationSchedulingUseCase>((ref) {
  final notificationService = LocalNotificationService();
  final settingsRepository = ref.watch(settingsRepositoryProvider);
  final patientRepository = ref.watch(patientRepositoryProvider);
  final planRepository = ref.watch(treatmentPlanRepositoryProvider);

  return NotificationSchedulingUseCase(
    notificationService,
    settingsRepository,
    patientRepository,
    planRepository,
  );
});
