import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../data/models/backup_snapshot.dart';
import '../../features/merchant/data/repositories/merchant_repository.dart';
import '../../features/merchant/domain/entities/merchant_models.dart';
import '../../features/patients/domain/entities/patient.dart';
import '../../features/patients/domain/repositories/patient_repository.dart';
import '../../features/pharmacist/data/repositories/pharmacist_repository.dart';
import '../../features/pharmacist/domain/entities/pharmacy_models.dart';
import '../../features/time_management/data/repositories/time_management_repository.dart';
import '../../features/time_management/domain/entities/time_management_models.dart';
import '../../features/treatment_plans/domain/entities/treatment_plan.dart';
import '../../features/treatment_plans/domain/repositories/treatment_plan_repository.dart';
import '../../features/treatments/domain/entities/treatment.dart';
import '../../features/treatments/domain/repositories/treatment_repository.dart';
import '../../features/wathaiqi/data/repositories/wathaiqi_repository.dart';
import '../../features/wathaiqi/domain/entities/wathaiqi_document.dart';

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
  final int workspaceRecords;
  final BackupImportMode mode;

  BackupImportResult({
    required this.patients,
    required this.plans,
    required this.treatments,
    this.workspaceRecords = 0,
    required this.mode,
  });

  int get total => patients + plans + treatments;
  int get totalAll => total + workspaceRecords;
}

/// Exports and imports the whole dataset as a JSON file.
///
/// Also keeps a rolling set of automatic snapshots inside the app's private
/// documents directory so data survives accidental edits.
class BackupService {
  final PatientRepository _patientRepository;
  final TreatmentPlanRepository _planRepository;
  final TreatmentRepository _treatmentRepository;
  final WathaiqiRepository? _wathaiqiRepository;
  final PharmacistRepository? _pharmacistRepository;
  final TimeManagementRepository? _timeManagementRepository;
  final MerchantRepository? _merchantRepository;
  final String? Function()? _activeUserIdReader;

  /// Number of automatic snapshots kept on disk.
  static const int maxAutoSnapshots = 5;
  static const String _autoBackupDirName = 'auto_backups';

  BackupService(
    this._patientRepository,
    this._planRepository,
    this._treatmentRepository, {
    WathaiqiRepository? wathaiqiRepository,
    PharmacistRepository? pharmacistRepository,
    TimeManagementRepository? timeManagementRepository,
    MerchantRepository? merchantRepository,
    String? Function()? activeUserIdReader,
  })  : _wathaiqiRepository = wathaiqiRepository,
        _pharmacistRepository = pharmacistRepository,
        _timeManagementRepository = timeManagementRepository,
        _merchantRepository = merchantRepository,
        _activeUserIdReader = activeUserIdReader;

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

