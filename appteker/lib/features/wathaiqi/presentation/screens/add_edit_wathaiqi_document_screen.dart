import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/features/wathaiqi/data/hijri_converter.dart';
import 'package:aheeapp/features/wathaiqi/data/wathaiqi_presets.dart';
import 'package:aheeapp/features/wathaiqi/domain/entities/wathaiqi_document.dart';
import 'package:aheeapp/features/wathaiqi/presentation/providers/wathaiqi_provider.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_main_layout_screen.dart';

class AddEditWathaiqiDocumentScreen extends ConsumerStatefulWidget {
  final WathaiqiDocument? existingDoc;
  final WathaiqiPreset? initialPreset;

  const AddEditWathaiqiDocumentScreen({
    super.key,
    this.existingDoc,
    this.initialPreset,
  });

  @override
  ConsumerState<AddEditWathaiqiDocumentScreen> createState() =>
      _AddEditWathaiqiDocumentScreenState();
}

class _AddEditWathaiqiDocumentScreenState
    extends ConsumerState<AddEditWathaiqiDocumentScreen> {
  final _formKey = GlobalKey<FormState>();
  static const Uuid _uuid = Uuid();

  late final TextEditingController _titleController;
  late final TextEditingController _holderController;
  late final TextEditingController _numberController;
  late final TextEditingController _issuerController;
  late final TextEditingController _reminderController;
  late final TextEditingController _costController;
  late final TextEditingController _penaltyController;
  late final TextEditingController _urlController;
  late final TextEditingController _notesController;
  final TextEditingController _newTaskController = TextEditingController();

  late WathaiqiCategory _category;
  late WathaiqiRecurrence _recurrence;
  late DateTime _expiryDate;
  late List<WathaiqiChecklistItem> _checklist;
  bool _useHijriInput = false;
  int _hYear = 1447;
  int _hMonth = 1;
  int _hDay = 1;
  bool _saving = false;

  bool get _isEditing => widget.existingDoc != null;

  @override
  void initState() {
    super.initState();
    final doc = widget.existingDoc;
    final preset = widget.initialPreset;
    final defaultReminder =
        ref.read(wathaiqiSettingsProvider).defaultReminderDays;

    _titleController = TextEditingController(
      text: doc?.title ?? preset?.title ?? '',
    );
    _holderController = TextEditingController(
      text: doc?.holder ?? preset?.holder ?? 'شخصي',
    );
    _numberController = TextEditingController(text: doc?.documentNumber ?? '');
    _issuerController = TextEditingController(
      text: doc?.issuer ?? preset?.issuer ?? '',
    );
    _reminderController = TextEditingController(
      text: '${doc?.reminderDays ?? preset?.reminderDays ?? defaultReminder}',
    );
    _costController = TextEditingController(
      text: doc != null
          ? '${doc.estimatedCost.round()}'
          : preset != null
              ? '${preset.estimatedCost.round()}'
              : '0',
    );
    _penaltyController = TextEditingController(
      text: doc != null
          ? '${doc.latePenalty.round()}'
          : preset != null
              ? '${preset.latePenalty.round()}'
              : '0',
    );
    _urlController = TextEditingController(
      text: doc?.renewalUrl ?? preset?.renewalUrl ?? '',
    );
    _notesController = TextEditingController(text: doc?.notes ?? '');

    _category = doc?.category ?? preset?.category ?? WathaiqiCategory.identity;
    _recurrence =
        doc?.recurrence ?? preset?.recurrence ?? WathaiqiRecurrence.yearly;
    _expiryDate =
        doc?.expiryDate ?? DateTime.now().add(const Duration(days: 30));
    final hParts = gregorianToHijri(_expiryDate);
    _hYear = hParts.year;
    _hMonth = hParts.month;
    _hDay = hParts.day;
    if (doc != null) {
      _checklist = List<WathaiqiChecklistItem>.from(doc.checklist);
    } else if (preset != null) {
      _checklist = preset.checklist
          .map(
            (label) => WathaiqiChecklistItem(
              id: _uuid.v4().substring(0, 8),
              label: label,
              done: false,
            ),
          )
          .toList();
    } else {
      _checklist = [];
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _holderController.dispose();
    _numberController.dispose();
    _issuerController.dispose();
    _reminderController.dispose();
    _costController.dispose();
    _penaltyController.dispose();
    _urlController.dispose();
    _notesController.dispose();
    _newTaskController.dispose();
    super.dispose();
  }

  void _applyPreset(WathaiqiPreset preset) {
    setState(() {
      _titleController.text = preset.title;
      _category = preset.category;
      _holderController.text = preset.holder;
      _issuerController.text = preset.issuer;
      _reminderController.text = '${preset.reminderDays}';
      _costController.text = '${preset.estimatedCost.round()}';
      _penaltyController.text = '${preset.latePenalty.round()}';
      _urlController.text = preset.renewalUrl ?? '';
      _recurrence = preset.recurrence;
      _checklist = preset.checklist
          .map((label) => WathaiqiChecklistItem(
                id: _uuid.v4(),
                label: label,
                done: false,
              ))
          .toList();
    });
  }

  Future<void> _pickExpiryDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiryDate,
      firstDate: DateTime(2015),
      lastDate: DateTime(2060),
    );
    if (picked != null) {
      setState(() => _expiryDate = picked);
    }
  }

  void _addTask() {
    final text = _newTaskController.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _checklist.add(
        WathaiqiChecklistItem(id: _uuid.v4(), label: text, done: false),
      );
      _newTaskController.clear();
    });
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);

    try {
      final notifier = ref.read(wathaiqiDocumentsProvider.notifier);
      final reminderDays = int.tryParse(_reminderController.text.trim()) ?? 30;
      final cost = double.tryParse(_costController.text.trim()) ?? 0;
      final penalty = double.tryParse(_penaltyController.text.trim()) ?? 0;

      if (_isEditing) {
        final updated = widget.existingDoc!.copyWith(
          title: _titleController.text.trim(),
          category: _category,
          holder: _holderController.text.trim().isEmpty
              ? 'شخصي'
              : _holderController.text.trim(),
          documentNumber: _numberController.text.trim(),
          clearDocumentNumber: _numberController.text.trim().isEmpty,
          issuer: _issuerController.text.trim(),
          clearIssuer: _issuerController.text.trim().isEmpty,
          expiryDate: _expiryDate,
          reminderDays: reminderDays.clamp(1, 365),
          estimatedCost: cost < 0 ? 0 : cost,
          latePenalty: penalty < 0 ? 0 : penalty,
          renewalUrl: WathaiqiDocument.sanitizeUrl(_urlController.text),
          clearRenewalUrl:
              WathaiqiDocument.sanitizeUrl(_urlController.text) == null,
          recurrence: _recurrence,
          notes: _notesController.text.trim(),
          clearNotes: _notesController.text.trim().isEmpty,
          checklist: _checklist,
        );
        await notifier.updateDocument(updated);
      } else {
        await notifier.addDocument(
          title: _titleController.text,
          category: _category,
          holder: _holderController.text,
          documentNumber: _numberController.text,
          issuer: _issuerController.text,
          expiryDate: _expiryDate,
          reminderDays: reminderDays,
          estimatedCost: cost,
          latePenalty: penalty,
          renewalUrl: _urlController.text,
          recurrence: _recurrence,
          notes: _notesController.text,
          checklist: _checklist,
        );
      }

      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'تعديل الوثيقة' : 'إضافة وثيقة جديدة'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: AppSpacing.edgeInsetsAll16,
          children: [
            if (!_isEditing) ...[
              const Text(
                'قوالب سريعة:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: wathaiqiPresets
                    .map(
                      (p) => ActionChip(
                        label: Text(p.title, style: const TextStyle(fontSize: 12)),
                        onPressed: () => _applyPreset(p),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: AppSpacing.s16),
            ],

            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'اسم الوثيقة أو الالتزام *',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'الاسم مطلوب' : null,
            ),
            const SizedBox(height: AppSpacing.s12),

            DropdownButtonFormField<WathaiqiCategory>(
              key: ValueKey(_category),
              initialValue: _category,
              decoration: const InputDecoration(
                labelText: 'الفئة',
                border: OutlineInputBorder(),
              ),
              items: WathaiqiCategory.values
                  .map((c) => DropdownMenuItem(
                        value: c,
                        child: Text(c.arabicLabel),
                      ))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _category = v);
              },
            ),
            const SizedBox(height: AppSpacing.s12),

            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _holderController,
                    decoration: const InputDecoration(
                      labelText: 'المالك (شخصي/المركبة/السكن)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _issuerController,
                    decoration: const InputDecoration(
                      labelText: 'الجهة المصدرة',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s12),

            TextFormField(
              controller: _numberController,
              decoration: const InputDecoration(
                labelText: 'الرقم المرجعي / رقم الوثيقة (اختياري)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.s12),

            // Dual Gregorian | Hijri Date Input Card
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: Colors.grey.withValues(alpha: 0.4)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'تاريخ الانتهاء / الاستحقاق *',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        SegmentedButton<bool>(
                          segments: const [
                            ButtonSegment(value: false, label: Text('ميلادي')),
                            ButtonSegment(value: true, label: Text('هجري')),
                          ],
                          selected: {_useHijriInput},
                          onSelectionChanged: (s) {
                            final h = gregorianToHijri(_expiryDate);
                            setState(() {
                              _useHijriInput = s.first;
                              _hYear = h.year;
                              _hMonth = h.month;
                              _hDay = h.day;
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (!_useHijriInput)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.event,
                          color: wathaiqiPrimaryColor,
                        ),
                        title: Text(
                          WathaiqiDocument.formatIsoDate(_expiryDate),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: wathaiqiPrimaryColor,
                          ),
                        ),
                        subtitle: Text(
                          'الموافق هجرياً: ${gregorianToHijri(_expiryDate).formatArabic()}',
                        ),
                        trailing: const Icon(Icons.edit_calendar_outlined),
                        onTap: _pickExpiryDate,
                      )
                    else
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<int>(
                                  key: ValueKey('hday-$_hDay'),
                                  initialValue: _hDay.clamp(1, 30),
                                  decoration: const InputDecoration(
                                    labelText: 'اليوم',
                                    isDense: true,
                                    border: OutlineInputBorder(),
                                  ),
                                  items: List.generate(
                                    30,
                                    (i) => DropdownMenuItem(
                                      value: i + 1,
                                      child: Text('${i + 1}'),
                                    ),
                                  ),
                                  onChanged: (d) {
                                    if (d == null) return;
                                    setState(() {
                                      _hDay = d;
                                      _expiryDate =
                                          hijriToGregorian(_hYear, _hMonth, _hDay);
                                    });
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 2,
                                child: DropdownButtonFormField<int>(
                                  key: ValueKey('hmonth-$_hMonth'),
                                  initialValue: _hMonth.clamp(1, 12),
                                  decoration: const InputDecoration(
                                    labelText: 'الشهر الهجري',
                                    isDense: true,
                                    border: OutlineInputBorder(),
                                  ),
                                  items: List.generate(
                                    12,
                                    (i) => DropdownMenuItem(
                                      value: i + 1,
                                      child: Text('${i + 1} - ${hijriMonthNames[i]}'),
                                    ),
                                  ),
                                  onChanged: (m) {
                                    if (m == null) return;
                                    setState(() {
                                      _hMonth = m;
                                      _expiryDate =
                                          hijriToGregorian(_hYear, _hMonth, _hDay);
                                    });
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: DropdownButtonFormField<int>(
                                  key: ValueKey('hyear-$_hYear'),
                                  initialValue: _hYear.clamp(1440, 1475),
                                  decoration: const InputDecoration(
                                    labelText: 'السنة هـ',
                                    isDense: true,
                                    border: OutlineInputBorder(),
                                  ),
                                  items: List.generate(
                                    36,
                                    (i) => DropdownMenuItem(
                                      value: 1440 + i,
                                      child: Text('${1440 + i}'),
                                    ),
                                  ),
                                  onChanged: (y) {
                                    if (y == null) return;
                                    setState(() {
                                      _hYear = y;
                                      _expiryDate =
                                          hijriToGregorian(_hYear, _hMonth, _hDay);
                                    });
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'الموافق ميلادياً: ${WathaiqiDocument.formatIsoDate(_expiryDate)}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: wathaiqiPrimaryColor,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s12),

            DropdownButtonFormField<WathaiqiRecurrence>(
              key: ValueKey(_recurrence),
              initialValue: _recurrence,
              decoration: const InputDecoration(
                labelText: 'دورة التجديد',
                border: OutlineInputBorder(),
              ),
              items: WathaiqiRecurrence.values
                  .map((r) => DropdownMenuItem(
                        value: r,
                        child: Text(r.arabicLabel),
                      ))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _recurrence = v);
              },
            ),
            const SizedBox(height: AppSpacing.s12),

            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _reminderController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'تذكير قبل (يوم)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _costController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'التكلفة التقديرية',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _penaltyController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'غرامة التأخير',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s12),

            TextFormField(
              controller: _urlController,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'رابط بوابة التجديد الرسمية (اختياري)',
                hintText: 'https://www.absher.sa',
                border: OutlineInputBorder(),
              ),
              validator: (v) {
                if (v != null &&
                    v.trim().isNotEmpty &&
                    WathaiqiDocument.sanitizeUrl(v) == null) {
                  return 'يرجى إدخال رابط صالح يبدأ بـ http أو https';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.s12),

            TextFormField(
              controller: _notesController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'ملاحظات إضافية',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.s16),

            // Checklist Editor
            const Text(
              'خطوات ومستندات التجديد:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _newTaskController,
                    decoration: const InputDecoration(
                      hintText: 'أضف خطوة مثل: الفحص الطبي، سداد الرسوم...',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _addTask(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  style: IconButton.styleFrom(
                    backgroundColor: wathaiqiPrimaryColor,
                  ),
                  onPressed: _addTask,
                  icon: const Icon(Icons.add, color: Colors.white),
                ),
              ],
            ),
            ..._checklist.map(
              (item) => ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.check_box_outline_blank, size: 18),
                title: Text(item.label),
                trailing: IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => setState(
                    () => _checklist.removeWhere((c) => c.id == item.id),
                  ),
                ),
              ),
            ),

            const SizedBox(height: AppSpacing.s24),
            FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: wathaiqiPrimaryColor,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                _isEditing ? 'حفظ التعديلات' : 'حفظ الوثيقة',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
