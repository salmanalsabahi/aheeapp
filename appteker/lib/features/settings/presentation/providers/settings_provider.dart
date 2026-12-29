import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/repositories/settings_repository.dart';
import '../../../treatments/domain/entities/treatment.dart';
import '../../../../core/providers/repository_providers.dart';
import 'package:aheeapp/features/notifications/domain/usecases/notification_scheduling_usecase.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden in main');
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return SettingsRepository(prefs);
});

class NotificationSettings {
  final bool notificationsEnabled;
  final int reminderDaysBefore;
  final int repeatIntervalHours;
  final String notificationSound;
  final String doctorName;
  final String clinicLogoBase64;
  final String clinicStampBase64;
  final int alarmHour;

  NotificationSettings({
    required this.notificationsEnabled,
    required this.reminderDaysBefore,
    required this.repeatIntervalHours,
    this.notificationSound = 'tone_01',
    this.doctorName = 'عاهد الشاوش',
    this.clinicLogoBase64 = '',
    this.clinicStampBase64 = '',
    this.alarmHour = 9,
  });

  NotificationSettings copyWith({
    bool? notificationsEnabled,
    int? reminderDaysBefore,
    int? repeatIntervalHours,
    String? notificationSound,
    String? doctorName,
    String? clinicLogoBase64,
    String? clinicStampBase64,
    int? alarmHour,
  }) {
    return NotificationSettings(
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      reminderDaysBefore: reminderDaysBefore ?? this.reminderDaysBefore,
      repeatIntervalHours: repeatIntervalHours ?? this.repeatIntervalHours,
      notificationSound: notificationSound ?? this.notificationSound,
      doctorName: doctorName ?? this.doctorName,
      clinicLogoBase64: clinicLogoBase64 ?? this.clinicLogoBase64,
      clinicStampBase64: clinicStampBase64 ?? this.clinicStampBase64,
      alarmHour: alarmHour ?? this.alarmHour,
    );
  }
}

class SettingsNotifier extends Notifier<NotificationSettings> {
  SettingsRepository? _repository;

  @override
  NotificationSettings build() {
    try {
      final repo = ref.watch(settingsRepositoryProvider);
      _repository = repo;
      return NotificationSettings(
        notificationsEnabled: repo.getNotificationsEnabled(),
        reminderDaysBefore: repo.getReminderDays(),
        repeatIntervalHours: repo.getRepeatIntervalHours(),
        notificationSound: repo.getNotificationSound(),
        doctorName: repo.getDoctorName(),
        clinicLogoBase64: repo.getClinicLogoBase64(),
        clinicStampBase64: repo.getClinicStampBase64(),
        alarmHour: repo.getAlarmHour(),
      );
    } catch (_) {
      return NotificationSettings(
        notificationsEnabled: true,
        reminderDaysBefore: 3,
        repeatIntervalHours: 6,
        notificationSound: 'tone_01',
        doctorName: 'عاهد الشاوش',
        clinicLogoBase64: '',
        clinicStampBase64: '',
        alarmHour: 9,
      );
    }
  }

  Future<void> updateDoctorName(String name) async {
    await _repository?.setDoctorName(name);
    state = state.copyWith(doctorName: name);
  }

  Future<void> updateClinicLogo(String base64) async {
    await _repository?.setClinicLogoBase64(base64);
    state = state.copyWith(clinicLogoBase64: base64);
  }

  Future<void> updateClinicStamp(String base64) async {
    await _repository?.setClinicStampBase64(base64);
    state = state.copyWith(clinicStampBase64: base64);
  }

  Future<void> updateNotificationSound(String soundId) async {
    await _repository?.setNotificationSound(soundId);
    state = state.copyWith(notificationSound: soundId);
    await _syncAllTreatments();
  }

  Future<void> updateNotificationsEnabled(bool enabled) async {
    await _repository?.setNotificationsEnabled(enabled);
    state = state.copyWith(notificationsEnabled: enabled);
    await _syncAllTreatments();
  }

  Future<void> updateReminderDays(int days) async {
    await _repository?.setReminderDays(days);
    state = state.copyWith(reminderDaysBefore: days);
    await _syncAllTreatments();
  }

  Future<void> updateRepeatIntervalHours(int hours) async {
    await _repository?.setRepeatIntervalHours(hours);
    state = state.copyWith(repeatIntervalHours: hours);
    await _syncAllTreatments();
  }

  Future<void> updateAlarmHour(int hour) async {
    await _repository?.setAlarmHour(hour);
    state = state.copyWith(alarmHour: hour);
    await _syncAllTreatments();
  }

  Future<void> _syncAllTreatments() async {
    final treatmentRepo = ref.read(treatmentRepositoryProvider);
    final notificationUseCase = ref.read(notificationSchedulingUseCaseProvider);
    
    final allTreatments = await treatmentRepo.getAllTreatments();
    for (final treatment in allTreatments) {
      if (treatment.status != TreatmentStatus.paused && treatment.status != TreatmentStatus.completed) {
        await notificationUseCase.syncTreatmentNotification(treatment);
      }
    }
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, NotificationSettings>(() {
  return SettingsNotifier();
});
