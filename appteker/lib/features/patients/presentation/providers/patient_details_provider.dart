import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aheeapp/features/patients/domain/entities/patient.dart';
import 'package:aheeapp/features/treatment_plans/domain/entities/treatment_plan.dart';
import 'package:aheeapp/features/treatments/domain/entities/treatment.dart';
import 'package:aheeapp/core/providers/usecase_providers.dart';

class PatientDetailsState {
  final Patient patient;
  final List<TreatmentPlan> plans;
  final List<Treatment> activeTreatments;
  final List<Treatment> pastTreatments;

  PatientDetailsState({
    required this.patient,
    required this.plans,
    required this.activeTreatments,
    required this.pastTreatments,
  });
}

final patientDetailsProvider = FutureProvider.family<PatientDetailsState, String>((ref, patientId) async {
  final patientUseCases = ref.read(patientUseCasesProvider);
  final planUseCases = ref.read(treatmentPlanUseCasesProvider);
  final treatmentUseCases = ref.read(treatmentUseCasesProvider);

  final patient = await patientUseCases.getPatientById(patientId);
  if (patient == null) {
    throw Exception('Patient not found');
  }

  final plans = await planUseCases.getPlansByPatientId(patientId);
  
  final List<Treatment> allTreatments = [];
  for (final plan in plans) {
    final treatments = await treatmentUseCases.getTreatmentsByPlanId(plan.id);
    allTreatments.addAll(treatments);
  }

  final activeTreatments = allTreatments.where((t) {
    return t.computedStatus == TreatmentComputedStatus.active ||
           t.computedStatus == TreatmentComputedStatus.endingSoon ||
           t.computedStatus == TreatmentComputedStatus.paused;
  }).toList();

  final pastTreatments = allTreatments.where((t) {
    return t.computedStatus == TreatmentComputedStatus.completed ||
           t.computedStatus == TreatmentComputedStatus.expired;
  }).toList();

  return PatientDetailsState(
    patient: patient,
    plans: plans,
    activeTreatments: activeTreatments,
    pastTreatments: pastTreatments,
  );
});
