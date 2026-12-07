import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aheeapp/app/routes.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/core/theme/app_radius.dart';
import 'package:aheeapp/core/providers/usecase_providers.dart';
import 'package:aheeapp/features/treatments/domain/entities/treatment.dart';
import 'package:aheeapp/features/treatments/presentation/providers/treatment_details_provider.dart';
import 'package:aheeapp/features/treatments/presentation/widgets/renew_treatment_dialog.dart';
import 'package:aheeapp/core/utils/messaging_helper.dart';

class TreatmentDetailsScreen extends ConsumerWidget {
  final String treatmentId;

  const TreatmentDetailsScreen({super.key, required this.treatmentId});

  String _formatDate(DateTime date) {
    return '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
  }

  String _durationUnitToString(DurationUnit unit) {
    switch (unit) {
      case DurationUnit.days: return 'أيام';
      case DurationUnit.weeks: return 'أسابيع';
      case DurationUnit.months: return 'أشهر';
      case DurationUnit.years: return 'سنوات';
    }
  }

  String _statusToString(TreatmentComputedStatus status) {
    switch (status) {
      case TreatmentComputedStatus.active: return 'نشط';
      case TreatmentComputedStatus.endingSoon: return 'ينتهي قريباً';
      case TreatmentComputedStatus.completed: return 'مكتمل';
      case TreatmentComputedStatus.expired: return 'منتهي';
      case TreatmentComputedStatus.paused: return 'متوقف';
    }
  }

  Color _getStatusColor(TreatmentComputedStatus status) {
    switch (status) {
      case TreatmentComputedStatus.active: return AppColors.statusActive;
      case TreatmentComputedStatus.endingSoon: return AppColors.statusEndingSoon;
      case TreatmentComputedStatus.completed: return AppColors.statusCompleted;
      case TreatmentComputedStatus.expired: return AppColors.statusExpired;
      case TreatmentComputedStatus.paused: return AppColors.statusPaused;
    }
  }

