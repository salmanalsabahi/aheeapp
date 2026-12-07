import '../entities/patient.dart';
import '../repositories/patient_repository.dart';

class PatientUseCases {
  final PatientRepository repository;

  PatientUseCases(this.repository);

  Future<List<Patient>> getAllPatients() {
    return repository.getAllPatients();
  }

  Future<Patient?> getPatientById(String id) {
    return repository.getPatientById(id);
  }

  Future<void> createPatient(Patient patient) async {
    if (patient.fullName.trim().isEmpty) {
      throw Exception('Patient name cannot be empty');
    }
    await repository.createPatient(patient);
  }

  Future<void> updatePatient(Patient patient) async {
    if (patient.fullName.trim().isEmpty) {
      throw Exception('Patient name cannot be empty');
    }
    await repository.updatePatient(patient);
  }

  Future<void> deletePatient(String id) {
    return repository.deletePatient(id);
  }
}
