import 'dart:convert';
import 'package:flutter/material.dart';

import 'package:aheeapp/data/database/database_constants.dart';

enum WathaiqiCategory {
  identity,
  vehicle,
  housing,
  subscription,
  health,
  appointment,
  education,
  work,
  warranty,
  custom;

  String get arabicLabel => switch (this) {
        WathaiqiCategory.identity => 'هوية وجوازات',
        WathaiqiCategory.vehicle => 'المركبة والمرور',
        WathaiqiCategory.housing => 'السكن والعقود',
        WathaiqiCategory.subscription => 'اشتراكات وفواتير وأقساط',
        WathaiqiCategory.health => 'أدوية وعلاج وصحة',
        WathaiqiCategory.appointment => 'مواعيد ومناسبات شخصية',
        WathaiqiCategory.education => 'دراسة وتعليم وأبناء',
        WathaiqiCategory.work => 'العمل والتراخيص',
        WathaiqiCategory.warranty => 'الضمانات والأجهزة',
        WathaiqiCategory.custom => 'فئة أخرى (مخصصة — تكتبها بنفسك)',
      };

  IconData get icon => switch (this) {
        WathaiqiCategory.identity => Icons.badge_outlined,
        WathaiqiCategory.vehicle => Icons.directions_car_outlined,
        WathaiqiCategory.housing => Icons.home_outlined,
        WathaiqiCategory.subscription => Icons.receipt_long_outlined,
        WathaiqiCategory.health => Icons.medication_outlined,
        WathaiqiCategory.appointment => Icons.event_available_outlined,
        WathaiqiCategory.education => Icons.school_outlined,
        WathaiqiCategory.work => Icons.work_outline,
        WathaiqiCategory.warranty => Icons.verified_outlined,
        WathaiqiCategory.custom => Icons.category_outlined,
      };

  static WathaiqiCategory fromString(String value) {
    final clean = value.split('|').first;
    return WathaiqiCategory.values.firstWhere(
      (c) => c.name == clean,
      orElse: () => WathaiqiCategory.identity,
    );
  }
}

enum WathaiqiRecurrence {
  none,
  daily,
  weekly,
  monthly,
  quarterly,
  semiannual,
  yearly,
  twoYears,
  fiveYears,
  tenYears;

  String get arabicLabel => switch (this) {
        WathaiqiRecurrence.none => 'مرة واحدة (موعد محدد بدون تكرار)',
        WathaiqiRecurrence.daily => 'يومياً (تذكير يومي كالعلاج)',
        WathaiqiRecurrence.weekly => 'أسبوعياً (كل أسبوع)',
        WathaiqiRecurrence.monthly => 'شهرياً',
        WathaiqiRecurrence.quarterly => 'كل 3 أشهر',
        WathaiqiRecurrence.semiannual => 'كل 6 أشهر',
        WathaiqiRecurrence.yearly => 'سنوياً',
        WathaiqiRecurrence.twoYears => 'كل سنتين',
        WathaiqiRecurrence.fiveYears => 'كل 5 سنوات',
        WathaiqiRecurrence.tenYears => 'كل 10 سنوات',
      };

  String get dbValue => switch (this) {
        WathaiqiRecurrence.twoYears => 'two_years',
        WathaiqiRecurrence.fiveYears => 'five_years',
        WathaiqiRecurrence.tenYears => 'ten_years',
        _ => name,
      };

  static WathaiqiRecurrence fromDbValue(String value) {
    return switch (value) {
      'none' => WathaiqiRecurrence.none,
      'daily' => WathaiqiRecurrence.daily,
      'weekly' => WathaiqiRecurrence.weekly,
      'monthly' => WathaiqiRecurrence.monthly,
      'quarterly' => WathaiqiRecurrence.quarterly,
      'semiannual' => WathaiqiRecurrence.semiannual,
      'yearly' => WathaiqiRecurrence.yearly,
      'two_years' || 'twoYears' => WathaiqiRecurrence.twoYears,
      'five_years' || 'fiveYears' => WathaiqiRecurrence.fiveYears,
      'ten_years' || 'tenYears' => WathaiqiRecurrence.tenYears,
      _ => WathaiqiRecurrence.yearly,
    };
  }

