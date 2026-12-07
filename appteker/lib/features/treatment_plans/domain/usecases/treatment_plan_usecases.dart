import '../entities/treatment_plan.dart';
import '../repositories/treatment_plan_repository.dart';

class TreatmentPlanUseCases {
  final TreatmentPlanRepository repository;

  TreatmentPlanUseCases(this.repository);

  Future<List<TreatmentPlan>> getAllPlans() {
    return repository.getAllPlans();
  }

  Future<List<TreatmentPlan>> getPlansByPatientId(String patientId) {
    return repository.getPlansByPatientId(patientId);
  }

  Future<TreatmentPlan?> getPlanById(String id) {
    return repository.getPlanById(id);
  }

  Future<void> createPlan(TreatmentPlan plan) async {
    if (plan.title.trim().isEmpty) {
      throw Exception('Treatment plan title cannot be empty');
    }
    await repository.createPlan(plan);
  }

  Future<void> updatePlan(TreatmentPlan plan) async {
    if (plan.title.trim().isEmpty) {
      throw Exception('Treatment plan title cannot be empty');
    }
    await repository.updatePlan(plan);
  }

  Future<void> deletePlan(String id) {
    return repository.deletePlan(id);
  }
}
