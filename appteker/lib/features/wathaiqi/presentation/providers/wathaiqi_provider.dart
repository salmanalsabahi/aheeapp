import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:aheeapp/core/providers/database_provider.dart';
import 'package:aheeapp/core/services/local_notification_service.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';
import 'package:aheeapp/features/wathaiqi/data/repositories/wathaiqi_repository.dart';
import 'package:aheeapp/features/wathaiqi/data/wathaiqi_attachment_storage.dart';
import 'package:aheeapp/features/wathaiqi/data/wathaiqi_presets.dart';
import 'package:aheeapp/features/wathaiqi/domain/entities/wathaiqi_document.dart';

const String _wathaiqiTrackedNotifIdsKey = 'wathaiqi_scheduled_notif_ids';

final wathaiqiRepositoryProvider = Provider<WathaiqiRepository>((ref) {
  return WathaiqiRepository(ref.watch(databaseProvider));
});

class WathaiqiSettings {
  final String currency;
  final bool notificationsEnabled;
  final int defaultReminderDays;
  final int repeatIntervalHours; // 0 = once (no hourly repeat), 2/4/6/8/12 = repeat hours
  final int alarmHour;
  final int alarmMinute;
  final String notificationSound;
  final int urgentThresholdDays;
  final bool showHijriDates;

  const WathaiqiSettings({
    this.currency = 'SAR',
    this.notificationsEnabled = true,
    this.defaultReminderDays = 30,
    this.repeatIntervalHours = 0,
    this.alarmHour = 9,
    this.alarmMinute = 0,
    this.notificationSound = 'tone_01',
    this.urgentThresholdDays = 14,
    this.showHijriDates = true,
  });

  String get formattedAlarmTime {
    final period = alarmHour >= 12 ? 'م' : 'ص';
    final displayHour = alarmHour == 0
        ? 12
        : (alarmHour > 12 ? alarmHour - 12 : alarmHour);
    final mm = alarmMinute.toString().padLeft(2, '0');
    return '$displayHour:$mm $period';
  }

  String get formattedAlarm24 =>
      '${alarmHour.toString().padLeft(2, '0')}:${alarmMinute.toString().padLeft(2, '0')}';

  WathaiqiSettings copyWith({
    String? currency,
    bool? notificationsEnabled,
    int? defaultReminderDays,
    int? repeatIntervalHours,
    int? alarmHour,
    int? alarmMinute,
    String? notificationSound,
    int? urgentThresholdDays,
    bool? showHijriDates,
  }) {
    return WathaiqiSettings(
      currency: currency ?? this.currency,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      defaultReminderDays: defaultReminderDays ?? this.defaultReminderDays,
      repeatIntervalHours: repeatIntervalHours ?? this.repeatIntervalHours,
      alarmHour: alarmHour ?? this.alarmHour,
      alarmMinute: alarmMinute ?? this.alarmMinute,
      notificationSound: notificationSound ?? this.notificationSound,
      urgentThresholdDays: urgentThresholdDays ?? this.urgentThresholdDays,
      showHijriDates: showHijriDates ?? this.showHijriDates,
    );
  }
}

class WathaiqiSettingsNotifier extends Notifier<WathaiqiSettings> {
  String get _prefix {
    final user = ref.watch(authProvider).asData?.value;
    return 'wathaiqi_${user?.id ?? 'default'}';
  }

