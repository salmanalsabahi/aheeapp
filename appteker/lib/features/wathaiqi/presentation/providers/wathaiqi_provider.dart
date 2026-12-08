import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:aheeapp/core/providers/database_provider.dart';
import 'package:aheeapp/core/services/local_notification_service.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';
import 'package:aheeapp/features/wathaiqi/data/repositories/wathaiqi_repository.dart';
import 'package:aheeapp/features/wathaiqi/data/wathaiqi_presets.dart';
import 'package:aheeapp/features/wathaiqi/domain/entities/wathaiqi_document.dart';

final wathaiqiRepositoryProvider = Provider<WathaiqiRepository>((ref) {
  return WathaiqiRepository(ref.watch(databaseProvider));
});

class WathaiqiSettings {
  final String currency;
  final int defaultReminderDays;
  final int urgentThresholdDays;
  final bool showHijriDates;

  const WathaiqiSettings({
    this.currency = 'SAR',
    this.defaultReminderDays = 30,
    this.urgentThresholdDays = 14,
    this.showHijriDates = true,
  });

  WathaiqiSettings copyWith({
    String? currency,
    int? defaultReminderDays,
    int? urgentThresholdDays,
    bool? showHijriDates,
  }) {
    return WathaiqiSettings(
      currency: currency ?? this.currency,
      defaultReminderDays: defaultReminderDays ?? this.defaultReminderDays,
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
      defaultReminderDays: prefs.getInt('${p}_reminder_days') ?? 30,
      urgentThresholdDays: prefs.getInt('${p}_urgent_days') ?? 14,
      showHijriDates: prefs.getBool('${p}_show_hijri') ?? true,
    );
  }

