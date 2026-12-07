import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../treatments/domain/entities/treatment.dart';
import '../../../../core/providers/repository_providers.dart';

class NotificationItem {
  final Treatment treatment;
  final String patientName;
  final String? planTitle;

  NotificationItem({
    required this.treatment,
    required this.patientName,
    this.planTitle,
  });
}

final notificationsProvider = FutureProvider<List<NotificationItem>>((ref) async {
  final treatmentRepository = ref.watch(treatmentRepositoryProvider);
  final patientRepository = ref.watch(patientRepositoryProvider);
  final planRepository = ref.watch(treatmentPlanRepositoryProvider);

  final allTreatments = await treatmentRepository.getAllTreatments();
  
  final notifications = <NotificationItem>[];

  for (final treatment in allTreatments) {
    if (treatment.computedStatus == TreatmentComputedStatus.endingSoon || 
        treatment.computedStatus == TreatmentComputedStatus.expired) {
      
      final plan = await planRepository.getPlanById(treatment.planId);
      if (plan != null) {
        final patient = await patientRepository.getPatientById(plan.patientId);
        if (patient != null) {
          notifications.add(NotificationItem(
            treatment: treatment,
            patientName: patient.fullName,
            planTitle: plan.title,
          ));
        }
      }
    }
  }

  // Sort: closest to expiration first
  // Meaning smallest remainingDays first (can be negative if expired)
  notifications.sort((a, b) => a.treatment.remainingDays.compareTo(b.treatment.remainingDays));

  return notifications;
});
