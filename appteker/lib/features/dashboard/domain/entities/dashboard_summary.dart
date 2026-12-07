import 'package:aheeapp/features/treatments/domain/entities/treatment.dart';

class DashboardSummary {
  final int totalPatients;
  final int totalPlans;
  final int activeTreatmentsCount;
  final int endingSoonTreatmentsCount;
  final int expiredTreatmentsCount;
  
  final List<Treatment> activeTreatments;
  final List<Treatment> endingSoonTreatments;
  final List<Treatment> expiredTreatments;

  DashboardSummary({
    required this.totalPatients,
    required this.totalPlans,
    required this.activeTreatmentsCount,
    required this.endingSoonTreatmentsCount,
    required this.expiredTreatmentsCount,
    this.activeTreatments = const [],
    required this.endingSoonTreatments,
    required this.expiredTreatments,
  });
}
