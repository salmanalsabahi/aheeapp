import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:aheeapp/core/providers/service_providers.dart';
import 'package:aheeapp/core/services/ai_assistant_service.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/workspaces/workspace_provider.dart';
import 'package:aheeapp/core/workspaces/workspace_registry.dart';
import 'package:aheeapp/features/merchant/domain/entities/merchant_models.dart';
import 'package:aheeapp/features/merchant/presentation/providers/merchant_provider.dart';
import 'package:aheeapp/features/patients/domain/entities/patient.dart';
import 'package:aheeapp/features/patients/presentation/providers/patients_provider.dart';
import 'package:aheeapp/features/pharmacist/domain/entities/pharmacy_models.dart';
import 'package:aheeapp/features/pharmacist/presentation/providers/pharmacist_provider.dart';
import 'package:aheeapp/features/pharmacist/presentation/providers/pharmacist_settings_provider.dart';
import 'package:aheeapp/features/time_management/domain/entities/time_management_models.dart';
import 'package:aheeapp/features/time_management/presentation/providers/time_management_provider.dart';
import 'package:aheeapp/features/wathaiqi/domain/entities/wathaiqi_document.dart';
import 'package:aheeapp/features/wathaiqi/presentation/providers/wathaiqi_provider.dart';

Future<void> showUniversalAiCommandSheet(
  BuildContext context, {
  required AppWorkspace activeWorkspace,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => _UniversalAiCommandSheet(activeWorkspace: activeWorkspace),
  );
}

class _UniversalAiCommandSheet extends ConsumerStatefulWidget {
  final AppWorkspace activeWorkspace;

  const _UniversalAiCommandSheet({required this.activeWorkspace});

  @override
  ConsumerState<_UniversalAiCommandSheet> createState() =>
      _UniversalAiCommandSheetState();
}

