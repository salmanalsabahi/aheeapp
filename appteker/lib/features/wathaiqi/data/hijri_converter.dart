import 'package:aheeapp/features/wathaiqi/data/wathaiqi_presets.dart';
import 'package:aheeapp/features/wathaiqi/domain/entities/wathaiqi_document.dart';

const List<String> hijriMonthNames = [
  'محرم',
  'صفر',
  'ربيع الأول',
  'ربيع الآخر',
  'جمادى الأولى',
  'جمادى الآخرة',
  'رجب',
  'شعبان',
  'رمضان',
  'شوال',
  'ذو القعدة',
  'ذو الحجة',
];

const List<String> arabicWeekdaysShort = [
  'أحد',
  'إثنين',
  'ثلاثاء',
  'أربعاء',
  'خميس',
  'جمعة',
  'سبت',
];

class HijriDateParts {
  final int year;
  final int month;
  final int day;

  const HijriDateParts({
    required this.year,
    required this.month,
    required this.day,
  });

  String get monthName =>
      hijriMonthNames[(month - 1).clamp(0, hijriMonthNames.length - 1)];

  String formatArabic() => '$day $monthName $year هـ';

  String get formattedArabic => formatArabic();
}

/// Converts a Gregorian DateTime to Hijri (Tabular Islamic / Kuwaiti algorithm)
/// offline in pure Dart.
HijriDateParts gregorianToHijri(DateTime date) {
  final int d = date.day;
  final int m = date.month;
  final int y = date.year;

  final int jd = ((1461 * (y + 4800 + ((m - 14) ~/ 12))) ~/ 4) +
      ((367 * (m - 2 - 12 * ((m - 14) ~/ 12))) ~/ 12) -
      ((3 * ((y + 4900 + ((m - 14) ~/ 12)) ~/ 100)) ~/ 4) +
      d -
      32075;

  int l = jd - 1948440 + 10632;
  final int n = (l - 1) ~/ 10631;
  l = l - 10631 * n + 354;
  final int j = ((10985 - l) ~/ 5316) * ((50 * l) ~/ 17719) +
      (l ~/ 5670) * ((43 * l) ~/ 15238);
  l = l -
      ((30 - j) ~/ 15) * ((17719 * j) ~/ 50) -
      (j ~/ 16) * ((15238 * j) ~/ 43) +
      29;
  final int hMonth = (24 * l) ~/ 709;
  final int hDay = l - (709 * hMonth) ~/ 24;
  final int hYear = 30 * n + j - 30;

  return HijriDateParts(year: hYear, month: hMonth, day: hDay);
}

/// Converts a Hijri year/month/day to Gregorian DateTime.
DateTime hijriToGregorian(int hYear, int hMonth, int hDay) {
  final int jd = ((11 * hYear + 3) ~/ 30) +
      354 * hYear +
      30 * hMonth -
      ((hMonth - 1) ~/ 2) +
      hDay +
      1948440 -
      385;

  int l = jd + 68569;
  final int n = (4 * l) ~/ 146097;
  l = l - ((146097 * n + 3) ~/ 4);
  final int i = (4000 * (l + 1)) ~/ 1461001;
  l = l - ((1461 * i) ~/ 4) + 31;
  final int j = (80 * l) ~/ 2447;
  final int day = l - ((2447 * j) ~/ 80);
  l = j ~/ 11;
  final int month = j + 2 - 12 * l;
  final int year = 100 * (n - 49) + i + l;

  return DateTime(year, month, day);
}

String formatHijriMonthSpan(int year, int month) {
  final first = gregorianToHijri(DateTime(year, month, 1));
  final last = gregorianToHijri(DateTime(year, month + 1, 0));

  if (first.year == last.year && first.month == last.month) {
    return '${first.monthName} ${first.year} هـ';
  }
  if (first.year == last.year) {
    return '${first.monthName} — ${last.monthName} ${first.year} هـ';
  }
  return '${first.monthName} ${first.year} — ${last.monthName} ${last.year} هـ';
}

String _escapeICS(String input) {
  return input
      .replaceAll('\\', '\\\\')
      .replaceAll('\n', '\\n')
      .replaceAll(',', '\\,')
      .replaceAll(';', '\\;');
}

