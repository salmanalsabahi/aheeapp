import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'database_provider.dart';
import 'package:aheeapp/features/patients/domain/repositories/patient_repository.dart';
import 'package:aheeapp/features/treatment_plans/domain/repositories/treatment_plan_repository.dart';
import 'package:aheeapp/features/treatments/domain/repositories/treatment_repository.dart';
import 'package:aheeapp/data/repositories/patient_repository_impl.dart';
import 'package:aheeapp/data/repositories/treatment_plan_repository_impl.dart';
import 'package:aheeapp/data/repositories/treatment_repository_impl.dart';

final patientRepositoryProvider = Provider<PatientRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return PatientRepositoryImpl(appDatabase: db);
});

final treatmentPlanRepositoryProvider = Provider<TreatmentPlanRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return TreatmentPlanRepositoryImpl(appDatabase: db);
});

final treatmentRepositoryProvider = Provider<TreatmentRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return TreatmentRepositoryImpl(appDatabase: db);
});
