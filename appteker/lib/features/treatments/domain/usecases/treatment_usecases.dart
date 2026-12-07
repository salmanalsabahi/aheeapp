import '../entities/treatment.dart';
import '../repositories/treatment_repository.dart';

import 'package:aheeapp/features/notifications/domain/usecases/notification_scheduling_usecase.dart';

class TreatmentUseCases {
  final TreatmentRepository repository;
  final NotificationSchedulingUseCase notificationSchedulingUseCase;

  TreatmentUseCases(this.repository, this.notificationSchedulingUseCase);

  Future<List<Treatment>> getAllTreatments() {
    return repository.getAllTreatments();
  }

  Future<List<Treatment>> getTreatmentsByPlanId(String planId) {
    return repository.getTreatmentsByPlanId(planId);
  }

  Future<Treatment?> getTreatmentById(String id) {
    return repository.getTreatmentById(id);
  }

  Future<void> createTreatment(Treatment treatment) async {
    if (treatment.name.trim().isEmpty) {
      throw Exception('Treatment name cannot be empty');
    }
    if (treatment.duration <= 0) {
      throw Exception('Treatment duration must be greater than zero');
    }
    await repository.createTreatment(treatment);
    await notificationSchedulingUseCase.syncTreatmentNotification(treatment);
  }

  Future<void> updateTreatment(Treatment treatment) async {
    if (treatment.name.trim().isEmpty) {
      throw Exception('Treatment name cannot be empty');
    }
    if (treatment.duration <= 0) {
      throw Exception('Treatment duration must be greater than zero');
    }
    await repository.updateTreatment(treatment);
    await notificationSchedulingUseCase.syncTreatmentNotification(treatment);
  }

  Future<void> deleteTreatment(String id) async {
    await repository.deleteTreatment(id);
    await notificationSchedulingUseCase.cancelTreatmentNotification(id);
  }

  Future<List<Treatment>> getActiveTreatments() async {
    final all = await repository.getAllTreatments();
    return all.where((t) => t.computedStatus == TreatmentComputedStatus.active).toList();
  }

  Future<List<Treatment>> getEndingSoonTreatments() async {
    final all = await repository.getAllTreatments();
    return all.where((t) => t.computedStatus == TreatmentComputedStatus.endingSoon).toList();
  }

  Future<List<Treatment>> getExpiredTreatments() async {
    final all = await repository.getAllTreatments();
    return all.where((t) => t.computedStatus == TreatmentComputedStatus.expired || t.computedStatus == TreatmentComputedStatus.completed).toList();
  }

  Future<void> recordDispense(String treatmentId, {DateTime? dispensedAt}) async {
    final treatment = await repository.getTreatmentById(treatmentId);
    if (treatment != null) {
      final updated = treatment.copyWith(
        lastDispensedAt: dispensedAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await repository.updateTreatment(updated);
    }
  }

  Future<void> undoDispense(String treatmentId) async {
    final treatment = await repository.getTreatmentById(treatmentId);
    if (treatment != null) {
      final updated = treatment.copyWith(
        clearLastDispensedAt: true,
        updatedAt: DateTime.now(),
      );
      await repository.updateTreatment(updated);
    }
  }

  Future<void> renewTreatment(String treatmentId, int newDurationInDays) async {
    final treatment = await repository.getTreatmentById(treatmentId);
    if (treatment != null) {
      final now = DateTime.now();
      final updated = treatment.copyWith(
        duration: newDurationInDays,
        durationUnit: DurationUnit.days,
        startDate: now,
        status: TreatmentStatus.active,
        lastDispensedAt: now, // We consider renewal as dispensing
        updatedAt: now,
      );
      await repository.updateTreatment(updated);
      await notificationSchedulingUseCase.syncTreatmentNotification(updated);
    }
  }
}
