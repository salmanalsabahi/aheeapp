import '../entities/treatment_plan.dart';

abstract class TreatmentPlanRepository {
  Future<List<TreatmentPlan>> getAllPlans();
  Future<List<TreatmentPlan>> getPlansByPatientId(String patientId);
  Future<TreatmentPlan?> getPlanById(String id);
  Future<void> createPlan(TreatmentPlan plan);
  Future<void> updatePlan(TreatmentPlan plan);
  Future<void> deletePlan(String id);
}
