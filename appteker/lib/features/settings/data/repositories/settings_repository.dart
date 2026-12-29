import 'package:shared_preferences/shared_preferences.dart';

class SettingsRepository {
  final SharedPreferences _prefs;

  SettingsRepository(this._prefs);

  static const String _notificationsEnabledKey = 'notifications_enabled';
  static const String _reminderDaysKey = 'reminder_days';
  static const String _repeatIntervalHoursKey = 'repeat_interval_hours';
  static const String _notificationSoundKey = 'notification_sound';
  static const String _doctorNameKey = 'doctor_name';
  static const String _clinicLogoBase64Key = 'clinic_logo_base64';
  static const String _clinicStampBase64Key = 'clinic_stamp_base64';
  static const String _alarmHourKey = 'alarm_hour';

  /// Supported repeat intervals (in hours) for follow-up reminders.
  static const List<int> supportedRepeatIntervals = [4, 6, 8, 12];

  static const int _defaultRepeatIntervalHours = 6;
  static const String defaultNotificationSound = 'tone_01';
  static const String defaultDoctorName = 'عاهد الشاوش';

  String getDoctorName() {
    return _prefs.getString(_doctorNameKey) ?? defaultDoctorName;
  }

  Future<void> setDoctorName(String name) async {
    await _prefs.setString(_doctorNameKey, name);
  }

  String getClinicLogoBase64() {
    return _prefs.getString(_clinicLogoBase64Key) ?? '';
  }

  Future<void> setClinicLogoBase64(String base64) async {
    await _prefs.setString(_clinicLogoBase64Key, base64);
  }

  String getClinicStampBase64() {
    return _prefs.getString(_clinicStampBase64Key) ?? '';
  }

  Future<void> setClinicStampBase64(String base64) async {
    await _prefs.setString(_clinicStampBase64Key, base64);
  }

  String getNotificationSound() {
    return _prefs.getString(_notificationSoundKey) ?? defaultNotificationSound;
  }

  Future<void> setNotificationSound(String soundId) async {
    await _prefs.setString(_notificationSoundKey, soundId);
  }

  bool getNotificationsEnabled() {
    return _prefs.getBool(_notificationsEnabledKey) ?? true;
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    await _prefs.setBool(_notificationsEnabledKey, enabled);
  }

  int getReminderDays() {
    return _prefs.getInt(_reminderDaysKey) ?? 3;
  }

  Future<void> setReminderDays(int days) async {
    await _prefs.setInt(_reminderDaysKey, days);
  }

  /// Hours between follow-up reminders sent on the reminder day.
  int getRepeatIntervalHours() {
    final hours = _prefs.getInt(_repeatIntervalHoursKey) ?? _defaultRepeatIntervalHours;
    return supportedRepeatIntervals.contains(hours) ? hours : _defaultRepeatIntervalHours;
  }

  Future<void> setRepeatIntervalHours(int hours) async {
    await _prefs.setInt(_repeatIntervalHoursKey, hours);
  }

  /// Hour of day (0-23) for the first daily reminder. Default: 9 (9:00 AM).
  int getAlarmHour() {
    final hour = _prefs.getInt(_alarmHourKey) ?? 9;
    return hour.clamp(0, 23);
  }

  Future<void> setAlarmHour(int hour) async {
    await _prefs.setInt(_alarmHourKey, hour.clamp(0, 23));
  }
}