/// Generates a standard RFC 5545 .ics calendar file compatible with
/// Android Calendar, Apple Calendar, Google Calendar, and Outlook.
String generateWathaiqiICS(
  List<WathaiqiDocument> documents,
  String currencyCode, {
  bool includeHijri = true,
  int defaultHour = 9,
  int defaultMinute = 0,
}) {
  final lines = <String>[
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//Wathaiqi Flutter//Document Tracker//AR',
    'CALSCALE:GREGORIAN',
    'METHOD:PUBLISH',
    'X-WR-CALNAME:تذكيرات وثائقي',
  ];

  final nowUtc = DateTime.now().toUtc();
  final dtStamp =
      '${nowUtc.year}${nowUtc.month.toString().padLeft(2, '0')}${nowUtc.day.toString().padLeft(2, '0')}T'
      '${nowUtc.hour.toString().padLeft(2, '0')}${nowUtc.minute.toString().padLeft(2, '0')}${nowUtc.second.toString().padLeft(2, '0')}Z';

  for (final doc in documents) {
    final hour = doc.hasCustomReminderTime ? doc.reminderHour : defaultHour;
    final minute =
        doc.hasCustomReminderTime ? doc.reminderMinute : defaultMinute;
    final start = DateTime(
      doc.expiryDate.year,
      doc.expiryDate.month,
      doc.expiryDate.day,
      hour,
      minute,
    );
    final end = start.add(const Duration(minutes: 30));
    String fmtDateTime(DateTime d) =>
        '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}T'
        '${d.hour.toString().padLeft(2, '0')}${d.minute.toString().padLeft(2, '0')}00';

    final dtStart = fmtDateTime(start);
    final dtEnd = fmtDateTime(end);

    final descParts = <String>[
      'الفئة: ${doc.categoryDisplayLabel}',
      'المالك: ${doc.holder}',
    ];
    if (doc.documentNumber != null && doc.documentNumber!.trim().isNotEmpty) {
      descParts.add('الرقم المرجعي: ${doc.documentNumber}');
    }
    if (doc.issuer != null && doc.issuer!.trim().isNotEmpty) {
      descParts.add('الجهة: ${doc.issuer}');
    }
    if (includeHijri) {
      descParts.add(
        'التاريخ الهجري: ${gregorianToHijri(doc.expiryDate).formatArabic()}',
      );
    }
    if (doc.estimatedCost > 0) {
      descParts.add(
        'التكلفة التقديرية: ${formatWathaiqiCurrency(doc.estimatedCost, currencyCode)}',
      );
    }
    if (doc.latePenalty > 0) {
      descParts.add(
        'غرامة التأخير: ${formatWathaiqiCurrency(doc.latePenalty, currencyCode)}',
      );
    }
    if (doc.renewalUrl != null && doc.renewalUrl!.trim().isNotEmpty) {
      descParts.add('الرابط: ${doc.renewalUrl}');
    }
    if (doc.notes != null && doc.notes!.trim().isNotEmpty) {
      descParts.add('ملاحظات: ${doc.notes}');
    }

    final rrule = switch (doc.recurrence) {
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

    final alarms = <int>{doc.reminderDays, 7, 1}
      ..removeWhere((d) => d <= 0);

    lines.add('BEGIN:VEVENT');
    lines.add('UID:wathaiqi-${doc.id}@aheeapp.local');
    lines.add('DTSTAMP:$dtStamp');
    lines.add('DTSTART:$dtStart');
    lines.add('DTEND:$dtEnd');
    if (rrule != null) lines.add('RRULE:$rrule');
    lines.add('SUMMARY:${_escapeICS('${doc.title} (${doc.holder})')}');
    lines.add('DESCRIPTION:${_escapeICS(descParts.join('\n'))}');

    // On-time reminder alarm
    lines.add('BEGIN:VALARM');
    lines.add('ACTION:DISPLAY');
    lines.add('TRIGGER:PT0M');
    lines.add('DESCRIPTION:${_escapeICS('حان موعد: ${doc.title}')}');
    lines.add('END:VALARM');

    for (final days in alarms) {
      lines.add('BEGIN:VALARM');
      lines.add('ACTION:DISPLAY');
      lines.add('TRIGGER:-P${days}D');
      lines.add(
        'DESCRIPTION:${_escapeICS('تذكير قبل $days يوماً: ${doc.title}')}',
      );
      lines.add('END:VALARM');
    }

    lines.add('END:VEVENT');
  }

  lines.add('END:VCALENDAR');
  return lines.join('\r\n');
}
