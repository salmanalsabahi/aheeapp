import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/features/wathaiqi/data/device_calendar_bridge.dart';
import 'package:aheeapp/features/wathaiqi/data/wathaiqi_presets.dart';
import 'package:aheeapp/features/wathaiqi/domain/entities/wathaiqi_document.dart';
import 'package:aheeapp/features/wathaiqi/presentation/providers/wathaiqi_provider.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/add_edit_wathaiqi_document_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_main_layout_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/widgets/dose_adherence_card.dart';

class WathaiqiDocumentDetailsScreen extends ConsumerStatefulWidget {
  final String documentId;

  const WathaiqiDocumentDetailsScreen({super.key, required this.documentId});

  @override
  ConsumerState<WathaiqiDocumentDetailsScreen> createState() =>
      _WathaiqiDocumentDetailsScreenState();
}

class _WathaiqiDocumentDetailsScreenState
    extends ConsumerState<WathaiqiDocumentDetailsScreen> {
  final _taskController = TextEditingController();

  @override
  void dispose() {
    _taskController.dispose();
    super.dispose();
  }

  Future<void> _sendWhatsAppReminder(
    WathaiqiDocument doc,
    WathaiqiSettings settings,
  ) async {
    final msg = StringBuffer('تذكير تجديد وثيقة — وثائقي\n')
      ..writeln('الوثيقة: ${doc.title} (${doc.holder})')
      ..writeln('الحالة: ${doc.daysRemainingArabicLabel}')
      ..writeln('تاريخ الانتهاء: ${WathaiqiDocument.formatIsoDate(doc.expiryDate)}');
    if (doc.documentNumber != null) {
      msg.writeln('الرقم المرجعي: ${doc.documentNumber}');
    }
    if (doc.estimatedCost > 0) {
      msg.writeln(
        'التكلفة التقديرية: ${formatWathaiqiCurrency(doc.estimatedCost, settings.currency)}',
      );
    }

    final uri = Uri.parse(
      'https://wa.me/?text=${Uri.encodeComponent(msg.toString())}',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _openRenewDialog(
    WathaiqiDocument doc,
    WathaiqiSettings settings,
  ) async {
    final result = await showDialog<
        ({
          DateTime expiryDate,
          double actualCost,
          String note,
          bool resetChecklist,
        })>(
      context: context,
      builder: (_) => _RenewWathaiqiDialog(
        doc: doc,
        currency: settings.currency,
      ),
    );

    if (result == null || !mounted) return;
    await ref.read(wathaiqiDocumentsProvider.notifier).renewDocument(
          doc: doc,
          newExpiryDate: result.expiryDate,
          actualCost: result.actualCost,
          note: result.note,
          resetChecklist: result.resetChecklist,
        );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم تسجيل التجديد بنجاح.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final docs = ref.watch(wathaiqiDocumentsProvider).asData?.value ?? [];
    final settings = ref.watch(wathaiqiSettingsProvider);
    final match = docs.where((d) => d.id == widget.documentId);

    if (match.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('تفاصيل الوثيقة')),
        body: const Center(child: Text('الوثيقة غير موجودة')),
      );
    }

    final doc = match.first;
    final status = doc.statusWithThreshold(settings.urgentThresholdDays);
    final statusColor = switch (status) {
      WathaiqiStatus.expired || WathaiqiStatus.urgent => AppColors.statusExpired,
      WathaiqiStatus.warning => AppColors.statusEndingSoon,
      WathaiqiStatus.safe => AppColors.statusActive,
    };
    final safeUrl = WathaiqiDocument.sanitizeUrl(doc.renewalUrl);

    return Scaffold(
      appBar: AppBar(
        title: Text(doc.title),
        actions: [
          IconButton(
            tooltip: 'تعديل',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => AddEditWathaiqiDocumentScreen(existingDoc: doc),
              ),
            ),
          ),
          IconButton(
            tooltip: 'حذف',
            icon: const Icon(Icons.delete_outline, color: AppColors.statusExpired),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('حذف الوثيقة'),
                  content: Text('هل تريد حذف «${doc.title}» نهائياً؟'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('إلغاء'),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.statusExpired,
                      ),
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('حذف'),
                    ),
                  ],
                ),
              );
              if (ok == true) {
                await ref
                    .read(wathaiqiDocumentsProvider.notifier)
                    .deleteDocument(doc.id);
                if (context.mounted) Navigator.of(context).pop();
              }
            },
          ),
        ],
      ),
      body: ListView(
        padding: AppSpacing.edgeInsetsAll16,
        children: [
          // Status Header Card
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: statusColor.withValues(alpha: 0.4)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(doc.category.icon, color: statusColor),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${doc.holder} · ${doc.categoryDisplayLabel}',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Text(
                        doc.daysRemainingArabicLabel,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: wathaiqiPrimaryColor,
                        ),
                        onPressed: () => _openRenewDialog(doc, settings),
                        icon: const Icon(Icons.refresh, size: 18),
                        label: const Text('تسجيل التجديد'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _sendWhatsAppReminder(doc, settings),
                        icon: const Icon(Icons.chat_outlined,
                            size: 18, color: AppColors.statusActive),
                        label: const Text('تذكير واتساب'),
                      ),
                      if (doc.category == WathaiqiCategory.health)
                        FilledButton.tonalIcon(
                          onPressed: () async {
                            final phoneMatch = RegExp(r'هاتف الصيدلية/العيادة:\s*([+\d\s-]+)')
                                .firstMatch(doc.notes ?? '');
                            final phone = phoneMatch?.group(1)?.replaceAll(RegExp(r'[^\d+]'), '') ?? '';
                            final drugName = doc.title.replaceFirst('إعادة شراء دواء: ', '').trim();
                            final msg = Uri.encodeComponent(
                              'السلام عليكم ${doc.issuer ?? ''}، أرغب في إعادة طلب/تجديد دواء: $drugName (${doc.documentNumber ?? ''}) عبر تطبيق مُنظّم.',
                            );
                            final url = Uri.parse(
                              phone.isNotEmpty
                                  ? 'https://wa.me/$phone?text=$msg'
                                  : 'https://wa.me/?text=$msg',
                            );
                            if (await canLaunchUrl(url)) {
                              await launchUrl(url, mode: LaunchMode.externalApplication);
                            }
                          },
                          icon: const Icon(Icons.shopping_bag_outlined, size: 18),
                          label: Text(
                            doc.issuer != null && doc.issuer!.isNotEmpty
                                ? 'إعادة الطلب من ${doc.issuer}'
                                : 'إعادة طلب الدواء',
                          ),
                        ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final ok =
                              await DeviceCalendarBridge.insertEventInDeviceCalendar(
                            doc,
                            settings,
                          );
                          if (!ok && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('تعذر فتح تقويم الجهاز.'),
                              ),
                            );
                          }
                        },
                        icon: const Icon(
                          Icons.event_available_outlined,
                          size: 18,
                          color: wathaiqiPrimaryColor,
                        ),
                        label: const Text('أضف لتقويم الجهاز'),
                      ),
                      if (safeUrl != null)
                        OutlinedButton.icon(
                          onPressed: () async {
                            final uri = Uri.tryParse(safeUrl);
                            if (uri != null && await canLaunchUrl(uri)) {
                              await launchUrl(
                                uri,
                                mode: LaunchMode.externalApplication,
                              );
                            }
                          },
                          icon: const Icon(Icons.open_in_new, size: 18),
                          label: const Text('بوابة التجديد'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          DocumentDoseTrackerCard(doc: doc),

          const SizedBox(height: AppSpacing.s16),

          // Metadata Summary
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
            ),
            child: Column(
              children: [
                _MetaRow(
                  label: 'تاريخ الانتهاء',
                  value: WathaiqiDocument.formatIsoDate(doc.expiryDate),
                ),
                _MetaRow(
                  label: 'الرقم المرجعي',
                  value: doc.documentNumber ?? '—',
                ),
                _MetaRow(label: 'الجهة المصدرة', value: doc.issuer ?? '—'),
                _MetaRow(
                  label: 'التكلفة التقديرية',
                  value: doc.estimatedCost > 0
                      ? formatWathaiqiCurrency(
                          doc.estimatedCost,
                          settings.currency,
                        )
                      : 'مجاني',
                ),
                _MetaRow(
                  label: 'غرامة التأخير',
                  value: doc.latePenalty > 0
                      ? formatWathaiqiCurrency(doc.latePenalty, settings.currency)
                      : 'لا توجد',
                ),
                _MetaRow(
                  label: 'دورة التجديد',
                  value: doc.recurrence.arabicLabel,
                ),
                _MetaRow(
                  label: 'حالة التنبيه',
                  value: !doc.reminderEnabled
                      ? 'معطّل لهذا السجل'
                      : (doc.reminderDays == 0
                          ? 'في نفس اليوم'
                          : 'قبل الموعد بـ ${doc.reminderDays} يوماً'),
                ),
                if (doc.reminderEnabled)
                  _MetaRow(
                    label: 'وقت التذكير بالساعة',
                    value: doc.hasCustomReminderTime
                        ? 'مخصص · الساعة ${doc.reminderTime}'
                        : 'حسب الإعدادات (${settings.formattedAlarmTime})',
                  ),
              ],
            ),
          ),

          if (doc.notes != null && doc.notes!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s16),
            Text(
              'ملاحظات',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 6),
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(doc.notes!),
              ),
            ),
          ],

          if (doc.attachmentPath != null && doc.attachmentPath!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s16),
            Text(
              'الصورة المرفقة',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 6),
            Card(
              elevation: 0,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: Colors.grey.withValues(alpha: 0.25)),
              ),
              child: File(doc.attachmentPath!).existsSync()
                  ? InkWell(
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (ctx) => Dialog(
                          insetPadding: const EdgeInsets.all(16),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AppBar(
                                title: Text(doc.title),
                                automaticallyImplyLeading: false,
                                actions: [
                                  IconButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    icon: const Icon(Icons.close),
                                  ),
                                ],
                              ),
                              Flexible(
                                child: InteractiveViewer(
                                  child: Image.file(File(doc.attachmentPath!)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      child: Stack(
                        alignment: Alignment.bottomLeft,
                        children: [
                          Image.file(
                            File(doc.attachmentPath!),
                            width: double.infinity,
                            height: 190,
                            fit: BoxFit.cover,
                          ),
                          Container(
                            margin: const EdgeInsets.all(10),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.zoom_in,
                                    color: Colors.white, size: 16),
                                SizedBox(width: 4),
                                Text(
                                  'اضغط للتكبير',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
                  : const Padding(
                      padding: EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Icon(Icons.image_not_supported_outlined,
                              color: AppColors.textSecondary),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'ملف الصورة غير موجود على هذا الجهاز.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ],

          // Checklist
          const SizedBox(height: AppSpacing.s20),
          Text(
            'خطوات التجديد (${doc.checklist.where((c) => c.done).length}/${doc.checklist.length})',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          ...doc.checklist.map(
            (item) => CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              activeColor: wathaiqiPrimaryColor,
              value: item.done,
              onChanged: (_) => ref
                  .read(wathaiqiDocumentsProvider.notifier)
                  .toggleChecklistItem(doc, item.id),
              title: Text(
                item.label,
                style: TextStyle(
                  decoration: item.done ? TextDecoration.lineThrough : null,
                  color: item.done ? AppColors.textSecondary : null,
                ),
              ),
              secondary: IconButton(
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => ref
                    .read(wathaiqiDocumentsProvider.notifier)
                    .removeChecklistItem(doc, item.id),
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _taskController,
                  decoration: const InputDecoration(
                    hintText: 'أضف خطوة جديدة...',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: wathaiqiPrimaryColor,
                ),
                onPressed: () async {
                  if (_taskController.text.trim().isEmpty) return;
                  await ref
                      .read(wathaiqiDocumentsProvider.notifier)
                      .addChecklistItem(doc, _taskController.text);
                  _taskController.clear();
                },
                icon: const Icon(Icons.add, color: Colors.white),
              ),
            ],
          ),

          // Renewal History
          const SizedBox(height: AppSpacing.s24),
          Text(
            'سجل التجديدات السابقة (${doc.history.length})',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          if (doc.history.isEmpty)
            const Text(
              'لم يتم تسجيل أي تجديد سابق بعد.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            )
          else
            ...doc.history.map(
              (rec) => Card(
                elevation: 0,
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  dense: true,
                  title: Text('تم التجديد في ${rec.renewedAt}'),
                  subtitle: Text(
                    'من ${rec.previousExpiry} إلى ${rec.newExpiry}'
                    '${rec.note != null ? '\n${rec.note}' : ''}',
                  ),
                  trailing: Text(
                    formatWathaiqiCurrency(rec.cost, settings.currency),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: wathaiqiPrimaryColor,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  final String label;
  final String value;

  const _MetaRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      title: Text(
        label,
        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
      ),
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 190),
        child: Text(
          value,
          textAlign: TextAlign.end,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

class _RenewWathaiqiDialog extends StatefulWidget {
  final WathaiqiDocument doc;
  final String currency;

  const _RenewWathaiqiDialog({
    required this.doc,
    required this.currency,
  });

  @override
  State<_RenewWathaiqiDialog> createState() => _RenewWathaiqiDialogState();
}

class _RenewWathaiqiDialogState extends State<_RenewWathaiqiDialog> {
  late DateTime _nextExpiry;
  late final TextEditingController _costController;
  late final TextEditingController _noteController;
  bool _resetChecklist = true;

  @override
  void initState() {
    super.initState();
    final base = widget.doc.daysRemaining < 0
        ? DateTime.now()
        : widget.doc.expiryDate;
    _nextExpiry = widget.doc.recurrence.addToDate(base);
    _costController =
        TextEditingController(text: '${widget.doc.estimatedCost.round()}');
    _noteController = TextEditingController();
  }

  @override
  void dispose() {
    _costController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('تسجيل تجديد الوثيقة'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('تاريخ الانتهاء الجديد'),
              subtitle: Text(WathaiqiDocument.formatIsoDate(_nextExpiry)),
              trailing: const Icon(Icons.calendar_today, size: 18),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _nextExpiry,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2060),
                );
                if (picked != null && mounted) {
                  setState(() => _nextExpiry = picked);
                }
              },
            ),
            TextField(
              controller: _costController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'التكلفة الفعلية (${widget.currency})',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _noteController,
              decoration: const InputDecoration(
                labelText: 'ملاحظة على التجديد (اختياري)',
              ),
            ),
            if (widget.doc.checklist.isNotEmpty)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _resetChecklist,
                onChanged: (v) =>
                    setState(() => _resetChecklist = v ?? true),
                title: const Text(
                  'إعادة تعيين خطوات التجديد',
                  style: TextStyle(fontSize: 13),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            FocusScope.of(context).unfocus();
            Navigator.pop(context);
          },
          child: const Text('إلغاء'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: wathaiqiPrimaryColor,
          ),
          onPressed: () {
            FocusScope.of(context).unfocus();
            final actualCost = double.tryParse(_costController.text.trim()) ??
                widget.doc.estimatedCost;
            Navigator.pop(context, (
              expiryDate: _nextExpiry,
              actualCost: actualCost,
              note: _noteController.text,
              resetChecklist: _resetChecklist,
            ));
          },
          child: const Text('تأكيد التجديد'),
        ),
      ],
    );
  }
}
