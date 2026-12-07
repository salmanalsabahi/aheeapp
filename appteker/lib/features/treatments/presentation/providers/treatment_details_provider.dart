import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aheeapp/features/treatments/domain/entities/treatment.dart';
import 'package:aheeapp/core/providers/usecase_providers.dart';

final treatmentDetailsProvider = FutureProvider.family<Treatment, String>((ref, treatmentId) async {
  final useCases = ref.read(treatmentUseCasesProvider);
  final treatment = await useCases.getTreatmentById(treatmentId);
  if (treatment == null) {
    throw Exception('Treatment not found');
  }
  
  try {
    final planUseCases = ref.read(treatmentPlanUseCasesProvider);
    final patientUseCases = ref.read(patientUseCasesProvider);
    
    final plan = await planUseCases.getPlanById(treatment.planId);
    if (plan != null) {
      final patient = await patientUseCases.getPatientById(plan.patientId);
      if (patient != null) {
        return treatment.copyWith(patientName: patient.fullName);
      }
    }
  } catch (e) {
    // Ignore error and return base treatment
  }
  
  return treatment;
});
