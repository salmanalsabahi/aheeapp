import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:aheeapp/features/wathaiqi/data/hijri_converter.dart';
import 'package:aheeapp/features/wathaiqi/data/wathaiqi_presets.dart';
import 'package:aheeapp/features/wathaiqi/domain/entities/wathaiqi_document.dart';
import 'package:aheeapp/features/wathaiqi/presentation/providers/wathaiqi_provider.dart';

class DeviceCalendarBridge {
  DeviceCalendarBridge._();

  static const MethodChannel _channel =
      MethodChannel('com.example.aheeapp/calendar');

  static bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  static String? _toRRule(WathaiqiRecurrence recurrence) {
    return switch (recurrence) {
      WathaiqiRecurrence.none => null,
      WathaiqiRecurrence.daily => 'FREQ=DAILY',
      WathaiqiRecurrence.weekly => 'FREQ=WEEKLY',
      WathaiqiRecurrence.monthly => 'FREQ=MONTHLY',
      WathaiqiRecurrence.quarterly => 'FREQ=MONTHLY;INTERVAL=3',
      WathaiqiRecurrence.semiannual => 'FREQ=MONTHLY;INTERVAL=6',
      WathaiqiRecurrence.yearly => 'FREQ=YEARLY',
      WathaiqiRecurrence.twoYears => 'FREQ=YEARLY;INTERVAL=2',
      WathaiqiRecurrence.fiveYears => 'FREQ=YEARLY;INTERVAL=5',
      WathaiqiRecurrence.tenYears => 'FREQ=YEARLY;INTERVAL=10',
    };
  }

  /// Opens the device's built-in Calendar app directly.
  static Future<bool> openDeviceCalendar({DateTime? focusDate}) async {
    if (!_isAndroid) return false;
    try {
      final millis = (focusDate ?? DateTime.now()).millisecondsSinceEpoch;
      final ok = await _channel.invokeMethod<bool>(
        'openDeviceCalendar',
        {'timeMillis': millis},
      );
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Launches the device's Calendar "New Event & Reminder" screen pre-filled
  /// with this document/medicine/appointment so the user can save and activate
  /// the calendar reminder directly inside their phone's calendar app.
  static Future<bool> insertEventInDeviceCalendar(
    WathaiqiDocument doc,
    WathaiqiSettings settings,
  ) async {
    final hour =
        doc.hasCustomReminderTime ? doc.reminderHour : settings.alarmHour;
    final minute =
        doc.hasCustomReminderTime ? doc.reminderMinute : settings.alarmMinute;

    final begin = DateTime(
      doc.expiryDate.year,
      doc.expiryDate.month,
      doc.expiryDate.day,
      hour,
      minute,
    );
    final end = begin.add(const Duration(minutes: 30));

    final desc = <String>[
      'الفئة: ${doc.categoryDisplayLabel}',
      'المالك: ${doc.holder}',
    ];
    if (doc.documentNumber != null && doc.documentNumber!.trim().isNotEmpty) {
      desc.add('الرقم المرجعي: ${doc.documentNumber}');
    }
    if (doc.issuer != null && doc.issuer!.trim().isNotEmpty) {
      desc.add('الجهة: ${doc.issuer}');
    }
    if (settings.showHijriDates) {
      desc.add(
        'التاريخ الهجري: ${gregorianToHijri(doc.expiryDate).formatArabic()}',
      );
    }
    if (doc.estimatedCost > 0) {
      desc.add(
        'التكلفة التقديرية: ${formatWathaiqiCurrency(doc.estimatedCost, settings.currency)}',
      );
    }
    if (doc.notes != null && doc.notes!.trim().isNotEmpty) {
      desc.add('ملاحظات: ${doc.notes}');
    }

    if (_isAndroid) {
      try {
        final ok = await _channel.invokeMethod<bool>('insertCalendarEvent', {
          'title': '${doc.title} (${doc.holder})',
          'description': desc.join('\n'),
          'beginMillis': begin.millisecondsSinceEpoch,
          'endMillis': end.millisecondsSinceEpoch,
          'allDay': false,
          'rrule': _toRRule(doc.recurrence),
        });
        if (ok == true) return true;
      } catch (_) {}
    }

    // Fallback: open single-event .ics in Calendar app or share
    return openAllEventsInDeviceCalendar([doc], settings);
  }

  /// Generates an .ics calendar file containing all events & alarms and opens
  /// it directly in the device's Calendar app (falling back to Share sheet).
  static Future<bool> openAllEventsInDeviceCalendar(
    List<WathaiqiDocument> documents,
    WathaiqiSettings settings,
  ) async {
    if (documents.isEmpty) return false;
    final ics = generateWathaiqiICS(
      documents,
      settings.currency,
      includeHijri: settings.showHijriDates,
      defaultHour: settings.alarmHour,
      defaultMinute: settings.alarmMinute,
    );
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/wathaiqi_reminders_${DateTime.now().millisecondsSinceEpoch}.ics',
    );
    await file.writeAsString(ics);

    if (_isAndroid) {
      try {
        final opened = await _channel.invokeMethod<bool>(
          'openIcsInCalendar',
          {'filePath': file.path},
        );
        if (opened == true) return true;
      } catch (_) {}
    }

    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(
            file.path,
            mimeType: 'text/calendar',
            name: 'wathaiqi_reminders.ics',
          ),
        ],
        subject: 'تذكيرات وثائقي لتقويم الجوال (.ics)',
      ),
    );
    return true;
  }

  static Future<void> shareIcsFile(
    List<WathaiqiDocument> documents,
    WathaiqiSettings settings,
  ) async {
    final ics = generateWathaiqiICS(
      documents,
      settings.currency,
      includeHijri: settings.showHijriDates,
      defaultHour: settings.alarmHour,
      defaultMinute: settings.alarmMinute,
    );
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/wathaiqi_reminders_${DateTime.now().millisecondsSinceEpoch}.ics',
    );
    await file.writeAsString(ics);
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(
            file.path,
            mimeType: 'text/calendar',
            name: 'wathaiqi_reminders.ics',
          ),
        ],
        subject: 'تذكيرات وثائقي لتقويم الجوال (.ics)',
      ),
    );
  }
}
