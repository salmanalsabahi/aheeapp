import 'dart:io' show Platform;
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../../app/routes.dart';
import '../constants/notification_sounds.dart';

class LocalNotificationService {
  static final LocalNotificationService _instance = LocalNotificationService._internal();
  factory LocalNotificationService() => _instance;
  LocalNotificationService._internal();

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

  static const MethodChannel _alarmChannel = MethodChannel('com.example.aheeapp/alarm_sound');
  static const String channelPrefix = 'treatment_alarm_v7';

  static String getChannelId(String soundId) => '${channelPrefix}_$soundId';

  static bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  /// Deterministic 31-bit FNV-1a hash consistent across app restarts.
  static int stableHash31(String input) {
    int hash = 0x811c9dc5;
    for (final codeUnit in input.codeUnits) {
      hash ^= codeUnit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash & 0x7FFFFFFF;
  }

  static String? _pendingCustomPayload;
  static void Function(String payload)? onCustomPayload;

  static String? takePendingCustomPayload() {
    final p = _pendingCustomPayload;
    _pendingCustomPayload = null;
    return p;
  }

  void _navigateFromPayload(GlobalKey<NavigatorState> navigatorKey, String? payload) {
    if (payload == null || payload.isEmpty) return;
    if (payload == 'daily_brief' || payload.startsWith('time_')) {
      if (onCustomPayload != null) {
        onCustomPayload!(payload);
      } else {
        _pendingCustomPayload = payload;
      }
      return;
    }
    if (payload.startsWith('wathaiqi:')) {
      final docId = payload.substring('wathaiqi:'.length);
      if (docId.isEmpty) return;
      navigatorKey.currentState?.pushNamed(
        AppRoutes.wathaiqiDocumentDetails,
        arguments: {'documentId': docId},
      );
      return;
    }
    navigatorKey.currentState?.pushNamed(
      AppRoutes.treatmentDetails,
      arguments: {'treatmentId': payload},
    );
  }

  Future<void> init(GlobalKey<NavigatorState> navigatorKey) async {
    tz.initializeTimeZones();

    const AndroidInitializationSettings initializationSettingsAndroid = AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
    );

    await flutterLocalNotificationsPlugin.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        _navigateFromPayload(navigatorKey, response.payload);
      },
    );

    final androidPlugin = flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      await androidPlugin.requestNotificationsPermission();
      await androidPlugin.requestExactAlarmsPermission();
      await androidPlugin.requestFullScreenIntentPermission();

      // Clear stale channels & alarms when migrating to native USAGE_ALARM audio playback
      final prefs = await SharedPreferences.getInstance();
      const migrationKey = 'notifications_migrated_v7';
      if (prefs.getBool(migrationKey) != true) {
        await flutterLocalNotificationsPlugin.cancelAll();
        await _cancelAllNativeAlarms();
        for (final sound in AppNotificationSounds.sounds) {
          await androidPlugin.deleteNotificationChannel(channelId: 'treatment_alarm_v3_${sound.id}');
          await androidPlugin.deleteNotificationChannel(channelId: 'treatment_alarm_v4_${sound.id}');
          await androidPlugin.deleteNotificationChannel(channelId: 'treatment_alarm_v5_${sound.id}');
        }
        await prefs.setBool(migrationKey, true);
      }

      // Pre-create alarm notification channels (visual + vibration only;
      // alarm audio plays via native MediaPlayer with USAGE_ALARM so OneUI/OEM
      // vibrate/silent modes never mute it, and normal mode never double-plays).
      for (final sound in AppNotificationSounds.sounds) {
        await _createAlarmChannel(androidPlugin, sound.id);
      }
    }

    final details = await flutterLocalNotificationsPlugin.getNotificationAppLaunchDetails();
    if (details != null && details.didNotificationLaunchApp && details.notificationResponse?.payload != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _navigateFromPayload(navigatorKey, details.notificationResponse!.payload);
      });
    }
  }

  Future<void> _cancelAllNativeAlarms() async {
    if (!_isAndroid) return;
    try {
      await _alarmChannel.invokeMethod('cancelAllAlarms');
    } catch (_) {}
  }

  Future<void> _createAlarmChannel(AndroidFlutterLocalNotificationsPlugin androidPlugin, String soundId) async {
    final soundTitle = AppNotificationSounds.getById(soundId).title;
    final channel = AndroidNotificationChannel(
      getChannelId(soundId),
      'تنبيهات علاج ($soundTitle)',
      description: 'تنبيهات مجدولة لمواعيد العلاج والأدوية والوثائق',
      importance: Importance.max,
      playSound: false,
      enableVibration: true,
      vibrationPattern: Int64List.fromList([0, 250, 200, 250]),
      bypassDnd: true,
    );
    await androidPlugin.createNotificationChannel(channel);
  }

  AndroidNotificationDetails _buildAndroidDetails(String soundId, String title) {
    final soundTitle = AppNotificationSounds.getById(soundId).title;
    return AndroidNotificationDetails(
      getChannelId(soundId),
      'تنبيهات علاج ($soundTitle)',
      channelDescription: 'تنبيهات مجدولة لمواعيد العلاج والأدوية والوثائق',
      importance: Importance.max,
      priority: Priority.max,
      playSound: false,
      category: AndroidNotificationCategory.alarm,
      channelBypassDnd: true,
      enableVibration: true,
      vibrationPattern: Int64List.fromList([0, 250, 200, 250]),
      fullScreenIntent: true,
      visibility: NotificationVisibility.public,
      ticker: title,
    );
  }

  Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    required String payload,
    String? sound,
  }) async {
    final tz.TZDateTime tzDate = tz.TZDateTime.from(scheduledDate, tz.local);

    if (tzDate.isBefore(tz.TZDateTime.now(tz.local))) {
      return;
    }

    final soundId = sound ?? 'tone_01';
    final androidPlugin = flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      await _createAlarmChannel(androidPlugin, soundId);
    }

    final platformChannelSpecifics = NotificationDetails(
      android: _buildAndroidDetails(soundId, title),
    );

    final safeId = id & 0x7FFFFFFF;

    await flutterLocalNotificationsPlugin.zonedSchedule(
      id: safeId,
      title: title,
      body: body,
      scheduledDate: tzDate,
      notificationDetails: platformChannelSpecifics,
      androidScheduleMode: AndroidScheduleMode.alarmClock,
      payload: payload,
    );

    if (_isAndroid) {
      try {
        await _alarmChannel.invokeMethod('scheduleAlarm', {
          'id': safeId,
          'triggerAtMillis': tzDate.millisecondsSinceEpoch,
          'soundId': soundId,
        });
      } catch (_) {}
    }
  }

  Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    required String payload,
    String? sound,
  }) async {
    final soundId = sound ?? 'tone_01';
    final androidPlugin = flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      await _createAlarmChannel(androidPlugin, soundId);
    }

    final platformChannelSpecifics = NotificationDetails(
      android: _buildAndroidDetails(soundId, title),
    );

    final safeId = id & 0x7FFFFFFF;

    await flutterLocalNotificationsPlugin.show(
      id: safeId,
      title: title,
      body: body,
      notificationDetails: platformChannelSpecifics,
      payload: payload,
    );

    if (_isAndroid) {
      try {
        await _alarmChannel.invokeMethod('playTestAlarm', {
          'soundId': soundId,
        });
      } catch (_) {}
    }
  }

  Future<void> cancelNotification(int id) async {
    final safeId = id & 0x7FFFFFFF;
    await flutterLocalNotificationsPlugin.cancel(id: safeId);
    if (_isAndroid) {
      try {
        await _alarmChannel.invokeMethod('cancelAlarm', {
          'id': safeId,
        });
      } catch (_) {}
    }
  }

  static Future<Map<String, int>?> getAlarmVolumeInfo() async {
    if (!_isAndroid) return null;
    try {
      final raw = await _alarmChannel.invokeMethod<Map<dynamic, dynamic>>('getAlarmVolumeInfo');
      if (raw == null) return null;
      return {
        'alarmVolume': (raw['alarmVolume'] as num?)?.toInt() ?? 0,
        'maxAlarmVolume': (raw['maxAlarmVolume'] as num?)?.toInt() ?? 0,
        'ringerMode': (raw['ringerMode'] as num?)?.toInt() ?? 2,
      };
    } catch (_) {
      return null;
    }
  }

  static Future<void> scheduleTestNotificationIn5Seconds({required String sound}) async {
    final triggerTime = DateTime.now().add(const Duration(seconds: 5));
    await _instance.scheduleNotification(
      id: 9999001,
      title: 'اختبار صوت منبّه مُنظّم 🔔',
      body: 'إذا سمعت النغمة الآن وهاتفك على الهزاز، فإن المنبّهات تعمل بنجاح!',
      scheduledDate: triggerTime,
      payload: 'daily_brief',
      sound: sound,
    );
  }

  Future<List<PendingNotificationRequest>> getPendingNotifications() async {
    return flutterLocalNotificationsPlugin.pendingNotificationRequests();
  }
}
