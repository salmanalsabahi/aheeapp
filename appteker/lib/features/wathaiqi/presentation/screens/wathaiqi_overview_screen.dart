import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/wathaiqi/data/hijri_converter.dart';
import 'package:aheeapp/features/wathaiqi/data/wathaiqi_presets.dart';
import 'package:aheeapp/features/wathaiqi/domain/entities/wathaiqi_document.dart';
import 'package:aheeapp/features/wathaiqi/presentation/providers/wathaiqi_provider.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/add_edit_wathaiqi_document_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_document_details_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_main_layout_screen.dart';

class WathaiqiOverviewScreen extends ConsumerStatefulWidget {
  const WathaiqiOverviewScreen({super.key});

  @override
  ConsumerState<WathaiqiOverviewScreen> createState() =>
      _WathaiqiOverviewScreenState();
}

class _WathaiqiOverviewScreenState
    extends ConsumerState<WathaiqiOverviewScreen> {
  bool _showQuickGuide = true;

  void _openAddWithPreset(BuildContext context, [WathaiqiPreset? preset]) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AddEditWathaiqiDocumentScreen(initialPreset: preset),
      ),
    );
  }

  Future<void> _showQuickRenewDialog(
    BuildContext context,
    WathaiqiDocument doc,
    String currency,
  ) async {
    final suggestedNext = doc.recurrence.addToDate(doc.expiryDate);
    DateTime pickedDate = suggestedNext;
    final costCtrl = TextEditingController(
      text: doc.estimatedCost > 0 ? '${doc.estimatedCost.round()}' : '0',
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: Text('تسجيل تجديد: ${doc.title}'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'سيتم تحديث تاريخ انتهاء الوثيقة للموعد الجديد وحفظ العملية في السجل:',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: ctx,
                        initialDate: pickedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2045),
                      );
                      if (d != null) {
                        setDialogState(() => pickedDate = d);
                      }
                    },
                    icon: const Icon(Icons.event_outlined),
                    label: Text(
                      'تاريخ الانتهاء الجديد: ${WathaiqiDocument.formatIsoDate(pickedDate)}',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: costCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'المبلغ المدفوع للتجديد ($currency)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('إلغاء'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  style: FilledButton.styleFrom(
                    backgroundColor: wathaiqiPrimaryColor,
                  ),
                  child: const Text('تأكيد التجديد'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed == true) {
      final paidCost = double.tryParse(costCtrl.text.trim()) ?? doc.estimatedCost;
      await ref.read(wathaiqiDocumentsProvider.notifier).renewDocument(
            doc: doc,
            newExpiryDate: pickedDate,
            actualCost: paidCost,
            note: 'تجديد سريع من الرئيسية',
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'تم تجديد "${doc.title}" حتى ${WathaiqiDocument.formatIsoDate(pickedDate)}',
            ),
          ),
        );
      }
    }
  }

  void _showQuickPresetsBottomSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'إضافة سريعة بضغطة واحدة (قوالب جاهزة)',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const Text(
                  'اختر نوع الوثيقة لتفتح لك استمارة جاهزة بكل بياناتها وتحدد فقط تاريخ الانتهاء:',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ...wathaiqiPresets.map(
                      (preset) => ActionChip(
                        avatar: Icon(
                          preset.category.icon,
                          size: 16,
                          color: wathaiqiPrimaryColor,
                        ),
                        label: Text(
                          '+ ${preset.title}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _openAddWithPreset(context, preset);
                        },
                      ),
                    ),
                    ActionChip(
                      avatar: const Icon(
                        Icons.add_circle_outline,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      label: const Text(
                        'وثيقة أخرى مخصصة...',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _openAddWithPreset(context);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).asData?.value;
    final docsAsync = ref.watch(wathaiqiDocumentsProvider);
    final settings = ref.watch(wathaiqiSettingsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'أهلاً ${user?.fullName ?? 'بك'} في وثائقي',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const Text(
              'ملخص حالة الوثائق والمواعيد العاجلة وحاسبة الادخار',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'قوالب إضافة سريعة',
            icon: const Icon(
              Icons.auto_awesome_outlined,
              color: wathaiqiPrimaryColor,
            ),
            onPressed: () => _showQuickPresetsBottomSheet(context),
          ),
          IconButton(
            tooltip:
                _showQuickGuide ? 'إخفاء التعليمات' : 'كيف أستخدم التطبيق؟',
            icon: Icon(
              _showQuickGuide
                  ? Icons.help_rounded
                  : Icons.help_outline_rounded,
              color: wathaiqiPrimaryColor,
            ),
            onPressed: () {
              setState(() => _showQuickGuide = !_showQuickGuide);
            },
          ),
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: FilledButton.icon(
              onPressed: () => _openAddWithPreset(context),
              style: FilledButton.styleFrom(
                backgroundColor: wathaiqiPrimaryColor,
                foregroundColor: Colors.white,
                visualDensity: VisualDensity.compact,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.add, size: 16),
              label: const Text(
                'إضافة وثيقة',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ),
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
              const Icon(Icons.error_outline,
                  color: AppColors.statusExpired, size: 42),
              const SizedBox(height: 12),
              const Text('تعذر تحميل الوثائق'),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () =>
                    ref.read(wathaiqiDocumentsProvider.notifier).reload(),
                child: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
        data: (documents) {
          if (documents.isEmpty) {
            return _EmptyOverview(
              onAddNew: () => _openAddWithPreset(context),
              onLoadSample: () async {
                await ref
                    .read(wathaiqiDocumentsProvider.notifier)
                    .loadSampleData();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('تم تحميل أمثلة وثائق جاهزة بنجاح.')),
                  );
                }
              },
            );
          }

          final urgentOrExpired = documents.where((d) {
            final s = d.statusWithThreshold(settings.urgentThresholdDays);
            return s == WathaiqiStatus.expired || s == WathaiqiStatus.urgent;
          }).toList();

          final warningDocs = documents.where((d) {
            final s = d.statusWithThreshold(settings.urgentThresholdDays);
            return s == WathaiqiStatus.warning;
          }).toList();

          final safeDocs = documents.where((d) {
            final s = d.statusWithThreshold(settings.urgentThresholdDays);
            return s == WathaiqiStatus.safe;
          }).toList();

          final actionQueue = documents.where((d) {
            final s = d.statusWithThreshold(settings.urgentThresholdDays);
            return s != WathaiqiStatus.safe;
          }).toList();

          final avoidablePenalties = documents
              .where((d) =>
                  d.statusWithThreshold(settings.urgentThresholdDays) !=
                  WathaiqiStatus.safe)
              .fold<double>(0, (sum, d) => sum + d.latePenalty);

          final forecast12 = buildWathaiqiForecast(documents, monthsCount: 12);
          final annualTotal =
              forecast12.fold<double>(0, (sum, b) => sum + b.totalCost);
          final monthlyReserve = (annualTotal / 12).ceilToDouble();

          final passportAlerts = documents
              .where((d) => d.isPassport && d.daysRemaining <= 180)
              .toList();

          return RefreshIndicator(
            color: wathaiqiPrimaryColor,
            onRefresh: () =>
                ref.read(wathaiqiDocumentsProvider.notifier).reload(),
            child: ListView(
              padding: AppSpacing.edgeInsetsAll16,
              children: [
                // 1. Immediate Top: 4 Rich Plain-Arabic Summary Cards
                _DetailedSummaryCard(
                  title: 'تحتاج تجديد الآن (عاجلة/منتهية)',
                  primaryValue: '${urgentOrExpired.length}',
                  unitLabel: 'وثيقة من أصل ${documents.length}',
                  subtitle:
                      'وثائق انتهت أو باقي عليها أقل من ${settings.urgentThresholdDays} يوماً',
                  accentColor: urgentOrExpired.isNotEmpty
                      ? AppColors.statusExpired
                      : AppColors.statusActive,
                  trailingWidget: Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: urgentOrExpired.isNotEmpty
                        ? AppColors.statusExpired
                        : AppColors.statusActive,
                  ),
                ),
                const SizedBox(height: 10),
                _DetailedSummaryCard(
                  title: 'اقترب موعدها (تنبيه مبكر)',
                  primaryValue: '${warningDocs.length}',
                  unitLabel: 'وثيقة قريبة',
                  subtitle:
                      'غرامات تأخير يمكنك تفاديها: ${formatWathaiqiCurrency(avoidablePenalties, settings.currency)}',
                  accentColor: AppColors.statusEndingSoon,
                  trailingWidget: const Text(
                    'للتجهيز المبكر',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                _DetailedSummaryCard(
                  title: 'سارية ومطمئنة',
                  primaryValue: '${safeDocs.length}',
                  unitLabel: 'وثيقة سارية',
                  subtitle: 'صلاحيتها طويلة ولا تحتاج لأي إجراء حالياً',
                  accentColor: AppColors.statusActive,
                  trailingWidget: const Icon(
                    Icons.check_circle_outline_rounded,
                    size: 18,
                    color: AppColors.statusActive,
                  ),
                ),
                const SizedBox(height: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () =>
                      ref.read(wathaiqiTabProvider.notifier).setTab(4),
                  child: _DetailedSummaryCard(
                    title: 'كم أدخر شهرياً للتجديدات؟',
                    primaryValue: formatWathaiqiCurrency(
                      monthlyReserve,
                      settings.currency,
                    ),
                    unitLabel: '/ شهرياً',
                    subtitle:
                        'لتغطية إجمالي ${formatWathaiqiCurrency(annualTotal, settings.currency)} طوال السنة',
                    accentColor: wathaiqiPrimaryColor,
                    trailingWidget: const Text(
                      'فتح الحاسبة',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: wathaiqiPrimaryColor,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.s16),

                // 2. 6-Month Passport Travel Rule Banner
                if (passportAlerts.isNotEmpty) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () =>
                        ref.read(wathaiqiTabProvider.notifier).setTab(2),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color:
                            AppColors.statusEndingSoon.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color:
                              AppColors.statusEndingSoon.withValues(alpha: 0.4),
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
                                  'تنبيه السفر الدولي: صلاحية الجواز أقل من 6 أشهر',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${passportAlerts.first.title} (${passportAlerts.first.daysRemainingArabicLabel}) — تشترط أغلب الدول بقاء 180 يوماً على الأقل في الجواز للسفر.',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 14,
                            color: AppColors.statusEndingSoon,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s16),
                ],

                // 3. Urgent & Upcoming Action Cards
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'وثائق تحتاج انتباهك قريباً (${actionQueue.length})',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Text(
                            'مرتبة حسب الأقرب انتهاءً — اضغط «تجديد الآن» بعد تجديدها',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          ref.read(wathaiqiTabProvider.notifier).setTab(1),
                      child: const Text(
                        'كل الوثائق',
                        style: TextStyle(
                          color: wathaiqiPrimaryColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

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
                              'كل وثائقك سارية ومطمئنة! لا توجد أي وثيقة منتهية أو قريبة الانتهاء حالياً.',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...actionQueue.map(
                    (doc) => _ClearActionDocumentCard(
                      doc: doc,
                      settings: settings,
                      onOpenDetails: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => WathaiqiDocumentDetailsScreen(
                              documentId: doc.id,
                            ),
                          ),
                        );
                      },
                      onQuickRenew: () => _showQuickRenewDialog(
                        context,
                        doc,
                        settings.currency,
                      ),
                    ),
                  ),

                const SizedBox(height: AppSpacing.s16),

                // 4. Quick Navigation Shortcuts to Other Sections
                const Text(
                  'أدوات وثائقي المساعدة:',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _QuickSectionShortcut(
                        icon: Icons.calendar_month_rounded,
                        title: 'التقويم الهجري والميلادي',
                        subtitle: 'عرض مواعيد الانتهاء بالشهر',
                        color: wathaiqiPrimaryColor,
                        onTap: () =>
                            ref.read(wathaiqiTabProvider.notifier).setTab(3),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _QuickSectionShortcut(
                        icon: Icons.shield_rounded,
                        title: 'بطاقة الطوارئ والسفر',
                        subtitle: 'ملخص أرقام وثائقك للطوارئ',
                        color: AppColors.primary,
                        onTap: () =>
                            ref.read(wathaiqiTabProvider.notifier).setTab(2),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s16),

                // 5. Quick 1-Tap Document Templates Strip (Relocated to bottom)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.grey.withValues(alpha: 0.22),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'إضافة سريعة بضغطة واحدة (قوالب جاهزة):',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'اضغط على نوع الوثيقة لتفتح لك جاهزة بكل بياناتها وتحدد فقط تاريخ الانتهاء:',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ...wathaiqiPresets.map(
                            (preset) => ActionChip(
                              avatar: Icon(
                                preset.category.icon,
                                size: 16,
                                color: wathaiqiPrimaryColor,
                              ),
                              label: Text(
                                '+ ${preset.title}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              onPressed: () =>
                                  _openAddWithPreset(context, preset),
                            ),
                          ),
                          ActionChip(
                            avatar: const Icon(
                              Icons.add_circle_outline,
                              size: 16,
                              color: AppColors.primary,
                            ),
                            label: const Text(
                              'وثيقة أخرى مخصصة...',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onPressed: () => _openAddWithPreset(context),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // 6. Beginner 3-Step Guide Card (Relocated to bottom)
                if (_showQuickGuide) ...[
                  const SizedBox(height: AppSpacing.s16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: wathaiqiPrimaryColor.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: wathaiqiPrimaryColor.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Expanded(
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.lightbulb_outline_rounded,
                                    color: wathaiqiPrimaryColor,
                                    size: 18,
                                  ),
                                  SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      'كيف تستخدم «وثائقي» في 3 خطوات؟',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13.5,
                                        color: wathaiqiPrimaryColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            InkWell(
                              onTap: () =>
                                  setState(() => _showQuickGuide = false),
                              child: const Text(
                                'إخفاء',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: wathaiqiPrimaryColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const _GuideStepRow(
                          number: '1',
                          title: 'أضف وثيقتك بضغطة واحدة:',
                          description:
                              'اختر من القوالب الجاهزة (هوية، جواز، تأمين، إيجار) وحدد تاريخ انتهائها بالميلادي أو الهجري.',
                        ),
                        const SizedBox(height: 6),
                        const _GuideStepRow(
                          number: '2',
                          title: 'راقب العداد الملون:',
                          description:
                              'الأحمر يعني منتهية أو عاجلة جداً، البرتقالي اقترب موعدها، والأخضر سارية ومطمئنة.',
                        ),
                        const SizedBox(height: 6),
                        const _GuideStepRow(
                          number: '3',
                          title: 'جدّد واعرف مصاريفك:',
                          description:
                              'اضغط زر «تجديد الآن» بعد تجديد أي وثيقة، وافتح تبويب «المصاريف» لمعرفة كم تدخر شهرياً.',
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _GuideStepRow extends StatelessWidget {
  final String number;
  final String title;
  final String description;

  const _GuideStepRow({
    required this.number,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: wathaiqiPrimaryColor,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            number,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: DefaultTextStyle.of(context).style.copyWith(
                    fontSize: 12,
                    height: 1.4,
                  ),
              children: [
                TextSpan(
                  text: '$title ',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                TextSpan(
                  text: description,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _QuickSectionShortcut extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _QuickSectionShortcut({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.withValues(alpha: 0.22)),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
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
      child: SingleChildScrollView(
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

class _DetailedSummaryCard extends StatelessWidget {
  final String title;
  final String primaryValue;
  final String unitLabel;
  final String subtitle;
  final Color accentColor;
  final Widget trailingWidget;

  const _DetailedSummaryCard({
    required this.title,
    required this.primaryValue,
    required this.unitLabel,
    required this.subtitle,
    required this.accentColor,
    required this.trailingWidget,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.28),
        ),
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
                  style: TextStyle(
                    fontSize: 12.5,
                    color: accentColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              trailingWidget,
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                primaryValue,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: accentColor == wathaiqiPrimaryColor
                      ? wathaiqiPrimaryColor
                      : Theme.of(context).textTheme.bodyLarge?.color,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  unitLabel,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 11.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ClearActionDocumentCard extends StatelessWidget {
  final WathaiqiDocument doc;
  final WathaiqiSettings settings;
  final VoidCallback onOpenDetails;
  final VoidCallback onQuickRenew;

  const _ClearActionDocumentCard({
    required this.doc,
    required this.settings,
    required this.onOpenDetails,
    required this.onQuickRenew,
  });

  @override
  Widget build(BuildContext context) {
    final status = doc.statusWithThreshold(settings.urgentThresholdDays);
    final statusColor = switch (status) {
      WathaiqiStatus.expired || WathaiqiStatus.urgent => AppColors.statusExpired,
      WathaiqiStatus.warning => AppColors.statusEndingSoon,
      WathaiqiStatus.safe => AppColors.statusActive,
    };
    final statusText = switch (status) {
      WathaiqiStatus.expired => 'منتهية — تحتاج تجديد الآن',
      WathaiqiStatus.urgent => 'عاجل جداً',
      WathaiqiStatus.warning => 'اقترب موعدها',
      WathaiqiStatus.safe => 'سارية',
    };
    final safeUrl = WathaiqiDocument.sanitizeUrl(doc.renewalUrl);
    final hijriStr = settings.showHijriDates
        ? ' · ${gregorianToHijri(doc.expiryDate).formatArabic()}'
        : '';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: statusColor.withValues(alpha: 0.35)),
      ),
      child: InkWell(
        onTap: onOpenDetails,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 19,
                    backgroundColor: statusColor.withValues(alpha: 0.12),
                    child: Icon(doc.category.icon, color: statusColor, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          doc.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${doc.holder} · ${doc.categoryDisplayLabel}'
                          '${doc.issuer != null && doc.issuer!.isNotEmpty ? ' · ${doc.issuer}' : ''}'
                          '${!doc.reminderEnabled ? ' · بدون تنبيه' : doc.hasCustomReminderTime ? ' · الساعة ${doc.reminderTime}' : ''}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        doc.daysRemainingArabicLabel,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                          color: statusColor,
                        ),
                      ),
                      Text(
                        statusText,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'تاريخ الانتهاء: ${WathaiqiDocument.formatIsoDate(doc.expiryDate)}$hijriStr',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  Text(
                    doc.estimatedCost > 0
                        ? 'الرسوم: ${formatWathaiqiCurrency(doc.estimatedCost, settings.currency)}'
                        : 'تجديد مجاني',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const Divider(height: 18),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: onQuickRenew,
                      style: FilledButton.styleFrom(
                        backgroundColor: wathaiqiPrimaryColor,
                        foregroundColor: Colors.white,
                        visualDensity: VisualDensity.compact,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                      ),
                      icon: const Icon(Icons.autorenew_rounded, size: 16),
                      label: const Text(
                        'تجديد الآن',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onOpenDetails,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: wathaiqiPrimaryColor,
                        side: BorderSide(
                          color: wathaiqiPrimaryColor.withValues(alpha: 0.45),
                        ),
                        visualDensity: VisualDensity.compact,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                      ),
                      icon: const Icon(Icons.checklist_rtl_rounded, size: 16),
                      label: const Text(
                        'التفاصيل والخطوات',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  if (safeUrl != null) ...[
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'فتح موقع التجديد الرسمي',
                      onPressed: () async {
                        final uri = Uri.tryParse(safeUrl);
                        if (uri != null && await canLaunchUrl(uri)) {
                          await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          );
                        }
                      },
                      icon: const Icon(
                        Icons.open_in_new_rounded,
                        size: 18,
                        color: wathaiqiPrimaryColor,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
