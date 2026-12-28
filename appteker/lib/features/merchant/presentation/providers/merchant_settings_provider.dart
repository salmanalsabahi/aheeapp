import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/constants/notification_sounds.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/pharmacist/presentation/providers/pharmacist_settings_provider.dart';
import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';

class MerchantSettings {
  final String storeName;
  final String contactPhone;
  final String currency;
  final int defaultMinStockAlert;
  final int debtReminderDays;
  final bool notificationsEnabled;
  final String notificationSound;

  const MerchantSettings({
    this.storeName = 'متجر مُنظّم التجاري',
    this.contactPhone = '',
    this.currency = 'YER',
    this.defaultMinStockAlert = 5,
    this.debtReminderDays = 3,
    this.notificationsEnabled = true,
    this.notificationSound = AppNotificationSounds.defaultSoundId,
  });

  String get currencySymbol => pharmacistCurrencies
      .firstWhere(
        (c) => c.code == currency,
        orElse: () => pharmacistCurrencies.first,
      )
      .symbol;

  MerchantSettings copyWith({
    String? storeName,
    String? contactPhone,
    String? currency,
    int? defaultMinStockAlert,
    int? debtReminderDays,
    bool? notificationsEnabled,
    String? notificationSound,
  }) {
    return MerchantSettings(
      storeName: storeName ?? this.storeName,
      contactPhone: contactPhone ?? this.contactPhone,
      currency: currency ?? this.currency,
      defaultMinStockAlert: defaultMinStockAlert ?? this.defaultMinStockAlert,
      debtReminderDays: debtReminderDays ?? this.debtReminderDays,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      notificationSound: notificationSound ?? this.notificationSound,
    );
  }

  Map<String, dynamic> toJson() => {
        'storeName': storeName,
        'contactPhone': contactPhone,
        'currency': currency,
        'defaultMinStockAlert': defaultMinStockAlert,
        'debtReminderDays': debtReminderDays,
        'notificationsEnabled': notificationsEnabled,
        'notificationSound': notificationSound,
      };

  factory MerchantSettings.fromJson(Map<String, dynamic> json) {
    return MerchantSettings(
      storeName: (json['storeName'] as String?)?.trim().isNotEmpty == true
          ? (json['storeName'] as String).trim()
          : 'متجر مُنظّم التجاري',
      contactPhone: json['contactPhone'] as String? ?? '',
      currency: json['currency'] as String? ?? 'YER',
      defaultMinStockAlert:
          (json['defaultMinStockAlert'] as num?)?.toInt() ?? 5,
      debtReminderDays: (json['debtReminderDays'] as num?)?.toInt() ?? 3,
      notificationsEnabled: json['notificationsEnabled'] as bool? ?? true,
      notificationSound: json['notificationSound'] as String? ??
          AppNotificationSounds.defaultSoundId,
    );
  }
}

final merchantSettingsProvider =
    NotifierProvider<MerchantSettingsNotifier, MerchantSettings>(
  MerchantSettingsNotifier.new,
);

class MerchantSettingsNotifier extends Notifier<MerchantSettings> {
  static String _prefsKey(String userId) => 'merchant_settings_v1_$userId';

  @override
  MerchantSettings build() {
    final user = ref.watch(authProvider).asData?.value;
    if (user == null) {
      return const MerchantSettings();
    }
    final prefs = ref.read(sharedPreferencesProvider);
    final raw = prefs.getString(_prefsKey(user.id));
    if (raw == null || raw.isEmpty) {
      return MerchantSettings(
        storeName: user.fullName,
        contactPhone: user.phone ?? user.identifier,
      );
    }
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return MerchantSettings.fromJson(decoded);
    } catch (_) {
      return MerchantSettings(
        storeName: user.fullName,
        contactPhone: user.phone ?? user.identifier,
      );
    }
  }

  Future<void> _save(MerchantSettings next) async {
    state = next;
    final user = ref.read(authProvider).asData?.value;
    if (user == null) return;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_prefsKey(user.id), jsonEncode(next.toJson()));
  }

  Future<void> setStoreInfo({String? storeName, String? contactPhone}) =>
      _save(state.copyWith(
        storeName: storeName?.trim(),
        contactPhone: contactPhone?.trim(),
      ));

  Future<void> setCurrency(String currency) =>
      _save(state.copyWith(currency: currency));

  Future<void> setDefaultMinStockAlert(int count) =>
      _save(state.copyWith(defaultMinStockAlert: count));

  Future<void> setDebtReminderDays(int days) =>
      _save(state.copyWith(debtReminderDays: days));

  Future<void> setNotificationsEnabled(bool value) =>
      _save(state.copyWith(notificationsEnabled: value));

  Future<void> setNotificationSound(String soundId) =>
      _save(state.copyWith(notificationSound: soundId));
}