  @override
  WathaiqiSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final p = _prefix;
    return WathaiqiSettings(
      currency: prefs.getString('${p}_currency') ?? 'SAR',
      notificationsEnabled: prefs.getBool('${p}_notif_enabled') ?? true,
      defaultReminderDays: prefs.getInt('${p}_reminder_days') ?? 30,
      repeatIntervalHours: prefs.getInt('${p}_repeat_hours') ?? 0,
      alarmHour: prefs.getInt('${p}_alarm_hour') ?? 9,
      alarmMinute: prefs.getInt('${p}_alarm_minute') ?? 0,
      notificationSound: prefs.getString('${p}_notif_sound') ?? 'tone_01',
      urgentThresholdDays: prefs.getInt('${p}_urgent_days') ?? 14,
      showHijriDates: prefs.getBool('${p}_show_hijri') ?? true,
    );
  }

  Future<void> _rescheduleIfLoaded() async {
    await ref.read(wathaiqiDocumentsProvider.notifier).rescheduleAll();
  }

  Future<void> setCurrency(String code) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString('${_prefix}_currency', code);
    state = state.copyWith(currency: code);
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool('${_prefix}_notif_enabled', enabled);
    state = state.copyWith(notificationsEnabled: enabled);
    await _rescheduleIfLoaded();
  }

  Future<void> setDefaultReminderDays(int days) async {
    final clamped = days.clamp(0, 365);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt('${_prefix}_reminder_days', clamped);
    state = state.copyWith(defaultReminderDays: clamped);
  }

  Future<void> setRepeatIntervalHours(int hours) async {
    final clamped = hours.clamp(0, 12);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt('${_prefix}_repeat_hours', clamped);
    state = state.copyWith(repeatIntervalHours: clamped);
    await _rescheduleIfLoaded();
  }

  Future<void> setAlarmTime(int hour, int minute) async {
    final h = hour.clamp(0, 23);
    final m = minute.clamp(0, 59);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt('${_prefix}_alarm_hour', h);
    await prefs.setInt('${_prefix}_alarm_minute', m);
    state = state.copyWith(alarmHour: h, alarmMinute: m);
    await _rescheduleIfLoaded();
  }

  Future<void> setNotificationSound(String soundId) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString('${_prefix}_notif_sound', soundId);
    state = state.copyWith(notificationSound: soundId);
    await _rescheduleIfLoaded();
  }

  Future<void> setUrgentThresholdDays(int days) async {
    final clamped = days.clamp(1, 180);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt('${_prefix}_urgent_days', clamped);
    state = state.copyWith(urgentThresholdDays: clamped);
  }

  Future<void> setShowHijriDates(bool value) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool('${_prefix}_show_hijri', value);
    state = state.copyWith(showHijriDates: value);
  }
}

final wathaiqiSettingsProvider =
    NotifierProvider<WathaiqiSettingsNotifier, WathaiqiSettings>(
  WathaiqiSettingsNotifier.new,
);

final wathaiqiDocumentsProvider =
    AsyncNotifierProvider<WathaiqiDocumentsNotifier, List<WathaiqiDocument>>(
  WathaiqiDocumentsNotifier.new,
);

class WathaiqiDocumentsNotifier extends AsyncNotifier<List<WathaiqiDocument>> {
  static const Uuid _uuid = Uuid();
  Future<void> _notifSyncChain = Future.value();

  int _notificationIdFor(String docId, int slot) {
    return LocalNotificationService.stableHash31('wathaiqi|$docId|$slot');
  }

  Future<void> _enqueueNotifTask(Future<void> Function() task) {
    final next = _notifSyncChain.then((_) => task()).catchError((_) {});
    _notifSyncChain = next;
    return next;
  }

  Future<void> _cancelAllWathaiqiNotificationsInternal() async {
    try {
      final service = LocalNotificationService();
      final prefs = ref.read(sharedPreferencesProvider);

      // 1. Cancel every previously tracked notification ID
      final tracked =
          prefs.getStringList(_wathaiqiTrackedNotifIdsKey) ?? const [];
      for (final rawId in tracked) {
        final parsed = int.tryParse(rawId);
        if (parsed != null) {
          await service.cancelNotification(parsed);
        }
      }

      // 2. Also cancel any pending platform request carrying a wathaiqi: payload
      final pending = await service.getPendingNotifications();
      for (final req in pending) {
        if (req.payload != null && req.payload!.startsWith('wathaiqi:')) {
          await service.cancelNotification(req.id);
        }
      }

      await prefs.setStringList(_wathaiqiTrackedNotifIdsKey, const []);
    } catch (_) {
      // Ignore on platforms without local notifications (e.g. web)
    }
  }

