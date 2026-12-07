import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:aheeapp/features/main_layout/presentation/screens/main_layout_screen.dart';
import 'package:aheeapp/features/treatments/domain/entities/treatment.dart';
import 'package:aheeapp/core/widgets/exit_confirmation_dialog.dart';
import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';
import '../widgets/dashboard_summary_card.dart';
import '../widgets/treatment_alert_card.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(dashboardProvider.notifier).loadDashboard();
    });
  }

  Future<void> _onRefresh() async {
    await ref.read(dashboardProvider.notifier).loadDashboard();
  }

  @override
  Widget build(BuildContext context) {
    final dashboardState = ref.watch(dashboardProvider);
    final settings = ref.watch(settingsProvider);
    final docName = settings.doctorName.trim();
    final greetingTitle = docName.isEmpty
        ? 'مرحباً بك دكتور'
        : (docName.startsWith('د.') || docName.startsWith('دكتور')
            ? 'مرحباً بك $docName'
            : 'مرحباً بك د. $docName');

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(greetingTitle, style: Theme.of(context).textTheme.headlineSmall),
            Text(
              'إليك ملخص حالة المرضى والعلاجات اليوم',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.exit_to_app_rounded, color: AppColors.textSecondary),
            tooltip: 'خروج من التطبيق',
            onPressed: () => showExitConfirmationDialog(context),
          ),
        ],
        toolbarHeight: 80,
      ),
      body: dashboardState.when(
        data: (summary) {
          final priorityTreatments = [
            ...summary.expiredTreatments,
            ...summary.endingSoonTreatments,
          ];

          return RefreshIndicator(
            onRefresh: _onRefresh,
            child: ListView(
              padding: AppSpacing.edgeInsetsAll16,
              children: [
                // Summary Cards Section
                Row(
                  children: [
                    Expanded(
                      child: DashboardSummaryCard(
                        title: 'إجمالي المرضى',
                        count: summary.totalPatients,
                        color: AppColors.primary,
                        icon: Icons.people_outline,
                        onTap: () {
                          ref.read(mainLayoutTabProvider.notifier).setTab(1);
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s12),
                    Expanded(
                      child: DashboardSummaryCard(
                        title: 'الخطط العلاجية',
                        count: summary.totalPlans,
                        color: AppColors.secondary,
                        icon: Icons.description_outlined,
                        onTap: () {
                          ref.read(mainLayoutTabProvider.notifier).setTab(1);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s12),
                Row(
                  children: [
                    Expanded(
                      child: DashboardSummaryCard(
                        title: 'علاجات نشطة',
                        count: summary.activeTreatmentsCount,
                        color: AppColors.statusActive,
                        icon: Icons.check_circle_outline,
                        onTap: () => _showTreatmentsModal(
                          context,
                          title: 'العلاجات النشطة',
                          treatments: summary.activeTreatments,
                          color: AppColors.statusActive,
                          filterType: 0,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s12),
                    Expanded(
                      child: DashboardSummaryCard(
                        title: 'تنتهي قريباً',
                        count: summary.endingSoonTreatmentsCount,
                        color: AppColors.statusEndingSoon,
                        icon: Icons.warning_amber_rounded,
                        onTap: () => _showTreatmentsModal(
                          context,
                          title: 'علاجات تنتهي قريباً',
                          treatments: summary.endingSoonTreatments,
                          color: AppColors.statusEndingSoon,
                          filterType: 1,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s12),
                    Expanded(
                      child: DashboardSummaryCard(
                        title: 'منتهية',
                        count: summary.expiredTreatmentsCount,
                        color: AppColors.statusExpired,
                        icon: Icons.error_outline,
                        onTap: () => _showTreatmentsModal(
                          context,
                          title: 'العلاجات المنتهية',
                          treatments: summary.expiredTreatments,
                          color: AppColors.statusExpired,
                          filterType: 2,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s32),
                
                // Priority Treatments Section
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('العلاجات ذات الأولوية', style: Theme.of(context).textTheme.titleLarge),
                    if (priorityTreatments.isNotEmpty)
                      Text(
                        '${priorityTreatments.length} علاجات',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s16),
                
                if (priorityTreatments.isEmpty)
                  _buildEmptyState(context)
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: priorityTreatments.length,
                    separatorBuilder: (context, index) => const SizedBox(height: AppSpacing.s12),
                    itemBuilder: (context, index) {
                      return TreatmentAlertCard(treatment: priorityTreatments[index]);
                    },
                  ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
        error: (error, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, color: AppColors.statusExpired, size: 48),
              const SizedBox(height: AppSpacing.s16),
              Text('حدث خطأ أثناء تحميل البيانات', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.s16),
              ElevatedButton(
                onPressed: _onRefresh,
                child: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s48),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.check_circle_outline, size: 64, color: AppColors.statusActive.withValues(alpha: 0.5)),
          const SizedBox(height: AppSpacing.s16),
          Text(
            'لا توجد علاجات تحتاج إلى متابعة حالياً',
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            'جميع علاجات مرضاك تسير وفق الخطة',
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  void _showTreatmentsModal(
    BuildContext context, {
    required String title,
    required List<Treatment> treatments,
    required Color color,
    int filterType = 0,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Consumer(
          builder: (context, ref, _) {
            final dashAsync = ref.watch(dashboardProvider);
            final currentTreatments = dashAsync.maybeWhen(
              data: (summary) {
                switch (filterType) {
                  case 0: return summary.activeTreatments;
                  case 1: return summary.endingSoonTreatments;
                  case 2: return summary.expiredTreatments;
                  default: return treatments;
                }
              },
              orElse: () => treatments,
            );

            return Container(
              height: MediaQuery.of(context).size.height * 0.75,
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Text(
                              title,
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '${currentTreatments.length}',
                                style: TextStyle(
                                  color: color,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: currentTreatments.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.inbox_outlined, size: 64, color: AppColors.textSecondary.withValues(alpha: 0.5)),
                                const SizedBox(height: 12),
                                Text(
                                  'لا توجد علاجات في هذه القائمة حالياً',
                                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: currentTreatments.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 12),
                            itemBuilder: (_, index) => TreatmentAlertCard(treatment: currentTreatments[index]),
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
