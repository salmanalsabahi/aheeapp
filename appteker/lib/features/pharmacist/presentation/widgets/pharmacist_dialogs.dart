import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:aheeapp/core/providers/service_providers.dart';
import 'package:aheeapp/core/services/ai_assistant_service.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/features/pharmacist/domain/entities/pharmacy_models.dart';
import 'package:aheeapp/features/pharmacist/presentation/providers/pharmacist_provider.dart';
import 'package:aheeapp/features/pharmacist/presentation/providers/pharmacist_settings_provider.dart';

const Color _pharmacyAccent = Color(0xFF0D9488);
const _pharmacistUuid = Uuid();

String _formatPharmacistDate(DateTime dt) =>
    '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

String _formatPharmacistMoney(double value) {
  if (value == value.roundToDouble()) {
    return value.toStringAsFixed(0);
  }
  return value.toStringAsFixed(2);
}

Future<AiBarcodeResult?> scanPharmacistBarcodeImage(
  BuildContext context,
  WidgetRef ref,
) async {
  try {
    final files = await FilePicker.pickFiles(type: FileType.image);
    if (files.isEmpty) return null;
    final picked = files.first;
    final bytes = await picked.readAsBytes();
    if (bytes.lengthInBytes > 6 * 1024 * 1024) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('حجم الصورة يتجاوز 6 ميجابايت.')),
        );
      }
      return null;
    }
    final ext = picked.name.contains('.')
        ? picked.name.split('.').last.toLowerCase()
        : 'jpg';
    final mime = ext == 'png'
        ? 'image/png'
        : (ext == 'webp' ? 'image/webp' : 'image/jpeg');
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('جاري قراءة باركود الدواء بالذكاء الاصطناعي...'),
          duration: Duration(seconds: 2),
        ),
      );
    }
    return await ref
        .read(aiAssistantServiceProvider)
        .scanBarcodeImage(imageBytes: bytes, mimeType: mime);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
    return null;
  }
}

class PharmacistDrugDialog extends ConsumerStatefulWidget {
  final PharmacyDrugItem? existing;
  final String initialBarcode;
  final int defaultMinStockAlert;

  const PharmacistDrugDialog({
    super.key,
    this.existing,
    this.initialBarcode = '',
    required this.defaultMinStockAlert,
  });

  @override
  ConsumerState<PharmacistDrugDialog> createState() =>
      _PharmacistDrugDialogState();
}