  Future<void> _syncAllWathaiqiNotifications(List<WathaiqiDocument> docs) {
    return _enqueueNotifTask(() async {
      await _cancelAllWathaiqiNotificationsInternal();

      final wSettings = ref.read(wathaiqiSettingsProvider);
      if (!wSettings.notificationsEnabled || docs.isEmpty) {
        return;
      }

      try {
        final service = LocalNotificationService();
        final prefs = ref.read(sharedPreferencesProvider);
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final scheduledIds = <String>[];

        const ordinalLabels = [
          'التذكير الأول',
          'التذكير الثاني - تذكير متكرر',
          'التذكير الثالث - تذكير متكرر',
          'التذكير الرابع - تذكير متكرر',
        ];

        for (final doc in docs) {
          if (!doc.reminderEnabled) continue;

          final int hour = doc.hasCustomReminderTime
              ? doc.reminderHour
              : wSettings.alarmHour;
          final int minute = doc.hasCustomReminderTime
              ? doc.reminderMinute
              : wSettings.alarmMinute;
          final seenMillis = <int>{};
          var slot = 0;

          if (doc.recurrence == WathaiqiRecurrence.daily) {
            final expDay = DateTime(
              doc.expiryDate.year,
              doc.expiryDate.month,
              doc.expiryDate.day,
            );
            final startDay = expDay.isAfter(today) ? expDay : today;
            for (int dayOffset = 0; dayOffset < 7; dayOffset++) {
              final day = startDay.add(Duration(days: dayOffset));
              final scheduledAt =
                  DateTime(day.year, day.month, day.day, hour, minute);
              if (scheduledAt.isAfter(now) &&
                  seenMillis.add(scheduledAt.millisecondsSinceEpoch)) {
                slot++;
                final notifId = _notificationIdFor(doc.id, slot);
                await service.scheduleNotification(
                  id: notifId,
                  title: 'موعد التذكير اليومي: ${doc.title}',
                  body:
                      'حان الآن موعد "${doc.title}" (${doc.holder})${doc.documentNumber != null ? ' — ${doc.documentNumber}' : ''}.',
                  scheduledDate: scheduledAt,
                  payload: 'wathaiqi:${doc.id}',
                  sound: wSettings.notificationSound,
                );
                scheduledIds.add(notifId.toString());
              }
            }
            continue;
          }

          // Non-daily items: never schedule reminders for items already expired in the past
          final expDay = DateTime(
            doc.expiryDate.year,
            doc.expiryDate.month,
            doc.expiryDate.day,
          );
          if (expDay.isBefore(today)) {
            continue;
          }

          final rawTargetDay =
              expDay.subtract(Duration(days: doc.reminderDays));
          final primaryDay =
              rawTargetDay.isBefore(today) ? today : rawTargetDay;

          final targetDays = <DateTime>[primaryDay];
          if (expDay != primaryDay) {
            targetDays.add(expDay);
          }

          final repeatInterval = wSettings.repeatIntervalHours;

          for (final targetDay in targetDays) {
            final dayTimes = <DateTime>[];
            if (repeatInterval <= 0) {
              dayTimes.add(
                DateTime(
                  targetDay.year,
                  targetDay.month,
                  targetDay.day,
                  hour,
                  minute,
                ),
              );
            } else {
              int h = hour;
              while (h < 24 && dayTimes.length < 4) {
                dayTimes.add(
                  DateTime(
                    targetDay.year,
                    targetDay.month,
                    targetDay.day,
                    h,
                    minute,
                  ),
                );
                h += repeatInterval;
              }
            }

            final bool isDueDay = targetDay == expDay;
            for (int i = 0; i < dayTimes.length; i++) {
              final scheduledAt = dayTimes[i];
              if (!scheduledAt.isAfter(now)) continue;
              if (!seenMillis.add(scheduledAt.millisecondsSinceEpoch)) continue;
              if (slot >= 8) break;

              slot++;
              final notifId = _notificationIdFor(doc.id, slot);
              final timeStr =
                  '${scheduledAt.hour.toString().padLeft(2, '0')}:${scheduledAt.minute.toString().padLeft(2, '0')}';
              final baseBody = isDueDay
                  ? 'اليوم هو موعد "${doc.title}" (${doc.holder}) الساعة $timeStr.'
                  : 'تذكير لموعد "${doc.title}" (${doc.holder}) بتاريخ ${WathaiqiDocument.formatIsoDate(doc.expiryDate)}.';
              final body = repeatInterval > 0 && i < ordinalLabels.length
                  ? '$baseBody (${ordinalLabels[i]})'
                  : baseBody;

              await service.scheduleNotification(
                id: notifId,
                title: repeatInterval > 0 && i > 0
                    ? 'تذكير وثائقي: ${doc.title} (${ordinalLabels[i]})'
                    : 'تذكير وثائقي: ${doc.title}',
                body: body,
                scheduledDate: scheduledAt,
                payload: 'wathaiqi:${doc.id}',
                sound: wSettings.notificationSound,
              );
              scheduledIds.add(notifId.toString());
            }
          }
        }

        await prefs.setStringList(_wathaiqiTrackedNotifIdsKey, scheduledIds);
      } catch (_) {
        // Ignore notification errors on unsupported platforms
      }
    });
  }

  Future<void> rescheduleAll() async {
    final docs = state.asData?.value ?? const <WathaiqiDocument>[];
    await _syncAllWathaiqiNotifications(docs);
  }

