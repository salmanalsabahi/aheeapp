import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:aheeapp/core/providers/service_providers.dart';
import 'package:aheeapp/core/services/ai_assistant_service.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/widgets/brand_logo_picker.dart';
import 'package:aheeapp/features/merchant/domain/entities/merchant_models.dart';
import 'package:aheeapp/features/merchant/presentation/providers/merchant_provider.dart';
import 'package:aheeapp/features/merchant/presentation/providers/merchant_settings_provider.dart';

const _merchantUuid = Uuid();

String _fmtMerchantMoney(double value, String symbol) {
  final clean = value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);
  return '$clean $symbol';
}

String _fmtMerchantDate(DateTime dt) =>
    '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

Future<AiBarcodeResult?> scanMerchantBarcodeImage(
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
          content: Text('جاري قراءة الباركود بالذكاء الاصطناعي...'),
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

class MerchantProductDialog extends ConsumerStatefulWidget {
  final MerchantProduct? existing;
  final String initialBarcode;
  final int defaultMinStock;

  const MerchantProductDialog({
    super.key,
    this.existing,
    this.initialBarcode = '',
    required this.defaultMinStock,
  });

  @override
  ConsumerState<MerchantProductDialog> createState() =>
      _MerchantProductDialogState();
}

class _MerchantProductDialogState
    extends ConsumerState<MerchantProductDialog> {
  static const _units = ['حبة', 'كرتون', 'درزن', 'كيلو', 'علبة', 'متر'];

  late final TextEditingController _nameCtrl;
  late final TextEditingController _catCtrl;
  late final TextEditingController _barcodeCtrl;
  late final TextEditingController _costCtrl;
  late final TextEditingController _sellCtrl;
  late final TextEditingController _wholesaleCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _minCtrl;
  late final TextEditingController _supplierCtrl;
  late final TextEditingController _notesCtrl;

  late String _unit;
  String? _nameError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameCtrl = TextEditingController(text: existing?.name ?? '');
    _catCtrl = TextEditingController(text: existing?.category ?? 'عام');
    _barcodeCtrl = TextEditingController(
      text: existing?.barcode.isNotEmpty == true
          ? existing!.barcode
          : widget.initialBarcode,
    );
    _costCtrl = TextEditingController(
      text: existing != null && existing.costPrice > 0
          ? existing.costPrice.toStringAsFixed(0)
          : '',
    );
    _sellCtrl = TextEditingController(
      text: existing != null && existing.sellPrice > 0
          ? existing.sellPrice.toStringAsFixed(0)
          : '',
    );
    _wholesaleCtrl = TextEditingController(
      text: existing != null && existing.wholesalePrice > 0
          ? existing.wholesalePrice.toStringAsFixed(0)
          : '',
    );
    _qtyCtrl = TextEditingController(
      text: existing != null ? '${existing.stockQty}' : '',
    );
    _minCtrl = TextEditingController(
      text: '${existing?.minStockAlert ?? widget.defaultMinStock}',
    );
    _supplierCtrl = TextEditingController(text: existing?.supplierName ?? '');
    _notesCtrl = TextEditingController(text: existing?.notes ?? '');
    _unit = _units.contains(existing?.unit) ? existing!.unit : 'حبة';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _catCtrl.dispose();
    _barcodeCtrl.dispose();
    _costCtrl.dispose();
    _sellCtrl.dispose();
    _wholesaleCtrl.dispose();
    _qtyCtrl.dispose();
    _minCtrl.dispose();
    _supplierCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_nameCtrl.text.trim().isEmpty) {
      setState(() => _nameError = 'اكتب اسم الصنف أولاً');
      return;
    }
    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      final existing = widget.existing;
      final item = MerchantProduct(
        id: existing?.id ?? _merchantUuid.v4(),
        name: _nameCtrl.text.trim(),
        category: _catCtrl.text.trim().isEmpty ? 'عام' : _catCtrl.text.trim(),
        unit: _unit,
        barcode: _barcodeCtrl.text.trim(),
        costPrice: double.tryParse(_costCtrl.text.trim()) ?? 0,
        sellPrice: double.tryParse(_sellCtrl.text.trim()) ?? 0,
        wholesalePrice: double.tryParse(_wholesaleCtrl.text.trim()) ?? 0,
        stockQty: int.tryParse(_qtyCtrl.text.trim()) ?? 0,
        minStockAlert:
            int.tryParse(_minCtrl.text.trim()) ?? widget.defaultMinStock,
        supplierName: _supplierCtrl.text.trim(),
        notes: _notesCtrl.text.trim(),
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      );
      await ref.read(merchantWorkspaceProvider.notifier).upsertProduct(item);
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حفظ الصنف: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.existing == null ? 'إضافة صنف للمخزون' : 'تعديل الصنف',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              autofocus: true,
              onChanged: (_) {
                if (_nameError != null) {
                  setState(() => _nameError = null);
                }
              },
              decoration: InputDecoration(
                labelText: 'اسم الصنف / البضاعة *',
                errorText: _nameError,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _barcodeCtrl,
              decoration: InputDecoration(
                labelText: 'الباركود (قارئ ليزر أو كاميرا AI)',
                prefixIcon: const Icon(Icons.qr_code_2_rounded),
                suffixIcon: IconButton(
                  tooltip: 'قراءة الباركود من صورة (AI)',
                  icon: const Icon(
                    Icons.camera_alt_outlined,
                    color: merchantAccent,
                  ),
                  onPressed: () async {
                    final res = await scanMerchantBarcodeImage(context, ref);
                    if (!mounted || res == null) return;
                    setState(() {
                      if (res.barcode.isNotEmpty) {
                        _barcodeCtrl.text = res.barcode;
                      }
                      if (_nameCtrl.text.trim().isEmpty &&
                          res.productName.isNotEmpty) {
                        _nameCtrl.text = res.productName;
                      }
                      if (res.estimatedCategory.isNotEmpty &&
                          _catCtrl.text.trim() == 'عام') {
                        _catCtrl.text = res.estimatedCategory;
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
                    controller: _catCtrl,
                    decoration: InputDecoration(
                      labelText: 'التصنيف',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _unit,
                    decoration: InputDecoration(
                      labelText: 'الوحدة',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    items: _units
                        .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _unit = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _costCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'سعر الشراء',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _sellCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'سعر البيع (تجزئة)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _wholesaleCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'سعر الجملة (اختياري)',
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
                    controller: _qtyCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'الكمية المتوفرة',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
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
            TextField(
              controller: _supplierCtrl,
              decoration: InputDecoration(
                labelText: 'المورد / المصدر (اختياري)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notesCtrl,
              decoration: InputDecoration(
                labelText: 'ملاحظات',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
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
          style: FilledButton.styleFrom(backgroundColor: merchantAccent),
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
              : const Text('حفظ الصنف'),
        ),
      ],
    );
  }
}

class MerchantPartyDialog extends ConsumerStatefulWidget {
  final MerchantParty? existing;
  final MerchantPartyType initialType;

  const MerchantPartyDialog({
    super.key,
    this.existing,
    this.initialType = MerchantPartyType.customer,
  });

  @override
  ConsumerState<MerchantPartyDialog> createState() =>
      _MerchantPartyDialogState();
}

class _MerchantPartyDialogState extends ConsumerState<MerchantPartyDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _balanceCtrl;
  late final TextEditingController _notesCtrl;

  late MerchantPartyType _partyType;
  DateTime? _dueDate;
  String? _nameError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameCtrl = TextEditingController(text: existing?.name ?? '');
    _phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    _balanceCtrl = TextEditingController(
      text: existing != null && existing.balance > 0
          ? existing.balance.toStringAsFixed(0)
          : '',
    );
    _notesCtrl = TextEditingController(text: existing?.notes ?? '');
    _partyType = existing?.partyType ?? widget.initialType;
    _dueDate = existing?.dueDate;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _balanceCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_nameCtrl.text.trim().isEmpty) {
      setState(() => _nameError = 'الرجاء كتابة الاسم');
      return;
    }
    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      final existing = widget.existing;
      final party = MerchantParty(
        id: existing?.id ?? _merchantUuid.v4(),
        name: _nameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        partyType: _partyType,
        balance: double.tryParse(_balanceCtrl.text.trim()) ?? 0,
        dueDate: _dueDate,
        notes: _notesCtrl.text.trim(),
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      );
      await ref.read(merchantWorkspaceProvider.notifier).upsertParty(party);
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حفظ الحساب: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.existing == null ? 'إضافة عميل / مورد' : 'تعديل الحساب',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<MerchantPartyType>(
              initialValue: _partyType,
              decoration: InputDecoration(
                labelText: 'نوع الحساب',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              items: MerchantPartyType.values
                  .map(
                    (t) => DropdownMenuItem(
                      value: t,
                      child: Text(t.label),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _partyType = v);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _nameCtrl,
              autofocus: true,
              onChanged: (_) {
                if (_nameError != null) {
                  setState(() => _nameError = null);
                }
              },
              decoration: InputDecoration(
                labelText: 'الاسم *',
                errorText: _nameError,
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
                labelText: 'رقم الهاتف (للتواصل بالواتساب)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _balanceCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: _partyType == MerchantPartyType.customer
                    ? 'الرصيد المتبقي لنا عنده'
                    : 'الرصيد المتبقي علينا له',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate:
                      _dueDate ?? DateTime.now().add(const Duration(days: 7)),
                  firstDate: DateTime(2022),
                  lastDate: DateTime(2040),
                );
                if (picked != null && mounted) {
                  setState(() => _dueDate = picked);
                }
              },
              icon: const Icon(Icons.event_outlined),
              label: Text(
                _dueDate == null
                    ? 'تحديد موعد استحقاق السداد (اختياري)'
                    : 'موعد السداد: ${_fmtMerchantDate(_dueDate!)}',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notesCtrl,
              decoration: InputDecoration(
                labelText: 'ملاحظات',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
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
          style: FilledButton.styleFrom(backgroundColor: merchantAccent),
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
              : const Text('حفظ الحساب'),
        ),
      ],
    );
  }
}

class MerchantPartyPaymentDialog extends ConsumerStatefulWidget {
  final MerchantParty party;
  final String symbol;

  const MerchantPartyPaymentDialog({
    super.key,
    required this.party,
    required this.symbol,
  });

  @override
  ConsumerState<MerchantPartyPaymentDialog> createState() =>
      _MerchantPartyPaymentDialogState();
}

class _MerchantPartyPaymentDialogState
    extends ConsumerState<MerchantPartyPaymentDialog> {
  late final TextEditingController _amountCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _amountCtrl = TextEditingController(
      text: widget.party.balance.toStringAsFixed(0),
    );
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_saving) return;
    final paid = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (paid <= 0) {
      FocusScope.of(context).unfocus();
      Navigator.of(context).pop(0.0);
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(merchantWorkspaceProvider.notifier)
          .recordPartyPayment(widget.party.id, paid);
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      Navigator.of(context).pop(paid);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تسجيل الدفعة: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('تسجيل سداد — ${widget.party.name}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'الرصيد الحالي: ${_fmtMerchantMoney(widget.party.balance, widget.symbol)}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amountCtrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
            ),
            decoration: InputDecoration(
              labelText: 'المبلغ المدفوع (${widget.symbol})',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving
              ? null
              : () {
                  FocusScope.of(context).unfocus();
                  Navigator.of(context).pop();
                },
          child: const Text('إلغاء'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: merchantAccent),
          onPressed: _saving ? null : _confirm,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('تأكيد السداد'),
        ),
      ],
    );
  }
}

class MerchantInvoiceDialog extends ConsumerStatefulWidget {
  final MerchantInvoiceType invoiceType;
  final List<MerchantProduct> products;
  final List<MerchantParty> parties;
  final String symbol;

  const MerchantInvoiceDialog({
    super.key,
    required this.invoiceType,
    required this.products,
    required this.parties,
    required this.symbol,
  });

  @override
  ConsumerState<MerchantInvoiceDialog> createState() =>
      _MerchantInvoiceDialogState();
}

class _MerchantInvoiceDialogState
    extends ConsumerState<MerchantInvoiceDialog> {
  final List<MerchantInvoiceLine> _lines = [];
  MerchantPaymentType _paymentType = MerchantPaymentType.cash;
  String? _selectedPartyId;
  String? _selectedProductId;
  bool _useWholesale = false;
  int _itemQty = 1;
  bool _saving = false;

  late final TextEditingController _partyNameCtrl;
  late final TextEditingController _paidCtrl;
  late final TextEditingController _notesCtrl;
  late final TextEditingController _customNameCtrl;
  late final TextEditingController _customQtyCtrl;
  late final TextEditingController _customPriceCtrl;
  late final TextEditingController _barcodeScanCtrl;

  late final List<MerchantProduct> _uniqueProducts;
  late final List<MerchantParty> _eligibleParties;

  @override
  void initState() {
    super.initState();
    _partyNameCtrl = TextEditingController();
    _paidCtrl = TextEditingController();
    _notesCtrl = TextEditingController();
    _customNameCtrl = TextEditingController();
    _customQtyCtrl = TextEditingController(text: '1');
    _customPriceCtrl = TextEditingController();
    _barcodeScanCtrl = TextEditingController();

    final seenProductIds = <String>{};
    _uniqueProducts = [
      for (final p in widget.products)
        if (seenProductIds.add(p.id)) p,
    ];
    _selectedProductId =
        _uniqueProducts.isNotEmpty ? _uniqueProducts.first.id : null;

    final seenPartyIds = <String>{};
    _eligibleParties = [
      for (final p in widget.parties)
        if ((widget.invoiceType == MerchantInvoiceType.sale
                ? p.partyType == MerchantPartyType.customer
                : p.partyType == MerchantPartyType.supplier) &&
            seenPartyIds.add(p.id))
          p,
    ];
  }

  @override
  void dispose() {
    _partyNameCtrl.dispose();
    _paidCtrl.dispose();
    _notesCtrl.dispose();
    _customNameCtrl.dispose();
    _customQtyCtrl.dispose();
    _customPriceCtrl.dispose();
    _barcodeScanCtrl.dispose();
    super.dispose();
  }

  double _calcTotal() => _lines.fold<double>(0, (s, l) => s + l.subtotal);
  double _calcCost() => _lines.fold<double>(0, (s, l) => s + l.totalCost);

  void _matchAndAddBarcode(String rawCode) {
    final code = rawCode.trim().toLowerCase();
    if (code.isEmpty) return;
    MerchantProduct? hit;
    for (final p in _uniqueProducts) {
      if (p.barcode.trim().toLowerCase() == code) {
        hit = p;
        break;
      }
    }
    if (hit == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('لا يوجد صنف مسجل بالباركود: $rawCode')),
        );
      }
      return;
    }
    final matched = hit;
    final price = widget.invoiceType == MerchantInvoiceType.sale
        ? (_useWholesale ? matched.effectiveWholesalePrice : matched.sellPrice)
        : matched.costPrice;
    setState(() {
      _selectedProductId = matched.id;
      _lines.add(
        MerchantInvoiceLine(
          productId: matched.id,
          productName: matched.name,
          qty: _itemQty,
          unitPrice: price,
          costPrice: matched.costPrice,
        ),
      );
      _barcodeScanCtrl.clear();
      if (_paymentType == MerchantPaymentType.cash) {
        _paidCtrl.text = _calcTotal().toStringAsFixed(0);
      }
    });
  }

  Future<void> _saveInvoice() async {
    if (_saving || _lines.isEmpty) return;
    setState(() => _saving = true);
    try {
      final total = _calcTotal();
      final totalCost = _calcCost();
      final paid = _paymentType == MerchantPaymentType.cash
          ? total
          : (double.tryParse(_paidCtrl.text.trim()) ?? 0).clamp(0.0, total);
      final remaining = (total - paid).clamp(0.0, double.infinity);
      final profit =
          widget.invoiceType == MerchantInvoiceType.sale
              ? (total - totalCost)
              : 0.0;

      String? partyId = _selectedPartyId;
      final enteredPartyName = _partyNameCtrl.text.trim();

      if (partyId == null &&
          _paymentType == MerchantPaymentType.credit &&
          enteredPartyName.isNotEmpty) {
        final now = DateTime.now();
        final newParty = MerchantParty(
          id: _merchantUuid.v4(),
          name: enteredPartyName,
          partyType: widget.invoiceType == MerchantInvoiceType.sale
              ? MerchantPartyType.customer
              : MerchantPartyType.supplier,
          balance: 0,
          dueDate: now.add(const Duration(days: 7)),
          createdAt: now,
          updatedAt: now,
        );
        await ref.read(merchantWorkspaceProvider.notifier).upsertParty(newParty);
        partyId = newParty.id;
      }

      final invoice = MerchantInvoice(
        id: _merchantUuid.v4(),
        invoiceType: widget.invoiceType,
        paymentType: _paymentType,
        partyId: partyId,
        partyName: enteredPartyName.isNotEmpty
            ? enteredPartyName
            : (widget.invoiceType == MerchantInvoiceType.sale
                ? 'عميل نقدي'
                : 'مورد نقدي'),
        items: List<MerchantInvoiceLine>.from(_lines),
        totalAmount: total,
        totalCost: totalCost,
        paidAmount: paid,
        remainingAmount: remaining,
        profitAmount: profit,
        notes: _notesCtrl.text.trim(),
        createdAt: DateTime.now(),
      );

      await ref.read(merchantWorkspaceProvider.notifier).recordInvoice(invoice);
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      Navigator.of(context).pop(total);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حفظ الفاتورة: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _calcTotal();
    final totalCost = _calcCost();
    final paid = _paymentType == MerchantPaymentType.cash
        ? total
        : (double.tryParse(_paidCtrl.text.trim()) ?? 0).clamp(0.0, total);
    final remaining = (total - paid).clamp(0.0, double.infinity);

    final safeProductId =
        _uniqueProducts.any((p) => p.id == _selectedProductId)
            ? _selectedProductId
            : (_uniqueProducts.isNotEmpty ? _uniqueProducts.first.id : null);
    final safePartyId =
        _eligibleParties.any((p) => p.id == _selectedPartyId)
            ? _selectedPartyId
            : null;

    return AlertDialog(
      title: Text(widget.invoiceType.label),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_uniqueProducts.isNotEmpty) ...[
                TextField(
                  controller: _barcodeScanCtrl,
                  onSubmitted: _matchAndAddBarcode,
                  decoration: InputDecoration(
                    labelText: 'مسح أو كتابة باركود لإدراج سريع',
                    isDense: true,
                    prefixIcon: const Icon(Icons.qr_code_scanner_rounded),
                    suffixIcon: IconButton(
                      tooltip: 'قراءة الباركود بالكاميرا (AI)',
                      icon: const Icon(
                        Icons.camera_alt_outlined,
                        color: merchantAccent,
                      ),
                      onPressed: () async {
                        final res = await scanMerchantBarcodeImage(context, ref);
                        if (!mounted || res == null || res.barcode.isEmpty) {
                          return;
                        }
                        _barcodeScanCtrl.text = res.barcode;
                        _matchAndAddBarcode(res.barcode);
                      },
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: safeProductId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'اختر صنفاً من المخزون',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  items: _uniqueProducts
                      .map(
                        (p) => DropdownMenuItem(
                          value: p.id,
                          child: Text(
                            '${p.name} (متوفر: ${p.stockQty})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _selectedProductId = v),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (widget.invoiceType == MerchantInvoiceType.sale)
                      Expanded(
                        child: SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: const Text(
                            'سعر الجملة',
                            style: TextStyle(fontSize: 12.5),
                          ),
                          value: _useWholesale,
                          activeThumbColor: merchantAccent,
                          onChanged: (v) => setState(() => _useWholesale = v),
                        ),
                      ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: _itemQty > 1
                              ? () => setState(() => _itemQty--)
                              : null,
                        ),
                        Text(
                          '$_itemQty',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: () => setState(() => _itemQty++),
                        ),
                      ],
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: merchantAccent,
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () {
                        final prod = _uniqueProducts.firstWhere(
                          (p) => p.id == safeProductId,
                          orElse: () => _uniqueProducts.first,
                        );
                        final price = widget.invoiceType ==
                                MerchantInvoiceType.sale
                            ? (_useWholesale
                                ? prod.effectiveWholesalePrice
                                : prod.sellPrice)
                            : prod.costPrice;
                        setState(() {
                          _lines.add(
                            MerchantInvoiceLine(
                              productId: prod.id,
                              productName: prod.name,
                              qty: _itemQty,
                              unitPrice: price,
                              costPrice: prod.costPrice,
                            ),
                          );
                          _itemQty = 1;
                          if (_paymentType == MerchantPaymentType.cash) {
                            _paidCtrl.text = _calcTotal().toStringAsFixed(0);
                          }
                        });
                      },
                      child: const Text('إضافة'),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 6),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text(
                  'أو أضف بنداً يدوياً (غير مسجل بالمخزون)',
                  style: TextStyle(fontSize: 12.5),
                ),
                children: [
                  TextField(
                    controller: _customNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'اسم الصنف / الخدمة',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _customQtyCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'الكمية',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _customPriceCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'السعر',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () {
                          final n = _customNameCtrl.text.trim();
                          final q =
                              int.tryParse(_customQtyCtrl.text.trim()) ?? 1;
                          final p =
                              double.tryParse(_customPriceCtrl.text.trim()) ??
                                  0;
                          if (n.isEmpty || q <= 0) return;
                          setState(() {
                            _lines.add(
                              MerchantInvoiceLine(
                                productName: n,
                                qty: q,
                                unitPrice: p,
                                costPrice: widget.invoiceType ==
                                        MerchantInvoiceType.purchase
                                    ? p
                                    : 0,
                              ),
                            );
                            _customNameCtrl.clear();
                            _customQtyCtrl.text = '1';
                            _customPriceCtrl.clear();
                            if (_paymentType == MerchantPaymentType.cash) {
                              _paidCtrl.text = _calcTotal().toStringAsFixed(0);
                            }
                          });
                        },
                        child: const Text('إدراج'),
                      ),
                    ],
                  ),
                ],
              ),
              if (_lines.isNotEmpty) ...[
                const Divider(),
                ..._lines.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final line = entry.value;
                  return Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${line.productName} × ${line.qty}',
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                      Text(
                        _fmtMerchantMoney(line.subtotal, widget.symbol),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 16),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() {
                          _lines.removeAt(idx);
                          if (_paymentType == MerchantPaymentType.cash) {
                            _paidCtrl.text = _calcTotal().toStringAsFixed(0);
                          }
                        }),
                      ),
                    ],
                  );
                }),
                const Divider(),
              ],
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Text('نقدي'),
                      selected: _paymentType == MerchantPaymentType.cash,
                      selectedColor: merchantAccent,
                      labelStyle: TextStyle(
                        color: _paymentType == MerchantPaymentType.cash
                            ? Colors.white
                            : null,
                      ),
                      onSelected: (_) => setState(() {
                        _paymentType = MerchantPaymentType.cash;
                        _paidCtrl.text = total.toStringAsFixed(0);
                      }),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: const Text('آجل / دين'),
                      selected: _paymentType == MerchantPaymentType.credit,
                      selectedColor: merchantAccent,
                      labelStyle: TextStyle(
                        color: _paymentType == MerchantPaymentType.credit
                            ? Colors.white
                            : null,
                      ),
                      onSelected: (_) => setState(() {
                        _paymentType = MerchantPaymentType.credit;
                        _paidCtrl.text = '0';
                      }),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_eligibleParties.isNotEmpty)
                DropdownButtonFormField<String?>(
                  initialValue: safePartyId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: widget.invoiceType == MerchantInvoiceType.sale
                        ? 'العميل (من الدفتر)'
                        : 'المورد (من الدفتر)',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('عميل نقدي / بدون تحديد'),
                    ),
                    ..._eligibleParties.map(
                      (p) => DropdownMenuItem<String?>(
                        value: p.id,
                        child: Text(p.name),
                      ),
                    ),
                  ],
                  onChanged: (v) {
                    setState(() {
                      _selectedPartyId = v;
                      if (v != null) {
                        final match = _eligibleParties.firstWhere(
                          (p) => p.id == v,
                        );
                        _partyNameCtrl.text = match.name;
                      }
                    });
                  },
                ),
              if (safePartyId == null) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _partyNameCtrl,
                  decoration: InputDecoration(
                    labelText: widget.invoiceType == MerchantInvoiceType.sale
                        ? 'اسم العميل (اختياري)'
                        : 'اسم المورد (اختياري)',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
              if (_paymentType == MerchantPaymentType.credit) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _paidCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'الدفعة المقدمة الآن (${widget.symbol})',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: merchantAccent.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'الإجمالي: ${_fmtMerchantMoney(total, widget.symbol)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    if (_paymentType == MerchantPaymentType.credit)
                      Text(
                        'المتبقي آجل: ${_fmtMerchantMoney(remaining, widget.symbol)}',
                        style: const TextStyle(
                          color: AppColors.statusExpired,
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                        ),
                      ),
                    if (widget.invoiceType == MerchantInvoiceType.sale)
                      Text(
                        'الربح التقديري: ${_fmtMerchantMoney(total - totalCost, widget.symbol)}',
                        style: const TextStyle(
                          color: AppColors.statusActive,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving
              ? null
              : () {
                  FocusScope.of(context).unfocus();
                  Navigator.of(context).pop();
                },
          child: const Text('إلغاء'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: merchantAccent),
          onPressed: (_lines.isEmpty || _saving) ? null : _saveInvoice,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('اعتماد وحفظ'),
        ),
      ],
    );
  }
}

