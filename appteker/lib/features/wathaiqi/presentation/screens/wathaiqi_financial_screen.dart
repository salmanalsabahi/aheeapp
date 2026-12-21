import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/features/wathaiqi/data/wathaiqi_pdf_exporter.dart';
import 'package:aheeapp/features/wathaiqi/data/wathaiqi_presets.dart';
import 'package:aheeapp/features/wathaiqi/domain/entities/wathaiqi_document.dart';
import 'package:aheeapp/features/wathaiqi/presentation/providers/wathaiqi_provider.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_document_details_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_main_layout_screen.dart';

class WathaiqiFinancialScreen extends ConsumerStatefulWidget {
  const WathaiqiFinancialScreen({super.key});

  @override
  ConsumerState<WathaiqiFinancialScreen> createState() =>
      _WathaiqiFinancialScreenState();
}

class _WathaiqiFinancialScreenState
    extends ConsumerState<WathaiqiFinancialScreen> {
  double _bufferRate = 0.10;
  int _selectedMonthIndex = 0;

  void _openPdfPreview({
    required List<MonthlyForecastBucket> forecast,
    required double annualBase,
    required double annualBuffered,
    required double monthlyContribution,
    required double seedCushion,
    required String currency,
  }) {
    showWathaiqiFinancialPdfPreview(
      context: context,
      forecast: forecast,
      annualBase: annualBase,
      annualBuffered: annualBuffered,
      monthlyContribution: monthlyContribution,
      seedCushion: seedCushion,
      bufferRate: _bufferRate,
      currency: currency,
    );
  }

  @override
  Widget build(BuildContext context) {
    final docsAsync = ref.watch(wathaiqiDocumentsProvider);
    final settings = ref.watch(wathaiqiSettingsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('صندوق التجديدات'),
        actions: [
          if (docsAsync.hasValue)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: TextButton.icon(
                onPressed: () {
                  final documents = docsAsync.value ?? const [];
                  final forecast =
                      buildWathaiqiForecast(documents, monthsCount: 12);
                  final annualBase = forecast.fold<double>(
                    0,
                    (sum, b) => sum + b.totalCost,
                  );
                  final annualBuffered =
                      (annualBase * (1 + _bufferRate)).ceilToDouble();
                  final monthlyContribution =
                      (annualBuffered / 12).ceilToDouble();
                  double runningBalance = 0;
                  double lowestBalance = 0;
                  for (final b in forecast) {
                    runningBalance += monthlyContribution - b.totalCost;
                    if (runningBalance < lowestBalance) {
                      lowestBalance = runningBalance;
                    }
                  }
                  final seedCushion =
                      lowestBalance < 0 ? lowestBalance.abs() : 0.0;
                  _openPdfPreview(
                    forecast: forecast,
                    annualBase: annualBase,
                    annualBuffered: annualBuffered,
                    monthlyContribution: monthlyContribution,
                    seedCushion: seedCushion,
                    currency: settings.currency,
                  );
                },
                icon: const Icon(
                  Icons.picture_as_pdf_outlined,
                  size: 18,
                  color: wathaiqiPrimaryColor,
                ),
                label: const Text(
                  'طباعة / PDF',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: wathaiqiPrimaryColor,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: docsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: wathaiqiPrimaryColor),
        ),
        error: (_, _) => const Center(child: Text('تعذر تحميل الخطة المالية')),
        data: (documents) {
          final forecast = buildWathaiqiForecast(documents, monthsCount: 12);
          final annualBase =
              forecast.fold<double>(0, (sum, b) => sum + b.totalCost);
          final annualBuffered = (annualBase * (1 + _bufferRate)).ceilToDouble();
          final monthlyContribution = (annualBuffered / 12).ceilToDouble();

          double runningBalance = 0;
          double lowestBalance = 0;
          for (final b in forecast) {
            runningBalance += monthlyContribution - b.totalCost;
            if (runningBalance < lowestBalance) {
              lowestBalance = runningBalance;
            }
          }
          final seedCushion = lowestBalance < 0 ? lowestBalance.abs() : 0.0;

          final maxBar = forecast.fold<double>(
            monthlyContribution > 1 ? monthlyContribution : 1,
            (m, b) => b.totalCost > m ? b.totalCost : m,
          );

          final safeIndex = _selectedMonthIndex.clamp(0, forecast.length - 1);
          final selectedBucket = forecast[safeIndex];

          final catTotals = <WathaiqiCategory, double>{};
          for (final b in forecast) {
            for (final item in b.items) {
              catTotals[item.category] =
                  (catTotals[item.category] ?? 0) + item.cost;
            }
          }
          final sortedCats = catTotals.entries.toList()
            ..sort((a, b) => b.value.compareTo(a.value));

          return ListView(
            padding: AppSpacing.edgeInsetsAll16,
            children: [
              // Safety Buffer Toggle + Quick PDF Action
              Row(
                children: [
                  const Text(
                    'هامش الأمان:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SegmentedButton<double>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: 0.0, label: Text('0%')),
                        ButtonSegment(value: 0.10, label: Text('10%')),
                        ButtonSegment(value: 0.15, label: Text('15%')),
                      ],
                      selected: {_bufferRate},
                      onSelectionChanged: (set) =>
                          setState(() => _bufferRate = set.first),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s16),

              // Summary Cards
              Row(
                children: [
                  Expanded(
                    child: _FinanceMetricCard(
                      label: 'الادخار الشهري',
                      value: formatWathaiqiCurrency(
                        monthlyContribution,
                        settings.currency,
                      ),
                      color: wathaiqiPrimaryColor,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: _FinanceMetricCard(
                      label: 'رصيد بداية مقترح',
                      value: formatWathaiqiCurrency(
                        seedCushion,
                        settings.currency,
                      ),
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s12),
              _FinanceMetricCard(
                label: 'إجمالي التزامات 12 شهراً (مع هامش الأمان)',
                value:
                    '${formatWathaiqiCurrency(annualBase, settings.currency)}  ←  ${formatWathaiqiCurrency(annualBuffered, settings.currency)}',
                color: AppColors.textPrimary,
              ),

              const SizedBox(height: AppSpacing.s24),
              Text(
                'التدفق الشهري (انقر على أي شهر للتفاصيل)',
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
                  padding: const EdgeInsets.all(14),
                  child: SizedBox(
                    height: 170,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: forecast.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final bucket = forecast[index];
                        final selected = index == safeIndex;
                        final fraction = bucket.totalCost > 0
                            ? (bucket.totalCost / maxBar).clamp(0.1, 1.0)
                            : 0.05;
                        final isPeak = bucket.totalCost > monthlyContribution;

                        return GestureDetector(
                          onTap: () => setState(() => _selectedMonthIndex = index),
                          child: Container(
                            width: 52,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? wathaiqiPrimaryColor.withValues(alpha: 0.12)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  bucket.totalCost > 0
                                      ? bucket.totalCost.round().toString()
                                      : '0',
                                  style: const TextStyle(fontSize: 10),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 6),
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: FractionallySizedBox(
                                      heightFactor: fraction,
                                      child: Container(
                                        width: 24,
                                        decoration: BoxDecoration(
                                          color: bucket.totalCost == 0
                                              ? Colors.grey.withValues(alpha: 0.25)
                                              : isPeak
                                                  ? AppColors.statusEndingSoon
                                                  : wathaiqiPrimaryColor,
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  bucket.shortLabel,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: selected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    color: selected ? wathaiqiPrimaryColor : null,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),

              const SizedBox(height: AppSpacing.s16),
              // Selected Month Drill-down
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListTile(
                      title: Text(
                        'التزامات ${selectedBucket.fullLabel}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      trailing: Text(
                        formatWathaiqiCurrency(
                          selectedBucket.totalCost,
                          settings.currency,
                        ),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: wathaiqiPrimaryColor,
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    if (selectedBucket.items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'لا توجد مدفوعات مجدولة في هذا الشهر.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      )
                    else
                      ...selectedBucket.items.map(
                        (item) => ListTile(
                          dense: true,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => WathaiqiDocumentDetailsScreen(
                                documentId: item.docId,
                              ),
                            ),
                          ),
                          title: Text(item.title),
                          subtitle: Text(
                            '${item.holder} · ${WathaiqiDocument.formatIsoDate(item.dueDate)}',
                          ),
                          trailing: Text(
                            formatWathaiqiCurrency(item.cost, settings.currency),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              if (sortedCats.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.s24),
                Text(
                  'توزيع التكاليف حسب الفئة',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.s8),
                ...sortedCats.map((entry) {
                  final pct =
                      annualBase > 0 ? (entry.value / annualBase) : 0.0;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                entry.key.arabicLabel,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${formatWathaiqiCurrency(entry.value, settings.currency)} (${(pct * 100).round()}%)',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        LinearProgressIndicator(
                          value: pct.clamp(0.03, 1.0),
                          color: wathaiqiPrimaryColor,
                          backgroundColor: Colors.grey.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                  );
                }),
              ],

              const SizedBox(height: AppSpacing.s24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'جدول خطة صندوق التجديدات (12 شهراً)',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _openPdfPreview(
                      forecast: forecast,
                      annualBase: annualBase,
                      annualBuffered: annualBuffered,
                      monthlyContribution: monthlyContribution,
                      seedCushion: seedCushion,
                      currency: settings.currency,
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: wathaiqiPrimaryColor,
                      side: const BorderSide(color: wathaiqiPrimaryColor),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.print_outlined, size: 16),
                    label: const Text(
                      'طباعة / PDF',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
                ),
                child: Column(
                  children: () {
                    double cumulative = seedCushion;
                    return forecast.map((b) {
                      cumulative =
                          cumulative + monthlyContribution - b.totalCost;
                      return ListTile(
                        dense: true,
                        title: Text(
                          '${b.fullLabel} (${b.count} التزام)',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        subtitle: Text(
                          'ادخار: +${formatWathaiqiCurrency(monthlyContribution, settings.currency)}  ·  استحقاق: -${formatWathaiqiCurrency(b.totalCost, settings.currency)}',
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text(
                              'رصيد الصندوق',
                              style: TextStyle(
                                fontSize: 10,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            Text(
                              formatWathaiqiCurrency(
                                cumulative,
                                settings.currency,
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                color: wathaiqiPrimaryColor,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList();
                  }(),
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              FilledButton.icon(
                onPressed: () => _openPdfPreview(
                  forecast: forecast,
                  annualBase: annualBase,
                  annualBuffered: annualBuffered,
                  monthlyContribution: monthlyContribution,
                  seedCushion: seedCushion,
                  currency: settings.currency,
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: wathaiqiPrimaryColor,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text(
                  'طباعة أو تصدير خطة الصندوق (PDF)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FinanceMetricCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _FinanceMetricCard({
    required this.label,
    required this.value,
    required this.color,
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
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
