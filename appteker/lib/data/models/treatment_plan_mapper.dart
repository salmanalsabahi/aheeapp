import '../../features/treatment_plans/domain/entities/treatment_plan.dart';
import '../database/database_constants.dart';

class TreatmentPlanMapper {
  static Map<String, dynamic> toMap(TreatmentPlan plan) {
    return {
      DatabaseConstants.colId: plan.id,
      DatabaseConstants.colPatientId: plan.patientId,
      DatabaseConstants.colTitle: plan.title,
      DatabaseConstants.colDescription: plan.description,
      DatabaseConstants.colPlanStartDate: plan.startDate.toIso8601String(),
      DatabaseConstants.colPlanEndDate: plan.endDate?.toIso8601String(),
      DatabaseConstants.colNotes: plan.notes,
      DatabaseConstants.colCreatedAt: plan.createdAt.toIso8601String(),
      DatabaseConstants.colUpdatedAt: plan.updatedAt.toIso8601String(),
    };
  }

  static TreatmentPlan fromMap(Map<String, dynamic> map) {
    return TreatmentPlan(
      id: map[DatabaseConstants.colId] as String,
      patientId: map[DatabaseConstants.colPatientId] as String,
      title: map[DatabaseConstants.colTitle] as String,
      description: map[DatabaseConstants.colDescription] as String?,
      startDate: DateTime.parse(map[DatabaseConstants.colPlanStartDate] as String),
      endDate: map[DatabaseConstants.colPlanEndDate] != null 
          ? DateTime.parse(map[DatabaseConstants.colPlanEndDate] as String)
          : null,
      notes: map[DatabaseConstants.colNotes] as String?,
      createdAt: DateTime.parse(map[DatabaseConstants.colCreatedAt] as String),
      updatedAt: DateTime.parse(map[DatabaseConstants.colUpdatedAt] as String),
    );
  }
}
