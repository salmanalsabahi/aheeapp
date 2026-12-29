import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/providers/service_providers.dart';
import 'package:aheeapp/core/services/ai_assistant_service.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/features/wathaiqi/data/rx_share_codec.dart';
import 'package:aheeapp/features/wathaiqi/data/wathaiqi_presets.dart';
import 'package:aheeapp/features/wathaiqi/domain/entities/wathaiqi_document.dart';
import 'package:aheeapp/features/wathaiqi/presentation/providers/wathaiqi_provider.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/add_edit_wathaiqi_document_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_document_details_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_main_layout_screen.dart';

class WathaiqiDocumentsScreen extends ConsumerStatefulWidget {
  const WathaiqiDocumentsScreen({super.key});

  @override
  ConsumerState<WathaiqiDocumentsScreen> createState() =>
      _WathaiqiDocumentsScreenState();
}

class _WathaiqiDocumentsScreenState
    extends ConsumerState<WathaiqiDocumentsScreen> {
  String _query = '';
  WathaiqiCategory? _categoryFilter;

  Future<void> _showImportRxDialog() async {
    final title = await showDialog<String>(
      context: context,
      builder: (_) => const _ImportRxDialog(),
    );
    if (title != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '✓ تم تفعيل منبه الجرعات اليومي + تذكير إعادة شراء «$title» قبل النفاد',
          ),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final docsAsync = ref.watch(wathaiqiDocumentsProvider);
    final settings = ref.watch(wathaiqiSettingsProvider);
    final statusFilter = ref.watch(wathaiqiDocumentsFilterProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('الوثائق والالتزامات'),
        actions: [
          TextButton.icon(
            onPressed: _showImportRxDialog,
            icon: const Icon(Icons.medication_outlined, size: 18),
            label: const Text('استيراد وصفة'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'wathaiqi_add_doc_fab',
        backgroundColor: wathaiqiPrimaryColor,
        foregroundColor: Colors.white,
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const AddEditWathaiqiDocumentScreen(),
            ),
          );
        },
        icon: const Icon(Icons.add),
        label: const Text('وثيقة جديدة'),
      ),
      body: docsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: wathaiqiPrimaryColor),
        ),
        error: (_, _) => const Center(child: Text('تعذر تحميل الوثائق')),
        data: (documents) {
          final q = _query.trim().toLowerCase();
          final filtered = documents.where((doc) {
            final status = doc.statusWithThreshold(settings.urgentThresholdDays);
            if (statusFilter == 'action' && status == WathaiqiStatus.safe) {
              return false;
            }
            if (statusFilter == 'urgent_expired' &&
                status != WathaiqiStatus.expired &&
                status != WathaiqiStatus.urgent) {
              return false;
            }
            if (statusFilter == 'expired' && status != WathaiqiStatus.expired) {
              return false;
            }
            if (statusFilter == 'urgent' && status != WathaiqiStatus.urgent) {
              return false;
            }
            if (statusFilter == 'warning' && status != WathaiqiStatus.warning) {
              return false;
            }
            if (statusFilter == 'safe' && status != WathaiqiStatus.safe) {
              return false;
            }
            if (_categoryFilter != null && doc.category != _categoryFilter) {
              return false;
            }
            if (q.isNotEmpty) {
              final text =
                  '${doc.title} ${doc.holder} ${doc.issuer ?? ''} ${doc.documentNumber ?? ''} ${doc.categoryDisplayLabel}'
                      .toLowerCase();
              if (!text.contains(q)) return false;
            }
            return true;
          }).toList();

          return Column(
            children: [
              // Search & Filter Controls
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'ابحث باسم الوثيقة، الرقم المرجعي، أو المالك...',
                    prefixIcon: const Icon(Icons.search),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _FilterChip(
                      label: 'الكل (${documents.length})',
                      selected: statusFilter == 'all',
                      onTap: () => ref
                          .read(wathaiqiDocumentsFilterProvider.notifier)
                          .setFilter('all'),
                    ),
                    _FilterChip(
                      label: 'تحتاج متابعة',
                      selected: statusFilter == 'action',
                      onTap: () => ref
                          .read(wathaiqiDocumentsFilterProvider.notifier)
                          .setFilter('action'),
                    ),
                    _FilterChip(
                      label: 'عاجلة ومنتهية',
                      selected: statusFilter == 'urgent_expired',
                      onTap: () => ref
                          .read(wathaiqiDocumentsFilterProvider.notifier)
                          .setFilter('urgent_expired'),
                    ),
                    _FilterChip(
                      label: 'اقترب موعدها',
                      selected: statusFilter == 'warning',
                      onTap: () => ref
                          .read(wathaiqiDocumentsFilterProvider.notifier)
                          .setFilter('warning'),
                    ),
                    _FilterChip(
                      label: 'منتهية',
                      selected: statusFilter == 'expired',
                      onTap: () => ref
                          .read(wathaiqiDocumentsFilterProvider.notifier)
                          .setFilter('expired'),
                    ),
                    _FilterChip(
                      label: 'عاجل',
                      selected: statusFilter == 'urgent',
                      onTap: () => ref
                          .read(wathaiqiDocumentsFilterProvider.notifier)
                          .setFilter('urgent'),
                    ),
                    _FilterChip(
                      label: 'سارية',
                      selected: statusFilter == 'safe',
                      onTap: () => ref
                          .read(wathaiqiDocumentsFilterProvider.notifier)
                          .setFilter('safe'),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 42,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _FilterChip(
                      label: 'كل الفئات',
                      selected: _categoryFilter == null,
                      onTap: () => setState(() => _categoryFilter = null),
                    ),
                    ...WathaiqiCategory.values.map(
                      (cat) => _FilterChip(
                        label: cat.arabicLabel,
                        selected: _categoryFilter == cat,
                        onTap: () => setState(() => _categoryFilter = cat),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),

              // Results List
              Expanded(
                child: filtered.isEmpty
                    ? const Center(
                        child: Text(
                          'لا توجد وثائق مطابقة للبحث الحالي.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.s8),
                        itemBuilder: (context, index) {
                          final doc = filtered[index];
                          final status = doc.statusWithThreshold(
                            settings.urgentThresholdDays,
                          );
                          final color = switch (status) {
                            WathaiqiStatus.expired ||
                            WathaiqiStatus.urgent =>
                              AppColors.statusExpired,
                            WathaiqiStatus.warning =>
                              AppColors.statusEndingSoon,
                            WathaiqiStatus.safe => AppColors.statusActive,
                          };
                          final doneTasks =
                              doc.checklist.where((c) => c.done).length;

                          return Card(
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(
                                color: Colors.grey.withValues(alpha: 0.2),
                              ),
                            ),
                            child: ListTile(
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        WathaiqiDocumentDetailsScreen(
                                      documentId: doc.id,
                                    ),
                                  ),
                                );
                              },
                              leading: CircleAvatar(
                                backgroundColor: color.withValues(alpha: 0.12),
                                child: Icon(
                                  doc.category.icon,
                                  color: color,
                                  size: 20,
                                ),
                              ),
                              title: Text(
                                doc.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 3),
                                  Text(
                                    '${doc.holder} · ${doc.categoryDisplayLabel}'
                                    '${!doc.reminderEnabled ? ' · بدون تنبيه' : doc.hasCustomReminderTime ? ' · الساعة ${doc.reminderTime}' : ''}'
                                    '${doc.checklist.isNotEmpty ? ' · المهام $doneTasks/${doc.checklist.length}' : ''}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${doc.daysRemainingArabicLabel} (${WathaiqiDocument.formatIsoDate(doc.expiryDate)})',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: color,
                                    ),
                                  ),
                                ],
                              ),
                              trailing: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    doc.estimatedCost > 0
                                        ? formatWathaiqiCurrency(
                                            doc.estimatedCost,
                                            settings.currency,
                                          )
                                        : 'مجاني',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                  if (doc.latePenalty > 0)
                                    Text(
                                      'غرامة ${formatWathaiqiCurrency(doc.latePenalty, settings.currency)}',
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: AppColors.statusEndingSoon,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 12)),
        selected: selected,
        selectedColor: wathaiqiPrimaryColor,
        labelStyle: TextStyle(
          color: selected ? Colors.white : null,
          fontWeight: selected ? FontWeight.bold : FontWeight.normal,
        ),
        onSelected: (_) => onTap(),
      ),
    );
  }
}

