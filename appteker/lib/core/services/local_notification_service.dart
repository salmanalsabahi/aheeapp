import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../../../app/routes.dart';
import '../constants/notification_sounds.dart';

class LocalNotificationService {
  static final LocalNotificationService _instance = LocalNotificationService._internal();
  factory LocalNotificationService() => _instance;
  LocalNotificationService._internal();

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

  static const String channelPrefix = 'treatment_alarm_v5';

  static String getChannelId(String soundId) => '${channelPrefix}_$soundId';

  Future<void> init(GlobalKey<NavigatorState> navigatorKey) async {
    tz.initializeTimeZones();

    const AndroidInitializationSettings initializationSettingsAndroid = AndroidInitializationSettings('@mipmap/ic_launcher');
    
    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
    );

    await flutterLocalNotificationsPlugin.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        if (response.payload != null) {
          navigatorKey.currentState?.pushNamed(
            AppRoutes.treatmentDetails,
            arguments: {'treatmentId': response.payload},
          );
        }
      },
    );

    final androidPlugin = flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      await androidPlugin.requestNotificationsPermission();
      await androidPlugin.requestExactAlarmsPermission();
      await androidPlugin.requestFullScreenIntentPermission();

      // On first run after channel upgrade, cancel all stale notifications
      // that were scheduled on old channel IDs to prevent duplicates.
      final prefs = await SharedPreferences.getInstance();
      const migrationKey = 'notifications_migrated_v5';
      if (prefs.getBool(migrationKey) != true) {
        await flutterLocalNotificationsPlugin.cancelAll();
        for (final sound in AppNotificationSounds.sounds) {
          await androidPlugin.deleteNotificationChannel(channelId: 'treatment_alarm_v3_${sound.id}');
          await androidPlugin.deleteNotificationChannel(channelId: 'treatment_alarm_v4_${sound.id}');
        }
        await prefs.setBool(migrationKey, true);
      }

      // Pre-create alarm channels for all sounds so Android registers high priority & DND bypass
      for (final sound in AppNotificationSounds.sounds) {
        await _createAlarmChannel(androidPlugin, sound.id);
      }
    }

    final details = await flutterLocalNotificationsPlugin.getNotificationAppLaunchDetails();
    if (details != null && details.didNotificationLaunchApp && details.notificationResponse?.payload != null) {
      // Delay to ensure navigator is mounted
      WidgetsBinding.instance.addPostFrameCallback((_) {
        navigatorKey.currentState?.pushNamed(
          AppRoutes.treatmentDetails,
          arguments: {'treatmentId': details.notificationResponse!.payload},
        );
      });
    }
  }

  Future<void> _createAlarmChannel(AndroidFlutterLocalNotificationsPlugin androidPlugin, String soundId) async {
    final soundTitle = AppNotificationSounds.getById(soundId).title;
    final channel = AndroidNotificationChannel(
      getChannelId(soundId),
      'تنبيهات علاج ($soundTitle)',
      description: 'تنبيهات صوتية لمواعيد العلاج تخترق الصامت والاهتزاز',
      importance: Importance.max,
      playSound: true,
      sound: RawResourceAndroidNotificationSound(soundId),
      audioAttributesUsage: AudioAttributesUsage.alarm,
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
      channelDescription: 'تنبيهات صوتية لمواعيد العلاج تخترق الصامت والاهتزاز',
      importance: Importance.max,
      priority: Priority.max,
      playSound: true,
      sound: RawResourceAndroidNotificationSound(soundId),
      audioAttributesUsage: AudioAttributesUsage.alarm,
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
  }

  Future<void> cancelNotification(int id) async {
    await flutterLocalNotificationsPlugin.cancel(id: id);
  }
}
