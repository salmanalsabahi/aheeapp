import 'package:flutter/material.dart';
import 'package:aheeapp/features/treatment_plans/domain/entities/treatment_plan.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/core/theme/app_radius.dart';
class TreatmentPlanCard extends StatelessWidget {
  final TreatmentPlan plan;
  final VoidCallback? onAddTreatment;
  final VoidCallback? onEditPlan;
  final int? treatmentCount;

  const TreatmentPlanCard({
    super.key,
    required this.plan,
    this.onAddTreatment,
    this.onEditPlan,
    this.treatmentCount,
  });

  String _formatDate(DateTime date) {
    return '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: AppSpacing.edgeInsetsAll16,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: AppRadius.mediumRadius,
          border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    plan.title,
                    style: Theme.of(context).textTheme.titleLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline, color: AppColors.primary),
                      onPressed: onAddTreatment,
                      tooltip: 'إضافة علاج',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                    const SizedBox(width: AppSpacing.s12),
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, color: AppColors.textSecondary),
                      onPressed: onEditPlan,
                      tooltip: 'تعديل الخطة',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ],
            ),
            if (plan.description != null && plan.description!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s8),
              Text(
                plan.description!,
                style: Theme.of(context).textTheme.bodyMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: AppSpacing.s12),
            Row(
              children: [
                const Icon(Icons.date_range_outlined, size: 16, color: AppColors.textSecondary),
                const SizedBox(width: AppSpacing.s4),
                Text(
                  'بدأ: ${_formatDate(plan.startDate)}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (plan.endDate != null) ...[
                  const SizedBox(width: AppSpacing.s8),
                  Text('•', style: Theme.of(context).textTheme.bodyMedium),
                  const SizedBox(width: AppSpacing.s8),
                  Text(
                    'ينتهي: ${_formatDate(plan.endDate!)}',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ],
            ),
          ],
        ),
      );
  }
}
