import 'dart:convert';

class RxSharePayload {
  final String title;
  final String dosage;
  final int durationDays;
  final String reminderTime;
  final String sourceLabel;
  final String sourcePhone;
  final String barcode;

  const RxSharePayload({
    required this.title,
    required this.dosage,
    required this.durationDays,
    required this.reminderTime,
    required this.sourceLabel,
    this.sourcePhone = '',
    this.barcode = '',
  });
}

class RxShareCodec {
  static const String prefix = 'WATHAIQI_RX_V1:';
  static final RegExp _tokenRegex = RegExp(r'WATHAIQI_RX_V1:([A-Za-z0-9\-_=]+)');

  static String encode({
    required String title,
    required String dosage,
    required int durationDays,
    String reminderTime = '09:00',
    String sourceLabel = 'العيادة',
    String sourcePhone = '',
    String barcode = '',
  }) {
    final map = <String, dynamic>{
      't': title.trim(),
      'd': dosage.trim(),
      'n': durationDays.clamp(1, 3650),
      'tm': reminderTime.trim().isEmpty ? '09:00' : reminderTime.trim(),
      's': sourceLabel.trim().isEmpty ? 'العيادة' : sourceLabel.trim(),
      if (sourcePhone.trim().isNotEmpty) 'ph': sourcePhone.trim(),
      if (barcode.trim().isNotEmpty) 'bc': barcode.trim(),
    };
    final encoded = base64UrlEncode(utf8.encode(jsonEncode(map)));
    return '$prefix$encoded';
  }

  static String buildShareMessage({
    required String patientName,
    required String drugTitle,
    required String dosage,
    required int durationDays,
    String reminderTime = '09:00',
    String sourceLabel = 'العيادة',
    String sourcePhone = '',
    String barcode = '',
  }) {
    final code = encode(
      title: drugTitle,
      dosage: dosage,
      durationDays: durationDays,
      reminderTime: reminderTime,
      sourceLabel: sourceLabel,
      sourcePhone: sourcePhone,
      barcode: barcode,
    );
    return 'خطة الجرعة الدوائية — $sourceLabel (تطبيق مُنظّم)\n'
        'المريض: $patientName\n'
        'الدواء: $drugTitle\n'
        'الجرعة: $dosage\n'
        'المدة: $durationDays أيام\n\n'
        'لإضافة تنبيه يومي وتذكير إعادة الشراء قبل نفاد الدواء في تطبيق مُنظّم (مساحة وثائقي)، انسخ هذه الرسالة واختر «استيراد وصفة»:\n'
        '$code';
  }

  static RxSharePayload? tryParseFromText(String rawText) {
    final match = _tokenRegex.firstMatch(rawText.trim());
    if (match == null) return null;
    final token = match.group(1);
    if (token == null || token.isEmpty) return null;

    try {
      final padded = base64Url.normalize(token);
      final decodedStr = utf8.decode(base64Url.decode(padded));
      final raw = jsonDecode(decodedStr);
      if (raw is! Map<String, dynamic>) return null;

      final title = (raw['t'] as String?)?.trim() ?? '';
      if (title.isEmpty) return null;

      final dosage = (raw['d'] as String?)?.trim() ?? '';
      final duration = (raw['n'] as num?)?.toInt().clamp(1, 3650) ?? 7;
      final timeRaw = (raw['tm'] as String?)?.trim() ?? '09:00';
      final validTime = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(timeRaw)
          ? timeRaw
          : '09:00';
      final source = (raw['s'] as String?)?.trim() ?? 'العيادة';
      final phone = (raw['ph'] as String?)?.trim() ?? '';
      final barcode = (raw['bc'] as String?)?.trim() ?? '';

      return RxSharePayload(
        title: title,
        dosage: dosage,
        durationDays: duration,
        reminderTime: validTime,
        sourceLabel: source,
        sourcePhone: phone,
        barcode: barcode,
      );
    } catch (_) {
      return null;
    }
  }
}
