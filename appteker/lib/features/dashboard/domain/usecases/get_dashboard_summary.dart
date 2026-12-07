import 'package:aheeapp/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:aheeapp/features/patients/domain/repositories/patient_repository.dart';
import 'package:aheeapp/features/treatment_plans/domain/repositories/treatment_plan_repository.dart';
import 'package:aheeapp/features/treatments/domain/repositories/treatment_repository.dart';
import 'package:aheeapp/features/treatments/domain/entities/treatment.dart';

class GetDashboardSummary {
  final PatientRepository patientRepository;
  final TreatmentPlanRepository planRepository;
  final TreatmentRepository treatmentRepository;

  GetDashboardSummary({
    required this.patientRepository,
    required this.planRepository,
    required this.treatmentRepository,
  });

  Future<DashboardSummary> execute() async {
    final patients = await patientRepository.getAllPatients();
    final plans = await planRepository.getAllPlans();
    final treatments = await treatmentRepository.getAllTreatments();

    int activeCount = 0;
    int endingSoonCount = 0;
    int expiredCount = 0;
    
    final List<Treatment> activeList = [];
    final List<Treatment> endingSoonList = [];
    final List<Treatment> expiredList = [];

    for (var treatment in treatments) {
      final status = treatment.computedStatus;
      if (status == TreatmentComputedStatus.active) {
        activeCount++;
        activeList.add(await _populatePatientName(treatment, plans, patients));
      } else if (status == TreatmentComputedStatus.endingSoon) {
        endingSoonCount++;
        endingSoonList.add(await _populatePatientName(treatment, plans, patients));
      } else if (status == TreatmentComputedStatus.expired || status == TreatmentComputedStatus.completed) {
        expiredCount++;
        expiredList.add(await _populatePatientName(treatment, plans, patients));
      }
    }

    return DashboardSummary(
      totalPatients: patients.length,
      totalPlans: plans.length,
      activeTreatmentsCount: activeCount,
      endingSoonTreatmentsCount: endingSoonCount,
      expiredTreatmentsCount: expiredCount,
      activeTreatments: activeList,
      endingSoonTreatments: endingSoonList,
      expiredTreatments: expiredList,
    );
  }

  Future<Treatment> _populatePatientName(
    Treatment treatment, 
    List<dynamic> plans, 
    List<dynamic> patients
  ) async {
    try {
      final plan = plans.firstWhere((p) => p.id == treatment.planId);
      final patient = patients.firstWhere((p) => p.id == plan.patientId);
      return treatment.copyWith(patientName: patient.fullName);
    } catch (e) {
      return treatment;
    }
  }
}
