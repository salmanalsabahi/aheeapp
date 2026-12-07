import '../entities/treatment.dart';

abstract class TreatmentRepository {
  Future<List<Treatment>> getAllTreatments();
  Future<List<Treatment>> getTreatmentsByPlanId(String planId);
  Future<Treatment?> getTreatmentById(String id);
  Future<void> createTreatment(Treatment treatment);
  Future<void> updateTreatment(Treatment treatment);
  Future<void> deleteTreatment(String id);
}
