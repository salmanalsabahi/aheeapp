import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aheeapp/features/treatments/domain/entities/treatment.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/core/theme/app_radius.dart';
import 'package:aheeapp/app/routes.dart';
import 'package:aheeapp/features/treatments/presentation/widgets/renew_treatment_dialog.dart';
import 'package:aheeapp/core/utils/messaging_helper.dart';

class TreatmentAlertCard extends ConsumerWidget {
  final Treatment treatment;

  const TreatmentAlertCard({super.key, required this.treatment});

  Color _getStatusColor() {
    switch (treatment.computedStatus) {
      case TreatmentComputedStatus.expired:
        return AppColors.statusExpired;
      case TreatmentComputedStatus.endingSoon:
        return AppColors.statusEndingSoon;
      case TreatmentComputedStatus.active:
        return AppColors.statusActive;
      case TreatmentComputedStatus.paused:
        return AppColors.statusPaused;
      case TreatmentComputedStatus.completed:
        return AppColors.statusCompleted;
    }
  }

  /// Progress bar color:
  /// - Expired or 0 days left: Red (and progress is 0.0)
  /// - Less than 5 days remaining or <= 15%: Red
  /// - Up to 10 days remaining or <= 35%: Orange (الثلث الأخير)
  /// - Above 10 days and > 35%: Green
  Color _getProgressColor() {
    final p = treatment.progress;
    final daysLeft = treatment.remainingDays;
    if (p <= 0.0 || daysLeft <= 0) return AppColors.statusExpired;
    if (daysLeft < 5 || p <= 0.15) return AppColors.statusExpired;
    if (daysLeft <= 10 || p <= 0.35) return Colors.orange;
    return AppColors.statusActive;
  }

  String _getStatusText() {
    switch (treatment.computedStatus) {
      case TreatmentComputedStatus.expired:
        return 'منتهي';
      case TreatmentComputedStatus.endingSoon:
        return 'ينتهي قريباً';
      case TreatmentComputedStatus.active:
        return 'نشط';
      case TreatmentComputedStatus.paused:
        return 'موقوف';
      case TreatmentComputedStatus.completed:
        return 'مكتمل';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusColor = _getStatusColor();
    final remainingDays = treatment.remainingDays;

    return InkWell(
      onTap: () {
        Navigator.pushNamed(
          context,
          AppRoutes.treatmentDetails,
          arguments: {'treatmentId': treatment.id},
        );
      },
      borderRadius: AppRadius.mediumRadius,
      child: Container(
        padding: AppSpacing.edgeInsetsAll16,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: AppRadius.mediumRadius,
          border: Border.all(color: statusColor.withValues(alpha: 0.3), width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (treatment.patientName != null) ...[
                        Text(
                          treatment.patientName!,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: AppSpacing.s4),
                      ],
                      Text(
                        treatment.name,
                        style: Theme.of(context).textTheme.titleLarge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.message, color: Colors.blue, size: 18),
                      tooltip: 'إرسال SMS',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () => MessagingHelper.sendSMSForTreatment(context, ref, treatment),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.wechat, color: Colors.green, size: 18),
                      tooltip: 'مراسلة عبر واتساب',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () => MessagingHelper.sendWhatsAppForTreatment(context, ref, treatment),
                    ),
                    const SizedBox(width: 8),
                    if (treatment.computedStatus == TreatmentComputedStatus.active || treatment.computedStatus == TreatmentComputedStatus.endingSoon || treatment.computedStatus == TreatmentComputedStatus.expired) ...[
                      GestureDetector(
                        onTap: () {
                          showRenewTreatmentDialog(context, ref, treatment);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s8, vertical: AppSpacing.s4),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            borderRadius: AppRadius.smallRadius,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.refresh, color: AppColors.primary, size: 14),
                              const SizedBox(width: 4),
                              Text(
                                treatment.computedStatus == TreatmentComputedStatus.expired ? 'تجديد' : 'صرف / تجديد',
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s8, vertical: AppSpacing.s4),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.1),
                        borderRadius: AppRadius.smallRadius,
                      ),
                      child: Text(
                        _getStatusText(),
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: statusColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s12),
            Row(
              children: [
                const Icon(Icons.medication_outlined, size: 16, color: AppColors.textSecondary),
                const SizedBox(width: AppSpacing.s4),
                Text(
                  '${treatment.dosage} • ${treatment.frequency}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.calendar_today_outlined, size: 16, color: AppColors.textSecondary),
                    const SizedBox(width: AppSpacing.s4),
                    Text(
                      remainingDays < 0
                          ? 'انتهى منذ ${remainingDays.abs()} يوم'
                          : (remainingDays == 0 ? 'انتهت المدة' : 'متبقي $remainingDays يوم'),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: remainingDays <= 0 ? AppColors.statusExpired : AppColors.textSecondary,
                        fontWeight: remainingDays <= 0 ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
                Text(
                  '${treatment.progressPercentage}%',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: _getProgressColor(),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: treatment.progress,
                minHeight: 3,
                backgroundColor: Colors.black.withValues(alpha: 0.05),
                valueColor: AlwaysStoppedAnimation<Color>(_getProgressColor()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
