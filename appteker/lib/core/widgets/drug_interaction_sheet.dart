import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/providers/service_providers.dart';
import 'package:aheeapp/core/services/ai_assistant_service.dart';
import 'package:aheeapp/core/theme/app_colors.dart';

class DrugInteractionInputItem {
  final String name;
  final String dosage;

  const DrugInteractionInputItem({
    required this.name,
    this.dosage = '',
  });
}

Future<void> showDrugInteractionSheet(
  BuildContext context, {
  required List<DrugInteractionInputItem> initialMedications,
  List<String> suggestedDrugNames = const [],
  String patientContext = '',
  String title = 'فاحص التداخلات الدوائية (AI)',
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _DrugInteractionSheet(
      initialMedications: initialMedications,
      suggestedDrugNames: suggestedDrugNames,
      patientContext: patientContext,
      title: title,
    ),
  );
}

class _DrugInteractionSheet extends ConsumerStatefulWidget {
  final List<DrugInteractionInputItem> initialMedications;
  final List<String> suggestedDrugNames;
  final String patientContext;
  final String title;

  const _DrugInteractionSheet({
    required this.initialMedications,
    required this.suggestedDrugNames,
    required this.patientContext,
    required this.title,
  });

  @override
  ConsumerState<_DrugInteractionSheet> createState() =>
      _DrugInteractionSheetState();
}

class _DrugInteractionSheetState extends ConsumerState<_DrugInteractionSheet> {
  final TextEditingController _drugCtrl = TextEditingController();
  late List<DrugInteractionInputItem> _meds;
  bool _checking = false;
  AiDrugInteractionReport? _report;
  String? _error;

  @override
  void initState() {
    super.initState();
    _meds = List<DrugInteractionInputItem>.from(widget.initialMedications);
    if (_meds.length >= 2) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _runCheck();
      });
    }
  }

  @override
  void dispose() {
    _drugCtrl.dispose();
    super.dispose();
  }

  void _addDrug(String rawName) {
    final clean = rawName.trim();
    if (clean.isEmpty) return;
    if (_meds.any((m) => m.name.toLowerCase() == clean.toLowerCase())) {
      _drugCtrl.clear();
      return;
    }
    setState(() {
      _meds.add(DrugInteractionInputItem(name: clean));
      _drugCtrl.clear();
      _error = null;
      _report = null;
    });
  }

  Future<void> _runCheck() async {
    if (_meds.length < 2) {
      setState(() => _error = 'أضف دواءين على الأقل لإجراء الفحص.');
      return;
    }
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final result =
          await ref.read(aiAssistantServiceProvider).checkDrugInteractions(
                medications: _meds
                    .map((m) => {'name': m.name, 'dosage': m.dosage})
                    .toList(),
                patientContext: widget.patientContext,
              );
      if (mounted) {
        setState(() => _report = result);
      }
    } on AiAssistantException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'تعذر فحص التداخلات بالذكاء الاصطناعي.');
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final availableSuggestions = widget.suggestedDrugNames
        .where((s) => !_meds.any((m) => m.name.toLowerCase() == s.toLowerCase()))
        .take(10)
        .toList();

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.94,
        builder: (context, scrollController) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  const Icon(
                    Icons.health_and_safety_outlined,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _drugCtrl,
                          onSubmitted: _addDrug,
                          decoration: InputDecoration(
                            hintText: 'أضف اسم دواء للفحص (مثلاً: Aspirin)...',
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () => _addDrug(_drugCtrl.text),
                        child: const Text('إضافة'),
                      ),
                    ],
                  ),
                  if (availableSuggestions.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'إضافة سريعة من مخزون الصيدلية:',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: availableSuggestions
                          .map(
                            (name) => ActionChip(
                              avatar: const Icon(Icons.add, size: 14),
                              label: Text(name, style: const TextStyle(fontSize: 11.5)),
                              onPressed: () => _addDrug(name),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                  const SizedBox(height: 12),
                  const Text(
                    'الأدوية المشمولة في الفحص:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  if (_meds.isEmpty)
                    const Text(
                      'أضف دواءين على الأقل للبدء.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: _meds
                          .map(
                            (m) => InputChip(
                              label: Text(
                                m.dosage.isNotEmpty
                                    ? '${m.name} (${m.dosage})'
                                    : m.name,
                                style: const TextStyle(fontSize: 12),
                              ),
                              onDeleted: () {
                                setState(() {
                                  _meds.remove(m);
                                  _report = null;
                                });
                              },
                            ),
                          )
                          .toList(),
                    ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _checking ? null : _runCheck,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: _checking
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.auto_awesome_rounded, size: 18),
                    label: Text(
                      _checking
                          ? 'جارٍ تحليل التداخلات الدوائية...'
                          : 'فحص التداخلات الدوائية بالذكاء الاصطناعي',
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.statusExpired.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.statusExpired,
                        ),
                      ),
                    ),
                  ],
                  if (_report != null) ...[
                    const SizedBox(height: 16),
                    _InteractionResultView(report: _report!),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InteractionResultView extends StatelessWidget {
  final AiDrugInteractionReport report;

  const _InteractionResultView({required this.report});

  @override
  Widget build(BuildContext context) {
    final riskColor = switch (report.riskLevel) {
      'high' => AppColors.statusExpired,
      'moderate' => AppColors.statusEndingSoon,
      'low' => AppColors.statusWarning,
      _ => AppColors.statusActive,
    };
    final riskLabel = switch (report.riskLevel) {
      'high' => 'تحذير: تداخل مرتفع الخطورة',
      'moderate' => 'انتباه: تداخل متوسط',
      'low' => 'ملاحظة: تداخل خفيف / إرشادي',
      _ => 'آمن: لم ترصد تداخلات جوهرية',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: riskColor.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: riskColor.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.shield_outlined, color: riskColor, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      riskLabel,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: riskColor,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
              if (report.summary.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  report.summary,
                  style: const TextStyle(fontSize: 13, height: 1.5),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        ...report.alerts.map(
          (a) => Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.withValues(alpha: 0.25)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        a.pair,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    if (a.severity.isNotEmpty)
                      Text(
                        a.severity,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: riskColor,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  a.advice,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (report.recommendation.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'التوصية: ${report.recommendation}',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        const SizedBox(height: 8),
        const Text(
          'تنبيه: هذا الفحص استرشادي بالذكاء الاصطناعي ولا يغني عن التقدير السريري للطبيب أو الصيدلي.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}
