import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../data/models/backup_snapshot.dart';
import '../../features/patients/domain/entities/patient.dart';
import '../../features/patients/domain/repositories/patient_repository.dart';
import '../../features/treatment_plans/domain/entities/treatment_plan.dart';
import '../../features/treatment_plans/domain/repositories/treatment_plan_repository.dart';
import '../../features/treatments/domain/entities/treatment.dart';
import '../../features/treatments/domain/repositories/treatment_repository.dart';

/// How an imported snapshot is applied on top of the existing database.
enum BackupImportMode {
  /// Adds records that do not exist yet and updates existing ones.
  /// Nothing is deleted.
  merge,

  /// Deletes every current record first, then inserts the snapshot.
  replace,
}

/// Result of an import, used to report to the user.
class BackupImportResult {
  final int patients;
  final int plans;
  final int treatments;
  final BackupImportMode mode;

  BackupImportResult({
    required this.patients,
    required this.plans,
    required this.treatments,
    required this.mode,
  });

  int get total => patients + plans + treatments;
}

/// Exports and imports the whole dataset as a JSON file.
///
/// Also keeps a rolling set of automatic snapshots inside the app's private
/// documents directory so data survives accidental edits.
class BackupService {
  final PatientRepository _patientRepository;
  final TreatmentPlanRepository _planRepository;
  final TreatmentRepository _treatmentRepository;

  /// Number of automatic snapshots kept on disk.
  static const int maxAutoSnapshots = 5;
  static const String _autoBackupDirName = 'auto_backups';

  BackupService(
    this._patientRepository,
    this._planRepository,
    this._treatmentRepository,
  );

  /// Imports a snapshot from an external file picked by the user.
  Future<BackupImportResult> importFromFile(
    File file, {
    BackupImportMode mode = BackupImportMode.merge,
  }) async {
    final content = await file.readAsString();
    final snapshot = decodeSnapshot(content);
    return importSnapshot(snapshot, mode: mode);
  }

  /// Imports a snapshot from a raw JSON string.
  Future<BackupImportResult> importFromString(
    String content, {
    BackupImportMode mode = BackupImportMode.merge,
  }) async {
    final snapshot = decodeSnapshot(content);
    return importSnapshot(snapshot, mode: mode);
  }

  /// Reads every record and builds a snapshot.
  Future<BackupSnapshot> createSnapshot() async {
    final patients = await _patientRepository.getAllPatients();
    final plans = await _planRepository.getAllPlans();
    final treatments = await _treatmentRepository.getAllTreatments();

    return BackupSnapshot(
      version: currentBackupVersion,
      exportedAt: DateTime.now(),
      patients: patients,
      plans: plans,
      treatments: treatments,
    );
  }

  /// Serializes a snapshot to a pretty-printed JSON string.
  String encodeSnapshot(BackupSnapshot snapshot) {
    return const JsonEncoder.withIndent('  ').convert(snapshot.toJson());
  }

  /// Parses a JSON string into a snapshot, validating its shape first.
  BackupSnapshot decodeSnapshot(String content) {
    final decoded = jsonDecode(content);
    if (decoded is! Map<String, dynamic>) {
      throw const BackupFormatException('الملف ليس نسخة احتياطية صالحة.');
    }
    return BackupSnapshot.fromJson(decoded);
  }

  /// Writes a snapshot to the app's documents directory and returns the file.
  Future<File> writeSnapshotToFile(BackupSnapshot snapshot, {String? fileName}) async {
    final dir = await _backupDirectory();
    final name = fileName ?? _snapshotFileName(snapshot.exportedAt);
    final file = File(p.join(dir.path, name));
    await file.writeAsString(encodeSnapshot(snapshot), flush: true);
    return file;
  }

  /// Applies a snapshot to the database.
  ///
  /// Referential integrity is preserved by inserting parents before children
  /// (patients -> plans -> treatments). In [BackupImportMode.replace] mode the
  /// deletion happens in the reverse order.
  Future<BackupImportResult> importSnapshot(
    BackupSnapshot snapshot, {
    BackupImportMode mode = BackupImportMode.merge,
  }) async {
    if (mode == BackupImportMode.replace) {
      await _deleteAll();
    }

    for (final patient in snapshot.patients) {
      await _upsertPatient(patient);
    }
    for (final plan in snapshot.plans) {
      await _upsertPlan(plan);
    }
    for (final treatment in snapshot.treatments) {
      await _upsertTreatment(treatment);
    }

    return BackupImportResult(
      patients: snapshot.patients.length,
      plans: snapshot.plans.length,
      treatments: snapshot.treatments.length,
      mode: mode,
    );
  }

  /// Creates an automatic snapshot and prunes older ones.
  ///
  /// Returns the written file, or null when the platform has no documents
  /// directory (for example during some tests).
  Future<File?> createAutoSnapshot() async {
    try {
      final snapshot = await createSnapshot();
      final file = await writeSnapshotToFile(snapshot);
      await _pruneAutoSnapshots();
      return file;
    } catch (e) {
      return null;
    }
  }

  /// Lists automatic snapshots, newest first.
  Future<List<File>> listAutoSnapshots() async {
    try {
      final dir = await _backupDirectory();
      if (!await dir.exists()) return [];

      final files = dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList();

      files.sort((a, b) => b.path.compareTo(a.path));
      return files;
    } catch (e) {
      return [];
    }
  }

  Future<void> _deleteAll() async {
    final treatments = await _treatmentRepository.getAllTreatments();
    for (final t in treatments) {
      await _treatmentRepository.deleteTreatment(t.id);
    }

    final plans = await _planRepository.getAllPlans();
    for (final plan in plans) {
      await _planRepository.deletePlan(plan.id);
    }

    final patients = await _patientRepository.getAllPatients();
    for (final patient in patients) {
      await _patientRepository.deletePatient(patient.id);
    }
  }

  Future<void> _upsertPatient(Patient patient) async {
    final existing = await _patientRepository.getPatientById(patient.id);
    if (existing == null) {
      await _patientRepository.createPatient(patient);
    } else {
      await _patientRepository.updatePatient(patient);
    }
  }

  Future<void> _upsertPlan(TreatmentPlan plan) async {
    final existing = await _planRepository.getPlanById(plan.id);
    if (existing == null) {
      await _planRepository.createPlan(plan);
    } else {
      await _planRepository.updatePlan(plan);
    }
  }

  Future<void> _upsertTreatment(Treatment treatment) async {
    final existing = await _treatmentRepository.getTreatmentById(treatment.id);
    if (existing == null) {
      await _treatmentRepository.createTreatment(treatment);
    } else {
      await _treatmentRepository.updateTreatment(treatment);
    }
  }

  Future<Directory> _backupDirectory() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, _autoBackupDirName));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  String _snapshotFileName(DateTime date) {
    String two(int v) => v.toString().padLeft(2, '0');
    return 'aheeapp_backup_${date.year}${two(date.month)}${two(date.day)}'
        '_${two(date.hour)}${two(date.minute)}${two(date.second)}.json';
  }

  Future<void> _pruneAutoSnapshots() async {
    final files = await listAutoSnapshots();
    if (files.length <= maxAutoSnapshots) return;

    for (final file in files.skip(maxAutoSnapshots)) {
      try {
        await file.delete();
      } catch (e) {
        // Ignore individual delete failures; pruning is best effort.
      }
    }
  }
}