  DateTime addToDate(DateTime base) {
    if (this == WathaiqiRecurrence.daily) {
      return base.add(const Duration(days: 1));
    }
    if (this == WathaiqiRecurrence.weekly) {
      return base.add(const Duration(days: 7));
    }
    int year = base.year;
    int month = base.month;
    switch (this) {
      case WathaiqiRecurrence.daily:
      case WathaiqiRecurrence.weekly:
        break;
      case WathaiqiRecurrence.monthly:
        month += 1;
        break;
      case WathaiqiRecurrence.quarterly:
        month += 3;
        break;
      case WathaiqiRecurrence.semiannual:
        month += 6;
        break;
      case WathaiqiRecurrence.yearly:
      case WathaiqiRecurrence.none:
        year += 1;
        break;
      case WathaiqiRecurrence.twoYears:
        year += 2;
        break;
      case WathaiqiRecurrence.fiveYears:
        year += 5;
        break;
      case WathaiqiRecurrence.tenYears:
        year += 10;
        break;
    }
    final normalized = DateTime(year, month, 1);
    final maxDay = DateTime(normalized.year, normalized.month + 1, 0).day;
    final clampedDay = base.day > maxDay ? maxDay : base.day;
    return DateTime(normalized.year, normalized.month, clampedDay);
  }

  DateTime nextExpiryFrom(DateTime base) => addToDate(base);
}

enum WathaiqiStatus { expired, urgent, warning, safe }

class WathaiqiChecklistItem {
  final String id;
  final String label;
  final bool done;

  const WathaiqiChecklistItem({
    required this.id,
    required this.label,
    required this.done,
  });

  WathaiqiChecklistItem copyWith({String? label, bool? done}) {
    return WathaiqiChecklistItem(
      id: id,
      label: label ?? this.label,
      done: done ?? this.done,
    );
  }

  Map<String, dynamic> toJson() => {'id': id, 'label': label, 'done': done};

  factory WathaiqiChecklistItem.fromJson(Map<String, dynamic> json) {
    return WathaiqiChecklistItem(
      id: (json['id'] as String?) ?? '',
      label: (json['label'] as String?) ?? '',
      done: (json['done'] as bool?) ?? false,
    );
  }
}

class WathaiqiRenewalRecord {
  final String id;
  final String renewedAt;
  final String previousExpiry;
  final String newExpiry;
  final double cost;
  final String? note;

  const WathaiqiRenewalRecord({
    required this.id,
    required this.renewedAt,
    required this.previousExpiry,
    required this.newExpiry,
    required this.cost,
    this.note,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'renewedAt': renewedAt,
        'previousExpiry': previousExpiry,
        'newExpiry': newExpiry,
        'cost': cost,
        'note': note,
      };

  factory WathaiqiRenewalRecord.fromJson(Map<String, dynamic> json) {
    return WathaiqiRenewalRecord(
      id: (json['id'] as String?) ?? '',
      renewedAt: (json['renewedAt'] as String?) ?? '',
      previousExpiry: (json['previousExpiry'] as String?) ?? '',
      newExpiry: (json['newExpiry'] as String?) ?? '',
      cost: (json['cost'] as num?)?.toDouble() ?? 0.0,
      note: json['note'] as String?,
    );
  }
}

class WathaiqiDocument {
  final String id;
  final String userId;
  final String title;
  final WathaiqiCategory category;
  final String? customCategoryLabel;
  final String holder;
  final String? documentNumber;
  final String? issuer;
  final DateTime expiryDate;
  final String reminderTime; // 'settings' or 'HH:mm'
  final bool reminderEnabled;
  final int reminderDays;
  final double estimatedCost;
  final double latePenalty;
  final String? renewalUrl;
  final WathaiqiRecurrence recurrence;
  final String? notes;
  final List<WathaiqiChecklistItem> checklist;
  final List<WathaiqiRenewalRecord> history;
  final String? attachmentPath;
  final DateTime createdAt;
  final DateTime updatedAt;

