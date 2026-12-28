import '../../features/patients/domain/entities/patient.dart';
import '../../features/treatment_plans/domain/entities/treatment_plan.dart';
import '../../features/treatments/domain/entities/treatment.dart';
import 'patient_mapper.dart';
import 'treatment_mapper.dart';
import 'treatment_plan_mapper.dart';

/// Version of the backup file format. Bump only when the shape of the JSON
/// changes in a way older app versions cannot read.
const int currentBackupVersion = 1;

/// A full snapshot of every user record in the app.
///
/// The snapshot is intentionally self-describing (version + exportedAt) so an
/// import can validate the file before touching the database.
class BackupSnapshot {
  final int version;
  final DateTime exportedAt;
  final List<Patient> patients;
  final List<TreatmentPlan> plans;
  final List<Treatment> treatments;
  final Map<String, dynamic>? workspaceData;

  BackupSnapshot({
    required this.version,
    required this.exportedAt,
    required this.patients,
    required this.plans,
    required this.treatments,
    this.workspaceData,
  });

  int get totalRecords => patients.length + plans.length + treatments.length;

  int get workspaceRecordCount {
    final data = workspaceData;
    if (data == null) return 0;
    int count = 0;
    for (final key in const [
      'wathaiqiDocuments',
      'pharmacyDrugs',
      'pharmacyDispenses',
      'pharmacyRepDrops',
      'timeTasks',
      'timeFocusStats',
      'merchantProducts',
      'merchantParties',
      'merchantInvoices',
      'merchantExpenses',
    ]) {
      final list = data[key];
      if (list is List) count += list.length;
    }
    return count;
  }

  int get totalAllRecords => totalRecords + workspaceRecordCount;

  Map<String, dynamic> toJson() {
    return {
      'version': version,
      'exportedAt': exportedAt.toIso8601String(),
      'patients': patients.map(PatientMapper.toMap).toList(),
      'treatmentPlans': plans.map(TreatmentPlanMapper.toMap).toList(),
      'treatments': treatments.map(TreatmentMapper.toMap).toList(),
      if (workspaceData != null && workspaceData!.isNotEmpty)
        'workspaceData': workspaceData,
    };
  }

  /// Parses a snapshot, throwing a [BackupFormatException] when the payload is
  /// not a valid backup file.
  static BackupSnapshot fromJson(Map<String, dynamic> json) {
    if (!json.containsKey('version') ||
        !json.containsKey('patients') ||
        !json.containsKey('treatmentPlans') ||
        !json.containsKey('treatments')) {
      throw const BackupFormatException('الملف ليس نسخة احتياطية صالحة.');
    }

    final version = json['version'];
    if (version is! int) {
      throw const BackupFormatException('إصدار النسخة الاحتياطية غير صالح.');
    }
    if (version > currentBackupVersion) {
      throw BackupFormatException(
        'النسخة الاحتياطية من إصدار أحدث ($version). يرجى تحديث التطبيق.',
      );
    }

    final exportedAtRaw = json['exportedAt'];
    DateTime exportedAt;
    if (exportedAtRaw is String) {
      exportedAt = DateTime.tryParse(exportedAtRaw) ?? DateTime.now();
    } else {
      exportedAt = DateTime.now();
    }

    try {
      final patients = (json['patients'] as List)
          .whereType<Map<String, dynamic>>()
          .map(PatientMapper.fromMap)
          .toList();
      final plans = (json['treatmentPlans'] as List)
          .whereType<Map<String, dynamic>>()
          .map(TreatmentPlanMapper.fromMap)
          .toList();
      final treatments = (json['treatments'] as List)
          .whereType<Map<String, dynamic>>()
          .map(TreatmentMapper.fromMap)
          .toList();
      final rawWorkspace = json['workspaceData'];
      final Map<String, dynamic>? workspaceData = rawWorkspace is Map
          ? Map<String, dynamic>.from(rawWorkspace)
          : null;

      return BackupSnapshot(
        version: version,
        exportedAt: exportedAt,
        patients: patients,
        plans: plans,
        treatments: treatments,
        workspaceData: workspaceData,
      );
    } catch (e) {
      throw const BackupFormatException('تعذر قراءة محتوى النسخة الاحتياطية.');
    }
  }
}

/// Thrown when a backup file cannot be parsed or is not a backup at all.
class BackupFormatException implements Exception {
  final String message;
  const BackupFormatException(this.message);

  @override
  String toString() => message;
}
