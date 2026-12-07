import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/wathaiqi/data/wathaiqi_presets.dart';
import 'package:aheeapp/features/wathaiqi/domain/entities/wathaiqi_document.dart';
import 'package:aheeapp/features/wathaiqi/presentation/providers/wathaiqi_provider.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/add_edit_wathaiqi_document_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_document_details_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_main_layout_screen.dart';

class WathaiqiOverviewScreen extends ConsumerWidget {
  const WathaiqiOverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).asData?.value;
    final docsAsync = ref.watch(wathaiqiDocumentsProvider);
    final settings = ref.watch(wathaiqiSettingsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 74,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'مرحباً ${user?.fullName ?? 'بك'} — وثائقي',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const Text(
              'متابعة ذكية لمواعيد الوثائق، الغرامات، وصندوق التجديدات',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'إضافة وثيقة جديدة',
            icon: const Icon(Icons.add_circle_outline, color: wathaiqiPrimaryColor),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const AddEditWathaiqiDocumentScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: docsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: wathaiqiPrimaryColor),
        ),
        error: (err, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, color: AppColors.statusExpired, size: 42),
              const SizedBox(height: 12),
              const Text('تعذر تحميل الوثائق'),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () => ref.read(wathaiqiDocumentsProvider.notifier).reload(),
                child: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
        data: (documents) {
          if (documents.isEmpty) {
            return _EmptyOverview(
              onAddNew: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const AddEditWathaiqiDocumentScreen(),
                  ),
                );
              },
              onLoadSample: () async {
                await ref.read(wathaiqiDocumentsProvider.notifier).loadSampleData();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('تم تحميل أمثلة وثائق جاهزة بنجاح.')),
                  );
                }
              },
            );
          }

          final urgentOrExpired = documents.where((d) {
            final s = d.statusWithThreshold(settings.urgentThresholdDays);
            return s == WathaiqiStatus.expired || s == WathaiqiStatus.urgent;
          }).toList();

          final actionQueue = documents.where((d) {
            final s = d.statusWithThreshold(settings.urgentThresholdDays);
            return s != WathaiqiStatus.safe;
          }).take(6).toList();

          final avoidablePenalties = documents
              .where((d) =>
                  d.statusWithThreshold(settings.urgentThresholdDays) !=
                  WathaiqiStatus.safe)
              .fold<double>(0, (sum, d) => sum + d.latePenalty);

          final due30Cost = documents
              .where((d) => d.daysRemaining <= 30)
              .fold<double>(0, (sum, d) => sum + d.estimatedCost);

          final forecast12 = buildWathaiqiForecast(documents, monthsCount: 12);
          final annualTotal =
              forecast12.fold<double>(0, (sum, b) => sum + b.totalCost);
          final monthlyReserve = (annualTotal / 12).ceilToDouble();
          final forecast6 = forecast12.take(6).toList();
          final maxMonthCost = forecast6.fold<double>(
            1,
            (m, b) => b.totalCost > m ? b.totalCost : m,
          );

          final passportAlerts = documents
              .where((d) => d.isPassport && d.daysRemaining <= 180)
              .toList();

          return RefreshIndicator(
            color: wathaiqiPrimaryColor,
            onRefresh: () => ref.read(wathaiqiDocumentsProvider.notifier).reload(),
            child: ListView(
              padding: AppSpacing.edgeInsetsAll16,
              children: [
                // 6-Month Passport Travel Rule Banner
                if (passportAlerts.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.statusEndingSoon.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.statusEndingSoon.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.flight_takeoff_rounded,
                          color: AppColors.statusEndingSoon,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'تنبيه قاعدة السفر (6 أشهر للجواز)',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${passportAlerts.first.title} (${passportAlerts.first.daysRemainingArabicLabel}) — تشترط أغلب الدول بقاء 180 يوماً على الأقل قبل السفر.',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s16),
                ],

                // 4 KPI Cards (2x2 Grid)
                Row(
                  children: [
                    Expanded(
                      child: _KpiTile(
                        title: 'عاجل ومنتهي',
                        value: '${urgentOrExpired.length}',
                        subtitle: 'من أصل ${documents.length} وثيقة',
                        color: urgentOrExpired.isNotEmpty
                            ? AppColors.statusExpired
                            : AppColors.statusActive,
                        icon: Icons.warning_amber_rounded,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s12),
                    Expanded(
                      child: _KpiTile(
                        title: 'غرامات يمكن تفاديها',
                        value: formatWathaiqiCurrency(
                          avoidablePenalties,
                          settings.currency,
                        ),
                        subtitle: 'بالتجديد قبل الموعد',
                        color: AppColors.statusEndingSoon,
                        icon: Icons.gavel_outlined,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s12),
                Row(
                  children: [
                    Expanded(
                      child: _KpiTile(
                        title: 'مستحق خلال 30 يوماً',
                        value: formatWathaiqiCurrency(
                          due30Cost,
                          settings.currency,
                        ),
                        subtitle: 'تكلفة الاستحقاقات القريبة',
                        color: AppColors.primary,
                        icon: Icons.calendar_today_outlined,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s12),
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () =>
                            ref.read(wathaiqiTabProvider.notifier).setTab(3),
                        child: _KpiTile(
                          title: 'الادخار الشهري المقترح',
                          value: formatWathaiqiCurrency(
                            monthlyReserve,
                            settings.currency,
                          ),
                          subtitle: 'صندوق التجديدات السنوي',
                          color: wathaiqiPrimaryColor,
                          icon: Icons.savings_outlined,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s24),

                // Urgent Action Queue
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'قائمة الإجراءات القريبة',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          ref.read(wathaiqiTabProvider.notifier).setTab(1),
                      child: const Text(
                        'عرض الكل',
                        style: TextStyle(color: wathaiqiPrimaryColor),
                      ),
                    ),
                  ],
                ),
                if (actionQueue.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        children: const [
                          Icon(Icons.check_circle_outline,
                              color: AppColors.statusActive, size: 32),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'وضعك ممتاز! لا توجد وثائق منتهية أو قريبة الانتهاء حالياً.',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...actionQueue.map(
                    (doc) => _UrgentDocumentCard(
                      doc: doc,
                      settings: settings,
                      onOpen: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                WathaiqiDocumentDetailsScreen(documentId: doc.id),
                          ),
                        );
                      },
                    ),
                  ),

                const SizedBox(height: AppSpacing.s24),

                // 6-Month Mini Forecast Chart
                Text(
                  'توقعات الأشهر الستة القادمة',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.s12),
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: SizedBox(
                      height: 150,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: forecast6.map((bucket) {
                          final fraction = bucket.totalCost > 0
                              ? (bucket.totalCost / maxMonthCost).clamp(0.12, 1.0)
                              : 0.05;
                          return Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Text(
                                    bucket.totalCost > 0
                                        ? bucket.totalCost.round().toString()
                                        : '0',
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: AppColors.textSecondary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 6),
                                  Expanded(
                                    child: Align(
                                      alignment: Alignment.bottomCenter,
                                      child: FractionallySizedBox(
                                        heightFactor: fraction,
                                        child: Container(
                                          width: double.infinity,
                                          decoration: BoxDecoration(
                                            color: bucket.totalCost > 0
                                                ? wathaiqiPrimaryColor
                                                : Colors.grey.withValues(alpha: 0.2),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    bucket.shortLabel,
                                    style: const TextStyle(fontSize: 10),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _EmptyOverview extends StatelessWidget {
  final VoidCallback onAddNew;
  final VoidCallback onLoadSample;

  const _EmptyOverview({
    required this.onAddNew,
    required this.onLoadSample,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: wathaiqiPrimaryColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.verified_user_rounded,
                color: wathaiqiPrimaryColor,
                size: 38,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'أهلاً بك في نظام وثائقي',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'ابدأ بإضافة وثائقك الرسمية، تأمين المركبة، عقود الإيجار والاشتراكات لمتابعة مواعيدها وتفادي الغرامات.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, height: 1.5),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onAddNew,
                style: FilledButton.styleFrom(
                  backgroundColor: wathaiqiPrimaryColor,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: const Icon(Icons.add),
                label: const Text('إضافة أول وثيقة'),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onLoadSample,
                style: OutlinedButton.styleFrom(
                  foregroundColor: wathaiqiPrimaryColor,
                  side: const BorderSide(color: wathaiqiPrimaryColor),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: const Icon(Icons.auto_awesome_outlined),
                label: const Text('تحميل أمثلة جاهزة للتجربة'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final Color color;
  final IconData icon;

  const _KpiTile({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(icon, size: 18, color: color),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _UrgentDocumentCard extends StatelessWidget {
  final WathaiqiDocument doc;
  final WathaiqiSettings settings;
  final VoidCallback onOpen;

  const _UrgentDocumentCard({
    required this.doc,
    required this.settings,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final status = doc.statusWithThreshold(settings.urgentThresholdDays);
    final statusColor = switch (status) {
      WathaiqiStatus.expired || WathaiqiStatus.urgent => AppColors.statusExpired,
      WathaiqiStatus.warning => AppColors.statusEndingSoon,
      WathaiqiStatus.safe => AppColors.statusActive,
    };
    final safeUrl = WathaiqiDocument.sanitizeUrl(doc.renewalUrl);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
      ),
      child: ListTile(
        onTap: onOpen,
        leading: CircleAvatar(
          backgroundColor: statusColor.withValues(alpha: 0.12),
          child: Icon(doc.category.icon, color: statusColor, size: 20),
        ),
        title: Text(
          doc.title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        subtitle: Text(
          '${doc.holder} · ${doc.daysRemainingArabicLabel} · ${WathaiqiDocument.formatIsoDate(doc.expiryDate)}',
          style: TextStyle(fontSize: 12, color: statusColor),
        ),
        trailing: safeUrl != null
            ? IconButton(
                tooltip: 'فتح بوابة التجديد',
                icon: const Icon(Icons.open_in_new, size: 18, color: wathaiqiPrimaryColor),
                onPressed: () async {
                  final uri = Uri.tryParse(safeUrl);
                  if (uri != null && await canLaunchUrl(uri)) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
              )
            : const Icon(Icons.chevron_left),
      ),
    );
  }
}
