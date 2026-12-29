import 'package:aheeapp/features/merchant/domain/entities/merchant_models.dart';
import 'package:aheeapp/features/time_management/data/repositories/time_management_repository.dart';
import 'package:aheeapp/features/time_management/domain/entities/time_management_models.dart';
import 'package:aheeapp/features/treatments/domain/entities/treatment.dart';

/// Closed-loop Ecosystem Automation:
/// Converts upcoming/overdue merchant debt due dates and patient treatment
/// follow-ups directly into actionable tasks inside Time Management.
class EcosystemBridgeService {
  static Future<int> syncDebtTasks({
    required String userId,
    required List<MerchantParty> parties,
    required TimeManagementRepository timeRepo,
    String currencySymbol = 'ر.ي',
  }) async {
    if (userId.isEmpty) return 0;
    final existingTasks = await timeRepo.getTasks(userId);
    final existingById = {for (final t in existingTasks) t.id: t};

    int changed = 0;
    final now = DateTime.now();

    for (final party in parties) {
      final taskId = 'eco_debt_${party.id}';
      final existing = existingById[taskId];

      if (party.balance <= 0) {
        if (existing != null && !existing.isDone) {
          await timeRepo.toggleTaskDone(userId, taskId, true);
          changed++;
        }
        continue;
      }

      if (party.dueDate == null) continue;
      final days = party.dueDaysRemaining ?? 99;
      if (days > 14 && existing == null) continue;

      final isCustomer = party.partyType == MerchantPartyType.customer;
      final prefix = isCustomer ? 'تحصيل دين' : 'سداد لمورد';
      final amt = party.balance.toStringAsFixed(0);
      final title = '$prefix: ${party.name} ($amt $currencySymbol)';
      final dueLabel =
          '${party.dueDate!.year}-${party.dueDate!.month.toString().padLeft(2, '0')}-${party.dueDate!.day.toString().padLeft(2, '0')}';

      if (existing == null || existing.title != title || existing.isDone) {
        await timeRepo.upsertTask(
          userId,
          TimeTaskItem(
            id: taskId,
            title: title,
            scheduledTime: '09:00 · $dueLabel',
            durationMinutes: 15,
            priority: days <= 2 ? TaskPriority.high : TaskPriority.normal,
            category: 'التاجر والديون',
            isDone: false,
            createdAt: existing?.createdAt ?? now,
            updatedAt: now,
          ),
        );
        changed++;
      }
    }
    return changed;
  }

  static Future<int> syncPatientFollowUpTasks({
    required String userId,
    required List<Treatment> treatments,
    required TimeManagementRepository timeRepo,
  }) async {
    if (userId.isEmpty) return 0;
    final existingTasks = await timeRepo.getTasks(userId);
    final existingById = {for (final t in existingTasks) t.id: t};

    int changed = 0;
    final now = DateTime.now();

    for (final tr in treatments) {
      final taskId = 'eco_rx_${tr.id}';
      final existing = existingById[taskId];

      if (tr.status == TreatmentStatus.completed) {
        if (existing != null && !existing.isDone) {
          await timeRepo.toggleTaskDone(userId, taskId, true);
          changed++;
        }
        continue;
      }

      if (tr.status == TreatmentStatus.paused) continue;
      final daysLeft = tr.remainingDays;
      if (daysLeft > 3 && existing == null) continue;

      final patientLabel = (tr.patientName ?? '').trim().isNotEmpty
          ? tr.patientName!.trim()
          : 'مريض العيادة';
      final statusNote = daysLeft <= 0 ? 'انتهت الخطة' : 'متبقي $daysLeft يوم';
      final title = 'متابعة مريض: $patientLabel (${tr.name} · $statusNote)';

      if (existing == null || existing.title != title || existing.isDone) {
        await timeRepo.upsertTask(
          userId,
          TimeTaskItem(
            id: taskId,
            title: title,
            scheduledTime: '10:00',
            durationMinutes: 15,
            priority: daysLeft <= 1 ? TaskPriority.high : TaskPriority.normal,
            category: 'متابعة العيادة',
            isDone: false,
            createdAt: existing?.createdAt ?? now,
            updatedAt: now,
          ),
        );
        changed++;
      }
    }
    return changed;
  }
}