  @override
  Future<List<WathaiqiDocument>> build() async {
    final user = ref.watch(authProvider).asData?.value;
    if (user == null) {
      await _enqueueNotifTask(_cancelAllWathaiqiNotificationsInternal);
      return [];
    }
    final repo = ref.read(wathaiqiRepositoryProvider);
    final docs = await repo.getDocumentsByUser(user.id);
    docs.sort((a, b) => a.daysRemaining.compareTo(b.daysRemaining));
    await _syncAllWathaiqiNotifications(docs);
    return docs;
  }

  Future<void> reload() async {
    final user = ref.read(authProvider).asData?.value;
    if (user == null) {
      await _enqueueNotifTask(_cancelAllWathaiqiNotificationsInternal);
      state = const AsyncValue.data([]);
      return;
    }
    state = await AsyncValue.guard(() async {
      final repo = ref.read(wathaiqiRepositoryProvider);
      final docs = await repo.getDocumentsByUser(user.id);
      docs.sort((a, b) => a.daysRemaining.compareTo(b.daysRemaining));
      await _syncAllWathaiqiNotifications(docs);
      return docs;
    });
  }

  Future<void> addDocument({
    required String title,
    required WathaiqiCategory category,
    String? customCategoryLabel,
    required String holder,
    String? documentNumber,
    String? issuer,
    required DateTime expiryDate,
    String reminderTime = 'settings',
    bool reminderEnabled = true,
    required int reminderDays,
    required double estimatedCost,
    required double latePenalty,
    String? renewalUrl,
    required WathaiqiRecurrence recurrence,
    String? notes,
    List<WathaiqiChecklistItem> checklist = const [],
    String? attachmentPath,
  }) async {
    final user = ref.read(authProvider).asData?.value;
    if (user == null) return;

    final now = DateTime.now();
    final doc = WathaiqiDocument(
      id: _uuid.v4(),
      userId: user.id,
      title: title.trim(),
      category: category,
      customCategoryLabel:
          customCategoryLabel?.trim().isEmpty == true
              ? null
              : customCategoryLabel?.trim(),
      holder: holder.trim().isEmpty ? 'شخصي' : holder.trim(),
      documentNumber: documentNumber?.trim().isEmpty == true
          ? null
          : documentNumber?.trim(),
      issuer: issuer?.trim().isEmpty == true ? null : issuer?.trim(),
      expiryDate: expiryDate,
      reminderTime:
          reminderTime.trim().isEmpty ? 'settings' : reminderTime.trim(),
      reminderEnabled: reminderEnabled,
      reminderDays: reminderDays.clamp(0, 365),
      estimatedCost: estimatedCost < 0 ? 0 : estimatedCost,
      latePenalty: latePenalty < 0 ? 0 : latePenalty,
      renewalUrl: WathaiqiDocument.sanitizeUrl(renewalUrl),
      recurrence: recurrence,
      notes: notes?.trim().isEmpty == true ? null : notes?.trim(),
      checklist: checklist,
      history: const [],
      attachmentPath:
          attachmentPath?.trim().isEmpty == true ? null : attachmentPath?.trim(),
      createdAt: now,
      updatedAt: now,
    );

    await ref.read(wathaiqiRepositoryProvider).insertDocument(doc);
    await reload();
  }

  Future<void> updateDocument(WathaiqiDocument updated) async {
    final clean = updated.copyWith(
      renewalUrl: WathaiqiDocument.sanitizeUrl(updated.renewalUrl),
      clearRenewalUrl: WathaiqiDocument.sanitizeUrl(updated.renewalUrl) == null,
      updatedAt: DateTime.now(),
    );
    await ref.read(wathaiqiRepositoryProvider).updateDocument(clean);
    await reload();
  }

  Future<void> deleteDocument(String docId) async {
    final user = ref.read(authProvider).asData?.value;
    if (user == null) return;
    final currentDocs = state.asData?.value ?? const <WathaiqiDocument>[];
    for (final doc in currentDocs) {
      if (doc.id == docId) {
        await WathaiqiAttachmentStorage.deleteAttachmentIfManaged(
          doc.attachmentPath,
        );
      }
    }
    await ref.read(wathaiqiRepositoryProvider).deleteDocument(docId, user.id);
    await reload();
  }