    Map<String, dynamic>? workspaceData;
    final userId = _activeUserIdReader?.call();
    if (userId != null && userId.isNotEmpty) {
      final wathaiqiDocs = _wathaiqiRepository != null
          ? await _wathaiqiRepository.getDocumentsByUser(userId)
          : const <WathaiqiDocument>[];
      final pharmacyDrugs = _pharmacistRepository != null
          ? await _pharmacistRepository.getDrugs(userId)
          : const <PharmacyDrugItem>[];
      final pharmacyDispenses = _pharmacistRepository != null
          ? await _pharmacistRepository.getDispenses(userId)
          : const <DispenseRecord>[];
      final pharmacyRepDrops = _pharmacistRepository != null
          ? await _pharmacistRepository.getRepDrops(userId)
          : const <RepStockDrop>[];
      final timeTasks = _timeManagementRepository != null
          ? await _timeManagementRepository.getTasks(userId)
          : const <TimeTaskItem>[];
      final timeFocusStats = _timeManagementRepository != null
          ? await _timeManagementRepository.getAllFocusStats(userId)
          : const <TimeFocusStats>[];
      final merchantProducts = _merchantRepository != null
          ? await _merchantRepository.getProducts(userId)
          : const <MerchantProduct>[];
      final merchantParties = _merchantRepository != null
          ? await _merchantRepository.getParties(userId)
          : const <MerchantParty>[];
      final merchantInvoices = _merchantRepository != null
          ? await _merchantRepository.getInvoices(userId)
          : const <MerchantInvoice>[];
      final merchantExpenses = _merchantRepository != null
          ? await _merchantRepository.getExpenses(userId)
          : const <MerchantExpense>[];

      if (wathaiqiDocs.isNotEmpty ||
          pharmacyDrugs.isNotEmpty ||
          pharmacyDispenses.isNotEmpty ||
          pharmacyRepDrops.isNotEmpty ||
          timeTasks.isNotEmpty ||
          timeFocusStats.isNotEmpty ||
          merchantProducts.isNotEmpty ||
          merchantParties.isNotEmpty ||
          merchantInvoices.isNotEmpty ||
          merchantExpenses.isNotEmpty) {
        workspaceData = {
          'wathaiqiDocuments': wathaiqiDocs.map((d) => d.toDbMap()).toList(),
          'pharmacyDrugs': pharmacyDrugs.map((d) => d.toJson()).toList(),
          'pharmacyDispenses':
              pharmacyDispenses.map((d) => d.toJson()).toList(),
          'pharmacyRepDrops':
              pharmacyRepDrops.map((d) => d.toJson()).toList(),
          'timeTasks': timeTasks.map((t) => t.toJson()).toList(),
          'timeFocusStats': timeFocusStats
              .map((s) => {
                    'statsDate': s.statsDate,
                    'completedSessions': s.completedSessions,
                    'focusedMinutes': s.focusedMinutes,
                  })
              .toList(),
          'merchantProducts':
              merchantProducts.map((p) => p.toJson()).toList(),
          'merchantParties': merchantParties.map((p) => p.toJson()).toList(),
          'merchantInvoices':
              merchantInvoices.map((i) => i.toJson()).toList(),
          'merchantExpenses':
              merchantExpenses.map((e) => e.toJson()).toList(),
        };
      }
    }

