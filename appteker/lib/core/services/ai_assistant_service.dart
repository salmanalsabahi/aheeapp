import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'package:aheeapp/features/wathaiqi/domain/entities/wathaiqi_document.dart';

class AiAssistantException implements Exception {
  final String message;
  const AiAssistantException(this.message);

  @override
  String toString() => message;
}

class AiParsedDocument {
  final String title;
  final WathaiqiCategory category;
  final String holder;
  final String issuer;
  final String documentNumber;
  final DateTime? expiryDate;
  final String reminderTime;
  final double estimatedCost;
  final WathaiqiRecurrence recurrence;
  final int reminderDays;
  final String notes;
  final List<String> checklist;

  const AiParsedDocument({
    required this.title,
    required this.category,
    required this.holder,
    required this.issuer,
    required this.documentNumber,
    this.expiryDate,
    required this.reminderTime,
    required this.estimatedCost,
    required this.recurrence,
    required this.reminderDays,
    required this.notes,
    required this.checklist,
  });

  factory AiParsedDocument.fromJson(Map<String, dynamic> json) {
    final rawExpiry = (json['expiryDate'] as String?)?.trim() ?? '';
    DateTime? parsedDate;
    if (rawExpiry.isNotEmpty) {
      parsedDate = DateTime.tryParse(rawExpiry);
    }
    return AiParsedDocument(
      title: (json['title'] as String?)?.trim() ?? '',
      category: WathaiqiCategory.fromString(
        (json['category'] as String?) ?? 'identity',
      ),
      holder: ((json['holder'] as String?)?.trim().isNotEmpty == true)
          ? (json['holder'] as String).trim()
          : 'شخصي',
      issuer: (json['issuer'] as String?)?.trim() ?? '',
      documentNumber: (json['documentNumber'] as String?)?.trim() ?? '',
      expiryDate: parsedDate,
      reminderTime: (json['reminderTime'] as String?)?.trim() ?? '',
      estimatedCost: (json['estimatedCost'] as num?)?.toDouble() ?? 0.0,
      recurrence: WathaiqiRecurrence.fromDbValue(
        (json['recurrence'] as String?) ?? 'yearly',
      ),
      reminderDays: (json['reminderDays'] as num?)?.toInt() ?? 30,
      notes: (json['notes'] as String?)?.trim() ?? '',
      checklist: (json['checklist'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList(),
    );
  }
}

class AiPatientSummary {
  final String clinicalSummary;
  final String nextAction;
  final String patientWhatsAppMessage;

  const AiPatientSummary({
    required this.clinicalSummary,
    required this.nextAction,
    required this.patientWhatsAppMessage,
  });

  factory AiPatientSummary.fromJson(Map<String, dynamic> json) {
    return AiPatientSummary(
      clinicalSummary: (json['clinicalSummary'] as String?)?.trim() ?? '',
      nextAction: (json['nextAction'] as String?)?.trim() ?? '',
      patientWhatsAppMessage:
          (json['patientWhatsAppMessage'] as String?)?.trim() ?? '',
    );
  }
}

class AiAssistantService {
  static const String _baseUrl = String.fromEnvironment(
    'AI_API_BASE_URL',
    defaultValue:
        'https://ais-pre-d3hlzxv5hgaae6cex74rc4-179686310005.europe-west2.run.app',
  );

  Uri _endpoint(String path) => Uri.parse('$_baseUrl$path');

  Future<Map<String, dynamic>> _postJson(
    String path,
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await http
          .post(
            _endpoint(path),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 35));

      final bodyText = utf8.decode(response.bodyBytes).trim();
      Map<String, dynamic>? decoded;
      if (bodyText.isNotEmpty) {
        try {
          final raw = jsonDecode(bodyText);
          if (raw is Map<String, dynamic>) {
            decoded = raw;
          }
        } catch (_) {}
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded == null) {
          throw const AiAssistantException('استجابة غير صالحة من الخادم الذكي.');
        }
        return decoded;
      }

      final serverErr = decoded?['error'] as String?;
      throw AiAssistantException(
        (serverErr != null && serverErr.trim().isNotEmpty)
            ? serverErr.trim()
            : 'تعذر إتمام الطلب الذكي (رمز ${response.statusCode}).',
      );
    } on AiAssistantException {
      rethrow;
    } on TimeoutException {
      throw const AiAssistantException(
        'انتهت مهلة الاتصال بالمساعد الذكي. تحقق من الإنترنت وأعد المحاولة.',
      );
    } catch (_) {
      throw const AiAssistantException(
        'تعذر الاتصال بالمساعد الذكي. تأكد من اتصالك بالإنترنت.',
      );
    }
  }

  Future<AiParsedDocument> scanDocumentImage({
    required Uint8List imageBytes,
    required String mimeType,
  }) async {
    final json = await _postJson('/api/scan-document', {
      'imageBase64': base64Encode(imageBytes),
      'mimeType': mimeType,
    });
    return AiParsedDocument.fromJson(json);
  }

  Future<AiParsedDocument> parseNaturalReminder(String sentence) async {
    final now = DateTime.now();
    final todayIso =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final json = await _postJson('/api/parse-reminder', {
      'text': sentence.trim(),
      'todayIso': todayIso,
    });
    return AiParsedDocument.fromJson(json);
  }

  Future<AiPatientSummary> summarizePatient({
    required String firstName,
    int? age,
    String? gender,
    required List<Map<String, dynamic>> plans,
    required List<Map<String, dynamic>> treatments,
  }) async {
    final json = await _postJson('/api/patient-summary', {
      'firstName': firstName,
      if (age != null) 'age': age,
      if (gender != null && gender.isNotEmpty) 'gender': gender,
      'plans': plans,
      'treatments': treatments,
    });
    return AiPatientSummary.fromJson(json);
  }
}
