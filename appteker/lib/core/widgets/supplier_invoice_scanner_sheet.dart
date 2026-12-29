import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:aheeapp/core/providers/service_providers.dart';
import 'package:aheeapp/core/services/ai_assistant_service.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/features/merchant/domain/entities/merchant_models.dart';
import 'package:aheeapp/features/merchant/presentation/providers/merchant_provider.dart';
import 'package:aheeapp/features/merchant/presentation/providers/merchant_settings_provider.dart';
import 'package:aheeapp/features/pharmacist/domain/entities/pharmacy_models.dart';
import 'package:aheeapp/features/pharmacist/presentation/providers/pharmacist_provider.dart';
import 'package:aheeapp/features/pharmacist/presentation/providers/pharmacist_settings_provider.dart';

Future<void> showSupplierInvoiceScannerSheet(
  BuildContext context, {
  required String targetWorkspace, // 'merchant' | 'pharmacist'
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) =>
        _SupplierInvoiceScannerSheet(targetWorkspace: targetWorkspace),
  );
}

class _SupplierInvoiceScannerSheet extends ConsumerStatefulWidget {
  final String targetWorkspace;

  const _SupplierInvoiceScannerSheet({required this.targetWorkspace});

  @override
  ConsumerState<_SupplierInvoiceScannerSheet> createState() =>
      _SupplierInvoiceScannerSheetState();
}

