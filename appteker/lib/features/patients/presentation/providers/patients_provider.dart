import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aheeapp/features/patients/domain/entities/patient.dart';
import 'package:aheeapp/core/providers/usecase_providers.dart';

final patientsProvider = AsyncNotifierProvider<PatientsNotifier, List<Patient>>(() {
  return PatientsNotifier();
});

class PatientsNotifier extends AsyncNotifier<List<Patient>> {
  @override
  Future<List<Patient>> build() async {
    return _fetchPatients();
  }

  Future<List<Patient>> _fetchPatients() async {
    final useCases = ref.read(patientUseCasesProvider);
    return await useCases.getAllPatients();
  }

  Future<void> loadPatients() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _fetchPatients());
  }

  Future<void> addPatient(Patient patient) async {
    try {
      final useCases = ref.read(patientUseCasesProvider);
      await useCases.createPatient(patient);
      // Reload state after adding
      await loadPatients();
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> updatePatient(Patient patient) async {
    try {
      final useCases = ref.read(patientUseCasesProvider);
      await useCases.updatePatient(patient);
      // Reload state
      await loadPatients();
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> deletePatient(String id) async {
    try {
      final useCases = ref.read(patientUseCasesProvider);
      await useCases.deletePatient(id);
      // Reload state
      await loadPatients();
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}