class MerchantExpenseDialog extends ConsumerStatefulWidget {
  const MerchantExpenseDialog({super.key});

  @override
  ConsumerState<MerchantExpenseDialog> createState() =>
      _MerchantExpenseDialogState();
}

class _MerchantExpenseDialogState
    extends ConsumerState<MerchantExpenseDialog> {
  static const _categories = [
    'نقل وشحن',
    'إيجار',
    'رواتب',
    'كهرباء وإنترنت',
    'صيانة وتجهيز',
    'أخرى',
  ];

  late final TextEditingController _titleCtrl;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _notesCtrl;
  String _category = 'نقل وشحن';
  String? _err;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController();
    _amountCtrl = TextEditingController();
    _notesCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_titleCtrl.text.trim().isEmpty) {
      setState(() => _err = 'اكتب وصف المصروف');
      return;
    }
    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      final expense = MerchantExpense(
        id: _merchantUuid.v4(),
        title: _titleCtrl.text.trim(),
        category: _category,
        amount: double.tryParse(_amountCtrl.text.trim()) ?? 0,
        notes: _notesCtrl.text.trim(),
        spentAt: now,
        createdAt: now,
      );
      await ref
          .read(merchantWorkspaceProvider.notifier)
          .upsertExpense(expense);
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تسجيل المصروف: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('تسجيل مصروف تجاري'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _titleCtrl,
              autofocus: true,
              onChanged: (_) {
                if (_err != null) setState(() => _err = null);
              },
              decoration: InputDecoration(
                labelText: 'وصف المصروف *',
                hintText: 'مثال: إيجار، شحن بضاعة، كهرباء...',
                errorText: _err,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: InputDecoration(
                labelText: 'الفئة',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              items: _categories
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _category = v);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'المبلغ *',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notesCtrl,
              decoration: InputDecoration(
                labelText: 'ملاحظات (اختياري)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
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
          style: FilledButton.styleFrom(backgroundColor: merchantAccent),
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
              : const Text('حفظ المصروف'),
        ),
      ],
    );
  }
}