  Future<void> setCurrency(String code) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString('${_prefix}_currency', code);
    state = state.copyWith(currency: code);
  }

  Future<void> setDefaultReminderDays(int days) async {
    final clamped = days.clamp(1, 365);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt('${_prefix}_reminder_days', clamped);
    state = state.copyWith(defaultReminderDays: clamped);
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

  int _notificationIdFor(String docId, int slot) {
    return ((docId.hashCode & 0x0FFFFFFF) * 10 + slot) & 0x7FFFFFFF;
  }

  Future<void> _scheduleNotificationsForDoc(WathaiqiDocument doc) async {
    try {
      final service = LocalNotificationService();
      final soundId = ref.read(settingsProvider).notificationSound;
      final int hour = doc.reminderHour;
      final int minute = doc.reminderMinute;

      // Cancel up to 8 previous slots for this item
      for (var s = 1; s <= 8; s++) {
        await service.cancelNotification(_notificationIdFor(doc.id, s));
      }

      if (doc.recurrence == WathaiqiRecurrence.daily) {
        // Schedule daily medication/habit reminder at exact hour:minute for upcoming 7 days
        final now = DateTime.now();
        var slot = 0;
        for (int dayOffset = 0; dayOffset < 7; dayOffset++) {
          final day = now.add(Duration(days: dayOffset));
          final scheduledAt = DateTime(
            day.year,
            day.month,
            day.day,
            hour,
            minute,
          );
          if (scheduledAt.isAfter(now)) {
            slot++;
            await service.scheduleNotification(
              id: _notificationIdFor(doc.id, slot),
              title: 'موعد التذكير اليومي: ${doc.title}',
              body:
                  'حان الآن موعد "${doc.title}" (${doc.holder})${doc.documentNumber != null ? ' — ${doc.documentNumber}' : ''}.',
              scheduledDate: scheduledAt,
              payload: doc.id,
              sound: soundId,
            );
          }
        }
        return;
      }

      final offsets = <int>{doc.reminderDays, 7, 1, 0}.toList();
      var slot = 0;
      for (final daysBefore in offsets) {
        slot++;
        final notifId = _notificationIdFor(doc.id, slot);
        final targetDay = doc.expiryDate.subtract(Duration(days: daysBefore));
        final scheduledAt = DateTime(
          targetDay.year,
          targetDay.month,
          targetDay.day,
          hour,
          minute,
        );
        if (scheduledAt.isAfter(DateTime.now())) {
          final String bodyText = daysBefore == 0
              ? 'اليوم هو موعد "${doc.title}" (${doc.holder}) الساعة ${doc.reminderTime}.'
              : 'باقي $daysBefore يوماً على موعد "${doc.title}" (${doc.holder}) بتاريخ ${WathaiqiDocument.formatIsoDate(doc.expiryDate)}.';
          await service.scheduleNotification(
            id: notifId,
            title: 'تذكير وثائقي: ${doc.title}',
            body: bodyText,
            scheduledDate: scheduledAt,
            payload: doc.id,
            sound: soundId,
          );
        }
      }
    } catch (_) {
      // Ignore notification scheduling errors on unsupported platforms
    }
  }

  Future<void> _cancelNotificationsForDoc(String docId) async {
    try {
      final service = LocalNotificationService();
      for (var slot = 1; slot <= 8; slot++) {
        await service.cancelNotification(_notificationIdFor(docId, slot));
      }
    } catch (_) {
      // Ignore
    }
  }

  @override
  Future<List<WathaiqiDocument>> build() async {
    final user = ref.watch(authProvider).asData?.value;
    if (user == null || !user.isClient) {
      return [];
    }
    final repo = ref.read(wathaiqiRepositoryProvider);
    final prefs = ref.read(sharedPreferencesProvider);
    final seededKey = 'wathaiqi_${user.id}_initial_seeded';

    var docs = await repo.getDocumentsByUser(user.id);
    if (docs.isEmpty && !(prefs.getBool(seededKey) ?? false)) {
      final samples = createSampleWathaiqiDocuments(user.id);
      await repo.insertBatch(samples);
      await prefs.setBool(seededKey, true);
      docs = await repo.getDocumentsByUser(user.id);
    }
    docs.sort((a, b) => a.daysRemaining.compareTo(b.daysRemaining));
    for (final d in docs) {
      await _scheduleNotificationsForDoc(d);
    }
    return docs;
  }

  Future<void> reload() async {
    final user = ref.read(authProvider).asData?.value;
    if (user == null) {
      state = const AsyncValue.data([]);
      return;
    }
    state = await AsyncValue.guard(() async {
      final repo = ref.read(wathaiqiRepositoryProvider);
      final docs = await repo.getDocumentsByUser(user.id);
      docs.sort((a, b) => a.daysRemaining.compareTo(b.daysRemaining));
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
    String reminderTime = '09:00',
    required int reminderDays,
    required double estimatedCost,
    required double latePenalty,
    String? renewalUrl,
    required WathaiqiRecurrence recurrence,
    String? notes,
    List<WathaiqiChecklistItem> checklist = const [],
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
      reminderTime: reminderTime.trim().isEmpty ? '09:00' : reminderTime.trim(),
      reminderDays: reminderDays.clamp(0, 365),
      estimatedCost: estimatedCost < 0 ? 0 : estimatedCost,
      latePenalty: latePenalty < 0 ? 0 : latePenalty,
      renewalUrl: WathaiqiDocument.sanitizeUrl(renewalUrl),
      recurrence: recurrence,
      notes: notes?.trim().isEmpty == true ? null : notes?.trim(),
      checklist: checklist,
      history: const [],
      createdAt: now,
      updatedAt: now,
    );

    await ref.read(wathaiqiRepositoryProvider).insertDocument(doc);
    await _scheduleNotificationsForDoc(doc);
    await reload();
  }

  Future<void> updateDocument(WathaiqiDocument updated) async {
    final clean = updated.copyWith(
      renewalUrl: WathaiqiDocument.sanitizeUrl(updated.renewalUrl),
      clearRenewalUrl: WathaiqiDocument.sanitizeUrl(updated.renewalUrl) == null,
      updatedAt: DateTime.now(),
    );
    await ref.read(wathaiqiRepositoryProvider).updateDocument(clean);
    await _scheduleNotificationsForDoc(clean);
    await reload();
  }

  Future<void> deleteDocument(String docId) async {
    final user = ref.read(authProvider).asData?.value;
    if (user == null) return;
    await _cancelNotificationsForDoc(docId);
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
    await _scheduleNotificationsForDoc(updated);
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