class _UniversalAiCommandSheetState
    extends ConsumerState<_UniversalAiCommandSheet> {
  static const _uuid = Uuid();
  final _cmdCtrl = TextEditingController();
  final _titleCtrl = TextEditingController();
  final _partyCtrl = TextEditingController();
  final _productCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  bool _analyzing = false;
  bool _transcribing = false;
  bool _executing = false;
  String? _error;
  AiUniversalCommand? _parsed;
  bool _isCredit = false;

  @override
  void dispose() {
    _cmdCtrl.dispose();
    _titleCtrl.dispose();
    _partyCtrl.dispose();
    _productCtrl.dispose();
    _qtyCtrl.dispose();
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  List<String> _examplesForWorkspace(AppWorkspace ws) => switch (ws) {
        AppWorkspace.merchant => const [
            'بعت لمتجر النور 3 كراتين عصير بـ 6000 آجل',
            'سجّل مصروف شحن بضاعة 4500',
            'اشتريت من شركة الهدى 10 حبات سكر بـ 12000',
          ],
        AppWorkspace.documents => const [
            'جدّد تأمين السيارة بعد شهر بـ 40000',
            'موعد مراجعة الجواز بكرة الساعة 10 صباحاً',
            'اشتراك الإنترنت الشهري بـ 5000',
          ],
        AppWorkspace.timeManagement => const [
            'أضف مهمة مراجعة الفواتير الساعة 5 لمدة 45 دقيقة أولوية عالية',
            'جلسة تركيز تحضير العرض 30 دقيقة الساعة 8 مساءً',
          ],
        AppWorkspace.doctor => const [
            'أضف المريض خالد محمد السالم هاتفه 771234567',
            'سجّل مريضة جديدة سارة علي متابعة ضغط',
          ],
        AppWorkspace.pharmacist => const [
            'سلّمت صيدلية الشفاء 10 علب أموكسيسيلين وبونص 2 بسعر 1200',
            'صرف للمريض سالم دواء بنادول قرص كل 8 ساعات لمدة 5 أيام',
          ],
      };

  String _intentLabel(String intent) => switch (intent) {
        'merchant_sale' => 'فاتورة بيع (التاجر)',
        'merchant_purchase' => 'فاتورة شراء (التاجر)',
        'merchant_expense' => 'مصروف تجاري (التاجر)',
        'wathaiqi_doc' => 'وثيقة / تذكير (وثائقي)',
        'time_task' => 'مهمة يومية (إدارة الوقت)',
        'doctor_patient' => 'إضافة مريض (العيادة)',
        'pharmacy_rep_drop' => 'دفعة توزيع لصيدلية (المندوب)',
        'pharmacy_dispense' => 'صرف وصفة دواء (الصيدلي)',
        _ => 'أمر ذكي',
      };

  AppWorkspace _workspaceFromId(String id) => switch (id) {
        'merchant' => AppWorkspace.merchant,
        'documents' => AppWorkspace.documents,
        'timeManagement' => AppWorkspace.timeManagement,
        'doctor' => AppWorkspace.doctor,
        'pharmacist' => AppWorkspace.pharmacist,
        _ => widget.activeWorkspace,
      };

  Future<void> _pickAndTranscribeAudio() async {
    if (_transcribing || _analyzing) return;
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['mp3', 'wav', 'm4a', 'aac', 'ogg', 'webm'],
      );
      if (files.isEmpty) return;
      final picked = files.first;
      final bytes = await picked.readAsBytes();
      if (bytes.lengthInBytes > 6 * 1024 * 1024) {
        setState(() => _error = 'حجم الملف الصوتي يتجاوز 6 ميجابايت.');
        return;
      }

      final ext = picked.name.contains('.')
          ? picked.name.split('.').last.toLowerCase()
          : 'm4a';
      final mime = switch (ext) {
        'mp3' => 'audio/mpeg',
        'wav' => 'audio/wav',
        'aac' => 'audio/aac',
        'ogg' => 'audio/ogg',
        'webm' => 'audio/webm',
        _ => 'audio/mp4',
      };

      setState(() {
        _transcribing = true;
        _error = null;
      });

      final text = await ref
          .read(aiAssistantServiceProvider)
          .transcribeAudio(audioBytes: bytes, mimeType: mime);
      if (!mounted) return;
      _cmdCtrl.text = text;
      setState(() => _transcribing = false);
      await _analyzeCommand();
    } catch (e) {
      if (mounted) {
        setState(() {
          _transcribing = false;
          _error = e.toString();
        });
      }
    }
  }

  Future<void> _analyzeCommand() async {
    final text = _cmdCtrl.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'اكتب أو أملِ الأمر أولاً.');
      return;
    }
    setState(() {
      _analyzing = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(aiAssistantServiceProvider)
          .parseUniversalCommand(
            text: text,
            activeWorkspaceId: widget.activeWorkspace.id,
          );
      if (!mounted) return;
      _applyParsedToControllers(result);
      setState(() {
        _parsed = result;
        _analyzing = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _analyzing = false;
          _error = e.toString();
        });
      }
    }
  }

  void _applyParsedToControllers(AiUniversalCommand cmd) {
    _titleCtrl.text = cmd.title;
    _partyCtrl.text = cmd.partyName;
    _productCtrl.text = cmd.productName;
    _qtyCtrl.text = '${cmd.qty}';
    _amountCtrl.text = cmd.totalAmount > 0
        ? (cmd.totalAmount == cmd.totalAmount.roundToDouble()
            ? cmd.totalAmount.toStringAsFixed(0)
            : cmd.totalAmount.toStringAsFixed(2))
        : (cmd.unitPrice > 0 ? (cmd.unitPrice * cmd.qty).toStringAsFixed(0) : '');
    _notesCtrl.text = cmd.notes;
    _isCredit = cmd.isCredit;
  }

  Future<void> _executeParsed() async {
    final parsed = _parsed;
    if (parsed == null || _executing) return;
    setState(() {
      _executing = true;
      _error = null;
    });

    try {
      final now = DateTime.now();
      final title = _titleCtrl.text.trim();
      final partyName = _partyCtrl.text.trim();
      final productName = _productCtrl.text.trim();
      final qty = (int.tryParse(_qtyCtrl.text.trim()) ?? parsed.qty).clamp(1, 999999);
      final totalAmount =
          double.tryParse(_amountCtrl.text.trim()) ?? parsed.totalAmount;
      final notes = _notesCtrl.text.trim();

      switch (parsed.intent) {
        case 'merchant_sale':
        case 'merchant_purchase':
          final isSale = parsed.intent == 'merchant_sale';
          final merchantData = ref.read(merchantWorkspaceProvider).asData?.value;
          final products = merchantData?.products ?? const [];
          final parties = merchantData?.parties ?? const [];

          MerchantProduct? matchedProd;
          if (productName.isNotEmpty) {
            final q = productName.toLowerCase();
            for (final p in products) {
              if (p.name.toLowerCase().contains(q) ||
                  q.contains(p.name.toLowerCase())) {
                matchedProd = p;
                break;
              }
            }
          }

          final unitPrice = qty > 0 && totalAmount > 0
              ? totalAmount / qty
              : (matchedProd != null
                  ? (isSale ? matchedProd.sellPrice : matchedProd.costPrice)
                  : parsed.unitPrice);
          final resolvedTotal =
              totalAmount > 0 ? totalAmount : (unitPrice * qty);
          final resolvedPaid = _isCredit
              ? parsed.paidAmount.clamp(0.0, resolvedTotal)
              : resolvedTotal;
          final remaining =
              (resolvedTotal - resolvedPaid).clamp(0.0, double.infinity);

          String? partyId;
          final effectivePartyName =
              partyName.isNotEmpty ? partyName : (isSale ? 'عميل نقدي' : 'مورد');
          if (partyName.isNotEmpty) {
            final expectedType = isSale
                ? MerchantPartyType.customer
                : MerchantPartyType.supplier;
            for (final p in parties) {
              if (p.partyType == expectedType &&
                  p.name.toLowerCase() == partyName.toLowerCase()) {
                partyId = p.id;
                break;
              }
            }
            if (partyId == null && remaining > 0) {
              final newParty = MerchantParty(
                id: _uuid.v4(),
                name: partyName,
                phone: parsed.phone,
                partyType: expectedType,
                balance: 0,
                dueDate: now.add(const Duration(days: 7)),
                createdAt: now,
                updatedAt: now,
              );
              await ref
                  .read(merchantWorkspaceProvider.notifier)
                  .upsertParty(newParty);
              partyId = newParty.id;
            }
          }

          final lineCost = matchedProd?.costPrice ?? (isSale ? 0 : unitPrice);
          final totalCost = lineCost * qty;
          final profit = isSale ? (resolvedTotal - totalCost) : 0.0;

          final inv = MerchantInvoice(
            id: _uuid.v4(),
            invoiceType: isSale
                ? MerchantInvoiceType.sale
                : MerchantInvoiceType.purchase,
            paymentType: _isCredit || remaining > 0
                ? MerchantPaymentType.credit
                : MerchantPaymentType.cash,
            partyId: partyId,
            partyName: effectivePartyName,
            items: [
              MerchantInvoiceLine(
                productId: matchedProd?.id,
                productName: matchedProd?.name ??
                    (productName.isNotEmpty
                        ? productName
                        : (title.isNotEmpty ? title : 'صنف عام')),
                qty: qty,
                unitPrice: unitPrice,
                costPrice: lineCost,
              ),
            ],
            totalAmount: resolvedTotal,
            totalCost: totalCost,
            paidAmount: resolvedPaid,
            remainingAmount: remaining,
            profitAmount: profit,
            notes: notes,
            createdAt: now,
          );
          await ref.read(merchantWorkspaceProvider.notifier).recordInvoice(inv);
          break;

        case 'merchant_expense':
          final exp = MerchantExpense(
            id: _uuid.v4(),
            title: title.isNotEmpty
                ? title
                : (productName.isNotEmpty ? productName : 'مصروف تجاري'),
            category: parsed.category.isNotEmpty ? parsed.category : 'أخرى',
            amount: totalAmount,
            notes: notes,
            spentAt: DateTime.tryParse(parsed.dateIso) ?? now,
            createdAt: now,
          );
          await ref.read(merchantWorkspaceProvider.notifier).upsertExpense(exp);
          break;

        case 'wathaiqi_doc':
          final docTitle = title.isNotEmpty
              ? title
              : (productName.isNotEmpty ? productName : parsed.summary);
          final cat = WathaiqiCategory.fromString(
            parsed.category.isNotEmpty ? parsed.category : 'identity',
          );
          final expiry = DateTime.tryParse(parsed.dateIso) ??
              now.add(const Duration(days: 30));
          await ref.read(wathaiqiDocumentsProvider.notifier).addDocument(
                title: docTitle,
                category: cat,
                holder: partyName.isNotEmpty ? partyName : 'شخصي',
                expiryDate: expiry,
                reminderTime: parsed.time.isNotEmpty ? parsed.time : 'settings',
                reminderDays: cat == WathaiqiCategory.appointment ? 1 : 14,
                estimatedCost: totalAmount,
                latePenalty: 0,
                recurrence: WathaiqiRecurrence.yearly,
                notes: notes.isNotEmpty ? notes : null,
              );
          break;

        case 'time_task':
          final priority = TaskPriority.values.firstWhere(
            (e) => e.name == parsed.priority,
            orElse: () => TaskPriority.normal,
          );
          await ref.read(timeManagementWorkspaceProvider.notifier).addTask(
                TimeTaskItem(
                  id: _uuid.v4(),
                  title: title.isNotEmpty ? title : parsed.summary,
                  scheduledTime: parsed.time.isNotEmpty ? parsed.time : '09:00',
                  durationMinutes: parsed.durationMinutes,
                  priority: priority,
                  category: parsed.category.isNotEmpty ? parsed.category : 'عمل',
                  isDone: false,
                ),
              );
          break;

        case 'doctor_patient':
          final name = partyName.isNotEmpty
              ? partyName
              : (title.isNotEmpty ? title : 'مريض جديد');
          await ref.read(patientsProvider.notifier).addPatient(
                Patient(
                  id: _uuid.v4(),
                  fullName: name,
                  phone: parsed.phone.isNotEmpty ? parsed.phone : null,
                  notes: notes.isNotEmpty ? notes : null,
                  createdAt: now,
                  updatedAt: now,
                ),
              );
          break;

        case 'pharmacy_rep_drop':
          final pSettings = ref.read(pharmacistSettingsProvider);
          final drop = RepStockDrop(
            id: _uuid.v4(),
            pharmacyName:
                partyName.isNotEmpty ? partyName : 'صيدلية غير محددة',
            pharmacyPhone: parsed.phone,
            drugName:
                productName.isNotEmpty ? productName : (title.isNotEmpty ? title : 'صنف دوائي'),
            deliveredQty: qty,
            bonusQty: parsed.bonusQty,
            unitPrice: parsed.unitPrice > 0
                ? parsed.unitPrice
                : (qty > 0 ? totalAmount / qty : 0),
            paidAmount: _isCredit ? 0 : totalAmount,
            notes: notes,
            droppedAt: now,
            updatedAt: now,
          );
          await ref.read(pharmacistWorkspaceProvider.notifier).recordRepDrop(
                drop,
                deductFromWarehouse: pSettings.autoDeductOnRepDrop,
              );
          break;

        case 'pharmacy_dispense':
          final pSettings = ref.read(pharmacistSettingsProvider);
          final record = DispenseRecord(
            id: _uuid.v4(),
            patientName: partyName.isNotEmpty ? partyName : 'مريض',
            drugName:
                productName.isNotEmpty ? productName : (title.isNotEmpty ? title : 'دواء'),
            dosageInstruction: parsed.dosage.isNotEmpty
                ? parsed.dosage
                : 'حسب إرشاد الصيدلي',
            durationDays: parsed.durationMinutes.clamp(1, 90),
            dispensedAt: now,
          );
          await ref.read(pharmacistWorkspaceProvider.notifier).recordDispense(
                record,
                deductFromStock: pSettings.autoDeductOnDispense,
              );
          break;
      }

      if (!mounted) return;
      final targetWs = _workspaceFromId(parsed.workspace);
      final enabled = ref.read(enabledWorkspacesProvider);
      if (enabled.contains(targetWs) && targetWs != widget.activeWorkspace) {
        await ref.read(activeWorkspaceProvider.notifier).setWorkspace(targetWs);
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم التنفيذ بنجاح: ${parsed.summary}'),
          backgroundColor: AppColors.statusActive,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _executing = false;
          _error = 'تعذر تنفيذ الأمر: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final descriptor = WorkspaceRegistry.of(widget.activeWorkspace);
    final accent = descriptor.accentColor;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 14, 16, 16 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(Icons.mic_rounded, color: accent),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'المساعد الصوتي واللغوي الشامل (AI)',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'تكلّم عبر الميكروفون أو اكتب جملتك بالعربي للتنفيذ الفوري بأي مساحة',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _cmdCtrl,
                minLines: 2,
                maxLines: 4,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _analyzeCommand(),
                decoration: InputDecoration(
                  hintText:
                      'اضغط زر المايك في لوحة المفاتيح وتكلّم، أو اكتب مثلاً: بعت لمتجر النور 3 كراتين عصير بـ 6000 آجل',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed:
                          (_analyzing || _transcribing) ? null : _analyzeCommand,
                      icon: _analyzing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.auto_awesome_rounded, size: 18),
                      label: Text(_analyzing ? 'جاري الفهم...' : 'تحليل الأمر الآن'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: (_analyzing || _transcribing)
                        ? null
                        : _pickAndTranscribeAudio,
                    icon: _transcribing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.graphic_eq_rounded, size: 18),
                    label: Text(_transcribing ? 'تفريغ...' : 'ملف صوتي'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_error != null)
                Container(
                  padding: const EdgeInsets.all(10),
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: AppColors.statusExpired.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.statusExpired.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.statusExpired,
                    ),
                  ),
                ),
              if (_parsed == null) ...[
                const Text(
                  'أمثلة سريعة (اضغط للتجربة):',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _examplesForWorkspace(widget.activeWorkspace).map((ex) {
                    return ActionChip(
                      label: Text(ex, style: const TextStyle(fontSize: 11.5)),
                      onPressed: () {
                        _cmdCtrl.text = ex;
                        _analyzeCommand();
                      },
                    );
                  }).toList(),
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: accent.withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.check_circle_outline, color: accent, size: 18),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _intentLabel(_parsed!.intent),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: accent,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(() => _parsed = null),
                            child: const Text('تعديل الجملة'),
                          ),
                        ],
                      ),
                      Text(
                        _parsed!.summary,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_titleCtrl.text.isNotEmpty ||
                          _parsed!.intent == 'wathaiqi_doc' ||
                          _parsed!.intent == 'time_task' ||
                          _parsed!.intent == 'merchant_expense')
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: TextField(
                            controller: _titleCtrl,
                            decoration: const InputDecoration(
                              labelText: 'العنوان / الوصف',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      if (_partyCtrl.text.isNotEmpty ||
                          _parsed!.intent == 'merchant_sale' ||
                          _parsed!.intent == 'merchant_purchase' ||
                          _parsed!.intent == 'doctor_patient' ||
                          _parsed!.intent == 'pharmacy_rep_drop' ||
                          _parsed!.intent == 'pharmacy_dispense')
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: TextField(
                            controller: _partyCtrl,
                            decoration: const InputDecoration(
                              labelText: 'العميل / المورد / المريض / الصيدلية',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      if (_productCtrl.text.isNotEmpty ||
                          _parsed!.intent == 'merchant_sale' ||
                          _parsed!.intent == 'merchant_purchase' ||
                          _parsed!.intent == 'pharmacy_rep_drop' ||
                          _parsed!.intent == 'pharmacy_dispense')
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: TextField(
                            controller: _productCtrl,
                            decoration: const InputDecoration(
                              labelText: 'الصنف / البضاعة / الدواء',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      if (_parsed!.intent != 'doctor_patient' &&
                          _parsed!.intent != 'time_task')
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _qtyCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'الكمية',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _amountCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'المبلغ الإجمالي',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      if (_parsed!.intent == 'merchant_sale' ||
                          _parsed!.intent == 'merchant_purchase' ||
                          _parsed!.intent == 'pharmacy_rep_drop')
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: const Text('تسجيل كآجل / دين'),
                          value: _isCredit,
                          activeThumbColor: accent,
                          onChanged: (v) => setState(() => _isCredit = v),
                        ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.statusActive,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: _executing ? null : _executeParsed,
                        icon: _executing
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.check_rounded),
                        label: Text(
                          _executing
                              ? 'جاري التنفيذ...'
                              : 'تأكيد وتنفيذ العملية الآن',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