class _PharmacistDrugDialogState extends ConsumerState<PharmacistDrugDialog> {
  late final TextEditingController _tradeCtrl;
  late final TextEditingController _genericCtrl;
  late final TextEditingController _batchCtrl;
  late final TextEditingController _barcodeCtrl;
  late final TextEditingController _stockCtrl;
  late final TextEditingController _minCtrl;
  late final TextEditingController _supplierCtrl;
  late DateTime _expiry;
  late bool _requiresRx;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _tradeCtrl = TextEditingController(text: existing?.tradeName ?? '');
    _genericCtrl = TextEditingController(text: existing?.genericName ?? '');
    _batchCtrl = TextEditingController(text: existing?.batchNumber ?? '');
    _barcodeCtrl = TextEditingController(
      text: existing?.barcode.isNotEmpty == true
          ? existing!.barcode
          : widget.initialBarcode,
    );
    _stockCtrl =
        TextEditingController(text: '${existing?.stockCount ?? 20}');
    _minCtrl = TextEditingController(
      text: '${existing?.minStockAlert ?? widget.defaultMinStockAlert}',
    );
    _supplierCtrl = TextEditingController(text: existing?.supplier ?? '');
    _expiry =
        existing?.expiryDate ?? DateTime.now().add(const Duration(days: 180));
    _requiresRx = existing?.requiresPrescription ?? false;
  }

  @override
  void dispose() {
    _tradeCtrl.dispose();
    _genericCtrl.dispose();
    _batchCtrl.dispose();
    _barcodeCtrl.dispose();
    _stockCtrl.dispose();
    _minCtrl.dispose();
    _supplierCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || _tradeCtrl.text.trim().isEmpty) return;
    setState(() => _saving = true);
    try {
      final item = PharmacyDrugItem(
        id: widget.existing?.id ?? _pharmacistUuid.v4(),
        tradeName: _tradeCtrl.text.trim(),
        genericName: _genericCtrl.text.trim(),
        batchNumber: _batchCtrl.text.trim(),
        stockCount: int.tryParse(_stockCtrl.text.trim()) ?? 0,
        minStockAlert:
            int.tryParse(_minCtrl.text.trim()) ?? widget.defaultMinStockAlert,
        expiryDate: _expiry,
        requiresPrescription: _requiresRx,
        supplier: _supplierCtrl.text.trim(),
        barcode: _barcodeCtrl.text.trim(),
      );
      await ref.read(pharmacistWorkspaceProvider.notifier).upsertDrug(item);
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حفظ الدواء: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final expStr = _formatPharmacistDate(_expiry);
    return AlertDialog(
      title: Text(widget.existing == null ? 'إضافة صنف دوائي' : 'تعديل الدواء'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _tradeCtrl,
              decoration: InputDecoration(
                labelText: 'الاسم التجاري *',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _genericCtrl,
              decoration: InputDecoration(
                labelText: 'الاسم العلمي / المادة الفعالة',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _barcodeCtrl,
              decoration: InputDecoration(
                labelText: 'الباركود (قارئ أو كاميرا AI)',
                prefixIcon: const Icon(Icons.qr_code_2_rounded),
                suffixIcon: IconButton(
                  tooltip: 'مسح باركود الدواء (AI)',
                  icon: const Icon(
                    Icons.camera_alt_outlined,
                    color: _pharmacyAccent,
                  ),
                  onPressed: () async {
                    final res = await scanPharmacistBarcodeImage(context, ref);
                    if (!mounted || res == null) return;
                    setState(() {
                      if (res.barcode.isNotEmpty) {
                        _barcodeCtrl.text = res.barcode;
                      }
                      if (_tradeCtrl.text.trim().isEmpty &&
                          res.productName.isNotEmpty) {
                        _tradeCtrl.text = res.productName;
                      }
                    });
                  },
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _stockCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'الكمية المتوفرة',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _minCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'حد تنبيه النقص',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: _expiry,
                  firstDate: DateTime(2022),
                  lastDate: DateTime(2040),
                );
                if (d != null && mounted) setState(() => _expiry = d);
              },
              icon: const Icon(Icons.event_outlined),
              label: Text('تاريخ الانتهاء: $expStr'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _batchCtrl,
              decoration: InputDecoration(
                labelText: 'رقم التشغيلة (Batch) - اختياري',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _supplierCtrl,
              decoration: InputDecoration(
                labelText: 'الشركة / المورد (اختياري)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'يصرف بوصفة طبية فقط',
                style: TextStyle(fontSize: 13.5),
              ),
              value: _requiresRx,
              activeThumbColor: _pharmacyAccent,
              onChanged: (v) => setState(() => _requiresRx = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving
              ? null
              : () {
                  FocusScope.of(context).unfocus();
                  Navigator.of(context).pop(false);
                },
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          style: FilledButton.styleFrom(backgroundColor: _pharmacyAccent),
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('حفظ الصنف'),
        ),
      ],
    );
  }
}

class PharmacistDispenseDialog extends ConsumerStatefulWidget {
  final List<PharmacyDrugItem> drugs;
  final bool defaultAutoDeduct;

  const PharmacistDispenseDialog({
    super.key,
    required this.drugs,
    required this.defaultAutoDeduct,
  });

  @override
  ConsumerState<PharmacistDispenseDialog> createState() =>
      _PharmacistDispenseDialogState();
}

class _PharmacistDispenseDialogState
    extends ConsumerState<PharmacistDispenseDialog> {
  late final TextEditingController _patientCtrl;
  late final TextEditingController _drugCtrl;
  late final TextEditingController _dosageCtrl;
  late final TextEditingController _daysCtrl;
  late final List<PharmacyDrugItem> _uniqueDrugs;
  late bool _deductFromStock;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final seenNames = <String>{};
    _uniqueDrugs = [
      for (final d in widget.drugs)
        if (seenNames.add(d.tradeName)) d,
    ];
    _patientCtrl = TextEditingController();
    _drugCtrl = TextEditingController(
      text: _uniqueDrugs.isNotEmpty ? _uniqueDrugs.first.tradeName : '',
    );
    _dosageCtrl = TextEditingController(text: 'قرص كل 8 ساعات بعد الأكل');
    _daysCtrl = TextEditingController(text: '7');
    _deductFromStock = _uniqueDrugs.isNotEmpty && widget.defaultAutoDeduct;
  }

  @override
  void dispose() {
    _patientCtrl.dispose();
    _drugCtrl.dispose();
    _dosageCtrl.dispose();
    _daysCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving ||
        _patientCtrl.text.trim().isEmpty ||
        _drugCtrl.text.trim().isEmpty) {
      return;
    }
    setState(() => _saving = true);
    try {
      final record = DispenseRecord(
        id: _pharmacistUuid.v4(),
        patientName: _patientCtrl.text.trim(),
        drugName: _drugCtrl.text.trim(),
        dosageInstruction: _dosageCtrl.text.trim(),
        durationDays: int.tryParse(_daysCtrl.text.trim()) ?? 7,
        dispensedAt: DateTime.now(),
      );
      await ref.read(pharmacistWorkspaceProvider.notifier).recordDispense(
            record,
            deductFromStock: _deductFromStock,
          );
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تسجيل الصرف: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedDropdown =
        _uniqueDrugs.any((d) => d.tradeName == _drugCtrl.text.trim())
            ? _drugCtrl.text.trim()
            : (_uniqueDrugs.isNotEmpty ? _uniqueDrugs.first.tradeName : null);

    return AlertDialog(
      title: const Text('صرف وصفة وتعليمات الجرعة'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _patientCtrl,
              decoration: InputDecoration(
                labelText: 'اسم المريض *',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (_uniqueDrugs.isNotEmpty) ...[
              DropdownButtonFormField<String>(
                initialValue: selectedDropdown,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'اختيار من المخزون',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                items: _uniqueDrugs
                    .map(
                      (d) => DropdownMenuItem(
                        value: d.tradeName,
                        child: Text(
                          '${d.tradeName} (متبقي ${d.stockCount})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) {
                    setState(() => _drugCtrl.text = v);
                  }
                },
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _drugCtrl,
              decoration: InputDecoration(
                labelText: 'اسم الدواء *',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _dosageCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'تعليمات الجرعة للمريض',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                'قرص كل 8 ساعات بعد الأكل',
                'قرص كل 12 ساعة',
                'مرة يومياً قبل النوم',
              ].map((preset) {
                return ActionChip(
                  label: Text(preset, style: const TextStyle(fontSize: 11)),
                  onPressed: () => _dosageCtrl.text = preset,
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _daysCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'المدة (بالأيام)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            if (_uniqueDrugs.isNotEmpty) ...[
              const SizedBox(height: 6),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'خصم عبوة واحدة من المخزون تلقائياً',
                  style: TextStyle(fontSize: 13),
                ),
                value: _deductFromStock,
                activeThumbColor: _pharmacyAccent,
                onChanged: (v) => setState(() => _deductFromStock = v),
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
                  Navigator.of(context).pop(false);
                },
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          style: FilledButton.styleFrom(backgroundColor: _pharmacyAccent),
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('تسجيل الصرف'),
        ),
      ],
    );
  }
}

class PharmacistRepDropDialog extends ConsumerStatefulWidget {
  final RepStockDrop? existing;
  final List<PharmacyDrugItem> drugs;
  final List<RepStockDrop> previousDrops;
  final PharmacistSettings pSettings;

  const PharmacistRepDropDialog({
    super.key,
    this.existing,
    required this.drugs,
    required this.previousDrops,
    required this.pSettings,
  });

  @override
  ConsumerState<PharmacistRepDropDialog> createState() =>
      _PharmacistRepDropDialogState();
}

class _PharmacistRepDropDialogState
    extends ConsumerState<PharmacistRepDropDialog> {
  late final TextEditingController _pharmacyCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _drugCtrl;
  late final TextEditingController _batchCtrl;
  late final TextEditingController _deliveredCtrl;
  late final TextEditingController _bonusCtrl;
  late final TextEditingController _soldCtrl;
  late final TextEditingController _returnedCtrl;
  late final TextEditingController _unitPriceCtrl;
  late final TextEditingController _paidCtrl;
  late final TextEditingController _notesCtrl;

  late final List<PharmacyDrugItem> _uniqueDrugs;
  late final Map<String, String> _recentPharmacies;
  late final bool _showBonus;

  DateTime? _expiry;
  late bool _deductWarehouse;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final seenNames = <String>{};
    _uniqueDrugs = [
      for (final d in widget.drugs)
        if (seenNames.add(d.tradeName)) d,
    ];

    final existing = widget.existing;
    _pharmacyCtrl =
        TextEditingController(text: existing?.pharmacyName ?? '');
    _phoneCtrl = TextEditingController(text: existing?.pharmacyPhone ?? '');
    _drugCtrl = TextEditingController(
      text: existing?.drugName ??
          (_uniqueDrugs.isNotEmpty ? _uniqueDrugs.first.tradeName : ''),
    );
    _batchCtrl = TextEditingController(
      text: existing?.batchNumber ??
          (_uniqueDrugs.isNotEmpty ? _uniqueDrugs.first.batchNumber : ''),
    );
    _deliveredCtrl = TextEditingController(
      text: '${existing?.deliveredQty ?? 10}',
    );
    _bonusCtrl = TextEditingController(text: '${existing?.bonusQty ?? 0}');
    _soldCtrl = TextEditingController(text: '${existing?.soldQty ?? 0}');
    _returnedCtrl =
        TextEditingController(text: '${existing?.returnedQty ?? 0}');
    _unitPriceCtrl = TextEditingController(
      text: existing != null && existing.unitPrice > 0
          ? _formatPharmacistMoney(existing.unitPrice)
          : '',
    );
    _paidCtrl = TextEditingController(
      text: existing != null && existing.paidAmount > 0
          ? _formatPharmacistMoney(existing.paidAmount)
          : '',
    );
    _notesCtrl = TextEditingController(text: existing?.notes ?? '');

    _expiry = existing?.expiryDate ??
        (_uniqueDrugs.isNotEmpty ? _uniqueDrugs.first.expiryDate : null);
    _deductWarehouse = existing == null &&
        _uniqueDrugs.isNotEmpty &&
        widget.pSettings.autoDeductOnRepDrop;

    _recentPharmacies = <String, String>{};
    for (final d in widget.previousDrops) {
      final key = d.pharmacyName.trim();
      if (key.isNotEmpty && !_recentPharmacies.containsKey(key)) {
        _recentPharmacies[key] = d.pharmacyPhone.trim();
        if (_recentPharmacies.length >= 6) break;
      }
    }

    _showBonus =
        widget.pSettings.enableBonusField || (existing?.bonusQty ?? 0) > 0;
  }

  @override
  void dispose() {
    _pharmacyCtrl.dispose();
    _phoneCtrl.dispose();
    _drugCtrl.dispose();
    _batchCtrl.dispose();
    _deliveredCtrl.dispose();
    _bonusCtrl.dispose();
    _soldCtrl.dispose();
    _returnedCtrl.dispose();
    _unitPriceCtrl.dispose();
    _paidCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving ||
        _pharmacyCtrl.text.trim().isEmpty ||
        _drugCtrl.text.trim().isEmpty) {
      return;
    }
    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      final existing = widget.existing;
      final delivered = (int.tryParse(_deliveredCtrl.text.trim()) ?? 0)
          .clamp(0, 999999);
      final bonus = _showBonus
          ? (int.tryParse(_bonusCtrl.text.trim()) ?? 0).clamp(0, 999999)
          : (existing?.bonusQty ?? 0);
      final returned = existing != null
          ? (int.tryParse(_returnedCtrl.text.trim()) ?? 0).clamp(0, 999999)
          : 0;
      final maxSold = (delivered + bonus - returned).clamp(0, 999999);
      final sold = existing != null
          ? (int.tryParse(_soldCtrl.text.trim()) ?? 0).clamp(0, maxSold)
          : 0;
      final price = double.tryParse(
            _unitPriceCtrl.text.trim().replaceAll(',', '.'),
          ) ??
          0;
      final paid = double.tryParse(
            _paidCtrl.text.trim().replaceAll(',', '.'),
          ) ??
          0;

      final drop = RepStockDrop(
        id: existing?.id ?? _pharmacistUuid.v4(),
        pharmacyName: _pharmacyCtrl.text.trim(),
        pharmacyPhone: _phoneCtrl.text.trim(),
        drugName: _drugCtrl.text.trim(),
        batchNumber: _batchCtrl.text.trim(),
        expiryDate: _expiry,
        deliveredQty: delivered,
        bonusQty: bonus,
        soldQty: sold,
        returnedQty: returned,
        unitPrice: price < 0 ? 0 : price,
        paidAmount: paid < 0 ? 0 : paid,
        notes: _notesCtrl.text.trim(),
        droppedAt: existing?.droppedAt ?? now,
        updatedAt: now,
      );

      if (existing == null) {
        await ref.read(pharmacistWorkspaceProvider.notifier).recordRepDrop(
              drop,
              deductFromWarehouse: _deductWarehouse,
            );
      } else {
        await ref.read(pharmacistWorkspaceProvider.notifier).upsertRepDrop(drop);
      }
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حفظ الدفعة: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final selectedDrug =
        _uniqueDrugs.any((d) => d.tradeName == _drugCtrl.text.trim())
            ? _drugCtrl.text.trim()
            : null;

    return AlertDialog(
      title: Text(
        existing == null
            ? 'تسجيل تنزيل أدوية لصيدلية'
            : 'تعديل دفعة التوزيع',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (existing == null && _recentPharmacies.isNotEmpty) ...[
              const Text(
                'اختيار سريع لصيدلية سابقة:',
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _recentPharmacies.entries.map((entry) {
                  return ActionChip(
                    avatar: const Icon(Icons.storefront, size: 15),
                    label: Text(
                      entry.key,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    onPressed: () {
                      _pharmacyCtrl.text = entry.key;
                      if (entry.value.isNotEmpty) {
                        _phoneCtrl.text = entry.value;
                      }
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _pharmacyCtrl,
              decoration: InputDecoration(
                labelText: 'اسم الصيدلية أو العميل *',
                prefixIcon: const Icon(Icons.store_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: 'رقم هاتف الصيدلية (اختياري لواتساب)',
                prefixIcon: const Icon(Icons.phone_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (_uniqueDrugs.isNotEmpty) ...[
              DropdownButtonFormField<String>(
                initialValue: selectedDrug,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'اختيار من مخزن المندوب',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                items: _uniqueDrugs
                    .map(
                      (d) => DropdownMenuItem(
                        value: d.tradeName,
                        child: Text(
                          '${d.tradeName} (متبقي ${d.stockCount})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v == null) return;
                  final picked = _uniqueDrugs.firstWhere((d) => d.tradeName == v);
                  setState(() {
                    _drugCtrl.text = picked.tradeName;
                    if (picked.batchNumber.isNotEmpty) {
                      _batchCtrl.text = picked.batchNumber;
                    }
                    _expiry = picked.expiryDate;
                  });
                },
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _drugCtrl,
              decoration: InputDecoration(
                labelText: 'اسم الصنف / الدواء *',
                prefixIcon: const Icon(Icons.medication_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _deliveredCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'الكمية المنزلة *',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                if (_showBonus) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _bonusCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'بونص مجاني',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (existing != null) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _soldCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'المصروف / المباع',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _returnedCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'المرتجع',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _unitPriceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText:
                          'سعر العبوة (${widget.pSettings.currencySymbol})',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _paidCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText:
                          'المحصّل (${widget.pSettings.currencySymbol})',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _expiry ??
                            DateTime.now().add(const Duration(days: 180)),
                        firstDate: DateTime(2022),
                        lastDate: DateTime(2040),
                      );
                      if (d != null && mounted) setState(() => _expiry = d);
                    },
                    icon: const Icon(Icons.event_outlined, size: 18),
                    label: Text(
                      _expiry == null
                          ? 'تاريخ الانتهاء (اختياري)'
                          : 'الانتهاء: ${_formatPharmacistDate(_expiry!)}',
                    ),
                  ),
                ),
                if (_expiry != null)
                  IconButton(
                    tooltip: 'مسح التاريخ',
                    onPressed: () => setState(() => _expiry = null),
                    icon: const Icon(Icons.clear, size: 18),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _batchCtrl,
              decoration: InputDecoration(
                labelText: 'رقم التشغيلة (اختياري)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'ملاحظات (اختياري)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            if (existing == null && _uniqueDrugs.isNotEmpty) ...[
              const SizedBox(height: 6),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'خصم الكمية من مخزن المندوب تلقائياً',
                  style: TextStyle(fontSize: 13),
                ),
                value: _deductWarehouse,
                activeThumbColor: _pharmacyAccent,
                onChanged: (v) => setState(() => _deductWarehouse = v),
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
                  Navigator.of(context).pop(false);
                },
          child: const Text('إلغاء'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _pharmacyAccent),
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(existing == null ? 'حفظ الدفعة' : 'تحديث الدفعة'),
        ),
      ],
    );
  }
}

class PharmacistRepPaymentDialog extends ConsumerStatefulWidget {
  final RepStockDrop drop;
  final PharmacistSettings pSettings;

  const PharmacistRepPaymentDialog({
    super.key,
    required this.drop,
    required this.pSettings,
  });

  @override
  ConsumerState<PharmacistRepPaymentDialog> createState() =>
      _PharmacistRepPaymentDialogState();
}

class _PharmacistRepPaymentDialogState
    extends ConsumerState<PharmacistRepPaymentDialog> {
  late final TextEditingController _addPaymentCtrl;
  late final TextEditingController _soldCtrl;
  late final TextEditingController _returnedCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _addPaymentCtrl = TextEditingController();
    _soldCtrl = TextEditingController(text: '${widget.drop.soldQty}');
    _returnedCtrl = TextEditingController(text: '${widget.drop.returnedQty}');
  }

  @override
  void dispose() {
    _addPaymentCtrl.dispose();
    _soldCtrl.dispose();
    _returnedCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final drop = widget.drop;
      final returned =
          (int.tryParse(_returnedCtrl.text.trim()) ?? drop.returnedQty)
              .clamp(0, drop.totalDeliveredWithBonus);
      final maxSold =
          (drop.totalDeliveredWithBonus - returned).clamp(0, 999999);
      final sold =
          (int.tryParse(_soldCtrl.text.trim()) ?? drop.soldQty).clamp(0, maxSold);
      final addedPay = double.tryParse(
            _addPaymentCtrl.text.trim().replaceAll(',', '.'),
          ) ??
          0;
      final nextPaid = (drop.paidAmount + (addedPay > 0 ? addedPay : 0))
          .clamp(0.0, 99999999.0);

      await ref.read(pharmacistWorkspaceProvider.notifier).upsertRepDrop(
            drop.copyWith(
              soldQty: sold,
              returnedQty: returned,
              paidAmount: nextPaid,
              updatedAt: DateTime.now(),
            ),
          );
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تحديث التحصيل: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final drop = widget.drop;
    final cur = widget.pSettings.currencySymbol;
    return AlertDialog(
      title: Text('جرد وتحصيل: ${drop.pharmacyName}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${drop.drugName} · إجمالي المنزّل: ${drop.totalDeliveredWithBonus} عبوة',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13.5,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _soldCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'الكمية المباعة',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _returnedCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'المرتجع',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (drop.unitPrice > 0)
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _pharmacyAccent.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'قيمة المباع الحالية: ${_formatPharmacistMoney(drop.soldValue)} $cur\n'
                  'المحصّل سابقاً: ${_formatPharmacistMoney(drop.paidAmount)} $cur\n'
                  'المتبقي للتحصيل: ${_formatPharmacistMoney(drop.remainingBalance)} $cur',
                  style: const TextStyle(fontSize: 12.5, height: 1.5),
                ),
              ),
            const SizedBox(height: 10),
            TextField(
              controller: _addPaymentCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'إضافة مبلغ محصّل اليوم ($cur)',
                hintText: 'اتركه فارغاً للتحديث بدون دفعة مالية',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            if (drop.remainingBalance > 0) ...[
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: ActionChip(
                  avatar: const Icon(Icons.done_all, size: 16),
                  label: Text(
                    'تحصيل المتبقي بالكامل (${_formatPharmacistMoney(drop.remainingBalance)} $cur)',
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  onPressed: () {
                    _addPaymentCtrl.text =
                        _formatPharmacistMoney(drop.remainingBalance);
                  },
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
                  Navigator.of(context).pop(false);
                },
          child: const Text('إلغاء'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _pharmacyAccent),
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('تحديث وحفظ'),
        ),
      ],
    );
  }
}
