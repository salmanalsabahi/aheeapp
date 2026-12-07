import '../../features/patients/domain/entities/patient.dart';
import '../database/database_constants.dart';

class PatientMapper {
  static Map<String, dynamic> toMap(Patient patient) {
    return {
      DatabaseConstants.colId: patient.id,
      DatabaseConstants.colFullName: patient.fullName,
      DatabaseConstants.colPhone: patient.phone,
      DatabaseConstants.colGender: patient.gender?.name, // Stores as 'male', 'female'
      DatabaseConstants.colDateOfBirth: patient.dateOfBirth?.toIso8601String(),
      DatabaseConstants.colAddress: patient.address,
      DatabaseConstants.colNotes: patient.notes,
      DatabaseConstants.colCreatedAt: patient.createdAt.toIso8601String(),
      DatabaseConstants.colUpdatedAt: patient.updatedAt.toIso8601String(),
    };
  }

  static Patient fromMap(Map<String, dynamic> map) {
    return Patient(
      id: map[DatabaseConstants.colId] as String,
      fullName: map[DatabaseConstants.colFullName] as String,
      phone: map[DatabaseConstants.colPhone] as String?,
      gender: map[DatabaseConstants.colGender] != null 
          ? Gender.values.firstWhere(
              (e) => e.name == map[DatabaseConstants.colGender], 
              orElse: () => Gender.male,
            )
          : null,
      dateOfBirth: map[DatabaseConstants.colDateOfBirth] != null 
          ? DateTime.parse(map[DatabaseConstants.colDateOfBirth] as String)
          : null,
      address: map[DatabaseConstants.colAddress] as String?,
      notes: map[DatabaseConstants.colNotes] as String?,
      createdAt: DateTime.parse(map[DatabaseConstants.colCreatedAt] as String),
      updatedAt: DateTime.parse(map[DatabaseConstants.colUpdatedAt] as String),
    );
  }
}
