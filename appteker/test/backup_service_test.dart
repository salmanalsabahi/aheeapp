import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:aheeapp/core/services/backup_service.dart';
import 'package:aheeapp/data/models/backup_snapshot.dart';
import 'package:aheeapp/features/patients/domain/entities/patient.dart';
import 'package:aheeapp/features/patients/domain/repositories/patient_repository.dart';
import 'package:aheeapp/features/treatment_plans/domain/entities/treatment_plan.dart';
import 'package:aheeapp/features/treatment_plans/domain/repositories/treatment_plan_repository.dart';
import 'package:aheeapp/features/treatments/domain/entities/treatment.dart';
import 'package:aheeapp/features/treatments/domain/repositories/treatment_repository.dart';

class FakePatientRepository implements PatientRepository {
  final Map<String, Patient> store = {};

  @override
  Future<List<Patient>> getAllPatients() async => store.values.toList();

  @override
  Future<Patient?> getPatientById(String id) async => store[id];

  @override
  Future<void> createPatient(Patient patient) async => store[patient.id] = patient;

  @override
  Future<void> updatePatient(Patient patient) async => store[patient.id] = patient;

  @override
  Future<void> deletePatient(String id) async => store.remove(id);
}

class FakePlanRepository implements TreatmentPlanRepository {
  final Map<String, TreatmentPlan> store = {};

  @override
  Future<List<TreatmentPlan>> getAllPlans() async => store.values.toList();

  @override
  Future<List<TreatmentPlan>> getPlansByPatientId(String patientId) async =>
      store.values.where((p) => p.patientId == patientId).toList();

  @override
  Future<TreatmentPlan?> getPlanById(String id) async => store[id];

  @override
  Future<void> createPlan(TreatmentPlan plan) async => store[plan.id] = plan;

  @override
  Future<void> updatePlan(TreatmentPlan plan) async => store[plan.id] = plan;

  @override
  Future<void> deletePlan(String id) async => store.remove(id);
}

class FakeTreatmentRepository implements TreatmentRepository {
  final Map<String, Treatment> store = {};

  @override
  Future<List<Treatment>> getAllTreatments() async => store.values.toList();

  @override
  Future<List<Treatment>> getTreatmentsByPlanId(String planId) async =>
      store.values.where((t) => t.planId == planId).toList();

  @override
  Future<Treatment?> getTreatmentById(String id) async => store[id];

  @override
  Future<void> createTreatment(Treatment treatment) async =>
      store[treatment.id] = treatment;

  @override
  Future<void> updateTreatment(Treatment treatment) async =>
      store[treatment.id] = treatment;

  @override
  Future<void> deleteTreatment(String id) async => store.remove(id);
}