  const WathaiqiDocument({
    required this.id,
    required this.userId,
    required this.title,
    required this.category,
    this.customCategoryLabel,
    required this.holder,
    this.documentNumber,
    this.issuer,
    required this.expiryDate,
    this.reminderTime = 'settings',
    this.reminderEnabled = true,
    this.reminderDays = 30,
    this.estimatedCost = 0,
    this.latePenalty = 0,
    this.renewalUrl,
    this.recurrence = WathaiqiRecurrence.yearly,
    this.notes,
    this.checklist = const [],
    this.history = const [],
    this.attachmentPath,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get hasCustomReminderTime {
    final trimmed = reminderTime.trim();
    return trimmed.isNotEmpty && trimmed != 'settings' && trimmed.contains(':');
  }

  String get categoryDisplayLabel {
    if (customCategoryLabel != null && customCategoryLabel!.trim().isNotEmpty) {
      return customCategoryLabel!.trim();
    }
    if (category == WathaiqiCategory.custom) {
      return 'فئة مخصصة';
    }
    return category.arabicLabel;
  }

  int get reminderHour {
    if (!hasCustomReminderTime) return 9;
    final parts = reminderTime.split(':');
    if (parts.isNotEmpty) {
      final h = int.tryParse(parts.first);
      if (h != null && h >= 0 && h <= 23) return h;
    }
    return 9;
  }

  int get reminderMinute {
    if (!hasCustomReminderTime) return 0;
    final parts = reminderTime.split(':');
    if (parts.length > 1) {
      final m = int.tryParse(parts[1]);
      if (m != null && m >= 0 && m <= 59) return m;
    }
    return 0;
  }

  int get daysRemaining {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final exp = DateTime(expiryDate.year, expiryDate.month, expiryDate.day);
    return exp.difference(today).inDays;
  }

  WathaiqiStatus statusWithThreshold(int urgentThresholdDays) {
    final days = daysRemaining;
    if (days < 0) return WathaiqiStatus.expired;
    if (days <= urgentThresholdDays) return WathaiqiStatus.urgent;
    if (days <= (reminderDays > urgentThresholdDays ? reminderDays : urgentThresholdDays)) {
      return WathaiqiStatus.warning;
    }
    return WathaiqiStatus.safe;
  }

  bool get isPassport {
    final lower = title.toLowerCase();
    return lower.contains('جواز') ||
        lower.contains('passport') ||
        (category == WathaiqiCategory.identity && lower.contains('سفر'));
  }

  String maskedNumber({bool masked = true}) {
    final raw = documentNumber?.trim() ?? '';
    if (raw.isEmpty) return '—';
    if (!masked || raw.length <= 4) return raw;
    final tail = raw.substring(raw.length - 4);
    final dots = '•' * (raw.length - 4).clamp(3, 6);
    return '$dots$tail';
  }

  String get daysRemainingArabicLabel {
    final d = daysRemaining;
    if (d < -1) return 'منتهية منذ ${d.abs()} يوماً';
    if (d == -1) return 'منتهية منذ أمس';
    if (d == 0) return 'تنتهي اليوم';
    if (d == 1) return 'تنتهي غداً';
    if (d == 2) return 'بعد يومين';
    if (d <= 10) return 'بعد $d أيام';
    return 'بعد $d يوماً';
  }

  static String formatIsoDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String? sanitizeUrl(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final trimmed = raw.trim();
    final candidate =
        RegExp(r'^https?://', caseSensitive: false).hasMatch(trimmed)
            ? trimmed
            : 'https://$trimmed';
    final uri = Uri.tryParse(candidate);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return null;
    }
    if (uri.host.isEmpty) return null;
    return uri.toString();
  }

  WathaiqiDocument copyWith({
    String? title,
    WathaiqiCategory? category,
    String? customCategoryLabel,
    bool clearCustomCategoryLabel = false,
    String? holder,
    String? documentNumber,
    bool clearDocumentNumber = false,
    String? issuer,
    bool clearIssuer = false,
    DateTime? expiryDate,
    String? reminderTime,
    bool? reminderEnabled,
    int? reminderDays,
    double? estimatedCost,
    double? latePenalty,
    String? renewalUrl,
    bool clearRenewalUrl = false,
    WathaiqiRecurrence? recurrence,
    String? notes,
    bool clearNotes = false,
    List<WathaiqiChecklistItem>? checklist,
    List<WathaiqiRenewalRecord>? history,
    String? attachmentPath,
    bool clearAttachmentPath = false,
    DateTime? updatedAt,
  }) {
    return WathaiqiDocument(
      id: id,
      userId: userId,
      title: title ?? this.title,
      category: category ?? this.category,
      customCategoryLabel: clearCustomCategoryLabel
          ? null
          : (customCategoryLabel ?? this.customCategoryLabel),
      holder: holder ?? this.holder,
      documentNumber: clearDocumentNumber
          ? null
          : (documentNumber ?? this.documentNumber),
      issuer: clearIssuer ? null : (issuer ?? this.issuer),
      expiryDate: expiryDate ?? this.expiryDate,
      reminderTime: reminderTime ?? this.reminderTime,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      reminderDays: reminderDays ?? this.reminderDays,
      estimatedCost: estimatedCost ?? this.estimatedCost,
      latePenalty: latePenalty ?? this.latePenalty,
      renewalUrl: clearRenewalUrl ? null : (renewalUrl ?? this.renewalUrl),
      recurrence: recurrence ?? this.recurrence,
      notes: clearNotes ? null : (notes ?? this.notes),
      checklist: checklist ?? this.checklist,
      history: history ?? this.history,
      attachmentPath: clearAttachmentPath
          ? null
          : (attachmentPath ?? this.attachmentPath),
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toDbMap() {
    final cleanCustom =
        (customCategoryLabel?.trim().replaceAll('|', ' ') ?? '');
    final cleanTime =
        reminderTime.trim().isEmpty ? 'settings' : reminderTime.trim();
    final enabledFlag = reminderEnabled ? '1' : '0';
    final encodedCategory = (cleanCustom.isNotEmpty ||
            cleanTime != 'settings' ||
            !reminderEnabled)
        ? '${category.name}|$cleanCustom|$cleanTime|$enabledFlag'
        : category.name;

    return {
      DatabaseConstants.colId: id,
      DatabaseConstants.colUserId: userId,
      DatabaseConstants.colTitle: title,
      DatabaseConstants.colCategory: encodedCategory,
      DatabaseConstants.colHolder: holder,
      DatabaseConstants.colDocumentNumber: documentNumber,
      DatabaseConstants.colIssuer: issuer,
      DatabaseConstants.colExpiryDate: formatIsoDate(expiryDate),
      DatabaseConstants.colReminderDays: reminderDays,
      DatabaseConstants.colEstimatedCost: estimatedCost,
      DatabaseConstants.colLatePenalty: latePenalty,
      DatabaseConstants.colRenewalUrl: renewalUrl,
      DatabaseConstants.colRecurrence: recurrence.dbValue,
      DatabaseConstants.colNotes: notes,
      DatabaseConstants.colChecklistJson:
          jsonEncode(checklist.map((e) => e.toJson()).toList()),
      DatabaseConstants.colHistoryJson:
          jsonEncode(history.map((e) => e.toJson()).toList()),
      DatabaseConstants.colAttachmentPath: attachmentPath,
      DatabaseConstants.colCreatedAt: createdAt.toIso8601String(),
      DatabaseConstants.colUpdatedAt: updatedAt.toIso8601String(),
    };
  }

  factory WathaiqiDocument.fromDbMap(Map<String, dynamic> map) {
    List<WathaiqiChecklistItem> parsedChecklist = [];
    try {
      final raw = map[DatabaseConstants.colChecklistJson] as String? ?? '[]';
      final decoded = jsonDecode(raw) as List<dynamic>;
      parsedChecklist = decoded
          .whereType<Map<String, dynamic>>()
          .map(WathaiqiChecklistItem.fromJson)
          .toList();
    } catch (_) {}

    List<WathaiqiRenewalRecord> parsedHistory = [];
    try {
      final raw = map[DatabaseConstants.colHistoryJson] as String? ?? '[]';
      final decoded = jsonDecode(raw) as List<dynamic>;
      parsedHistory = decoded
          .whereType<Map<String, dynamic>>()
          .map(WathaiqiRenewalRecord.fromJson)
          .toList();
    } catch (_) {}

    final rawCat = map[DatabaseConstants.colCategory] as String? ?? 'identity';
    final catParts = rawCat.split('|');
    final parsedCategory = WathaiqiCategory.fromString(catParts.first);
    final parsedCustomLabel =
        (catParts.length > 1 && catParts[1].trim().isNotEmpty)
            ? catParts[1].trim()
            : null;
    final parsedReminderTime =
        (catParts.length > 2 && catParts[2].trim().isNotEmpty)
            ? catParts[2].trim()
            : 'settings';
    final parsedReminderEnabled =
        catParts.length > 3 ? (catParts[3].trim() != '0') : true;

    return WathaiqiDocument(
      id: map[DatabaseConstants.colId] as String,
      userId: map[DatabaseConstants.colUserId] as String,
      title: map[DatabaseConstants.colTitle] as String,
      category: parsedCategory,
      customCategoryLabel: parsedCustomLabel,
      holder: map[DatabaseConstants.colHolder] as String? ?? 'شخصي',
      documentNumber: map[DatabaseConstants.colDocumentNumber] as String?,
      issuer: map[DatabaseConstants.colIssuer] as String?,
      expiryDate: DateTime.parse(map[DatabaseConstants.colExpiryDate] as String),
      reminderTime: parsedReminderTime,
      reminderEnabled: parsedReminderEnabled,
      reminderDays: (map[DatabaseConstants.colReminderDays] as int?) ?? 30,
      estimatedCost:
          (map[DatabaseConstants.colEstimatedCost] as num?)?.toDouble() ?? 0.0,
      latePenalty:
          (map[DatabaseConstants.colLatePenalty] as num?)?.toDouble() ?? 0.0,
      renewalUrl: map[DatabaseConstants.colRenewalUrl] as String?,
      recurrence: WathaiqiRecurrence.fromDbValue(
        map[DatabaseConstants.colRecurrence] as String? ?? 'yearly',
      ),
      notes: map[DatabaseConstants.colNotes] as String?,
      checklist: parsedChecklist,
      history: parsedHistory,
      attachmentPath:
          (map[DatabaseConstants.colAttachmentPath] as String?)?.trim().isEmpty ==
                  true
              ? null
              : map[DatabaseConstants.colAttachmentPath] as String?,
      createdAt: DateTime.parse(map[DatabaseConstants.colCreatedAt] as String),
      updatedAt: DateTime.parse(map[DatabaseConstants.colUpdatedAt] as String),
    );
  }
}

class MonthlyForecastItem {
  final String docId;
  final String title;
  final String holder;
  final WathaiqiCategory category;
  final DateTime dueDate;
  final double cost;

  const MonthlyForecastItem({
    required this.docId,
    required this.title,
    required this.holder,
    required this.category,
    required this.dueDate,
    required this.cost,
  });
}

class MonthlyForecastBucket {
  final int year;
  final int month;
  final String shortLabel;
  final String fullLabel;
  final List<MonthlyForecastItem> items;

  const MonthlyForecastBucket({
    required this.year,
    required this.month,
    required this.shortLabel,
    required this.fullLabel,
    required this.items,
  });

  double get totalCost => items.fold(0.0, (sum, item) => sum + item.cost);
  int get count => items.length;
}

typedef WathaiqiMonthForecast = MonthlyForecastBucket;
