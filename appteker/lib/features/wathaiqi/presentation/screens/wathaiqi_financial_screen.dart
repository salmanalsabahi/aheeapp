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
        title: const Text('حاسبة المصاريف والادخار'),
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
                  'PDF',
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

          final peakMonth = forecast.reduce(
            (max, curr) => curr.totalCost > max.totalCost ? curr : max,
          );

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
              // 1. Plain-Arabic Guide Banner explaining what this page is & how it works
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: wathaiqiPrimaryColor.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: wathaiqiPrimaryColor.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.savings_outlined,
                          color: wathaiqiPrimaryColor,
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'ما فائدة هذه الصفحة؟',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                              color: wathaiqiPrimaryColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'تجمع هذه الحاسبة تلقائياً التكاليف التي سجلتها في وثائقك وفواتيرك خلال 12 شهراً القادمة، وتقسمها لك إلى مبلغ شهري ثابت توفره براحة حتى لا تتفاجأ بمصاريف كبيرة دفعة واحدة.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.45,
                      ),
                    ),
                    if (annualBase == 0) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardColor,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Colors.grey.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.info_outline,
                              size: 18,
                              color: AppColors.statusEndingSoon,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'لم تُضف تكاليف بعد. لإظهار الحسابات، افتح أي وثيقة وأدخل «التكلفة التقديرية».',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                ref
                                    .read(wathaiqiDocumentsFilterProvider
                                        .notifier)
                                    .setFilter('all');
                                ref
                                    .read(wathaiqiTabProvider.notifier)
                                    .setTab(1);
                              },
                              child: const Text(
                                'وثائقي',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: wathaiqiPrimaryColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s16),

              // 2. Clear 2x2 Summary Cards
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _FinanceMetricCard(
                        label: 'كم أُوفّر كل شهر؟',
                        value: formatWathaiqiCurrency(
                          monthlyContribution,
                          settings.currency,
                        ),
                        subtitle:
                            'مبلغ شهري ثابت يغطي كل مصاريف السنة',
                        color: wathaiqiPrimaryColor,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _FinanceMetricCard(
                        label: 'إجمالي مصاريف السنة',
                        value: formatWathaiqiCurrency(
                          annualBuffered,
                          settings.currency,
                        ),
                        subtitle: _bufferRate > 0
                            ? 'الأساس ${formatWathaiqiCurrency(annualBase, settings.currency)} + ${(_bufferRate * 100).round()}% احتياط'
                            : 'مجموع تكاليف 12 شهراً بالضبط',
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _FinanceMetricCard(
                        label: 'مبلغ بداية احتياطي اليوم',
                        value: formatWathaiqiCurrency(
                          seedCushion,
                          settings.currency,
                        ),
                        subtitle: seedCushion == 0
                            ? 'لا تحتاج رصيد بداية — التوفير الشهري يكفي'
                            : 'مبلغ جاهز اليوم للفواتير القريبة جداً',
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _FinanceMetricCard(
                        label: 'أثقل شهر في المصاريف',
                        value: formatWathaiqiCurrency(
                          peakMonth.totalCost,
                          settings.currency,
                        ),
                        subtitle: peakMonth.totalCost > 0
                            ? 'في شهر ${peakMonth.fullLabel}'
                            : 'لا توجد التزامات مسجلة حالياً',
                        color: peakMonth.totalCost > monthlyContribution
                            ? AppColors.statusEndingSoon
                            : AppColors.statusActive,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s16),

              // 3. Simple Safety Buffer Selector
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'احتياطي لزيادة الأسعار أو الطوارئ:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'يمكنك إضافة نسبة احتياط بسيطة تحسباً لتغير الرسوم عند التجديد:',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<double>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                              value: 0.0,
                              label: Text('0% بدون', overflow: TextOverflow.ellipsis),
                            ),
                            ButtonSegment(
                              value: 0.10,
                              label: Text('10% احتياط', overflow: TextOverflow.ellipsis),
                            ),
                            ButtonSegment(
                              value: 0.15,
                              label: Text('15% أمان', overflow: TextOverflow.ellipsis),
                            ),
                          ],
                          selected: {_bufferRate},
                          onSelectionChanged: (set) =>
                              setState(() => _bufferRate = set.first),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: AppSpacing.s20),
              Text(
                'مصاريفك خلال الـ 12 شهراً القادمة',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'اضغط على أي شهر لمعرفة ما ستدفعه فيه — البرتقالي يعني شهراً مصاريفه أعلى من المتوسط:',
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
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
                            width: 54,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? wathaiqiPrimaryColor.withValues(alpha: 0.12)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                              border: selected
                                  ? Border.all(
                                      color: wathaiqiPrimaryColor
                                          .withValues(alpha: 0.45),
                                    )
                                  : null,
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
                        'ما ستدفعه في ${selectedBucket.fullLabel}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        selectedBucket.items.isEmpty
                            ? 'لا توجد فواتير أو تجديدات مسجلة في هذا الشهر'
                            : '${selectedBucket.items.length} التزام — اضغط على أي بند لعرضه أو تعديل تكلفته',
                        style: const TextStyle(fontSize: 11),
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
                          'شهر خفيف! ما توفره في هذا الشهر يظل رصيداً جاهزاً للأشهر القادمة.',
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
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                formatWathaiqiCurrency(
                                  item.cost,
                                  settings.currency,
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.chevron_left,
                                size: 16,
                                color: AppColors.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              if (sortedCats.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.s20),
                Text(
                  'أين تذهب مصاريفك؟ (حسب الفئة)',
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

              const SizedBox(height: AppSpacing.s16),
              // Collapsible 12-Month Detailed Ledger (keeps UI clean until expanded)
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
                ),
                clipBehavior: Clip.antiAlias,
                child: ExpansionTile(
                  title: const Text(
                    'جدول خطة الادخار الشهري (12 شهراً)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                  ),
                  subtitle: const Text(
                    'اضغط هنا لعرض الرصيد المتراكم شهراً بشهر',
                    style: TextStyle(fontSize: 11.5),
                  ),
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
                          'ادخار: +${formatWathaiqiCurrency(monthlyContribution, settings.currency)}  ·  دفع: -${formatWathaiqiCurrency(b.totalCost, settings.currency)}',
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text(
                              'المتبقي بالصندوق',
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
                  'طباعة أو حفظ خطة المصاريف (PDF)',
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
  final String subtitle;
  final Color color;

  const _FinanceMetricCard({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              color: AppColors.textSecondary,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}
