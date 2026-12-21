import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/features/wathaiqi/data/wathaiqi_pdf_exporter.dart';
import 'package:aheeapp/features/wathaiqi/domain/entities/wathaiqi_document.dart';
import 'package:aheeapp/features/wathaiqi/presentation/providers/wathaiqi_provider.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/add_edit_wathaiqi_document_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_document_details_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_main_layout_screen.dart';

class WathaiqiReadinessScreen extends ConsumerStatefulWidget {
  const WathaiqiReadinessScreen({super.key});

  @override
  ConsumerState<WathaiqiReadinessScreen> createState() =>
      _WathaiqiReadinessScreenState();
}

class _GaugeItem {
  final String label;
  final String subtitle;
  final int score;
  final IconData icon;

  const _GaugeItem({
    required this.label,
    required this.subtitle,
    required this.score,
    required this.icon,
  });
}

class _WathaiqiReadinessScreenState
    extends ConsumerState<WathaiqiReadinessScreen> {
  bool _maskNumbers = true;

  int _computeScore(
    List<WathaiqiDocument> docs,
    int urgentThreshold, {
    int? minSafeDays,
  }) {
    if (docs.isEmpty) return 0;
    int sum = 0;
    for (final d in docs) {
      if (minSafeDays != null) {
        if (d.daysRemaining >= minSafeDays) {
          sum += 100;
        } else if (d.daysRemaining > 90) {
          sum += 65;
        } else if (d.daysRemaining > 0) {
          sum += 30;
        }
      } else {
        switch (d.statusWithThreshold(urgentThreshold)) {
          case WathaiqiStatus.safe:
            sum += 100;
            break;
          case WathaiqiStatus.warning:
            sum += 70;
            break;
          case WathaiqiStatus.urgent:
            sum += 30;
            break;
          case WathaiqiStatus.expired:
            sum += 0;
            break;
        }
      }
    }
    return (sum / docs.length).round();
  }

  List<WathaiqiDocument> _pickEmergencyDocs(List<WathaiqiDocument> documents) {
    final priority = documents
        .where(
          (d) =>
              d.category == WathaiqiCategory.identity ||
              d.category == WathaiqiCategory.health ||
              d.category == WathaiqiCategory.vehicle ||
              d.category == WathaiqiCategory.housing,
        )
        .toList();
    return priority.isNotEmpty ? priority : documents;
  }

  String _buildEmergencyText(List<WathaiqiDocument> docs) {
    final buffer = StringBuffer('بطاقة الطوارئ المرجعية — وثائقي\n\n');
    for (final d in docs) {
      buffer.writeln(
        '• ${d.title} (${d.holder} · ${d.categoryDisplayLabel}) | الرقم/المرجع: ${d.maskedNumber(masked: _maskNumbers)} | التاريخ: ${WathaiqiDocument.formatIsoDate(d.expiryDate)}',
      );
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final docsAsync = ref.watch(wathaiqiDocumentsProvider);
    final settings = ref.watch(wathaiqiSettingsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('الجاهزية والطوارئ'),
        actions: [
          if (docsAsync.hasValue && (docsAsync.value ?? const []).isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: TextButton.icon(
                onPressed: () {
                  final documents = docsAsync.value ?? const [];
                  showWathaiqiEmergencyPdfPreview(
                    context: context,
                    documents: _pickEmergencyDocs(documents),
                    maskNumbers: _maskNumbers,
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
        error: (_, _) => const Center(child: Text('تعذر تحميل بيانات الجاهزية')),
        data: (documents) {
          if (documents.isEmpty) {
            return ListView(
              padding: AppSpacing.edgeInsetsAll16,
              children: [
                _buildHowItWorksCard(context),
                const SizedBox(height: AppSpacing.s16),
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(
                          Icons.shield_outlined,
                          size: 46,
                          color: wathaiqiPrimaryColor.withValues(alpha: 0.75),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'لا توجد بنود مسجلة بعد',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'أضف أي علاج، موعد، وثيقة رسمية، أو التزام ليظهر لك مؤشر الجاهزية الخاص بفئتك وبطاقة الطوارئ المرجعية تلقائياً.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  const AddEditWathaiqiDocumentScreen(),
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: wathaiqiPrimaryColor,
                          ),
                          icon: const Icon(Icons.add),
                          label: const Text('إضافة أول بند'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }

          final passports = documents.where((d) => d.isPassport).toList();
          final vehicles = documents
              .where((d) => d.category == WathaiqiCategory.vehicle)
              .toList();
          final homeIdentity = documents
              .where(
                (d) =>
                    d.category == WathaiqiCategory.identity ||
                    d.category == WathaiqiCategory.housing,
              )
              .toList();
          final healthDocs = documents
              .where((d) => d.category == WathaiqiCategory.health)
              .toList();
          final appointmentDocs = documents
              .where((d) => d.category == WathaiqiCategory.appointment)
              .toList();
          final otherDocs = documents
              .where(
                (d) =>
                    d.category != WathaiqiCategory.vehicle &&
                    d.category != WathaiqiCategory.identity &&
                    d.category != WathaiqiCategory.housing &&
                    d.category != WathaiqiCategory.health &&
                    d.category != WathaiqiCategory.appointment,
              )
              .toList();

          final safeCount = documents
              .where(
                (d) =>
                    d.statusWithThreshold(settings.urgentThresholdDays) ==
                    WathaiqiStatus.safe,
              )
              .length;

          final dynamicGauges = <_GaugeItem>[
            _GaugeItem(
              label: 'الجاهزية العامة',
              subtitle: '$safeCount سارية من ${documents.length}',
              score: _computeScore(documents, settings.urgentThresholdDays),
              icon: Icons.verified_user_outlined,
            ),
            if (healthDocs.isNotEmpty)
              _GaugeItem(
                label: 'الصحة والعلاج',
                subtitle: '${healthDocs.length} دواء أو متابعة',
                score: _computeScore(healthDocs, settings.urgentThresholdDays),
                icon: Icons.medication_outlined,
              ),
            if (appointmentDocs.isNotEmpty)
              _GaugeItem(
                label: 'المواعيد والمناسبات',
                subtitle: '${appointmentDocs.length} موعد مجدول',
                score: _computeScore(
                  appointmentDocs,
                  settings.urgentThresholdDays,
                ),
                icon: Icons.event_available_outlined,
              ),
            if (passports.isNotEmpty)
              _GaugeItem(
                label: 'السفر (180 يوم)',
                subtitle: '${passports.length} جواز سفر',
                score: _computeScore(
                  passports,
                  settings.urgentThresholdDays,
                  minSafeDays: 180,
                ),
                icon: Icons.flight_takeoff,
              ),
            if (vehicles.isNotEmpty)
              _GaugeItem(
                label: 'المركبة',
                subtitle: '${vehicles.length} وثيقة مرورية',
                score: _computeScore(vehicles, settings.urgentThresholdDays),
                icon: Icons.directions_car_outlined,
              ),
            if (homeIdentity.isNotEmpty)
              _GaugeItem(
                label: 'الهوية والسكن',
                subtitle: '${homeIdentity.length} وثيقة أساسية',
                score:
                    _computeScore(homeIdentity, settings.urgentThresholdDays),
                icon: Icons.home_outlined,
              ),
            if (otherDocs.isNotEmpty)
              _GaugeItem(
                label: 'الاشتراكات والالتزامات',
                subtitle: '${otherDocs.length} بند مسجل',
                score: _computeScore(otherDocs, settings.urgentThresholdDays),
                icon: Icons.work_outline,
              ),
          ];

          final byHolder = <String, List<WathaiqiDocument>>{};
          for (final d in documents) {
            final key = d.holder.trim().isEmpty ? 'شخصي' : d.holder;
            byHolder.putIfAbsent(key, () => []).add(d);
          }

          final emergencyDocs = _pickEmergencyDocs(documents);

          return ListView(
            padding: AppSpacing.edgeInsetsAll16,
            children: [
              _buildHowItWorksCard(context),
              const SizedBox(height: AppSpacing.s16),

              // Dynamic 2-column Gauges for categories the user actually uses
              ...List.generate((dynamicGauges.length / 2).ceil(), (rowIdx) {
                final first = dynamicGauges[rowIdx * 2];
                final second = rowIdx * 2 + 1 < dynamicGauges.length
                    ? dynamicGauges[rowIdx * 2 + 1]
                    : null;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: _GaugeCard(item: first)),
                        if (second != null) ...[
                          const SizedBox(width: 10),
                          Expanded(child: _GaugeCard(item: second)),
                        ],
                      ],
                    ),
                  ),
                );
              }),

              // Conditional 6-month Passport Check (Only if user has passports)
              if (passports.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.s16),
                Text(
                  'فحص قاعدة السفر (صلاحية 6 أشهر للجواز)',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.s8),
                ...passports.map((p) {
                  final ready = p.daysRemaining >= 180;
                  return Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
                    ),
                    child: ListTile(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              WathaiqiDocumentDetailsScreen(documentId: p.id),
                        ),
                      ),
                      leading: Icon(
                        ready ? Icons.check_circle : Icons.warning_amber_rounded,
                        color: ready
                            ? AppColors.statusActive
                            : AppColors.statusEndingSoon,
                      ),
                      title: Text('${p.title} · ${p.holder}'),
                      subtitle: Text(
                        'ينتهي ${WathaiqiDocument.formatIsoDate(p.expiryDate)} (${p.daysRemainingArabicLabel})',
                      ),
                      trailing: Text(
                        ready ? 'جاهز للسفر' : 'أقل من 6 أشهر',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: ready
                              ? AppColors.statusActive
                              : AppColors.statusEndingSoon,
                        ),
                      ),
                    ),
                  );
                }),
              ],

              const SizedBox(height: AppSpacing.s16),
              Text(
                'ملفات العائلة والأصول',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
              ...byHolder.entries.map((entry) {
                final score =
                    _computeScore(entry.value, settings.urgentThresholdDays);
                final sortedByDue = [...entry.value]
                  ..sort((a, b) => a.daysRemaining.compareTo(b.daysRemaining));
                final nextDue = sortedByDue.first;
                return Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => WathaiqiDocumentDetailsScreen(
                          documentId: nextDue.id,
                        ),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  '${entry.key} (${entry.value.length} بند)',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '$score%',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: wathaiqiPrimaryColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          LinearProgressIndicator(
                            value: score / 100,
                            color: wathaiqiPrimaryColor,
                            backgroundColor: Colors.grey.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'الأقرب: ${nextDue.title} (${nextDue.daysRemainingArabicLabel})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),

              const SizedBox(height: AppSpacing.s16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'بطاقة الطوارئ المرجعية',
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip:
                            _maskNumbers ? 'إظهار الأرقام' : 'إخفاء الأرقام',
                        padding: const EdgeInsets.all(6),
                        constraints: const BoxConstraints(
                          minWidth: 34,
                          minHeight: 34,
                        ),
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          _maskNumbers
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 20,
                          color: wathaiqiPrimaryColor,
                        ),
                        onPressed: () =>
                            setState(() => _maskNumbers = !_maskNumbers),
                      ),
                      IconButton(
                        tooltip: 'نسخ البطاقة',
                        padding: const EdgeInsets.all(6),
                        constraints: const BoxConstraints(
                          minWidth: 34,
                          minHeight: 34,
                        ),
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.copy, size: 19),
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(
                              text: _buildEmergencyText(emergencyDocs),
                            ),
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('تم نسخ بطاقة الطوارئ بنجاح.'),
                              ),
                            );
                          }
                        },
                      ),
                      IconButton(
                        tooltip: 'طباعة / تصدير PDF',
                        padding: const EdgeInsets.all(6),
                        constraints: const BoxConstraints(
                          minWidth: 34,
                          minHeight: 34,
                        ),
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(
                          Icons.picture_as_pdf_outlined,
                          size: 19,
                          color: wathaiqiPrimaryColor,
                        ),
                        onPressed: () {
                          showWathaiqiEmergencyPdfPreview(
                            context: context,
                            documents: emergencyDocs,
                            maskNumbers: _maskNumbers,
                          );
                        },
                      ),
                      IconButton(
                        tooltip: 'مشاركة البطاقة',
                        padding: const EdgeInsets.all(6),
                        constraints: const BoxConstraints(
                          minWidth: 34,
                          minHeight: 34,
                        ),
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.share_outlined, size: 19),
                        onPressed: () {
                          SharePlus.instance.share(
                            ShareParams(
                              text: _buildEmergencyText(emergencyDocs),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
              const Text(
                'ملخص سريع لأهم بنودك (الهوية، الصحة والعلاج، المركبة، السكن) للرجوع إليها وقت الحاجة أو الطوارئ.',
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: Colors.grey.withValues(alpha: 0.25)),
                ),
                child: Column(
                  children: emergencyDocs.map((d) {
                    return ListTile(
                      dense: true,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              WathaiqiDocumentDetailsScreen(documentId: d.id),
                        ),
                      ),
                      title: Text(
                        '${d.title} (${d.holder})',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        '${d.categoryDisplayLabel} · الرقم/المرجع: ${d.maskedNumber(masked: _maskNumbers)}${d.issuer != null && d.issuer!.trim().isNotEmpty ? ' · ${d.issuer}' : ''}',
                      ),
                      trailing: Text(
                        WathaiqiDocument.formatIsoDate(d.expiryDate),
                        style: const TextStyle(fontSize: 12),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              OutlinedButton.icon(
                onPressed: () {
                  showWathaiqiEmergencyPdfPreview(
                    context: context,
                    documents: emergencyDocs,
                    maskNumbers: _maskNumbers,
                  );
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: wathaiqiPrimaryColor,
                  side: const BorderSide(color: wathaiqiPrimaryColor),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                label: const Text(
                  'طباعة أو تصدير بطاقة الطوارئ (PDF)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHowItWorksCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: wathaiqiPrimaryColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: wathaiqiPrimaryColor.withValues(alpha: 0.25),
        ),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.shield_outlined,
                color: wathaiqiPrimaryColor,
                size: 20,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'كيف تعمل صفحة الجاهزية والطوارئ؟',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                    color: wathaiqiPrimaryColor,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 6),
          Text(
            'تظهر هنا الأقسام التي أضفت فيها بيانات فقط (مثل العلاج، المواعيد، السيارة، أو السفر). تُحسب الجاهزية حسب الوقت المتبقي: الساري = 100%، القريب = 70%، العاجل = 30%، المنتهي = 0%.',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _GaugeCard extends StatelessWidget {
  final _GaugeItem item;

  const _GaugeCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final color = item.score >= 80
        ? AppColors.statusActive
        : item.score >= 50
            ? AppColors.statusEndingSoon
            : AppColors.statusExpired;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 48,
            height: 48,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: item.score / 100,
                  strokeWidth: 5,
                  color: color,
                  backgroundColor: Colors.grey.withValues(alpha: 0.2),
                ),
                Center(
                  child: Text(
                    '${item.score}%',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(item.icon, size: 17, color: wathaiqiPrimaryColor),
                const SizedBox(height: 3),
                Text(
                  item.label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  item.subtitle,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