  Future<void> renewDocument({
    required WathaiqiDocument doc,
    required DateTime newExpiryDate,
    required double actualCost,
    String? note,
    bool resetChecklist = true,
  }) async {
    final now = DateTime.now();
    final record = WathaiqiRenewalRecord(
      id: _uuid.v4(),
      renewedAt: WathaiqiDocument.formatIsoDate(now),
      previousExpiry: WathaiqiDocument.formatIsoDate(doc.expiryDate),
      newExpiry: WathaiqiDocument.formatIsoDate(newExpiryDate),
      cost: actualCost < 0 ? 0 : actualCost,
      note: note?.trim().isEmpty == true ? null : note?.trim(),
    );

    final updated = doc.copyWith(
      expiryDate: newExpiryDate,
      estimatedCost: actualCost >= 0 ? actualCost : doc.estimatedCost,
      checklist: resetChecklist
          ? doc.checklist.map((c) => c.copyWith(done: false)).toList()
          : doc.checklist,
      history: [record, ...doc.history],
      updatedAt: now,
    );

    await ref.read(wathaiqiRepositoryProvider).updateDocument(updated);
    await reload();
  }

  Future<void> toggleChecklistItem(WathaiqiDocument doc, String itemId) async {
    final updated = doc.copyWith(
      checklist: doc.checklist
          .map((item) =>
              item.id == itemId ? item.copyWith(done: !item.done) : item)
          .toList(),
      updatedAt: DateTime.now(),
    );
    await ref.read(wathaiqiRepositoryProvider).updateDocument(updated);
    await reload();
  }

  Future<void> addChecklistItem(WathaiqiDocument doc, String label) async {
    final clean = label.trim();
    if (clean.isEmpty) return;
    final updated = doc.copyWith(
      checklist: [
        ...doc.checklist,
        WathaiqiChecklistItem(id: _uuid.v4(), label: clean, done: false),
      ],
      updatedAt: DateTime.now(),
    );
    await ref.read(wathaiqiRepositoryProvider).updateDocument(updated);
    await reload();
  }

  Future<void> removeChecklistItem(WathaiqiDocument doc, String itemId) async {
    final updated = doc.copyWith(
      checklist: doc.checklist.where((item) => item.id != itemId).toList(),
      updatedAt: DateTime.now(),
    );
    await ref.read(wathaiqiRepositoryProvider).updateDocument(updated);
    await reload();
  }

  Future<void> loadSampleData() async {
    final user = ref.read(authProvider).asData?.value;
    if (user == null) return;
    final samples = createSampleWathaiqiDocuments(user.id);
    await ref.read(wathaiqiRepositoryProvider).insertBatch(samples);
    await reload();
  }

  Future<void> clearAll() async {
    final user = ref.read(authProvider).asData?.value;
    if (user == null) return;
    await _enqueueNotifTask(_cancelAllWathaiqiNotificationsInternal);
    await ref.read(wathaiqiRepositoryProvider).deleteAllForUser(user.id);
    await reload();
  }

  String exportBackupJson() {
    final docs = state.asData?.value ?? [];
    final settings = ref.read(wathaiqiSettingsProvider);
    return const JsonEncoder.withIndent('  ').convert({
      'version': 1,
      'app': 'wathaiqi-flutter',
      'exportedAt': DateTime.now().toIso8601String(),
      'settings': {
        'currency': settings.currency,
        'defaultReminderDays': settings.defaultReminderDays,
        'urgentThresholdDays': settings.urgentThresholdDays,
      },
      'documents': docs.map((d) => d.toDbMap()).toList(),
    });
  }

  Future<int> importBackupJson(String rawJson) async {
    final user = ref.read(authProvider).asData?.value;
    if (user == null) return 0;

    final decoded = jsonDecode(rawJson);
    final List<dynamic> list = decoded is List
        ? decoded
        : (decoded is Map && decoded['documents'] is List)
            ? decoded['documents'] as List<dynamic>
            : throw const FormatException('صيغة ملف النسخة الاحتياطية غير صالحة.');

    final imported = <WathaiqiDocument>[];
    for (final item in list) {
      if (item is! Map<String, dynamic>) continue;
      final normalized = Map<String, dynamic>.from(item);
      // Force ownership to the currently signed-in account
      normalized['user_id'] = user.id;
      normalized['id'] = (normalized['id'] as String?)?.isNotEmpty == true
          ? normalized['id']
          : _uuid.v4();
      normalized['created_at'] ??= DateTime.now().toIso8601String();
      normalized['updated_at'] ??= DateTime.now().toIso8601String();
      imported.add(WathaiqiDocument.fromDbMap(normalized));
    }

    await ref.read(wathaiqiRepositoryProvider).insertBatch(imported);
    await reload();
    return imported.length;
  }
}
