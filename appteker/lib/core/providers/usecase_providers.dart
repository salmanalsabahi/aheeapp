import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aheeapp/features/notifications/domain/usecases/notification_scheduling_usecase.dart';
import 'repository_providers.dart';
import 'package:aheeapp/features/patients/domain/usecases/patient_usecases.dart';
import 'package:aheeapp/features/treatment_plans/domain/usecases/treatment_plan_usecases.dart';
import 'package:aheeapp/features/treatments/domain/usecases/treatment_usecases.dart';
import 'package:aheeapp/features/dashboard/domain/usecases/get_dashboard_summary.dart';

final patientUseCasesProvider = Provider<PatientUseCases>((ref) {
  final repo = ref.watch(patientRepositoryProvider);
  return PatientUseCases(repo);
});

final treatmentPlanUseCasesProvider = Provider<TreatmentPlanUseCases>((ref) {
  final repo = ref.watch(treatmentPlanRepositoryProvider);
  return TreatmentPlanUseCases(repo);
});

final treatmentUseCasesProvider = Provider<TreatmentUseCases>((ref) {
  final repo = ref.watch(treatmentRepositoryProvider);
  final notificationUseCase = ref.watch(notificationSchedulingUseCaseProvider);
  return TreatmentUseCases(repo, notificationUseCase);
});

final getDashboardSummaryUseCaseProvider = Provider<GetDashboardSummary>((ref) {
  final patientRepo = ref.watch(patientRepositoryProvider);
  final planRepo = ref.watch(treatmentPlanRepositoryProvider);
  final treatmentRepo = ref.watch(treatmentRepositoryProvider);
  return GetDashboardSummary(
    patientRepository: patientRepo,
    planRepository: planRepo,
    treatmentRepository: treatmentRepo,
  );
});