class _ImportRxDialog extends ConsumerStatefulWidget {
  const _ImportRxDialog();

  @override
  ConsumerState<_ImportRxDialog> createState() => _ImportRxDialogState();
}

class _ImportRxDialogState extends ConsumerState<_ImportRxDialog> {
  late final TextEditingController _pasteCtrl;
  RxSharePayload? _parsed;
  TimeOfDay _chosenTime = const TimeOfDay(hour: 9, minute: 0);
  bool _scanningImage = false;
  bool _saving = false;
  String? _scanError;

  @override
  void initState() {
    super.initState();
    _pasteCtrl = TextEditingController();
    _readClipboard();
  }

  @override
  void dispose() {
    _pasteCtrl.dispose();
    super.dispose();
  }

  Future<void> _readClipboard() async {
    try {
      final clip = await Clipboard.getData(Clipboard.kTextPlain);
      if (!mounted) return;
      final clipText = clip?.text ?? '';
      final fromClip = RxShareCodec.tryParseFromText(clipText);
      if (fromClip != null) {
        _pasteCtrl.text = clipText;
        TimeOfDay nextTime = _chosenTime;
        final parts = fromClip.reminderTime.split(':');
        if (parts.length == 2) {
          nextTime = TimeOfDay(
            hour: int.tryParse(parts[0]) ?? 9,
            minute: int.tryParse(parts[1]) ?? 0,
          );
        }
        setState(() {
          _parsed = fromClip;
          _chosenTime = nextTime;
        });
      }
    } catch (_) {}
  }