class MerchantStoreInfoDialog extends ConsumerStatefulWidget {
  final MerchantSettings current;

  const MerchantStoreInfoDialog({
    super.key,
    required this.current,
  });

  @override
  ConsumerState<MerchantStoreInfoDialog> createState() =>
      _MerchantStoreInfoDialogState();
}

class _MerchantStoreInfoDialogState
    extends ConsumerState<MerchantStoreInfoDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late String _logo;
  late String _stamp;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.current.storeName);
    _phoneCtrl = TextEditingController(text: widget.current.contactPhone);
    _logo = widget.current.storeLogoBase64;
    _stamp = widget.current.storeStampBase64;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await ref.read(merchantSettingsProvider.notifier).setStoreInfo(
            storeName: _nameCtrl.text,
            contactPhone: _phoneCtrl.text,
            storeLogoBase64: _logo,
            storeStampBase64: _stamp,
          );
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حفظ هوية المتجر: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('هوية المتجر والشعار والختم الرقمي'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Column(
                  children: [
                    BrandLogoAvatar(
                      logoBase64: _logo,
                      fallbackIcon: Icons.storefront_rounded,
                      accentColor: merchantAccent,
                      size: 56,
                    ),
                    const SizedBox(height: 4),
                    const Text('الشعار', style: TextStyle(fontSize: 11)),
                  ],
                ),
                Column(
                  children: [
                    DigitalStampBadge(
                      stampBase64: _stamp,
                      entityName: _nameCtrl.text,
                      accentColor: merchantAccent,
                      size: 58,
                    ),
                    const SizedBox(height: 4),
                    const Text('الختم الرقمي', style: TextStyle(fontSize: 11)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              alignment: WrapAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: () async {
                    final picked = await pickBrandLogoBase64(context);
                    if (!mounted || picked == null) return;
                    setState(() => _logo = picked);
                  },
                  icon: const Icon(Icons.image_outlined, size: 17),
                  label: Text(_logo.isEmpty ? 'رفع الشعار' : 'تغيير الشعار'),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final picked = await pickBrandLogoBase64(context);
                    if (!mounted || picked == null) return;
                    setState(() => _stamp = picked);
                  },
                  icon: const Icon(Icons.approval_outlined, size: 17),
                  label: Text(_stamp.isEmpty ? 'رفع صورة ختم' : 'تغيير الختم'),
                ),
                if (_logo.isNotEmpty || _stamp.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(() {
                      _logo = '';
                      _stamp = '';
                    }),
                    child: const Text(
                      'إعادة الافتراضي',
                      style: TextStyle(
                        color: AppColors.statusExpired,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _nameCtrl,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'اسم المتجر / المؤسسة',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'رقم الهاتف للفواتير',
                border: OutlineInputBorder(),
              ),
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
          style: FilledButton.styleFrom(backgroundColor: merchantAccent),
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
              : const Text('حفظ'),
        ),
      ],
    );
  }
}
