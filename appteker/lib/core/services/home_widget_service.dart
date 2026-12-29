import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';

class HomeWidgetSnapshot {
  final String todaySales;
  final String nextTask;
  final String nearestDoc;
  final String updatedAt;
  final bool hideSalesAmount;

  const HomeWidgetSnapshot({
    this.todaySales = '0',
    this.nextTask = 'لا توجد مهام معلقة',
    this.nearestDoc = 'جميع الوثائق آمنة',
    this.updatedAt = '',
    this.hideSalesAmount = false,
  });
}

class HomeWidgetService {
  static const MethodChannel _channel =
      MethodChannel('com.example.aheeapp/home_widget');
  static const String _hideSalesPrefsKey = 'home_widget_hide_sales_v1';

  final SharedPreferences _prefs;

  HomeWidgetService(this._prefs);

  bool get isHideSalesEnabled => _prefs.getBool(_hideSalesPrefsKey) ?? false;

  Future<void> setHideSalesEnabled(bool hide) async {
    await _prefs.setBool(_hideSalesPrefsKey, hide);
  }

  Future<bool> pushToNativeWidget(HomeWidgetSnapshot snapshot) async {
    final salesDisplay =
        snapshot.hideSalesAmount ? '•••••• (مخفي للخصوصية)' : snapshot.todaySales;
    try {
      await _prefs.setString('widget_cached_sales', salesDisplay);
      await _prefs.setString('widget_cached_task', snapshot.nextTask);
      await _prefs.setString('widget_cached_doc', snapshot.nearestDoc);
      await _prefs.setString('widget_cached_updated', snapshot.updatedAt);

      final res = await _channel.invokeMethod<bool>('updateWidget', {
        'todaySales': salesDisplay,
        'nextTask': snapshot.nextTask,
        'nearestDoc': snapshot.nearestDoc,
        'updatedAt': snapshot.updatedAt,
      });
      return res ?? false;
    } catch (_) {
      return false;
    }
  }
}

final homeWidgetServiceProvider = Provider<HomeWidgetService>((ref) {
  return HomeWidgetService(ref.watch(sharedPreferencesProvider));
});