  Future<void> _scanRxPhoto() async {
    if (_scanningImage) return;
    try {
      final files = await FilePicker.pickFiles(type: FileType.image);
      if (!mounted || files.isEmpty) return;
      final picked = files.first;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      if (bytes.lengthInBytes > 6 * 1024 * 1024) {
        setState(() {
          _scanError = 'حجم الصورة يتجاوز 6 ميجابايت.';
        });
        return;
      }
      final ext = picked.name.contains('.')
          ? picked.name.split('.').last.toLowerCase()
          : 'jpg';
      final mimeType = ext == 'png'
          ? 'image/png'
          : (ext == 'webp' ? 'image/webp' : 'image/jpeg');

      setState(() {
        _scanningImage = true;
        _scanError = null;
      });

      final aiParsed = await ref
          .read(aiAssistantServiceProvider)
          .scanDocumentImage(imageBytes: bytes, mimeType: mimeType);
      if (!mounted) return;

      final fromToken = RxShareCodec.tryParseFromText(
        '${aiParsed.notes} ${aiParsed.documentNumber}',
      );
      final resolved = fromToken ??
          RxSharePayload(
            title:
                aiParsed.title.isNotEmpty ? aiParsed.title : 'وصفة علاجية',
            dosage: aiParsed.documentNumber.isNotEmpty
                ? aiParsed.documentNumber
                : aiParsed.notes,
            durationDays: 7,
            reminderTime: aiParsed.reminderTime.isNotEmpty
                ? aiParsed.reminderTime
                : '09:00',
            sourceLabel: aiParsed.issuer.isNotEmpty
                ? aiParsed.issuer
                : 'صورة روشتة',
          );

      setState(() {
        _parsed = resolved;
        final parts = resolved.reminderTime.split(':');
        if (parts.length == 2) {
          _chosenTime = TimeOfDay(
            hour: int.tryParse(parts[0]) ?? 9,
            minute: int.tryParse(parts[1]) ?? 0,
          );
        }
      });
    } on AiAssistantException catch (e) {
      if (mounted) setState(() => _scanError = e.message);
    } catch (_) {
      if (mounted) setState(() => _scanError = 'تعذر قراءة صورة الوصفة.');
    } finally {
      if (mounted) {
        setState(() => _scanningImage = false);
      }
    }
  }