void main() {
  late FakePatientRepository patients;
  late FakePlanRepository plans;
  late FakeTreatmentRepository treatments;
  late BackupService service;

  Patient buildPatient(String id, String name) => Patient(
        id: id,
        fullName: name,
        gender: Gender.male,
        createdAt: DateTime(2024, 1, 1),
        updatedAt: DateTime(2024, 1, 1),
      );

  TreatmentPlan buildPlan(String id, String patientId) => TreatmentPlan(
        id: id,
        patientId: patientId,
        title: 'Plan $id',
        startDate: DateTime(2024, 1, 1),
        createdAt: DateTime(2024, 1, 1),
        updatedAt: DateTime(2024, 1, 1),
      );

  Treatment buildTreatment(String id, String planId) => Treatment(
        id: id,
        planId: planId,
        name: 'Med $id',
        dosage: '1',
        frequency: 'daily',
        startDate: DateTime(2024, 1, 1),
        duration: 10,
        durationUnit: DurationUnit.days,
        status: TreatmentStatus.active,
        createdAt: DateTime(2024, 1, 1),
        updatedAt: DateTime(2024, 1, 1),
      );

  setUp(() {
    patients = FakePatientRepository();
    plans = FakePlanRepository();
    treatments = FakeTreatmentRepository();
    service = BackupService(patients, plans, treatments);
  });

  group('BackupSnapshot', () {
    test('round-trips through JSON without losing data', () {
      final snapshot = BackupSnapshot(
        version: currentBackupVersion,
        exportedAt: DateTime(2024, 5, 10, 12, 30),
        patients: [buildPatient('p1', 'أحمد')],
        plans: [buildPlan('pl1', 'p1')],
        treatments: [buildTreatment('t1', 'pl1')],
      );

      final json = jsonDecode(jsonEncode(snapshot.toJson())) as Map<String, dynamic>;
      final restored = BackupSnapshot.fromJson(json);

      expect(restored.version, currentBackupVersion);
      expect(restored.patients.single.fullName, 'أحمد');
      expect(restored.plans.single.patientId, 'p1');
      expect(restored.treatments.single.name, 'Med t1');
      expect(restored.totalRecords, 3);
    });

    test('round-trips workspaceData without breaking clinic totalRecords', () {
      final snapshot = BackupSnapshot(
        version: currentBackupVersion,
        exportedAt: DateTime(2025, 1, 15, 9, 0),
        patients: [buildPatient('p1', 'أحمد')],
        plans: const [],
        treatments: const [],
        workspaceData: {
          'wathaiqiDocuments': [
            {'id': 'd1', 'title': 'جواز السفر'}
          ],
          'pharmacyDrugs': [
            {'id': 'drug1', 'tradeName': 'Panadol'}
          ],
          'timeTasks': [
            {'id': 'task1', 'title': 'مراجعة ملفات'}
          ],
        },
      );

      final json = jsonDecode(jsonEncode(snapshot.toJson())) as Map<String, dynamic>;
      final restored = BackupSnapshot.fromJson(json);

      expect(restored.totalRecords, 1);
      expect(restored.workspaceRecordCount, 3);
      expect(restored.totalAllRecords, 4);
      expect((restored.workspaceData!['timeTasks'] as List).first['title'], 'مراجعة ملفات');
    });

    test('rejects a payload that is not a backup', () {
      expect(
        () => BackupSnapshot.fromJson({'foo': 'bar'}),
        throwsA(isA<BackupFormatException>()),
      );
    });

    test('rejects a backup from a newer version', () {
      expect(
        () => BackupSnapshot.fromJson({
          'version': currentBackupVersion + 1,
          'patients': [],
          'treatmentPlans': [],
          'treatments': [],
        }),
        throwsA(isA<BackupFormatException>()),
      );
    });
  });

  group('BackupService', () {
    test('createSnapshot collects every record', () async {
      await patients.createPatient(buildPatient('p1', 'أحمد'));
      await plans.createPlan(buildPlan('pl1', 'p1'));
      await treatments.createTreatment(buildTreatment('t1', 'pl1'));

      final snapshot = await service.createSnapshot();

      expect(snapshot.patients.length, 1);
      expect(snapshot.plans.length, 1);
      expect(snapshot.treatments.length, 1);
      expect(snapshot.totalRecords, 3);
    });

    test('importSnapshot in merge mode updates existing and adds new', () async {
      await patients.createPatient(buildPatient('p1', 'أحمد'));

      final snapshot = BackupSnapshot(
        version: currentBackupVersion,
        exportedAt: DateTime.now(),
        patients: [buildPatient('p1', 'أحمد المعدل'), buildPatient('p2', 'سارة')],
        plans: [buildPlan('pl1', 'p1')],
        treatments: [buildTreatment('t1', 'pl1')],
      );

      final result = await service.importSnapshot(snapshot);

      expect(result.mode, BackupImportMode.merge);
      expect(result.total, 4);
      expect(patients.store.length, 2);
      expect(patients.store['p1']!.fullName, 'أحمد المعدل');
      expect(patients.store['p2']!.fullName, 'سارة');
    });

    test('importSnapshot in replace mode clears existing data first', () async {
      await patients.createPatient(buildPatient('old', 'قديم'));

      final snapshot = BackupSnapshot(
        version: currentBackupVersion,
        exportedAt: DateTime.now(),
        patients: [buildPatient('p1', 'أحمد')],
        plans: [],
        treatments: [],
      );

      await service.importSnapshot(snapshot, mode: BackupImportMode.replace);

      expect(patients.store.length, 1);
      expect(patients.store.containsKey('old'), isFalse);
      expect(patients.store['p1']!.fullName, 'أحمد');
    });

    test('decodeSnapshot rejects content that is not valid JSON', () {
      expect(
        () => service.decodeSnapshot('not json at all'),
        throwsA(isA<FormatException>()),
      );
    });

    test('decodeSnapshot rejects valid JSON that is not a backup', () {
      expect(
        () => service.decodeSnapshot('{"hello": "world"}'),
        throwsA(isA<BackupFormatException>()),
      );
    });

    test('encodeSnapshot produces indented JSON containing all sections', () async {
      await patients.createPatient(buildPatient('p1', 'أحمد'));
      final snapshot = await service.createSnapshot();

      final encoded = service.encodeSnapshot(snapshot);

      expect(encoded, contains('\n'));
      expect(encoded, contains('"patients"'));
      expect(encoded, contains('"treatmentPlans"'));
      expect(encoded, contains('"treatments"'));
    });

    test('export then import restores the same dataset', () async {
      await patients.createPatient(buildPatient('p1', 'أحمد'));
      await plans.createPlan(buildPlan('pl1', 'p1'));
      await treatments.createTreatment(buildTreatment('t1', 'pl1'));

      final exported = service.encodeSnapshot(await service.createSnapshot());

      await patients.deletePatient('p1');
      await plans.deletePlan('pl1');
      await treatments.deleteTreatment('t1');
      expect(patients.store, isEmpty);

      await service.importSnapshot(service.decodeSnapshot(exported));

      expect(patients.store['p1']!.fullName, 'أحمد');
      expect(plans.store['pl1']!.patientId, 'p1');
      expect(treatments.store['t1']!.name, 'Med t1');
    });
  });
}