class _SupplierInvoiceScannerSheetState
    extends ConsumerState<_SupplierInvoiceScannerSheet> {
  static const _uuid = Uuid();
  final _supplierCtrl = TextEditingController();
  final _paidCtrl = TextEditingController();
  List<AiSupplierInvoiceLine> _lines = [];
  bool _scanning = false;
  bool _saving = false;
  bool _recordPurchaseInvoice = true;
  String? _error;

  @override
  void dispose() {
    _supplierCtrl.dispose();
    _paidCtrl.dispose();
    super.dispose();
  }

  bool get _isPharmacist => widget.targetWorkspace == 'pharmacist';
  Color get _accent =>
      _isPharmacist ? const Color(0xFF0D9488) : merchantAccent;

  Future<void> _pickAndScanInvoice() async {
    if (_scanning) return;
    try {
      final files = await FilePicker.pickFiles(type: FileType.image);
      if (files.isEmpty) return;
      final picked = files.first;
      final bytes = await picked.readAsBytes();
      if (bytes.lengthInBytes > 6 * 1024 * 1024) {
        setState(() => _error = 'حجم الصورة يتجاوز 6 ميجابايت.');
        return;
      }
      final ext = picked.name.contains('.')
          ? picked.name.split('.').last.toLowerCase()
          : 'jpg';
      final mimeType = ext == 'png'
          ? 'image/png'
          : (ext == 'webp' ? 'image/webp' : 'image/jpeg');

      setState(() {
        _scanning = true;
        _error = null;
      });

      final res = await ref
          .read(aiAssistantServiceProvider)
          .scanSupplierInvoice(
            imageBytes: bytes,
            mimeType: mimeType,
            targetWorkspace: widget.targetWorkspace,
          );

      if (!mounted) return;
      _supplierCtrl.text = res.supplierName;
      _paidCtrl.text = res.paidAmount > 0 ? res.paidAmount.toStringAsFixed(0) : '0';
      setState(() {
        _lines = res.items;
        _scanning = false;
        if (res.items.isEmpty) {
          _error = 'لم يتم العثور على بنود واضحة في الصورة.';
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _scanning = false;
          _error = e.toString();
        });
      }
    }
  }

  Future<void> _editLine(int index) async {
    final updated = await showDialog<AiSupplierInvoiceLine>(
      context: context,
      builder: (_) => _EditSupplierLineDialog(
        line: _lines[index],
        isPharmacist: _isPharmacist,
        accent: _accent,
      ),
    );
    if (updated != null && mounted) {
      setState(() => _lines[index] = updated);
    }
  }

  Future<void> _importAll() async {
    if (_lines.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      final supplier = _supplierCtrl.text.trim().isEmpty
          ? 'مورد غير محدد'
          : _supplierCtrl.text.trim();

      if (_isPharmacist) {
        final pNotifier = ref.read(pharmacistWorkspaceProvider.notifier);
        final pSettings = ref.read(pharmacistSettingsProvider);
        final existing =
            ref.read(pharmacistWorkspaceProvider).asData?.value.drugs ?? const [];
        for (final line in _lines) {
          PharmacyDrugItem? match;
          for (final d in existing) {
            final sameBarcode =
                line.barcode.isNotEmpty && d.barcode == line.barcode;
            final sameName =
                d.tradeName.toLowerCase() == line.name.toLowerCase();
            if (sameBarcode || sameName) {
              match = d;
              break;
            }
          }
          final exp = DateTime.tryParse(line.expiryDate) ??
              now.add(const Duration(days: 365));
          if (match != null) {
            await pNotifier.upsertDrug(
              match.copyWith(
                stockCount: match.stockCount + line.qty,
                batchNumber: line.batchNumber.isNotEmpty
                    ? line.batchNumber
                    : match.batchNumber,
                barcode:
                    line.barcode.isNotEmpty ? line.barcode : match.barcode,
                supplier: supplier,
              ),
            );
          } else {
            await pNotifier.upsertDrug(
              PharmacyDrugItem(
                id: _uuid.v4(),
                tradeName: line.name,
                genericName: line.genericName,
                batchNumber: line.batchNumber,
                stockCount: line.qty,
                minStockAlert: pSettings.defaultMinStockAlert,
                expiryDate: exp,
                requiresPrescription: false,
                supplier: supplier,
                barcode: line.barcode,
              ),
            );
          }
        }
      } else {
        final mNotifier = ref.read(merchantWorkspaceProvider.notifier);
        final mSettings = ref.read(merchantSettingsProvider);
        final data = ref.read(merchantWorkspaceProvider).asData?.value;
        final existing = data?.products ?? const [];
        final invoiceLines = <MerchantInvoiceLine>[];

        for (final line in _lines) {
          MerchantProduct? match;
          for (final p in existing) {
            final sameBarcode =
                line.barcode.isNotEmpty && p.barcode == line.barcode;
            final sameName = p.name.toLowerCase() == line.name.toLowerCase();
            if (sameBarcode || sameName) {
              match = p;
              break;
            }
          }

          final sellPrice = line.sellPrice > 0
              ? line.sellPrice
              : (match != null && match.sellPrice > 0
                  ? match.sellPrice
                  : (line.costPrice > 0 ? (line.costPrice * 1.2) : 0.0));

          final String productId;
          if (match != null) {
            productId = match.id;
            await mNotifier.upsertProduct(
              match.copyWith(
                stockQty: _recordPurchaseInvoice
                    ? match.stockQty
                    : (match.stockQty + line.qty),
                costPrice: line.costPrice > 0 ? line.costPrice : match.costPrice,
                sellPrice: sellPrice > 0 ? sellPrice : match.sellPrice,
                barcode:
                    line.barcode.isNotEmpty ? line.barcode : match.barcode,
                supplierName: supplier,
                updatedAt: now,
              ),
            );
          } else {
            productId = _uuid.v4();
            await mNotifier.upsertProduct(
              MerchantProduct(
                id: productId,
                name: line.name,
                category: line.genericName.isNotEmpty ? line.genericName : 'عام',
                unit: line.unit,
                barcode: line.barcode,
                costPrice: line.costPrice,
                sellPrice: sellPrice,
                stockQty: _recordPurchaseInvoice ? 0 : line.qty,
                minStockAlert: mSettings.defaultMinStockAlert,
                supplierName: supplier,
                createdAt: now,
                updatedAt: now,
              ),
            );
          }

          invoiceLines.add(
            MerchantInvoiceLine(
              productId: productId,
              productName: match?.name ?? line.name,
              qty: line.qty,
              unitPrice: line.costPrice,
              costPrice: line.costPrice,
            ),
          );
        }

        if (_recordPurchaseInvoice && invoiceLines.isNotEmpty) {
          final total =
              invoiceLines.fold<double>(0, (s, l) => s + l.subtotal);
          final paid = (double.tryParse(_paidCtrl.text.trim()) ?? 0)
              .clamp(0.0, total);
          final remaining = (total - paid).clamp(0.0, double.infinity);

          String? partyId;
          final parties = data?.parties ?? const [];
          for (final party in parties) {
            if (party.partyType == MerchantPartyType.supplier &&
                party.name.toLowerCase() == supplier.toLowerCase()) {
              partyId = party.id;
              break;
            }
          }
          if (partyId == null && remaining > 0) {
            final newParty = MerchantParty(
              id: _uuid.v4(),
              name: supplier,
              partyType: MerchantPartyType.supplier,
              balance: 0,
              dueDate: now.add(const Duration(days: 14)),
              createdAt: now,
              updatedAt: now,
            );
            await mNotifier.upsertParty(newParty);
            partyId = newParty.id;
          }

          await mNotifier.recordInvoice(
            MerchantInvoice(
              id: _uuid.v4(),
              invoiceType: MerchantInvoiceType.purchase,
              paymentType: remaining > 0
                  ? MerchantPaymentType.credit
                  : MerchantPaymentType.cash,
              partyId: partyId,
              partyName: supplier,
              items: invoiceLines,
              totalAmount: total,
              totalCost: total,
              paidAmount: paid,
              remainingAmount: remaining,
              profitAmount: 0,
              notes: 'استيراد تلقائي من صورة فاتورة المورد',
              createdAt: now,
            ),
          );
        }
      }

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم استيراد ${_lines.length} أصناف وتحديث المخزون بنجاح.'),
          backgroundColor: AppColors.statusActive,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'تعذر حفظ البنود: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _lines.fold<double>(0, (s, l) => s + l.qty * l.costPrice);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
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
                    color: _accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(Icons.document_scanner_rounded, color: _accent),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'مسح فاتورة المورد بالكاميرا (AI OCR)',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        _isPharmacist
                            ? 'استخراج الأدوية والكميات والتشغيلة وإضافتها للمخزون'
                            : 'استخراج الأصناف والأسعار وتحديث المخزون وفاتورة الشراء دفعة واحدة',
                        style: const TextStyle(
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
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: _scanning ? null : _pickAndScanInvoice,
              icon: _scanning
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.add_a_photo_rounded),
              label: Text(
                _scanning
                    ? 'جاري قراءة الفاتورة بالذكاء الاصطناعي...'
                    : (_lines.isEmpty
                        ? 'اختيار صورة فاتورة المورد'
                        : 'اختيار صورة أخرى'),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.statusExpired,
                ),
              ),
            ],
            if (_lines.isNotEmpty) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _supplierCtrl,
                      decoration: const InputDecoration(
                        labelText: 'اسم المورد',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  if (!_isPharmacist) ...[
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 115,
                      child: TextField(
                        controller: _paidCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'المدفوع',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (!_isPharmacist)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text(
                    'تسجيل فاتورة شراء/توريد تلقائياً في سجل الفواتير',
                    style: TextStyle(fontSize: 12.5),
                  ),
                  value: _recordPurchaseInvoice,
                  activeColor: _accent,
                  onChanged: (v) =>
                      setState(() => _recordPurchaseInvoice = v ?? true),
                ),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _lines.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (ctx, i) {
                    final line = _lines[i];
                    return Card(
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        dense: true,
                        title: Text(
                          line.name,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          'الكمية: ${line.qty} ${line.unit} · شراء: ${line.costPrice.toStringAsFixed(0)}'
                          '${line.barcode.isNotEmpty ? ' · باركود: ${line.barcode}' : ''}',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              onPressed: () => _editLine(i),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 18),
                              onPressed: () => setState(() => _lines.removeAt(i)),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.statusActive,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: _saving ? null : _importAll,
                icon: _saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.inventory_rounded),
                label: Text(
                  _saving
                      ? 'جاري الحفظ...'
                      : 'توريد ${_lines.length} أصناف للمخزون (إجمالي ${total.toStringAsFixed(0)})',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EditSupplierLineDialog extends StatefulWidget {
  final AiSupplierInvoiceLine line;
  final bool isPharmacist;
  final Color accent;

  const _EditSupplierLineDialog({
    required this.line,
    required this.isPharmacist,
    required this.accent,
  });

  @override
  State<_EditSupplierLineDialog> createState() =>
      _EditSupplierLineDialogState();
}

class _EditSupplierLineDialogState extends State<_EditSupplierLineDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _costCtrl;
  late final TextEditingController _sellCtrl;
  late final TextEditingController _barcodeCtrl;
  late final TextEditingController _batchCtrl;

  @override
  void initState() {
    super.initState();
    final line = widget.line;
    _nameCtrl = TextEditingController(text: line.name);
    _qtyCtrl = TextEditingController(text: '${line.qty}');
    _costCtrl = TextEditingController(
      text: line.costPrice > 0 ? line.costPrice.toStringAsFixed(0) : '',
    );
    _sellCtrl = TextEditingController(
      text: line.sellPrice > 0 ? line.sellPrice.toStringAsFixed(0) : '',
    );
    _barcodeCtrl = TextEditingController(text: line.barcode);
    _batchCtrl = TextEditingController(text: line.batchNumber);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _qtyCtrl.dispose();
    _costCtrl.dispose();
    _sellCtrl.dispose();
    _barcodeCtrl.dispose();
    _batchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final line = widget.line;
    return AlertDialog(
      title: const Text('تعديل البند المستخرج'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'اسم الصنف',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _qtyCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'الكمية',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _costCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'سعر الشراء',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (!widget.isPharmacist)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TextField(
                  controller: _sellCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'سعر البيع',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            TextField(
              controller: _barcodeCtrl,
              decoration: const InputDecoration(
                labelText: 'الباركود (اختياري)',
                border: OutlineInputBorder(),
              ),
            ),
            if (widget.isPharmacist) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _batchCtrl,
                decoration: const InputDecoration(
                  labelText: 'رقم التشغيلة',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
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
          style: FilledButton.styleFrom(backgroundColor: widget.accent),
          onPressed: () {
            final name = _nameCtrl.text.trim();
            FocusScope.of(context).unfocus();
            if (name.isEmpty) {
              Navigator.pop(context);
              return;
            }
            Navigator.pop(
              context,
              line.copyWith(
                name: name,
                qty: (int.tryParse(_qtyCtrl.text.trim()) ?? line.qty)
                    .clamp(1, 999999),
                costPrice:
                    double.tryParse(_costCtrl.text.trim()) ?? line.costPrice,
                sellPrice:
                    double.tryParse(_sellCtrl.text.trim()) ?? line.sellPrice,
                barcode: _barcodeCtrl.text.trim(),
                batchNumber: _batchCtrl.text.trim(),
              ),
            );
          },
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}

