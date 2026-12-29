import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/constants/notification_sounds.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';

enum PharmacistRoleMode {
  both,
  pharmacist,
  rep;

  String get id => switch (this) {
        PharmacistRoleMode.both => 'both',
        PharmacistRoleMode.pharmacist => 'pharmacist',
        PharmacistRoleMode.rep => 'rep',
      };

  String get label => switch (this) {
        PharmacistRoleMode.both => 'صيدلي ومندوب توزيع معاً',
        PharmacistRoleMode.pharmacist => 'صيدلي (المخزون وصرف الجرعات)',
        PharmacistRoleMode.rep => 'مندوب توزيع أدوية',
      };

  static PharmacistRoleMode fromId(String? raw) {
    return switch (raw) {
      'pharmacist' => PharmacistRoleMode.pharmacist,
      'rep' => PharmacistRoleMode.rep,
      _ => PharmacistRoleMode.both,
    };
  }
}

class PharmacistCurrencyOption {
  final String code;
  final String symbol;
  final String label;

  const PharmacistCurrencyOption({
    required this.code,
    required this.symbol,
    required this.label,
  });
}

const List<PharmacistCurrencyOption> pharmacistCurrencies = [
  PharmacistCurrencyOption(code: 'YER', symbol: 'ر.ي', label: 'ريال يمني (ر.ي)'),
  PharmacistCurrencyOption(code: 'SAR', symbol: 'ر.س', label: 'ريال سعودي (ر.س)'),
  PharmacistCurrencyOption(code: 'USD', symbol: '\$', label: 'دولار أمريكي (\$)'),
  PharmacistCurrencyOption(code: 'AED', symbol: 'د.إ', label: 'درهم إماراتي (د.إ)'),
  PharmacistCurrencyOption(code: 'EGP', symbol: 'ج.م', label: 'جنيه مصري (ج.م)'),
  PharmacistCurrencyOption(code: 'EUR', symbol: '€', label: 'يورو (€)'),
];

class PharmacistSettings {
  final PharmacistRoleMode roleMode;
  final String entityName;
  final String contactPhone;
  final String entityLogoBase64;
  final String entityStampBase64;
  final String currency;
  final int expiryAlertDays;
  final int defaultMinStockAlert;
  final bool autoDeductOnDispense;
  final bool autoDeductOnRepDrop;
  final bool enableBonusField;
  final bool notificationsEnabled;
  final String notificationSound;

  const PharmacistSettings({
    this.roleMode = PharmacistRoleMode.both,
    this.entityName = 'صيدلية ومكتب توزيع مُنظّم',
    this.contactPhone = '',
    this.entityLogoBase64 = '',
    this.entityStampBase64 = '',
    this.currency = 'YER',
    this.expiryAlertDays = 30,
    this.defaultMinStockAlert = 5,
    this.autoDeductOnDispense = true,
    this.autoDeductOnRepDrop = false,
    this.enableBonusField = true,
    this.notificationsEnabled = true,
    this.notificationSound = AppNotificationSounds.defaultSoundId,
  });

  String get currencySymbol => pharmacistCurrencies
      .firstWhere(
        (c) => c.code == currency,
        orElse: () => pharmacistCurrencies.first,
      )
      .symbol;

  PharmacistSettings copyWith({
    PharmacistRoleMode? roleMode,
    String? entityName,
    String? contactPhone,
    String? entityLogoBase64,
    String? entityStampBase64,
    String? currency,
    int? expiryAlertDays,
    int? defaultMinStockAlert,
    bool? autoDeductOnDispense,
    bool? autoDeductOnRepDrop,
    bool? enableBonusField,
    bool? notificationsEnabled,
    String? notificationSound,
  }) {
    return PharmacistSettings(
      roleMode: roleMode ?? this.roleMode,
      entityName: entityName ?? this.entityName,
      contactPhone: contactPhone ?? this.contactPhone,
      entityLogoBase64: entityLogoBase64 ?? this.entityLogoBase64,
      entityStampBase64: entityStampBase64 ?? this.entityStampBase64,
      currency: currency ?? this.currency,
      expiryAlertDays: expiryAlertDays ?? this.expiryAlertDays,
      defaultMinStockAlert: defaultMinStockAlert ?? this.defaultMinStockAlert,
      autoDeductOnDispense: autoDeductOnDispense ?? this.autoDeductOnDispense,
      autoDeductOnRepDrop: autoDeductOnRepDrop ?? this.autoDeductOnRepDrop,
      enableBonusField: enableBonusField ?? this.enableBonusField,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      notificationSound: notificationSound ?? this.notificationSound,
    );
  }

