import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:aheeapp/core/providers/service_providers.dart';
import 'package:aheeapp/core/services/ai_assistant_service.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/features/wathaiqi/data/hijri_converter.dart';
import 'package:aheeapp/features/wathaiqi/data/wathaiqi_attachment_storage.dart';
import 'package:aheeapp/features/wathaiqi/domain/entities/wathaiqi_document.dart';
import 'package:aheeapp/features/wathaiqi/presentation/providers/wathaiqi_provider.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_main_layout_screen.dart';

class AddEditWathaiqiDocumentScreen extends ConsumerStatefulWidget {
  final WathaiqiDocument? existingDoc;

  const AddEditWathaiqiDocumentScreen({
    super.key,
    this.existingDoc,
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
  late final TextEditingController _customCategoryController;
  late final TextEditingController _holderController;
  late final TextEditingController _numberController;
  late final TextEditingController _issuerController;
  late final TextEditingController _reminderController;
  late final TextEditingController _costController;
  late final TextEditingController _penaltyController;
  late final TextEditingController _urlController;
  late final TextEditingController _notesController;
  final TextEditingController _newTaskController = TextEditingController();
  final TextEditingController _aiSentenceController = TextEditingController();

  late WathaiqiCategory _category;
  late WathaiqiRecurrence _recurrence;
  late DateTime _expiryDate;
  late TimeOfDay _reminderTime;
  late bool _reminderEnabled;
  late bool _useCustomReminderTime;
  late List<WathaiqiChecklistItem> _checklist;
  String? _attachmentPath;
  bool _useHijriInput = false;
  int _hYear = 1447;
  int _hMonth = 1;
  int _hDay = 1;
  bool _saving = false;
  bool _aiBusy = false;

  bool get _isEditing => widget.existingDoc != null;

  TimeOfDay _parseTimeOfDay(String raw, WathaiqiSettings settings) {
    if (raw.trim().isEmpty || raw.trim() == 'settings' || !raw.contains(':')) {
      return TimeOfDay(hour: settings.alarmHour, minute: settings.alarmMinute);
    }
    final parts = raw.split(':');
    final h = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? settings.alarmHour) : settings.alarmHour;
    final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? settings.alarmMinute) : settings.alarmMinute;
    return TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
  }

