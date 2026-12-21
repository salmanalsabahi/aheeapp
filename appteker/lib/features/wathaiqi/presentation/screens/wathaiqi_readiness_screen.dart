import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/features/wathaiqi/data/wathaiqi_pdf_exporter.dart';
import 'package:aheeapp/features/wathaiqi/domain/entities/wathaiqi_document.dart';
import 'package:aheeapp/features/wathaiqi/presentation/providers/wathaiqi_provider.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_document_details_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_main_layout_screen.dart';

class WathaiqiReadinessScreen extends ConsumerStatefulWidget {
  const WathaiqiReadinessScreen({super.key});

  @override
  ConsumerState<WathaiqiReadinessScreen> createState() =>
      _WathaiqiReadinessScreenState();
}

class _WathaiqiReadinessScreenState
    extends ConsumerState<WathaiqiReadinessScreen> {
  bool _maskNumbers = true;

  int _computeScore(
    List<WathaiqiDocument> docs,
    int urgentThreshold, {
    int? minSafeDays,
  }) {
    if (docs.isEmpty) return 100;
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

  String _buildEmergencyText(List<WathaiqiDocument> docs) {
    final buffer = StringBuffer('بطاقة الطوارئ المرجعية — وثائقي\n\n');
    for (final d in docs) {
      buffer.writeln(
        '• ${d.title} (${d.holder}) | الرقم: ${d.maskedNumber(masked: _maskNumbers)} | الانتهاء: ${WathaiqiDocument.formatIsoDate(d.expiryDate)}',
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
          if (docsAsync.hasValue)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: TextButton.icon(
                onPressed: () {
                  final documents = docsAsync.value ?? const [];
                  final emergencyDocs = documents
                      .where((d) =>
                          d.category == WathaiqiCategory.identity ||
                          d.category == WathaiqiCategory.vehicle ||
                          d.category == WathaiqiCategory.housing)
                      .toList();
                  showWathaiqiEmergencyPdfPreview(
                    context: context,
                    documents: emergencyDocs,
                    maskNumbers: _maskNumbers,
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
        error: (_, _) => const Center(child: Text('تعذر تحميل بيانات الجاهزية')),
        data: (documents) {
          final passports = documents.where((d) => d.isPassport).toList();
          final vehicles = documents
              .where((d) => d.category == WathaiqiCategory.vehicle)
              .toList();
          final homeIdentity = documents
              .where((d) =>
                  d.category == WathaiqiCategory.identity ||
                  d.category == WathaiqiCategory.housing)
              .toList();

          final overallScore =
              _computeScore(documents, settings.urgentThresholdDays);
          final travelScore = passports.isNotEmpty
              ? _computeScore(
                  passports,
                  settings.urgentThresholdDays,
                  minSafeDays: 180,
                )
              : overallScore;
          final vehicleScore =
              _computeScore(vehicles, settings.urgentThresholdDays);
          final homeScore =
              _computeScore(homeIdentity, settings.urgentThresholdDays);

          final byHolder = <String, List<WathaiqiDocument>>{};
          for (final d in documents) {
            byHolder.putIfAbsent(d.holder, () => []).add(d);
          }

          final emergencyDocs = documents
              .where((d) =>
                  d.category == WathaiqiCategory.identity ||
                  d.category == WathaiqiCategory.vehicle ||
                  d.category == WathaiqiCategory.housing)
              .toList();

          return ListView(
            padding: AppSpacing.edgeInsetsAll16,
            children: [
              // 4 Gauges (2x2)
              Row(
                children: [
                  Expanded(
                    child: _GaugeCard(
                      label: 'الجاهزية العامة',
                      score: overallScore,
                      icon: Icons.verified_user_outlined,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: _GaugeCard(
                      label: 'السفر (180 يوم)',
                      score: travelScore,
                      icon: Icons.flight_takeoff,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s12),
              Row(
                children: [
                  Expanded(
                    child: _GaugeCard(
                      label: 'المركبة',
                      score: vehicleScore,
                      icon: Icons.directions_car_outlined,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: _GaugeCard(
                      label: 'الهوية والسكن',
                      score: homeScore,
                      icon: Icons.home_outlined,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: AppSpacing.s24),
              Text(
                'فحص قاعدة السفر (صلاحية 6 أشهر للجواز)',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
              if (passports.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'لم يتم تسجيل أي جواز سفر بعد.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                )
              else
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

              const SizedBox(height: AppSpacing.s24),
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
                return Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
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
                                '${entry.key} (${entry.value.length} وثيقة)',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.bold),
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
                      ],
                    ),
                  ),
                );
              }),

              const SizedBox(height: AppSpacing.s24),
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
                        tooltip: _maskNumbers ? 'إظهار الأرقام' : 'إخفاء الأرقام',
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
                            ClipboardData(text: _buildEmergencyText(emergencyDocs)),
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
                            ShareParams(text: _buildEmergencyText(emergencyDocs)),
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: Colors.grey.withValues(alpha: 0.25)),
                ),
                child: emergencyDocs.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('لا توجد وثائق أساسية مسجلة بعد.'),
                      )
                    : Column(
                        children: emergencyDocs.map((d) {
                          return ListTile(
                            dense: true,
                            title: Text(
                              '${d.title} (${d.holder})',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text(
                              'الرقم: ${d.maskedNumber(masked: _maskNumbers)} · ${d.issuer ?? '—'}',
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
}

class _GaugeCard extends StatelessWidget {
  final String label;
  final int score;
  final IconData icon;

  const _GaugeCard({
    required this.label,
    required this.score,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final color = score >= 80
        ? AppColors.statusActive
        : score >= 50
            ? AppColors.statusEndingSoon
            : AppColors.statusExpired;

    return Container(
      padding: const EdgeInsets.all(14),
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
                  value: score / 100,
                  strokeWidth: 5,
                  color: color,
                  backgroundColor: Colors.grey.withValues(alpha: 0.2),
                ),
                Center(
                  child: Text(
                    '$score%',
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
              children: [
                Icon(icon, size: 18, color: wathaiqiPrimaryColor),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 2,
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