  Future<void> _confirmImport() async {
    final parsed = _parsed;
    if (_saving || parsed == null) return;
    setState(() => _saving = true);
    try {
      final hh = _chosenTime.hour.toString().padLeft(2, '0');
      final mm = _chosenTime.minute.toString().padLeft(2, '0');
      final phoneTag = parsed.sourcePhone.isNotEmpty
          ? ' | هاتف الصيدلية/العيادة: ${parsed.sourcePhone}'
          : '';
      await ref.read(wathaiqiDocumentsProvider.notifier).addDocument(
            title: parsed.title,
            category: WathaiqiCategory.health,
            holder: 'شخصي',
            documentNumber: parsed.dosage,
            issuer: parsed.sourceLabel,
            expiryDate: DateTime.now(),
            reminderTime: '$hh:$mm',
            reminderEnabled: true,
            reminderDays: 0,
            estimatedCost: 0,
            latePenalty: 0,
            recurrence: WathaiqiRecurrence.daily,
            notes:
                'وصفة مستوردة (${parsed.sourceLabel}) لمدة ${parsed.durationDays} أيام$phoneTag.',
            checklist: [
              WathaiqiChecklistItem(
                id: 'rx_${DateTime.now().millisecondsSinceEpoch}',
                label: 'إتمام الكورس العلاجي (${parsed.durationDays} أيام)',
                done: false,
              ),
            ],
          );

      final daysToRefill = (parsed.durationDays - 2).clamp(1, 3650);
      final refillDate = DateTime.now().add(Duration(days: daysToRefill));
      await ref.read(wathaiqiDocumentsProvider.notifier).addDocument(
            title: 'إعادة شراء دواء: ${parsed.title}',
            category: WathaiqiCategory.health,
            holder: 'شخصي',
            documentNumber: parsed.barcode.isNotEmpty
                ? parsed.barcode
                : parsed.dosage,
            issuer: parsed.sourceLabel,
            expiryDate: refillDate,
            reminderTime: '10:00',
            reminderEnabled: true,
            reminderDays: 1,
            estimatedCost: 0,
            latePenalty: 0,
            recurrence: WathaiqiRecurrence.none,
            notes:
                'تنبيه تلقائي قبل نفاد الدواء بـ 48 ساعة لإعادة الشراء من ${parsed.sourceLabel}$phoneTag',
          );

      if (!mounted) return;
      FocusScope.of(context).unfocus();
      Navigator.pop(context, parsed.title);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _scanError = 'تعذر حفظ الوصفة: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('استيراد وصفة علاجية'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'الصق الرسالة المرسلة من الطبيب/الصيدلي، أو التقط/اختر صورة الروشتة أو كود QR:',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 10),
            FilledButton.tonalIcon(
              onPressed: _scanningImage ? null : _scanRxPhoto,
              icon: _scanningImage
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.qr_code_scanner_rounded, size: 18),
              label: Text(
                _scanningImage
                    ? 'جارٍ استخراج الوصفة بالذكاء الاصطناعي...'
                    : 'قراءة صورة الروشتة / لقطة QR (AI)',
              ),
            ),
            if (_scanError != null) ...[
              const SizedBox(height: 6),
              Text(
                _scanError!,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.statusExpired,
                ),
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: _pasteCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'أو الصق رسالة الوصفة / رمز WATHAIQI_RX_V1:...',
                border: OutlineInputBorder(),
              ),
              onChanged: (val) {
                final next = RxShareCodec.tryParseFromText(val);
                setState(() {
                  _parsed = next;
                  if (next != null) {
                    final parts = next.reminderTime.split(':');
                    if (parts.length == 2) {
                      _chosenTime = TimeOfDay(
                        hour: int.tryParse(parts[0]) ?? 9,
                        minute: int.tryParse(parts[1]) ?? 0,
                      );
                    }
                  }
                });
              },
            ),
            if (_parsed != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: wathaiqiPrimaryColor.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: wathaiqiPrimaryColor.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'الدواء: ${_parsed!.title}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    if (_parsed!.dosage.isNotEmpty)
                      Text(
                        'الجرعة: ${_parsed!.dosage}',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    Text(
                      'المدة: ${_parsed!.durationDays} أيام · المصدر: ${_parsed!.sourceLabel}',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: _chosenTime,
                        );
                        if (picked != null && mounted) {
                          setState(() => _chosenTime = picked);
                        }
                      },
                      child: Row(
                        children: [
                          const Icon(
                            Icons.access_time,
                            size: 16,
                            color: wathaiqiPrimaryColor,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'وقت التنبيه: ${_chosenTime.format(context)} (اضغط للتغيير)',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: wathaiqiPrimaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving
              ? null
              : () {
                  FocusScope.of(context).unfocus();
                  Navigator.pop(context);
                },
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: (_parsed == null || _saving) ? null : _confirmImport,
          style: FilledButton.styleFrom(
            backgroundColor: wathaiqiPrimaryColor,
          ),
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('إضافة للتنبيهات'),
        ),
      ],
    );
  }
}