  /// Progress bar color:
  /// - Expired or 0 days left: Red (and progress is 0.0)
  /// - Less than 5 days remaining or <= 15%: Red
  /// - Up to 10 days remaining or <= 35%: Orange (الثلث الأخير)
  /// - Above 10 days and > 35%: Green
  Color _getProgressColor(Treatment t) {
    final p = t.progress;
    final daysLeft = t.remainingDays;
    if (p <= 0.0 || daysLeft <= 0) return AppColors.statusExpired;
    if (daysLeft < 5 || p <= 0.15) return AppColors.statusExpired;
    if (daysLeft <= 10 || p <= 0.35) return Colors.orange;
    return AppColors.statusActive;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final treatmentAsync = ref.watch(treatmentDetailsProvider(treatmentId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('تفاصيل العلاج'),
        actions: [
          if (treatmentAsync.hasValue)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              onPressed: () {
                final treatment = treatmentAsync.value!;
                Navigator.pushNamed(
                  context,
                  AppRoutes.addEditTreatment,
                  arguments: {
                    'planId': treatment.planId,
                    'treatmentId': treatment.id,
                  },
                ).then((_) {
                  ref.invalidate(treatmentDetailsProvider(treatmentId));
                });
              },
              tooltip: 'تعديل',
            ),
          if (treatmentAsync.hasValue)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: AppColors.statusExpired),
              onPressed: () => _confirmDelete(context, ref, treatmentAsync.value!),
              tooltip: 'حذف',
            ),
        ],
      ),
      body: treatmentAsync.when(
        data: (treatment) => SingleChildScrollView(
          padding: AppSpacing.edgeInsetsAll16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeaderCard(context, ref, treatment),
              const SizedBox(height: AppSpacing.s16),
              _buildDetailsCard(context, treatment),
              if (treatment.notes != null && treatment.notes!.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.s16),
                _buildNotesCard(context, treatment.notes!),
              ],
            ],
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, color: AppColors.statusExpired, size: 48),
              const SizedBox(height: AppSpacing.s16),
              Text('حدث خطأ أثناء تحميل بيانات العلاج', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.s16),
              ElevatedButton(
                onPressed: () => ref.invalidate(treatmentDetailsProvider(treatmentId)),
                child: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderCard(BuildContext context, WidgetRef ref, Treatment treatment) {
    final statusColor = _getStatusColor(treatment.computedStatus);
    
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
          if (treatment.patientName != null) ...[
            Text(
              'المريض: ${treatment.patientName!}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: AppSpacing.s4),
          ],
          Text(
            treatment.name,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: AppSpacing.s16),
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s12, vertical: AppSpacing.s8),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.1),
                  borderRadius: AppRadius.smallRadius,
                ),
                child: Text(
                  _statusToString(treatment.computedStatus),
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (treatment.computedStatus == TreatmentComputedStatus.active || treatment.computedStatus == TreatmentComputedStatus.endingSoon || treatment.computedStatus == TreatmentComputedStatus.expired)
                GestureDetector(
                  onTap: () {
                    showRenewTreatmentDialog(context, ref, treatment);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s12, vertical: AppSpacing.s8),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: AppRadius.smallRadius,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.refresh, color: AppColors.primary, size: 16),
                        const SizedBox(width: 4),
                        Text(
                          treatment.computedStatus == TreatmentComputedStatus.expired ? 'تجديد' : 'صرف / تجديد',
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              IconButton(
                icon: const Icon(Icons.wechat, color: Colors.green, size: 24),
                tooltip: 'مراسلة عبر واتساب',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => MessagingHelper.sendWhatsAppForTreatment(context, ref, treatment),
              ),
              IconButton(
                icon: const Icon(Icons.message, color: Colors.blue, size: 24),
                tooltip: 'إرسال SMS',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => MessagingHelper.sendSMSForTreatment(context, ref, treatment),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s16),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.s16),
          Row(
            children: [
              const Icon(Icons.medication_outlined, size: 20, color: AppColors.textSecondary),
              const SizedBox(width: AppSpacing.s8),
              Text(
                treatment.dosage,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(width: AppSpacing.s16),
              Text('•', style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: AppColors.textSecondary)),
              const SizedBox(width: AppSpacing.s16),
              const Icon(Icons.repeat_outlined, size: 20, color: AppColors.textSecondary),
              const SizedBox(width: AppSpacing.s8),
              Expanded(
                child: Text(
                  treatment.frequency,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDetailsCard(BuildContext context, Treatment treatment) {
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
          Text(
            'معلومات الجدول الزمني',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: AppSpacing.s16),
          _buildInfoRow(context, 'تاريخ البداية', _formatDate(treatment.startDate)),
          const Divider(height: 24),
          _buildInfoRow(context, 'مدة العلاج', '${treatment.duration} ${_durationUnitToString(treatment.durationUnit)}'),
          const Divider(height: 24),
          _buildInfoRow(context, 'تاريخ النهاية المتوقع', _formatDate(treatment.endDate)),
          const Divider(height: 24),
          _buildInfoRow(
            context, 
            'الأيام المتبقية', 
            treatment.remainingDays > 0 ? '${treatment.remainingDays} أيام' : 'انتهت المدة',
            valueColor: treatment.remainingDays > 0 ? Theme.of(context).colorScheme.onSurface : AppColors.statusExpired,
          ),
          const Divider(height: 24),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'المدة المتبقية',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
                  ),
                  Text(
                    '${treatment.progressPercentage}%',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: _getProgressColor(treatment),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: treatment.progress,
                  minHeight: 6,
                  backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                  valueColor: AlwaysStoppedAnimation<Color>(_getProgressColor(treatment)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(BuildContext context, String label, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
        ),
        Text(
          value,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.bold,
            color: valueColor ?? Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }

  Widget _buildNotesCard(BuildContext context, String notes) {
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
            children: [
              const Icon(Icons.notes_outlined, size: 20, color: AppColors.textSecondary),
              const SizedBox(width: AppSpacing.s8),
              Text(
                'الملاحظات',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            notes,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref, Treatment treatment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف العلاج'),
        content: const Text('هل أنت متأكد من رغبتك في حذف هذا العلاج؟ لا يمكن التراجع عن هذا الإجراء.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.statusExpired),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      try {
        final useCases = ref.read(treatmentUseCasesProvider);
        await useCases.deleteTreatment(treatment.id);
        if (context.mounted) {
          Navigator.pop(context); // Go back after deletion
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم حذف العلاج بنجاح'), backgroundColor: AppColors.statusActive),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('حدث خطأ أثناء الحذف: $e'), backgroundColor: AppColors.statusExpired),
          );
        }
      }
    }
  }
}