  Map<String, dynamic> toJson() => {
        'roleMode': roleMode.id,
        'entityName': entityName,
        'contactPhone': contactPhone,
        'entityLogoBase64': entityLogoBase64,
        'entityStampBase64': entityStampBase64,
        'currency': currency,
        'expiryAlertDays': expiryAlertDays,
        'defaultMinStockAlert': defaultMinStockAlert,
        'autoDeductOnDispense': autoDeductOnDispense,
        'autoDeductOnRepDrop': autoDeductOnRepDrop,
        'enableBonusField': enableBonusField,
        'notificationsEnabled': notificationsEnabled,
        'notificationSound': notificationSound,
      };

  factory PharmacistSettings.fromJson(Map<String, dynamic> json) {
    return PharmacistSettings(
      roleMode: PharmacistRoleMode.fromId(json['roleMode'] as String?),
      entityName:
          (json['entityName'] as String?)?.trim().isNotEmpty == true
              ? (json['entityName'] as String).trim()
              : 'صيدلية ومكتب توزيع مُنظّم',
      contactPhone: json['contactPhone'] as String? ?? '',
      entityLogoBase64: json['entityLogoBase64'] as String? ?? '',
      entityStampBase64: json['entityStampBase64'] as String? ?? '',
      currency: json['currency'] as String? ?? 'YER',
      expiryAlertDays: (json['expiryAlertDays'] as num?)?.toInt() ?? 30,
      defaultMinStockAlert:
          (json['defaultMinStockAlert'] as num?)?.toInt() ?? 5,
      autoDeductOnDispense: json['autoDeductOnDispense'] as bool? ?? true,
      autoDeductOnRepDrop: json['autoDeductOnRepDrop'] as bool? ?? false,
      enableBonusField: json['enableBonusField'] as bool? ?? true,
      notificationsEnabled: json['notificationsEnabled'] as bool? ?? true,
      notificationSound: json['notificationSound'] as String? ??
          AppNotificationSounds.defaultSoundId,
    );
  }
}

final pharmacistSettingsProvider =
    NotifierProvider<PharmacistSettingsNotifier, PharmacistSettings>(
  PharmacistSettingsNotifier.new,
);

class PharmacistSettingsNotifier extends Notifier<PharmacistSettings> {
  static String _prefsKey(String userId) => 'pharmacist_settings_v1_$userId';

  @override
  PharmacistSettings build() {
    final user = ref.watch(authProvider).asData?.value;
    if (user == null) {
      return const PharmacistSettings();
    }
    final prefs = ref.read(sharedPreferencesProvider);
    final raw = prefs.getString(_prefsKey(user.id));
    if (raw == null || raw.isEmpty) {
      return PharmacistSettings(
        entityName: user.fullName,
        contactPhone: user.phone ?? user.identifier,
      );
    }
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return PharmacistSettings.fromJson(decoded);
    } catch (_) {
      return PharmacistSettings(
        entityName: user.fullName,
        contactPhone: user.phone ?? user.identifier,
      );
    }
  }

  Future<void> _save(PharmacistSettings next) async {
    state = next;
    final user = ref.read(authProvider).asData?.value;
    if (user == null) return;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_prefsKey(user.id), jsonEncode(next.toJson()));
  }

  Future<void> setRoleMode(PharmacistRoleMode mode) =>
      _save(state.copyWith(roleMode: mode));

  Future<void> setEntityInfo({
    String? entityName,
    String? contactPhone,
    String? entityLogoBase64,
    String? entityStampBase64,
  }) =>
      _save(state.copyWith(
        entityName: entityName?.trim(),
        contactPhone: contactPhone?.trim(),
        entityLogoBase64: entityLogoBase64,
        entityStampBase64: entityStampBase64,
      ));

  Future<void> setCurrency(String currency) =>
      _save(state.copyWith(currency: currency));

  Future<void> setExpiryAlertDays(int days) =>
      _save(state.copyWith(expiryAlertDays: days));

  Future<void> setDefaultMinStockAlert(int count) =>
      _save(state.copyWith(defaultMinStockAlert: count));

  Future<void> setAutoDeductOnDispense(bool value) =>
      _save(state.copyWith(autoDeductOnDispense: value));

  Future<void> setAutoDeductOnRepDrop(bool value) =>
      _save(state.copyWith(autoDeductOnRepDrop: value));

  Future<void> setEnableBonusField(bool value) =>
      _save(state.copyWith(enableBonusField: value));

  Future<void> setNotificationsEnabled(bool value) =>
      _save(state.copyWith(notificationsEnabled: value));

  Future<void> setNotificationSound(String soundId) =>
      _save(state.copyWith(notificationSound: soundId));
}