    return BackupSnapshot(
      version: currentBackupVersion,
      exportedAt: DateTime.now(),
      patients: patients,
      plans: plans,
      treatments: treatments,
      workspaceData: workspaceData,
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
    final userId = _activeUserIdReader?.call();

    if (mode == BackupImportMode.replace) {
      await _deleteAll(userId: userId);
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

    int workspaceImported = 0;
    final workspaceData = snapshot.workspaceData;
    if (userId != null && userId.isNotEmpty && workspaceData != null) {
      final rawDocs = workspaceData['wathaiqiDocuments'];
      if (_wathaiqiRepository != null && rawDocs is List) {
        final docsToInsert = <WathaiqiDocument>[];
        for (final raw in rawDocs.whereType<Map>()) {
          final map = Map<String, dynamic>.from(raw);
          map['user_id'] = userId;
          map['created_at'] ??= DateTime.now().toIso8601String();
          map['updated_at'] ??= DateTime.now().toIso8601String();
          if ((map['id'] as String?)?.isNotEmpty == true) {
            docsToInsert.add(WathaiqiDocument.fromDbMap(map));
          }
        }
        if (docsToInsert.isNotEmpty) {
          await _wathaiqiRepository.insertBatch(docsToInsert);
          workspaceImported += docsToInsert.length;
        }
      }

      final rawDrugs = workspaceData['pharmacyDrugs'];
      if (_pharmacistRepository != null && rawDrugs is List) {
        for (final raw in rawDrugs.whereType<Map>()) {
          final item = PharmacyDrugItem.fromJson(
            Map<String, dynamic>.from(raw),
          );
          if (item.id.isNotEmpty) {
            await _pharmacistRepository.upsertDrug(userId, item);
            workspaceImported++;
          }
        }
      }

      final rawDispenses = workspaceData['pharmacyDispenses'];
      if (_pharmacistRepository != null && rawDispenses is List) {
        for (final raw in rawDispenses.whereType<Map>()) {
          final record = DispenseRecord.fromJson(
            Map<String, dynamic>.from(raw),
          );
          if (record.id.isNotEmpty) {
            await _pharmacistRepository.upsertDispense(userId, record);
            workspaceImported++;
          }
        }
      }

      final rawRepDrops = workspaceData['pharmacyRepDrops'];
      if (_pharmacistRepository != null && rawRepDrops is List) {
        for (final raw in rawRepDrops.whereType<Map>()) {
          final drop = RepStockDrop.fromJson(
            Map<String, dynamic>.from(raw),
          );
          if (drop.id.isNotEmpty) {
            await _pharmacistRepository.upsertRepDrop(userId, drop);
            workspaceImported++;
          }
        }
      }

      final rawTasks = workspaceData['timeTasks'];
      if (_timeManagementRepository != null && rawTasks is List) {
        for (final raw in rawTasks.whereType<Map>()) {
          final task = TimeTaskItem.fromJson(
            Map<String, dynamic>.from(raw),
          );
          if (task.id.isNotEmpty) {
            await _timeManagementRepository.upsertTask(userId, task);
            workspaceImported++;
          }
        }
      }

      final rawStats = workspaceData['timeFocusStats'];
      if (_timeManagementRepository != null && rawStats is List) {
        for (final raw in rawStats.whereType<Map>()) {
          final map = Map<String, dynamic>.from(raw);
          final statsDate = map['statsDate'] as String? ?? '';
          if (statsDate.isNotEmpty) {
            await _timeManagementRepository.upsertFocusStats(
              userId,
              TimeFocusStats(
                statsDate: statsDate,
                completedSessions:
                    (map['completedSessions'] as num?)?.toInt() ?? 0,
                focusedMinutes: (map['focusedMinutes'] as num?)?.toInt() ?? 0,
              ),
            );
            workspaceImported++;
          }
        }
      }

      final rawMerchantProducts = workspaceData['merchantProducts'];
      if (_merchantRepository != null && rawMerchantProducts is List) {
        for (final raw in rawMerchantProducts.whereType<Map>()) {
          final item = MerchantProduct.fromJson(
            Map<String, dynamic>.from(raw),
          );
          if (item.id.isNotEmpty) {
            await _merchantRepository.upsertProduct(userId, item);
            workspaceImported++;
          }
        }
      }

      final rawMerchantParties = workspaceData['merchantParties'];
      if (_merchantRepository != null && rawMerchantParties is List) {
        for (final raw in rawMerchantParties.whereType<Map>()) {
          final party = MerchantParty.fromJson(
            Map<String, dynamic>.from(raw),
          );
          if (party.id.isNotEmpty) {
            await _merchantRepository.upsertParty(userId, party);
            workspaceImported++;
          }
        }
      }

      final rawMerchantInvoices = workspaceData['merchantInvoices'];
      if (_merchantRepository != null && rawMerchantInvoices is List) {
        for (final raw in rawMerchantInvoices.whereType<Map>()) {
          final inv = MerchantInvoice.fromJson(
            Map<String, dynamic>.from(raw),
          );
          if (inv.id.isNotEmpty) {
            await _merchantRepository.upsertInvoiceRaw(userId, inv);
            workspaceImported++;
          }
        }
      }

      final rawMerchantExpenses = workspaceData['merchantExpenses'];
      if (_merchantRepository != null && rawMerchantExpenses is List) {
        for (final raw in rawMerchantExpenses.whereType<Map>()) {
          final exp = MerchantExpense.fromJson(
            Map<String, dynamic>.from(raw),
          );
          if (exp.id.isNotEmpty) {
            await _merchantRepository.upsertExpense(userId, exp);
            workspaceImported++;
          }
        }
      }
    }

    return BackupImportResult(
      patients: snapshot.patients.length,
      plans: snapshot.plans.length,
      treatments: snapshot.treatments.length,
      workspaceRecords: workspaceImported,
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

  Future<void> _deleteAll({String? userId}) async {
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

    if (userId != null && userId.isNotEmpty) {
      if (_wathaiqiRepository != null) {
        await _wathaiqiRepository.deleteAllForUser(userId);
      }
      if (_pharmacistRepository != null) {
        await _pharmacistRepository.deleteAllForUser(userId);
      }
      if (_timeManagementRepository != null) {
        await _timeManagementRepository.deleteAllForUser(userId);
      }
      if (_merchantRepository != null) {
        await _merchantRepository.deleteAllForUser(userId);
      }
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