  String _formatTimeOfDay(TimeOfDay t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  void initState() {
    super.initState();
    final doc = widget.existingDoc;
    final wSettings = ref.read(wathaiqiSettingsProvider);

    _titleController = TextEditingController(text: doc?.title ?? '');
    _customCategoryController = TextEditingController(
      text: doc?.customCategoryLabel ?? '',
    );
    _holderController = TextEditingController(
      text: doc?.holder ?? 'شخصي',
    );
    _numberController = TextEditingController(text: doc?.documentNumber ?? '');
    _issuerController = TextEditingController(text: doc?.issuer ?? '');
    _reminderController = TextEditingController(
      text: '${doc?.reminderDays ?? wSettings.defaultReminderDays}',
    );
    _costController = TextEditingController(
      text: doc != null ? '${doc.estimatedCost.round()}' : '0',
    );
    _penaltyController = TextEditingController(
      text: doc != null ? '${doc.latePenalty.round()}' : '0',
    );
    _urlController = TextEditingController(text: doc?.renewalUrl ?? '');
    _notesController = TextEditingController(text: doc?.notes ?? '');

    _category = doc?.category ?? WathaiqiCategory.identity;
    _recurrence = doc?.recurrence ?? WathaiqiRecurrence.yearly;
    _expiryDate =
        doc?.expiryDate ?? DateTime.now().add(const Duration(days: 30));

    _reminderEnabled = doc?.reminderEnabled ?? true;
    final rawTime = doc?.reminderTime ?? 'settings';
    _useCustomReminderTime =
        rawTime.trim().isNotEmpty && rawTime.trim() != 'settings' && rawTime.contains(':');
    _reminderTime = _parseTimeOfDay(rawTime, wSettings);

    final hParts = gregorianToHijri(_expiryDate);
    _hYear = hParts.year;
    _hMonth = hParts.month;
    _hDay = hParts.day;
    _attachmentPath = doc?.attachmentPath;
    if (doc != null) {
      _checklist = List<WathaiqiChecklistItem>.from(doc.checklist);
    } else {
      _checklist = [];
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _customCategoryController.dispose();
    _holderController.dispose();
    _numberController.dispose();
    _issuerController.dispose();
    _reminderController.dispose();
    _costController.dispose();
    _penaltyController.dispose();
    _urlController.dispose();
    _notesController.dispose();
    _newTaskController.dispose();
    _aiSentenceController.dispose();
    super.dispose();
  }

  void _applyAiResult(AiParsedDocument parsed) {
    final wSettings = ref.read(wathaiqiSettingsProvider);
    setState(() {
      if (parsed.title.isNotEmpty) {
        _titleController.text = parsed.title;
      }
      _category = parsed.category;
      if (parsed.holder.isNotEmpty) {
        _holderController.text = parsed.holder;
      }
      if (parsed.issuer.isNotEmpty) {
        _issuerController.text = parsed.issuer;
      }
      if (parsed.documentNumber.isNotEmpty) {
        _numberController.text = parsed.documentNumber;
      }
      if (parsed.expiryDate != null) {
        _expiryDate = parsed.expiryDate!;
        final hp = gregorianToHijri(_expiryDate);
        _hYear = hp.year;
        _hMonth = hp.month;
        _hDay = hp.day;
      }
      if (parsed.reminderTime.isNotEmpty) {
        _reminderEnabled = true;
        _useCustomReminderTime = true;
        _reminderTime = _parseTimeOfDay(parsed.reminderTime, wSettings);
      }
      _estimatedCostApply(parsed.estimatedCost);
      _recurrence = parsed.recurrence;
      _reminderController.text = '${parsed.reminderDays}';
      if (parsed.notes.isNotEmpty) {
        _notesController.text = parsed.notes;
      }
      if (parsed.checklist.isNotEmpty) {
        _checklist = parsed.checklist
            .map(
              (label) => WathaiqiChecklistItem(
                id: _uuid.v4(),
                label: label,
                done: false,
              ),
            )
            .toList();
      }
    });
  }

  void _estimatedCostApply(double cost) {
    if (cost >= 0) {
      _costController.text = '${cost.round()}';
    }
  }

  String _mimeFromExtension(String? ext) {
    switch (ext?.toLowerCase()) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      default:
        return 'image/jpeg';
    }
  }

  Future<void> _pickAttachmentImage({required bool scanWithAi}) async {
    if (_aiBusy) return;
    try {
      final files = await FilePicker.pickFiles(type: FileType.image);
      if (files.isEmpty) return;

      final picked = files.first;
      final bytes = await picked.readAsBytes();
      if (bytes.lengthInBytes > 6 * 1024 * 1024) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('حجم الصورة يتجاوز 6 ميجابايت. اختر صورة أصغر.'),
            ),
          );
        }
        return;
      }

      final ext = picked.name.contains('.')
          ? picked.name.split('.').last
          : 'jpg';
      final savedPath = await WathaiqiAttachmentStorage.saveImageBytes(
        bytes,
        extension: ext,
      );
      if (_attachmentPath != null &&
          _attachmentPath != widget.existingDoc?.attachmentPath) {
        await WathaiqiAttachmentStorage.deleteAttachmentIfManaged(
          _attachmentPath,
        );
      }
      setState(() => _attachmentPath = savedPath);

      if (!scanWithAi) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم إرفاق صورة الوثيقة محلياً.')),
          );
        }
        return;
      }

      setState(() => _aiBusy = true);
      final parsed = await ref.read(aiAssistantServiceProvider).scanDocumentImage(
            imageBytes: bytes,
            mimeType: _mimeFromExtension(ext),
          );
      _applyAiResult(parsed);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✓ تم استخراج البيانات وإرفاق الصورة بنجاح'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } on AiAssistantException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: AppColors.statusExpired,
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر قراءة الصورة المختارة.')),
        );
      }
    } finally {
      if (mounted) setState(() => _aiBusy = false);
    }
  }

  Future<void> _parseQuickSentence() async {
    final sentence = _aiSentenceController.text.trim();
    if (sentence.isEmpty || _aiBusy) return;
    setState(() => _aiBusy = true);
    try {
      final parsed = await ref
          .read(aiAssistantServiceProvider)
          .parseNaturalReminder(sentence);
      _applyAiResult(parsed);
      if (mounted) {
        FocusScope.of(context).unfocus();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✓ تمت تعبئة التذكير تلقائياً من جملتك'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } on AiAssistantException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: AppColors.statusExpired,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _aiBusy = false);
    }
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

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _reminderTime,
      helpText: 'اختر وقت التنبيه بالساعة والدقيقة',
    );
    if (picked != null) {
      setState(() => _reminderTime = picked);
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
      final formattedTime = _useCustomReminderTime
          ? _formatTimeOfDay(_reminderTime)
          : 'settings';
      final customLabel = _category == WathaiqiCategory.custom
          ? _customCategoryController.text.trim()
          : '';

      if (_isEditing) {
        final previousPath = widget.existingDoc?.attachmentPath;
        if (previousPath != null && previousPath != _attachmentPath) {
          await WathaiqiAttachmentStorage.deleteAttachmentIfManaged(previousPath);
        }
        final updated = widget.existingDoc!.copyWith(
          title: _titleController.text.trim(),
          category: _category,
          customCategoryLabel: customLabel,
          clearCustomCategoryLabel: customLabel.isEmpty,
          holder: _holderController.text.trim().isEmpty
              ? 'شخصي'
              : _holderController.text.trim(),
          documentNumber: _numberController.text.trim(),
          clearDocumentNumber: _numberController.text.trim().isEmpty,
          issuer: _issuerController.text.trim(),
          clearIssuer: _issuerController.text.trim().isEmpty,
          expiryDate: _expiryDate,
          reminderTime: formattedTime,
          reminderEnabled: _reminderEnabled,
          reminderDays: reminderDays.clamp(0, 365),
          estimatedCost: cost < 0 ? 0 : cost,
          latePenalty: penalty < 0 ? 0 : penalty,
          renewalUrl: WathaiqiDocument.sanitizeUrl(_urlController.text),
          clearRenewalUrl:
              WathaiqiDocument.sanitizeUrl(_urlController.text) == null,
          recurrence: _recurrence,
          notes: _notesController.text.trim(),
          clearNotes: _notesController.text.trim().isEmpty,
          checklist: _checklist,
          attachmentPath: _attachmentPath,
          clearAttachmentPath:
              _attachmentPath == null || _attachmentPath!.isEmpty,
        );
        await notifier.updateDocument(updated);
      } else {
        await notifier.addDocument(
          title: _titleController.text,
          category: _category,
          customCategoryLabel: customLabel,
          holder: _holderController.text,
          documentNumber: _numberController.text,
          issuer: _issuerController.text,
          expiryDate: _expiryDate,
          reminderTime: formattedTime,
          reminderEnabled: _reminderEnabled,
          reminderDays: reminderDays,
          estimatedCost: cost,
          latePenalty: penalty,
          renewalUrl: _urlController.text,
          recurrence: _recurrence,
          notes: _notesController.text,
          checklist: _checklist,
          attachmentPath: _attachmentPath,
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
    final wSettings = ref.watch(wathaiqiSettingsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEditing ? 'تعديل التذكير / الوثيقة' : 'إضافة وثيقة أو تذكير',
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: AppSpacing.edgeInsetsAll16,
          children: [
            // AI Assistant Card: Photo OCR + 1-sentence Natural Language Input
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: wathaiqiPrimaryColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: wathaiqiPrimaryColor.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.auto_awesome_rounded,
                        size: 18,
                        color: wathaiqiPrimaryColor,
                      ),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'تعبئة ذكية بالذكاء الاصطناعي (AI)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: _aiBusy
                            ? null
                            : () => _pickAttachmentImage(scanWithAi: true),
                        style: FilledButton.styleFrom(
                          backgroundColor: wathaiqiPrimaryColor,
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: _aiBusy
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.document_scanner_outlined,
                                size: 16),
                        label: Text(
                          _aiBusy ? 'جارٍ القراءة...' : 'مسح صورة',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _aiSentenceController,
                          enabled: !_aiBusy,
                          decoration: const InputDecoration(
                            hintText:
                                'أو اكتب جملة: ذكرني بحبة الضغط يومياً 8 مساءً...',
                            isDense: true,
                            filled: true,
                            border: OutlineInputBorder(),
                          ),
                          onSubmitted: (_) => _parseQuickSentence(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: _aiBusy ? null : _parseQuickSentence,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: wathaiqiPrimaryColor,
                          side: const BorderSide(color: wathaiqiPrimaryColor),
                        ),
                        child: const Text('تحويل'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s16),

            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'اسم الوثيقة / الموعد / العلاج / الالتزام *',
                hintText: 'مثال: علاج الضغط، موعد أسنان، تأمين السيارة، جواز السفر...',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'الاسم مطلوب' : null,
            ),
            const SizedBox(height: AppSpacing.s12),

            DropdownButtonFormField<WathaiqiCategory>(
              key: ValueKey(_category),
              initialValue: _category,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'الفئة / نوع التذكير',
                border: OutlineInputBorder(),
              ),
              items: WathaiqiCategory.values
                  .map((c) => DropdownMenuItem(
                        value: c,
                        child: Row(
                          children: [
                            Icon(c.icon, size: 18, color: wathaiqiPrimaryColor),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                c.arabicLabel,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _category = v);
              },
            ),
            const SizedBox(height: AppSpacing.s12),

            if (_category == WathaiqiCategory.custom) ...[
              TextFormField(
                controller: _customCategoryController,
                decoration: const InputDecoration(
                  labelText: 'اسم الفئة المخصصة (اكتب أي تصنيف تريده) *',
                  hintText: 'مثال: أدوية الوالد، المزرعة، ديون، مناسبات...',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  if (_category == WathaiqiCategory.custom &&
                      (v == null || v.trim().isEmpty)) {
                    return 'يرجى كتابة اسم الفئة المخصصة';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.s12),
            ],

            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _holderController,
                    decoration: const InputDecoration(
                      labelText: 'لمن يخص؟ (شخصي/العائلة)',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _issuerController,
                    decoration: const InputDecoration(
                      labelText: 'الجهة / المستشفى / المكان',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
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
                labelText: 'الرقم المرجعي / الجرعة / رقم الوثيقة (اختياري)',
                hintText: 'مثال: رقم الوثيقة، أو حبة بعد الأكل...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.s12),

            // Dual Gregorian | Hijri Date Input Card + Reminder Time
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
                    const Text(
                      'تاريخ الموعد / الانتهاء / الاستحقاق *',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<bool>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: false,
                            label: Text('ميلادي', overflow: TextOverflow.ellipsis),
                            icon: Icon(Icons.calendar_today, size: 15),
                          ),
                          ButtonSegment(
                            value: true,
                            label: Text('هجري', overflow: TextOverflow.ellipsis),
                            icon: Icon(Icons.nights_stay_outlined, size: 15),
                          ),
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
                    ),
                    const SizedBox(height: 12),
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
                                  isExpanded: true,
                                  iconSize: 18,
                                  decoration: const InputDecoration(
                                    labelText: 'اليوم',
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 10,
                                    ),
                                    border: OutlineInputBorder(),
                                  ),
                                  items: List.generate(
                                    30,
                                    (i) => DropdownMenuItem(
                                      value: i + 1,
                                      child: Text(
                                        '${i + 1}',
                                        style: const TextStyle(fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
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
                                child: DropdownButtonFormField<int>(
                                  key: ValueKey('hyear-$_hYear'),
                                  initialValue: _hYear.clamp(1440, 1475),
                                  isExpanded: true,
                                  iconSize: 18,
                                  decoration: const InputDecoration(
                                    labelText: 'السنة هـ',
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 10,
                                    ),
                                    border: OutlineInputBorder(),
                                  ),
                                  items: List.generate(
                                    36,
                                    (i) => DropdownMenuItem(
                                      value: 1440 + i,
                                      child: Text(
                                        '${1440 + i}',
                                        style: const TextStyle(fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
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
                          const SizedBox(height: 10),
                          DropdownButtonFormField<int>(
                            key: ValueKey('hmonth-$_hMonth'),
                            initialValue: _hMonth.clamp(1, 12),
                            isExpanded: true,
                            iconSize: 18,
                            decoration: const InputDecoration(
                              labelText: 'الشهر الهجري',
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                              border: OutlineInputBorder(),
                            ),
                            items: List.generate(
                              12,
                              (i) => DropdownMenuItem(
                                value: i + 1,
                                child: Text(
                                  '${i + 1} - ${hijriMonthNames[i]}',
                                  style: const TextStyle(fontSize: 13),
                                  overflow: TextOverflow.ellipsis,
                                ),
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
                    const Divider(height: 16),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      secondary: Icon(
                        _reminderEnabled
                            ? Icons.notifications_active_outlined
                            : Icons.notifications_off_outlined,
                        color: _reminderEnabled
                            ? wathaiqiPrimaryColor
                            : Colors.grey,
                      ),
                      title: const Text(
                        'تفعيل التذكير والإشعار لهذه المهمة',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      subtitle: Text(
                        _reminderEnabled
                            ? 'سيصلك إشعار في الموعد المحدد'
                            : 'مهمة محفوظة بدون إرسال إشعارات',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      value: _reminderEnabled,
                      activeThumbColor: wathaiqiPrimaryColor,
                      onChanged: (v) => setState(() => _reminderEnabled = v),
                    ),
                    if (_reminderEnabled) ...[
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text(
                          'وقت مخصص بالساعة لهذه المهمة',
                          style: TextStyle(fontSize: 12.5),
                        ),
                        subtitle: Text(
                          _useCustomReminderTime
                              ? 'توقيت مخصص: ${_reminderTime.format(context)}'
                              : 'تلقائي حسب الإعدادات (${wSettings.formattedAlarmTime})',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        value: _useCustomReminderTime,
                        activeThumbColor: wathaiqiPrimaryColor,
                        onChanged: (v) =>
                            setState(() => _useCustomReminderTime = v),
                      ),
                      if (_useCustomReminderTime)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          leading: const Icon(
                            Icons.access_time_rounded,
                            color: wathaiqiPrimaryColor,
                          ),
                          title: Text(
                            'وقت التذكير بالساعة: ${_reminderTime.format(context)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          subtitle: const Text(
                            'مفيد لضبط ساعة تناول العلاج أو الموعد بدقة',
                            style: TextStyle(fontSize: 11.5),
                          ),
                          trailing:
                              const Icon(Icons.edit_notifications_outlined),
                          onTap: _pickReminderTime,
                        ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s12),

            DropdownButtonFormField<WathaiqiRecurrence>(
              key: ValueKey(_recurrence),
              initialValue: _recurrence,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'دورة التكرار / التجديد',
                border: OutlineInputBorder(),
              ),
              items: WathaiqiRecurrence.values
                  .map((r) => DropdownMenuItem(
                        value: r,
                        child: Text(
                          r.arabicLabel,
                          overflow: TextOverflow.ellipsis,
                        ),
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
                      labelText: 'قبل (يوم)',
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: _costController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'التكلفة',
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: _penaltyController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'الغرامة',
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 12,
                      ),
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
            const SizedBox(height: AppSpacing.s12),

            // Local Document Photo Attachment Card
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.photo_library_outlined,
                          size: 18, color: wathaiqiPrimaryColor),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'صورة مرفقة للوثيقة / الروشتة (محلية)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _aiBusy
                            ? null
                            : () => _pickAttachmentImage(scanWithAi: false),
                        icon: const Icon(Icons.attach_file, size: 16),
                        label: Text(
                          _attachmentPath == null ? 'إرفاق صورة' : 'تغيير',
                        ),
                      ),
                    ],
                  ),
                  if (_attachmentPath != null && _attachmentPath!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: File(_attachmentPath!).existsSync()
                                ? Image.file(
                                    File(_attachmentPath!),
                                    width: 64,
                                    height: 64,
                                    fit: BoxFit.cover,
                                  )
                                : const SizedBox(
                                    width: 64,
                                    height: 64,
                                    child: Icon(Icons.broken_image_outlined),
                                  ),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'تم حفظ نسخة الصورة محلياً على جهازك',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'إزالة المرفق',
                            icon: const Icon(
                              Icons.delete_outline,
                              color: AppColors.statusExpired,
                            ),
                            onPressed: () =>
                                setState(() => _attachmentPath = null),
                          ),
                        ],
                      ),
                    ),
                ],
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
