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

class AiPriorityItem {
  final String workspace;
  final String title;
  final String reason;

  const AiPriorityItem({
    required this.workspace,
    required this.title,
    required this.reason,
  });

  factory AiPriorityItem.fromJson(Map<String, dynamic> json) {
    return AiPriorityItem(
      workspace: (json['workspace'] as String?)?.trim() ?? '',
      title: (json['title'] as String?)?.trim() ?? '',
      reason: (json['reason'] as String?)?.trim() ?? '',
    );
  }
}

class AiDailyBrief {
  final String headline;
  final List<AiPriorityItem> topPriorities;
  final String focusTip;

  const AiDailyBrief({
    required this.headline,
    required this.topPriorities,
    required this.focusTip,
  });

  factory AiDailyBrief.fromJson(Map<String, dynamic> json) {
    final list = (json['topPriorities'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((m) => AiPriorityItem.fromJson(Map<String, dynamic>.from(m)))
        .where((item) => item.title.isNotEmpty)
        .toList();
    return AiDailyBrief(
      headline: (json['headline'] as String?)?.trim() ?? '',
      topPriorities: list,
      focusTip: (json['focusTip'] as String?)?.trim() ?? '',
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

  Future<AiDailyBrief> generateDailyBrief({
    required String userName,
    required List<Map<String, dynamic>> docsDue,
    required List<Map<String, dynamic>> pendingTasks,
    required List<Map<String, dynamic>> clinicAlerts,
    required List<Map<String, dynamic>> pharmacyAlerts,
    List<Map<String, dynamic>> merchantAlerts = const [],
  }) async {
    final now = DateTime.now();
    final todayIso =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final json = await _postJson('/api/daily-brief', {
      'userName': userName,
      'todayIso': todayIso,
      'docsDue': docsDue,
      'pendingTasks': pendingTasks,
      'clinicAlerts': clinicAlerts,
      'pharmacyAlerts': pharmacyAlerts,
      'merchantAlerts': merchantAlerts,
    });
    return AiDailyBrief.fromJson(json);
  }

  Future<AiDrugInteractionReport> checkDrugInteractions({
    required List<Map<String, String>> medications,
    String patientContext = '',
  }) async {
    final json = await _postJson('/api/drug-interactions', {
      'medications': medications,
      if (patientContext.trim().isNotEmpty)
        'patientContext': patientContext.trim(),
    });
    return AiDrugInteractionReport.fromJson(json);
  }
}

class AiDrugInteractionAlert {
  final String pair;
  final String severity;
  final String advice;

  const AiDrugInteractionAlert({
    required this.pair,
    required this.severity,
    required this.advice,
  });

  factory AiDrugInteractionAlert.fromJson(Map<String, dynamic> json) {
    return AiDrugInteractionAlert(
      pair: (json['pair'] as String?)?.trim() ?? '',
      severity: (json['severity'] as String?)?.trim() ?? '',
      advice: (json['advice'] as String?)?.trim() ?? '',
    );
  }
}

class AiDrugInteractionReport {
  final String riskLevel; // none | low | moderate | high
  final String summary;
  final List<AiDrugInteractionAlert> alerts;
  final String recommendation;

  const AiDrugInteractionReport({
    required this.riskLevel,
    required this.summary,
    required this.alerts,
    required this.recommendation,
  });

  factory AiDrugInteractionReport.fromJson(Map<String, dynamic> json) {
    final rawAlerts = (json['alerts'] as List?) ?? const [];
    return AiDrugInteractionReport(
      riskLevel: (json['riskLevel'] as String?)?.trim() ?? 'low',
      summary: (json['summary'] as String?)?.trim() ?? '',
      alerts: rawAlerts
          .whereType<Map>()
          .map(
            (e) =>
                AiDrugInteractionAlert.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList(),
      recommendation: (json['recommendation'] as String?)?.trim() ?? '',
    );
  }
}
