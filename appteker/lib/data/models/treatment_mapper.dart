import '../../features/treatments/domain/entities/treatment.dart';
import '../database/database_constants.dart';

class TreatmentMapper {
  static Map<String, dynamic> toMap(Treatment treatment) {
    return {
      DatabaseConstants.colId: treatment.id,
      DatabaseConstants.colPlanId: treatment.planId,
      DatabaseConstants.colName: treatment.name,
      DatabaseConstants.colDosage: treatment.dosage,
      DatabaseConstants.colFrequency: treatment.frequency,
      DatabaseConstants.colTreatmentStartDate: treatment.startDate.toIso8601String(),
      DatabaseConstants.colDuration: treatment.duration,
      DatabaseConstants.colDurationUnit: treatment.durationUnit.name,
      DatabaseConstants.colStatus: treatment.status.name,
      DatabaseConstants.colNotes: treatment.notes,
      DatabaseConstants.colLastDispensedAt: treatment.lastDispensedAt?.toIso8601String(),
      DatabaseConstants.colCreatedAt: treatment.createdAt.toIso8601String(),
      DatabaseConstants.colUpdatedAt: treatment.updatedAt.toIso8601String(),
    };
  }

  static Treatment fromMap(Map<String, dynamic> map) {
    return Treatment(
      id: map[DatabaseConstants.colId] as String,
      planId: map[DatabaseConstants.colPlanId] as String,
      name: map[DatabaseConstants.colName] as String,
      dosage: map[DatabaseConstants.colDosage] as String,
      frequency: map[DatabaseConstants.colFrequency] as String,
      startDate: DateTime.parse(map[DatabaseConstants.colTreatmentStartDate] as String),
      duration: map[DatabaseConstants.colDuration] as int,
      durationUnit: DurationUnit.values.firstWhere(
        (e) => e.name == map[DatabaseConstants.colDurationUnit],
      ),
      status: TreatmentStatus.values.firstWhere(
        (e) => e.name == map[DatabaseConstants.colStatus],
      ),
      notes: map[DatabaseConstants.colNotes] as String?,
      lastDispensedAt: map[DatabaseConstants.colLastDispensedAt] != null
          ? DateTime.parse(map[DatabaseConstants.colLastDispensedAt] as String)
          : null,
      createdAt: DateTime.parse(map[DatabaseConstants.colCreatedAt] as String),
      updatedAt: DateTime.parse(map[DatabaseConstants.colUpdatedAt] as String),
    );
  }
}
