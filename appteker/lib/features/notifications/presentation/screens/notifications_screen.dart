import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../providers/notifications_provider.dart';
import '../../../../app/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../treatments/domain/entities/treatment.dart';
import '../../../../core/utils/messaging_helper.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  String _formatDate(DateTime date) {
    return DateFormat('yyyy/MM/dd').format(date);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationsAsync = ref.watch(notificationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('التنبيهات'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              ref.invalidate(notificationsProvider);
            },
          ),
        ],
      ),
      body: notificationsAsync.when(
        data: (notifications) {
          if (notifications.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.notifications_none, size: 64, color: AppColors.textSecondary),
                  SizedBox(height: AppSpacing.s16),
                  Text(
                    'لا توجد تنبيهات حالية',
                    style: TextStyle(
                      fontSize: 18,
                      color: Theme.of(context).colorScheme.onSurface,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: AppSpacing.s8),
                  Text(
                    'جميع العلاجات الحالية لا تحتاج إلى تنبيه.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(notificationsProvider);
            },
            child: ListView.separated(
              padding: AppSpacing.edgeInsetsAll16,
              itemCount: notifications.length,
              separatorBuilder: (context, index) => const SizedBox(height: AppSpacing.s12),
              itemBuilder: (context, index) {
                final item = notifications[index];
                final treatment = item.treatment;
                
                final isExpired = treatment.computedStatus == TreatmentComputedStatus.expired;
                final statusColor = isExpired ? AppColors.error : AppColors.warning;
                final statusText = isExpired ? 'منتهي' : 'ينتهي قريباً';

                return InkWell(
                  onTap: () {
                    Navigator.pushNamed(
                      context,
                      AppRoutes.treatmentDetails,
                      arguments: {'treatmentId': treatment.id},
                    ).then((_) {
                      ref.invalidate(notificationsProvider);
                    });
                  },
                  borderRadius: AppRadius.mediumRadius,
                  child: Container(
                    padding: AppSpacing.edgeInsetsAll16,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: AppRadius.mediumRadius,
                      border: Border.all(color: statusColor.withValues(alpha: 0.5)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s8, vertical: AppSpacing.s4),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.1),
                                borderRadius: AppRadius.smallRadius,
                              ),
                              child: Text(
                                statusText,
                                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  color: statusColor,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Text(
                              _formatDate(treatment.endDate),
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.s12),
                        Text(
                          item.patientName,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s4),
                        Text(
                          treatment.name,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        if (item.planTitle != null) ...[
                          const SizedBox(height: AppSpacing.s4),
                          Text(
                            'الخطة: ${item.planTitle}',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.s8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              isExpired
                                  ? (treatment.remainingDays == 0
                                      ? 'انتهت المدة'
                                      : 'انتهى منذ ${treatment.remainingDays.abs()} يوم')
                                  : 'يتبقى ${treatment.remainingDays} يوم',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: statusColor,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.message, color: Colors.blue, size: 20),
                                  tooltip: 'إرسال SMS',
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  onPressed: () => MessagingHelper.sendSMSForTreatment(context, ref, treatment),
                                ),
                                const SizedBox(width: AppSpacing.s12),
                                IconButton(
                                  icon: const Icon(Icons.wechat, color: Colors.green, size: 20),
                                  tooltip: 'مراسلة عبر واتساب',
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  onPressed: () => MessagingHelper.sendWhatsAppForTreatment(context, ref, treatment),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: AppColors.error),
              const SizedBox(height: AppSpacing.s16),
              Text('حدث خطأ: $error'),
              TextButton(
                onPressed: () => ref.invalidate(notificationsProvider),
                child: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
