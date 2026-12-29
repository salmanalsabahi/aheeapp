import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';

enum AppLanguage {
  ar,
  en,
  fr;

  String get code => name;

  String get nativeLabel => switch (this) {
        AppLanguage.ar => 'العربية',
        AppLanguage.en => 'English',
        AppLanguage.fr => 'Français',
      };

  Locale get locale => Locale(code);

  static AppLanguage fromCode(String? raw) => switch (raw) {
        'en' => AppLanguage.en,
        'fr' => AppLanguage.fr,
        _ => AppLanguage.ar,
      };
}

class AppLocaleNotifier extends Notifier<AppLanguage> {
  static const String _prefsKey = 'munazzam_app_locale_v1';

  @override
  AppLanguage build() {
    try {
      final prefs = ref.watch(sharedPreferencesProvider);
      return AppLanguage.fromCode(prefs.getString(_prefsKey));
    } catch (_) {
      return AppLanguage.ar;
    }
  }

  Future<void> setLanguage(AppLanguage lang) async {
    state = lang;
    try {
      await ref.read(sharedPreferencesProvider).setString(_prefsKey, lang.code);
    } catch (_) {}
  }
}

final appLocaleProvider =
    NotifierProvider<AppLocaleNotifier, AppLanguage>(AppLocaleNotifier.new);

class AppStrings {
  static const Map<String, Map<String, String>> _dict = {
    'app_title': {
      'ar': 'مُنظّم',
      'en': 'Munazzam',
      'fr': 'Munazzam',
    },
    'ws_documents': {
      'ar': 'وثائقي',
      'en': 'Documents',
      'fr': 'Documents',
    },
    'ws_doctor': {
      'ar': 'الدكتور والعيادة',
      'en': 'Doctor & Clinic',
      'fr': 'Médecin & Clinique',
    },
    'ws_time': {
      'ar': 'إدارة الوقت',
      'en': 'Time Focus',
      'fr': 'Gestion du Temps',
    },
    'ws_pharmacist': {
      'ar': 'الصيدلي ومندوب التوزيع',
      'en': 'Pharmacy & Rep',
      'fr': 'Pharmacie & Délégué',
    },
    'ws_merchant': {
      'ar': 'التاجر والمبيعات',
      'en': 'Merchant & POS',
      'fr': 'Commerçant & Ventes',
    },
    'language': {
      'ar': 'لغة التطبيق',
      'en': 'App Language',
      'fr': 'Langue de l’app',
    },
    'team_sync': {
      'ar': 'الفريق والمندوبين',
      'en': 'Team & Live Sync',
      'fr': 'Équipe & Synchro',
    },
    'home_widget': {
      'ar': 'ويدجت الشاشة الرئيسية',
      'en': 'Home Screen Widget',
      'fr': 'Widget Écran d’accueil',
    },
    'currency_converter': {
      'ar': 'محول العملات الذكي',
      'en': 'Currency Converter',
      'fr': 'Convertisseur de devises',
    },
    'today_sales': {
      'ar': 'مبيعات اليوم',
      'en': 'Today Sales',
      'fr': 'Ventes du jour',
    },
    'next_task': {
      'ar': 'المهمة القادمة',
      'en': 'Next Task',
      'fr': 'Prochaine tâche',
    },
    'nearest_doc': {
      'ar': 'أقرب وثيقة منتهية',
      'en': 'Nearest Expiring Doc',
      'fr': 'Document urgent',
    },
    'digital_stamp': {
      'ar': 'الختم الرقمي',
      'en': 'Digital Stamp',
      'fr': 'Cachet numérique',
    },
    'verified_stamp': {
      'ar': 'معتمد رقمياً',
      'en': 'DIGITALLY VERIFIED',
      'fr': 'CERTIFIÉ NUMÉRIQUE',
    },
    'logout': {
      'ar': 'تسجيل الخروج',
      'en': 'Sign Out',
      'fr': 'Déconnexion',
    },
  };

  static String tr(AppLanguage lang, String key) {
    final entry = _dict[key];
    if (entry == null) return key;
    return entry[lang.code] ?? entry['ar'] ?? key;
  }
}
