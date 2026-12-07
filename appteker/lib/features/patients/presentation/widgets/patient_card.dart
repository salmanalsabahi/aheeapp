import 'package:flutter/material.dart';
import 'package:aheeapp/features/patients/domain/entities/patient.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/core/theme/app_radius.dart';

class PatientCard extends StatelessWidget {
  final Patient patient;
  final VoidCallback onTap;

  const PatientCard({
    super.key,
    required this.patient,
    required this.onTap,
  });

  String _getGenderText(Gender? gender) {
    switch (gender) {
      case Gender.male:
        return 'ذكر';
      case Gender.female:
        return 'أنثى';
      default:
        return 'غير محدد';
    }
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.mediumRadius,
      child: Container(
        padding: AppSpacing.edgeInsetsAll16,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: AppRadius.mediumRadius,
          border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 2),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  patient.fullName.isNotEmpty ? patient.fullName[0].toUpperCase() : '?',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.s16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    patient.fullName,
                    style: Theme.of(context).textTheme.titleLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  Row(
                    children: [
                      if (patient.age != null) ...[
                        Text(
                          '${patient.age} سنة',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(width: AppSpacing.s8),
                        Text('•', style: Theme.of(context).textTheme.bodyMedium),
                        const SizedBox(width: AppSpacing.s8),
                      ],
                      if (patient.gender != null) ...[
                        Text(
                          _getGenderText(patient.gender),
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ],
                  ),
                  if (patient.phone != null && patient.phone!.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.s4),
                    Row(
                      children: [
                        const Icon(Icons.phone_outlined, size: 14, color: AppColors.textSecondary),
                        const SizedBox(width: AppSpacing.s4),
                        Text(
                          patient.phone!,
                          style: Theme.of(context).textTheme.bodyMedium,
                          textDirection: TextDirection.ltr,
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const Icon(Icons.chevron_left, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}
