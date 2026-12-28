import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import 'package:aheeapp/core/constants/notification_sounds.dart';
import 'package:aheeapp/core/providers/theme_provider.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/core/widgets/about_developer_dialog.dart';
import 'package:aheeapp/core/widgets/app_user_guide_screen.dart';
import 'package:aheeapp/core/widgets/exit_confirmation_dialog.dart';
import 'package:aheeapp/core/workspaces/workspace_manager_sheet.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/merchant/domain/entities/merchant_models.dart';
import 'package:aheeapp/features/merchant/presentation/providers/merchant_provider.dart';
import 'package:aheeapp/features/merchant/presentation/providers/merchant_settings_provider.dart';
import 'package:aheeapp/features/pharmacist/presentation/providers/pharmacist_settings_provider.dart';
import 'package:aheeapp/features/settings/presentation/widgets/alarm_sound_test_tile.dart';
import 'package:aheeapp/features/settings/presentation/widgets/app_lock_settings_section.dart';
import 'package:aheeapp/features/settings/presentation/widgets/backup_settings_section.dart';
import 'package:aheeapp/features/settings/presentation/widgets/battery_optimization_tile.dart';
import 'package:aheeapp/features/settings/presentation/widgets/notification_sound_picker_sheet.dart';
import 'package:aheeapp/features/settings/presentation/widgets/settings_section_title.dart';

class MerchantWorkspaceScreen extends ConsumerStatefulWidget {
  const MerchantWorkspaceScreen({super.key});

  @override
  ConsumerState<MerchantWorkspaceScreen> createState() =>
      _MerchantWorkspaceScreenState();
}

class _MerchantWorkspaceScreenState
    extends ConsumerState<MerchantWorkspaceScreen>
    with SingleTickerProviderStateMixin {
  static const _uuid = Uuid();
  late final TabController _tabCtrl = TabController(length: 4, vsync: this);

  String _invoiceFilter = 'all'; // all | sale | purchase | credit
  String _stockQuery = '';
  String _stockFilter = 'all'; // all | low | out
  String _debtFilter = 'all'; // all | customer | supplier | due

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  String _fmtMoney(double value, String symbol) {
    final clean = value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2);
    return '$clean $symbol';
  }

  String _fmtDate(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  // --- Dialogs ---

  Future<void> _showProductDialog({
    MerchantProduct? existing,
    required int defaultMinStock,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final catCtrl = TextEditingController(text: existing?.category ?? 'عام');
    final costCtrl = TextEditingController(
      text: existing != null && existing.costPrice > 0
          ? existing.costPrice.toStringAsFixed(0)
          : '',
    );
    final sellCtrl = TextEditingController(
      text: existing != null && existing.sellPrice > 0
          ? existing.sellPrice.toStringAsFixed(0)
          : '',
    );
    final wholesaleCtrl = TextEditingController(
      text: existing != null && existing.wholesalePrice > 0
          ? existing.wholesalePrice.toStringAsFixed(0)
          : '',
    );
    final qtyCtrl = TextEditingController(
      text: existing != null ? '${existing.stockQty}' : '',
    );
    final minCtrl = TextEditingController(
      text: '${existing?.minStockAlert ?? defaultMinStock}',
    );
    final supplierCtrl =
        TextEditingController(text: existing?.supplierName ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    String unit = existing?.unit ?? 'حبة';
    String? nameError;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'إضافة صنف للمخزون' : 'تعديل الصنف'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  onChanged: (_) {
                    if (nameError != null) {
                      setDialogState(() => nameError = null);
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'اسم الصنف / البضاعة *',
                    errorText: nameError,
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
                        controller: catCtrl,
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
                        initialValue: const [
                          'حبة',
                          'كرتون',
                          'درزن',
                          'كيلو',
                          'علبة',
                          'متر',
                        ].contains(unit)
                            ? unit
                            : 'حبة',
                        decoration: InputDecoration(
                          labelText: 'الوحدة',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        items: const ['حبة', 'كرتون', 'درزن', 'كيلو', 'علبة', 'متر']
                            .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setDialogState(() => unit = v);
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
                        controller: costCtrl,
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
                        controller: sellCtrl,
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
                  controller: wholesaleCtrl,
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
                        controller: qtyCtrl,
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
                        controller: minCtrl,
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
                  controller: supplierCtrl,
                  decoration: InputDecoration(
                    labelText: 'المورد / المصدر (اختياري)',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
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
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: merchantAccent),
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) {
                  setDialogState(() => nameError = 'اكتب اسم الصنف أولاً');
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              child: const Text('حفظ الصنف'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && nameCtrl.text.trim().isNotEmpty) {
      final now = DateTime.now();
      final item = MerchantProduct(
        id: existing?.id ?? _uuid.v4(),
        name: nameCtrl.text.trim(),
        category:
            catCtrl.text.trim().isEmpty ? 'عام' : catCtrl.text.trim(),
        unit: unit,
        costPrice: double.tryParse(costCtrl.text.trim()) ?? 0,
        sellPrice: double.tryParse(sellCtrl.text.trim()) ?? 0,
        wholesalePrice: double.tryParse(wholesaleCtrl.text.trim()) ?? 0,
        stockQty: int.tryParse(qtyCtrl.text.trim()) ?? 0,
        minStockAlert:
            int.tryParse(minCtrl.text.trim()) ?? defaultMinStock,
        supplierName: supplierCtrl.text.trim(),
        notes: notesCtrl.text.trim(),
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      );
      await ref.read(merchantWorkspaceProvider.notifier).upsertProduct(item);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ الصنف في المخزون.')),
        );
      }
    }

    nameCtrl.dispose();
    catCtrl.dispose();
    costCtrl.dispose();
    sellCtrl.dispose();
    wholesaleCtrl.dispose();
    qtyCtrl.dispose();
    minCtrl.dispose();
    supplierCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _showPartyDialog({
    MerchantParty? existing,
    MerchantPartyType initialType = MerchantPartyType.customer,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final balanceCtrl = TextEditingController(
      text: existing != null && existing.balance > 0
          ? existing.balance.toStringAsFixed(0)
          : '',
    );
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    MerchantPartyType partyType = existing?.partyType ?? initialType;
    DateTime? dueDate = existing?.dueDate;
    String? nameError;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'إضافة عميل / مورد' : 'تعديل الحساب'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<MerchantPartyType>(
                  initialValue: partyType,
                  decoration: InputDecoration(
                    labelText: 'نوع الحساب',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  items: MerchantPartyType.values
                      .map((t) => DropdownMenuItem(
                            value: t,
                            child: Text(t.label),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => partyType = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  onChanged: (_) {
                    if (nameError != null) {
                      setDialogState(() => nameError = null);
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'الاسم *',
                    errorText: nameError,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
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
                  controller: balanceCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: partyType == MerchantPartyType.customer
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
                      context: ctx,
                      initialDate:
                          dueDate ?? DateTime.now().add(const Duration(days: 7)),
                      firstDate: DateTime(2022),
                      lastDate: DateTime(2040),
                    );
                    if (picked != null && ctx.mounted) {
                      setDialogState(() => dueDate = picked);
                    }
                  },
                  icon: const Icon(Icons.event_outlined),
                  label: Text(
                    dueDate == null
                        ? 'تحديد موعد استحقاق السداد (اختياري)'
                        : 'موعد السداد: ${_fmtDate(dueDate!)}',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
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
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: merchantAccent),
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) {
                  setDialogState(() => nameError = 'الرجاء كتابة الاسم');
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              child: const Text('حفظ الحساب'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && nameCtrl.text.trim().isNotEmpty) {
      final now = DateTime.now();
      final party = MerchantParty(
        id: existing?.id ?? _uuid.v4(),
        name: nameCtrl.text.trim(),
        phone: phoneCtrl.text.trim(),
        partyType: partyType,
        balance: double.tryParse(balanceCtrl.text.trim()) ?? 0,
        dueDate: dueDate,
        notes: notesCtrl.text.trim(),
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      );
      await ref.read(merchantWorkspaceProvider.notifier).upsertParty(party);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ بيانات الحساب.')),
        );
      }
    }

    nameCtrl.dispose();
    phoneCtrl.dispose();
    balanceCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _showPartyPaymentDialog(
    MerchantParty party,
    String symbol,
  ) async {
    final amountCtrl = TextEditingController(
      text: party.balance.toStringAsFixed(0),
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تسجيل سداد — ${party.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'الرصيد الحالي: ${_fmtMoney(party.balance, symbol)}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: amountCtrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'المبلغ المدفوع ($symbol)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: merchantAccent),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('تأكيد السداد'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final paid = double.tryParse(amountCtrl.text.trim()) ?? 0;
      if (paid > 0) {
        await ref
            .read(merchantWorkspaceProvider.notifier)
            .recordPartyPayment(party.id, paid);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('تم تسجيل دفعة ${_fmtMoney(paid, symbol)}.')),
          );
        }
      }
    }
    amountCtrl.dispose();
  }

  Future<void> _showInvoiceDialog({
    required MerchantInvoiceType invoiceType,
    required List<MerchantProduct> products,
    required List<MerchantParty> parties,
    required String symbol,
  }) async {
    final lines = <MerchantInvoiceLine>[];
    MerchantPaymentType paymentType = MerchantPaymentType.cash;
    String? selectedPartyId;
    final partyNameCtrl = TextEditingController();
    final paidCtrl = TextEditingController();
    final notesCtrl = TextEditingController();

    final customNameCtrl = TextEditingController();
    final customQtyCtrl = TextEditingController(text: '1');
    final customPriceCtrl = TextEditingController();
    String? selectedProductId = products.isNotEmpty ? products.first.id : null;
    bool useWholesale = false;
    int itemQty = 1;

    final eligibleParties = parties.where((p) {
      return invoiceType == MerchantInvoiceType.sale
          ? p.partyType == MerchantPartyType.customer
          : p.partyType == MerchantPartyType.supplier;
    }).toList();

    double calcTotal() => lines.fold<double>(0, (s, l) => s + l.subtotal);
    double calcCost() => lines.fold<double>(0, (s, l) => s + l.totalCost);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final total = calcTotal();
          final totalCost = calcCost();
          final paid = paymentType == MerchantPaymentType.cash
              ? total
              : (double.tryParse(paidCtrl.text.trim()) ?? 0).clamp(0.0, total);
          final remaining = (total - paid).clamp(0.0, double.infinity);

          return AlertDialog(
            title: Text(invoiceType.label),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (products.isNotEmpty) ...[
                      DropdownButtonFormField<String>(
                        initialValue: selectedProductId,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'اختر صنفاً من المخزون',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        items: products
                            .map((p) => DropdownMenuItem(
                                  value: p.id,
                                  child: Text(
                                    '${p.name} (متوفر: ${p.stockQty})',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ))
                            .toList(),
                        onChanged: (v) =>
                            setDialogState(() => selectedProductId = v),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          if (invoiceType == MerchantInvoiceType.sale)
                            Expanded(
                              child: SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                dense: true,
                                title: const Text('سعر الجملة',
                                    style: TextStyle(fontSize: 12.5)),
                                value: useWholesale,
                                activeThumbColor: merchantAccent,
                                onChanged: (v) =>
                                    setDialogState(() => useWholesale = v),
                              ),
                            ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: itemQty > 1
                                    ? () => setDialogState(() => itemQty--)
                                    : null,
                              ),
                              Text(
                                '$itemQty',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add_circle_outline),
                                onPressed: () => setDialogState(() => itemQty++),
                              ),
                            ],
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: merchantAccent,
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: () {
                              final prod = products.firstWhere(
                                (p) => p.id == selectedProductId,
                                orElse: () => products.first,
                              );
                              final price = invoiceType ==
                                      MerchantInvoiceType.sale
                                  ? (useWholesale
                                      ? prod.effectiveWholesalePrice
                                      : prod.sellPrice)
                                  : prod.costPrice;
                              setDialogState(() {
                                lines.add(MerchantInvoiceLine(
                                  productId: prod.id,
                                  productName: prod.name,
                                  qty: itemQty,
                                  unitPrice: price,
                                  costPrice: prod.costPrice,
                                ));
                                itemQty = 1;
                                if (paymentType == MerchantPaymentType.cash) {
                                  paidCtrl.text =
                                      calcTotal().toStringAsFixed(0);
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
                          controller: customNameCtrl,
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
                                controller: customQtyCtrl,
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
                                controller: customPriceCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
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
                                final n = customNameCtrl.text.trim();
                                final q =
                                    int.tryParse(customQtyCtrl.text.trim()) ??
                                        1;
                                final p = double.tryParse(
                                        customPriceCtrl.text.trim()) ??
                                    0;
                                if (n.isEmpty || q <= 0) return;
                                setDialogState(() {
                                  lines.add(MerchantInvoiceLine(
                                    productName: n,
                                    qty: q,
                                    unitPrice: p,
                                    costPrice: invoiceType ==
                                            MerchantInvoiceType.purchase
                                        ? p
                                        : 0,
                                  ));
                                  customNameCtrl.clear();
                                  customQtyCtrl.text = '1';
                                  customPriceCtrl.clear();
                                  if (paymentType ==
                                      MerchantPaymentType.cash) {
                                    paidCtrl.text =
                                        calcTotal().toStringAsFixed(0);
                                  }
                                });
                              },
                              child: const Text('إدراج'),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (lines.isNotEmpty) ...[
                      const Divider(),
                      ...lines.asMap().entries.map((entry) {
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
                              _fmtMoney(line.subtotal, symbol),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, size: 16),
                              visualDensity: VisualDensity.compact,
                              onPressed: () => setDialogState(() {
                                lines.removeAt(idx);
                                if (paymentType == MerchantPaymentType.cash) {
                                  paidCtrl.text =
                                      calcTotal().toStringAsFixed(0);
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
                            selected: paymentType == MerchantPaymentType.cash,
                            selectedColor: merchantAccent,
                            labelStyle: TextStyle(
                              color: paymentType == MerchantPaymentType.cash
                                  ? Colors.white
                                  : null,
                            ),
                            onSelected: (_) => setDialogState(() {
                              paymentType = MerchantPaymentType.cash;
                              paidCtrl.text = total.toStringAsFixed(0);
                            }),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ChoiceChip(
                            label: const Text('آجل / دين'),
                            selected:
                                paymentType == MerchantPaymentType.credit,
                            selectedColor: merchantAccent,
                            labelStyle: TextStyle(
                              color: paymentType == MerchantPaymentType.credit
                                  ? Colors.white
                                  : null,
                            ),
                            onSelected: (_) => setDialogState(() {
                              paymentType = MerchantPaymentType.credit;
                              paidCtrl.text = '0';
                            }),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (eligibleParties.isNotEmpty)
                      DropdownButtonFormField<String?>(
                        initialValue: selectedPartyId,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: invoiceType == MerchantInvoiceType.sale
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
                          ...eligibleParties.map((p) => DropdownMenuItem<String?>(
                                value: p.id,
                                child: Text(p.name),
                              )),
                        ],
                        onChanged: (v) {
                          setDialogState(() {
                            selectedPartyId = v;
                            if (v != null) {
                              partyNameCtrl.text = eligibleParties
                                  .firstWhere((p) => p.id == v)
                                  .name;
                            }
                          });
                        },
                      ),
                    if (selectedPartyId == null) ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: partyNameCtrl,
                        decoration: InputDecoration(
                          labelText: invoiceType == MerchantInvoiceType.sale
                              ? 'اسم العميل (اختياري)'
                              : 'اسم المورد (اختياري)',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ],
                    if (paymentType == MerchantPaymentType.credit) ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: paidCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setDialogState(() {}),
                        decoration: InputDecoration(
                          labelText: 'الدفعة المقدمة الآن ($symbol)',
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
                            'الإجمالي: ${_fmtMoney(total, symbol)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          if (paymentType == MerchantPaymentType.credit)
                            Text(
                              'المتبقي آجل: ${_fmtMoney(remaining, symbol)}',
                              style: const TextStyle(
                                color: AppColors.statusExpired,
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5,
                              ),
                            ),
                          if (invoiceType == MerchantInvoiceType.sale)
                            Text(
                              'الربح التقديري: ${_fmtMoney(total - totalCost, symbol)}',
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
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: merchantAccent),
                onPressed: lines.isEmpty
                    ? null
                    : () => Navigator.of(ctx).pop(true),
                child: const Text('اعتماد وحفظ'),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed == true && lines.isNotEmpty) {
      final total = calcTotal();
      final totalCost = calcCost();
      final paid = paymentType == MerchantPaymentType.cash
          ? total
          : (double.tryParse(paidCtrl.text.trim()) ?? 0).clamp(0.0, total);
      final remaining = (total - paid).clamp(0.0, double.infinity);
      final profit = invoiceType == MerchantInvoiceType.sale
          ? (total - totalCost)
          : 0.0;

      String? partyId = selectedPartyId;
      final enteredPartyName = partyNameCtrl.text.trim();

      // Auto-create party in ledger if user entered a name on a credit invoice
      if (partyId == null &&
          paymentType == MerchantPaymentType.credit &&
          enteredPartyName.isNotEmpty) {
        final now = DateTime.now();
        final newParty = MerchantParty(
          id: _uuid.v4(),
          name: enteredPartyName,
          partyType: invoiceType == MerchantInvoiceType.sale
              ? MerchantPartyType.customer
              : MerchantPartyType.supplier,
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

      final invoice = MerchantInvoice(
        id: _uuid.v4(),
        invoiceType: invoiceType,
        paymentType: paymentType,
        partyId: partyId,
        partyName: enteredPartyName.isNotEmpty
            ? enteredPartyName
            : (invoiceType == MerchantInvoiceType.sale
                ? 'عميل نقدي'
                : 'مورد نقدي'),
        items: lines,
        totalAmount: total,
        totalCost: totalCost,
        paidAmount: paid,
        remainingAmount: remaining,
        profitAmount: profit,
        notes: notesCtrl.text.trim(),
        createdAt: DateTime.now(),
      );

      await ref.read(merchantWorkspaceProvider.notifier).recordInvoice(invoice);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'تم حفظ ${invoiceType.label} (${_fmtMoney(total, symbol)}) وتحديث المخزون.',
            ),
          ),
        );
      }
    }

    partyNameCtrl.dispose();
    paidCtrl.dispose();
    notesCtrl.dispose();
    customNameCtrl.dispose();
    customQtyCtrl.dispose();
    customPriceCtrl.dispose();
  }

  Future<void> _showExpenseDialog() async {
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String category = 'نقل وشحن';
    String? err;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('تسجيل مصروف تجاري'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  autofocus: true,
                  onChanged: (_) {
                    if (err != null) setDialogState(() => err = null);
                  },
                  decoration: InputDecoration(
                    labelText: 'وصف المصروف *',
                    hintText: 'مثال: إيجار، شحن بضاعة، كهرباء...',
                    errorText: err,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: InputDecoration(
                    labelText: 'الفئة',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  items: const [
                    'نقل وشحن',
                    'إيجار',
                    'رواتب',
                    'كهرباء وإنترنت',
                    'صيانة وتجهيز',
                    'أخرى',
                  ]
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => category = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: amountCtrl,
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
                  controller: notesCtrl,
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
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: merchantAccent),
              onPressed: () {
                if (titleCtrl.text.trim().isEmpty) {
                  setDialogState(() => err = 'اكتب وصف المصروف');
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              child: const Text('حفظ المصروف'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && titleCtrl.text.trim().isNotEmpty) {
      final now = DateTime.now();
      final expense = MerchantExpense(
        id: _uuid.v4(),
        title: titleCtrl.text.trim(),
        category: category,
        amount: double.tryParse(amountCtrl.text.trim()) ?? 0,
        notes: notesCtrl.text.trim(),
        spentAt: now,
        createdAt: now,
      );
      await ref
          .read(merchantWorkspaceProvider.notifier)
          .upsertExpense(expense);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تسجيل المصروف.')),
        );
      }
    }

    titleCtrl.dispose();
    amountCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _showStoreInfoDialog(MerchantSettings current) async {
    final nameCtrl = TextEditingController(text: current.storeName);
    final phoneCtrl = TextEditingController(text: current.contactPhone);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('بيانات المتجر / التاجر'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'اسم المتجر / المؤسسة',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'رقم الهاتف للفواتير',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: merchantAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(merchantSettingsProvider.notifier).setStoreInfo(
            storeName: nameCtrl.text,
            contactPhone: phoneCtrl.text,
          );
    }
    nameCtrl.dispose();
    phoneCtrl.dispose();
  }

  Future<void> _shareInvoiceWhatsApp(
    MerchantInvoice inv,
    MerchantSettings settings,
  ) async {
    final sym = settings.currencySymbol;
    final itemsText = inv.items
        .map((l) =>
            '• ${l.productName} (${l.qty} × ${_fmtMoney(l.unitPrice, sym)}) = ${_fmtMoney(l.subtotal, sym)}')
        .join('\n');
    final msg = '''
🧾 ${inv.invoiceType.label} — ${settings.storeName}
التاريخ: ${_fmtDate(inv.createdAt)}
الطرف: ${inv.partyName}
الدفع: ${inv.paymentType.label}

الأصناف:
$itemsText

الإجمالي: ${_fmtMoney(inv.totalAmount, sym)}
المدفوع: ${_fmtMoney(inv.paidAmount, sym)}
المتبقي: ${_fmtMoney(inv.remainingAmount, sym)}
''';
    await SharePlus.instance.share(ShareParams(text: msg));
  }

  Future<void> _sharePartyWhatsApp(
    MerchantParty party,
    MerchantSettings settings,
  ) async {
    final sym = settings.currencySymbol;
    final isCustomer = party.partyType == MerchantPartyType.customer;
    final msg = '''
📒 كشف حساب — ${settings.storeName}
الاسم: ${party.name}
${isCustomer ? 'المبلغ المستحق لكم سداده' : 'المبلغ المستحق لكم لدينا'}: ${_fmtMoney(party.balance, sym)}
${party.dueDate != null ? 'تاريخ الاستحقاق: ${_fmtDate(party.dueDate!)}' : ''}
${settings.contactPhone.isNotEmpty ? 'للتواصل: ${settings.contactPhone}' : ''}
''';
    await SharePlus.instance.share(ShareParams(text: msg));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final asyncData = ref.watch(merchantWorkspaceProvider);
    final data = asyncData.asData?.value ?? const MerchantWorkspaceData();
    final settings = ref.watch(merchantSettingsProvider);
    final symbol = settings.currencySymbol;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop) await showExitConfirmationDialog(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('التاجر والمبيعات'),
          bottom: TabBar(
            controller: _tabCtrl,
            isScrollable: true,
            labelColor: merchantAccent,
            indicatorColor: merchantAccent,
            tabs: const [
              Tab(icon: Icon(Icons.point_of_sale_rounded), text: 'البيع والفواتير'),
              Tab(icon: Icon(Icons.inventory_2_outlined), text: 'المخزون'),
              Tab(icon: Icon(Icons.account_balance_wallet_outlined), text: 'الديون (لنا/علينا)'),
              Tab(icon: Icon(Icons.analytics_outlined), text: 'التقارير والإعدادات'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabCtrl,
          children: [
            _buildSalesTab(theme, data, settings, symbol),
            _buildInventoryTab(theme, data, settings, symbol),
            _buildDebtsTab(theme, data, settings, symbol),
            _buildReportsAndSettingsTab(theme, data, settings, symbol),
          ],
        ),
      ),
    );
  }

  // --- Tab 1: Sales & Invoices ---
  Widget _buildSalesTab(
    ThemeData theme,
    MerchantWorkspaceData data,
    MerchantSettings settings,
    String symbol,
  ) {
    final filteredInvoices = data.invoices.where((i) {
      if (_invoiceFilter == 'sale') {
        return i.invoiceType == MerchantInvoiceType.sale;
      }
      if (_invoiceFilter == 'purchase') {
        return i.invoiceType == MerchantInvoiceType.purchase;
      }
      if (_invoiceFilter == 'credit') {
        return i.remainingAmount > 0;
      }
      return true;
    }).toList();

    return ListView(
      padding: AppSpacing.edgeInsetsAll16,
      children: [
        Row(
          children: [
            Expanded(
              child: _KpiBox(
                label: 'مبيعات اليوم',
                value: _fmtMoney(data.todaySalesTotal, symbol),
                color: merchantAccent,
                icon: Icons.point_of_sale,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KpiBox(
                label: 'ربح اليوم',
                value: _fmtMoney(data.todayProfitTotal, symbol),
                color: AppColors.statusActive,
                icon: Icons.trending_up,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _KpiBox(
                label: 'لنا (العملاء)',
                value: _fmtMoney(data.totalReceivable, symbol),
                color: AppColors.primary,
                icon: Icons.arrow_downward_rounded,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KpiBox(
                label: 'علينا (الموردون)',
                value: _fmtMoney(data.totalPayable, symbol),
                color: AppColors.statusExpired,
                icon: Icons.arrow_upward_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: merchantAccent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () => _showInvoiceDialog(
                  invoiceType: MerchantInvoiceType.sale,
                  products: data.products,
                  parties: data.parties,
                  symbol: symbol,
                ),
                icon: const Icon(Icons.add_shopping_cart),
                label: const Text('فاتورة بيع جديدة'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: merchantAccent,
                  side: const BorderSide(color: merchantAccent),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () => _showInvoiceDialog(
                  invoiceType: MerchantInvoiceType.purchase,
                  products: data.products,
                  parties: data.parties,
                  symbol: symbol,
                ),
                icon: const Icon(Icons.local_shipping_outlined),
                label: const Text('شراء / توريد'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _chip('الكل', _invoiceFilter == 'all',
                  () => setState(() => _invoiceFilter = 'all')),
              const SizedBox(width: 8),
              _chip('المبيعات', _invoiceFilter == 'sale',
                  () => setState(() => _invoiceFilter = 'sale')),
              const SizedBox(width: 8),
              _chip('المشتريات', _invoiceFilter == 'purchase',
                  () => setState(() => _invoiceFilter = 'purchase')),
              const SizedBox(width: 8),
              _chip('الآجل فقط', _invoiceFilter == 'credit',
                  () => setState(() => _invoiceFilter = 'credit')),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (filteredInvoices.isEmpty)
          _EmptyCard(
            icon: Icons.receipt_long_outlined,
            title: 'لا توجد فواتير مسجلة بعد',
            subtitle: 'ابدأ بإضافة أول فاتورة بيع أو توريد بضاعة لتحديث المخزون والأرباح تلقائياً.',
          )
        else
          ...filteredInvoices.map((inv) {
            final isSale = inv.invoiceType == MerchantInvoiceType.sale;
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: (isSale ? merchantAccent : AppColors.primary)
                      .withValues(alpha: 0.14),
                  child: Icon(
                    isSale ? Icons.receipt_long : Icons.local_shipping_outlined,
                    color: isSale ? merchantAccent : AppColors.primary,
                  ),
                ),
                title: Text(
                  '${inv.partyName} · ${_fmtMoney(inv.totalAmount, symbol)}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                subtitle: Text(
                  '${inv.invoiceType.label} (${inv.paymentType.label}) · ${inv.items.length} أصناف · ${_fmtDate(inv.createdAt)}'
                  '${inv.remainingAmount > 0 ? '\nمتبقي: ${_fmtMoney(inv.remainingAmount, symbol)}' : ''}',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'مشاركة عبر واتساب',
                      icon: const Icon(Icons.share_outlined, size: 20),
                      onPressed: () => _shareInvoiceWhatsApp(inv, settings),
                    ),
                    IconButton(
                      tooltip: 'حذف الفاتورة',
                      icon: const Icon(Icons.delete_outline,
                          size: 20, color: AppColors.textSecondary),
                      onPressed: () => ref
                          .read(merchantWorkspaceProvider.notifier)
                          .deleteInvoice(inv.id),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  // --- Tab 2: Inventory ---
  Widget _buildInventoryTab(
    ThemeData theme,
    MerchantWorkspaceData data,
    MerchantSettings settings,
    String symbol,
  ) {
    final q = _stockQuery.trim().toLowerCase();
    final filtered = data.products.where((p) {
      final matchesQ = q.isEmpty ||
          p.name.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q) ||
          p.supplierName.toLowerCase().contains(q);
      if (!matchesQ) return false;
      if (_stockFilter == 'low') return p.isLowStock;
      if (_stockFilter == 'out') return p.isOutOfStock;
      return true;
    }).toList();

    return ListView(
      padding: AppSpacing.edgeInsetsAll16,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                onChanged: (v) => setState(() => _stockQuery = v),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'بحث في الأصناف والبضاعة...',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: merchantAccent),
              onPressed: () => _showProductDialog(
                defaultMinStock: settings.defaultMinStockAlert,
              ),
              icon: const Icon(Icons.add),
              label: const Text('صنف جديد'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _chip('الكل (${data.products.length})', _stockFilter == 'all',
                () => setState(() => _stockFilter = 'all')),
            const SizedBox(width: 8),
            _chip('قارب على النفاذ (${data.lowStockCount})',
                _stockFilter == 'low', () => setState(() => _stockFilter = 'low')),
            const SizedBox(width: 8),
            _chip('نفد', _stockFilter == 'out',
                () => setState(() => _stockFilter = 'out')),
          ],
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          const _EmptyCard(
            icon: Icons.inventory_2_outlined,
            title: 'لا توجد أصناف في المخزون',
            subtitle: 'أضف أصناف بضاعتك مع سعر الشراء وسعر البيع لتسهيل الفواتير وحساب الأرباح.',
          )
        else
          ...filtered.map((p) {
            final statusColor = p.isOutOfStock
                ? AppColors.statusExpired
                : (p.isLowStock
                    ? AppColors.statusWarning
                    : AppColors.statusActive);
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            p.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${p.stockQty} ${p.unit}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: statusColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'شراء: ${_fmtMoney(p.costPrice, symbol)} · بيع: ${_fmtMoney(p.sellPrice, symbol)}'
                      '${p.wholesalePrice > 0 ? ' · جملة: ${_fmtMoney(p.wholesalePrice, symbol)}' : ''}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text(
                          'الربح/وحدة: ${_fmtMoney(p.unitProfit, symbol)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.statusActive,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'إنقاص 1',
                          icon: const Icon(Icons.remove_circle_outline, size: 20),
                          onPressed: p.stockQty > 0
                              ? () => ref
                                  .read(merchantWorkspaceProvider.notifier)
                                  .adjustProductStock(p.id, -1)
                              : null,
                        ),
                        IconButton(
                          tooltip: 'زيادة 1',
                          icon: const Icon(Icons.add_circle_outline,
                              size: 20, color: merchantAccent),
                          onPressed: () => ref
                              .read(merchantWorkspaceProvider.notifier)
                              .adjustProductStock(p.id, 1),
                        ),
                        IconButton(
                          tooltip: 'تعديل',
                          icon: const Icon(Icons.edit_outlined, size: 20),
                          onPressed: () => _showProductDialog(
                            existing: p,
                            defaultMinStock: settings.defaultMinStockAlert,
                          ),
                        ),
                        IconButton(
                          tooltip: 'حذف',
                          icon: const Icon(Icons.delete_outline,
                              size: 20, color: AppColors.textSecondary),
                          onPressed: () => ref
                              .read(merchantWorkspaceProvider.notifier)
                              .deleteProduct(p.id),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  // --- Tab 3: Debts & Parties ---
  Widget _buildDebtsTab(
    ThemeData theme,
    MerchantWorkspaceData data,
    MerchantSettings settings,
    String symbol,
  ) {
    final filtered = data.parties.where((p) {
      if (_debtFilter == 'customer') {
        return p.partyType == MerchantPartyType.customer;
      }
      if (_debtFilter == 'supplier') {
        return p.partyType == MerchantPartyType.supplier;
      }
      if (_debtFilter == 'due') {
        return p.isDueSoon(settings.debtReminderDays);
      }
      return true;
    }).toList();

    return ListView(
      padding: AppSpacing.edgeInsetsAll16,
      children: [
        Row(
          children: [
            Expanded(
              child: _KpiBox(
                label: 'إجمالي لنا (عملاء)',
                value: _fmtMoney(data.totalReceivable, symbol),
                color: AppColors.statusActive,
                icon: Icons.account_balance_wallet,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KpiBox(
                label: 'إجمالي علينا (موردون)',
                value: _fmtMoney(data.totalPayable, symbol),
                color: AppColors.statusExpired,
                icon: Icons.payments_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: merchantAccent),
                onPressed: () => _showPartyDialog(
                  initialType: MerchantPartyType.customer,
                ),
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('إضافة عميل (لنا)'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: merchantAccent,
                  side: const BorderSide(color: merchantAccent),
                ),
                onPressed: () => _showPartyDialog(
                  initialType: MerchantPartyType.supplier,
                ),
                icon: const Icon(Icons.store_outlined),
                label: const Text('إضافة مورد (علينا)'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _chip('الكل', _debtFilter == 'all',
                  () => setState(() => _debtFilter = 'all')),
              const SizedBox(width: 8),
              _chip('العملاء (لنا)', _debtFilter == 'customer',
                  () => setState(() => _debtFilter = 'customer')),
              const SizedBox(width: 8),
              _chip('الموردون (علينا)', _debtFilter == 'supplier',
                  () => setState(() => _debtFilter = 'supplier')),
              const SizedBox(width: 8),
              _chip('مستحق قريباً', _debtFilter == 'due',
                  () => setState(() => _debtFilter = 'due')),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          const _EmptyCard(
            icon: Icons.account_balance_wallet_outlined,
            title: 'لا توجد حسابات في دفتر الديون',
            subtitle: 'أضف عملاءك ومورديك لتتبع الديون ومواعيد السداد وإرسال كشف الحساب بالواتساب.',
          )
        else
          ...filtered.map((party) {
            final isCustomer = party.partyType == MerchantPartyType.customer;
            final dueDays = party.dueDaysRemaining;
            final dueText = dueDays == null
                ? null
                : (dueDays < 0
                    ? 'متأخر ${-dueDays} يوم'
                    : (dueDays == 0 ? 'مستحق اليوم' : 'خلال $dueDays يوم'));
            final dueColor = dueDays != null && dueDays <= 0
                ? AppColors.statusExpired
                : merchantAccent;

            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${party.name} (${party.partyType.shortLabel})',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14.5,
                            ),
                          ),
                        ),
                        Text(
                          _fmtMoney(party.balance, symbol),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14.5,
                            color: party.balance <= 0
                                ? AppColors.statusActive
                                : (isCustomer
                                    ? merchantAccent
                                    : AppColors.statusExpired),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (party.phone.isNotEmpty)
                          Text(
                            party.phone,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        if (dueText != null && party.balance > 0) ...[
                          if (party.phone.isNotEmpty) const Text(' · '),
                          Text(
                            dueText,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: dueColor,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (party.balance > 0)
                          FilledButton.tonalIcon(
                            onPressed: () =>
                                _showPartyPaymentDialog(party, symbol),
                            icon: const Icon(Icons.payments_outlined, size: 16),
                            label: const Text('تسجيل سداد'),
                          ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'إرسال كشف حساب بالواتساب',
                          icon: const Icon(Icons.share_outlined, size: 20),
                          onPressed: () => _sharePartyWhatsApp(party, settings),
                        ),
                        IconButton(
                          tooltip: 'تعديل',
                          icon: const Icon(Icons.edit_outlined, size: 20),
                          onPressed: () => _showPartyDialog(existing: party),
                        ),
                        IconButton(
                          tooltip: 'حذف',
                          icon: const Icon(Icons.delete_outline,
                              size: 20, color: AppColors.textSecondary),
                          onPressed: () => ref
                              .read(merchantWorkspaceProvider.notifier)
                              .deleteParty(party.id),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  // --- Tab 4: Reports, Expenses & Settings ---
  Widget _buildReportsAndSettingsTab(
    ThemeData theme,
    MerchantWorkspaceData data,
    MerchantSettings settings,
    String symbol,
  ) {
    final user = ref.watch(authProvider).asData?.value;
    final notifier = ref.read(merchantSettingsProvider.notifier);
    final isDarkMode = ref.watch(themeProvider) == ThemeMode.dark;

    return ListView(
      padding: AppSpacing.edgeInsetsAll16,
      children: [
        const SettingsSectionTitle('الأرباح والمصاريف هذا الشهر'),
        const SizedBox(height: 10),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: merchantAccent.withValues(alpha: 0.3)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                _statRow('إجمالي مبيعات الشهر',
                    _fmtMoney(data.monthSalesTotal, symbol), merchantAccent),
                const SizedBox(height: 6),
                _statRow('مجمل ربح البضاعة',
                    _fmtMoney(data.monthGrossProfit, symbol), AppColors.primary),
                const SizedBox(height: 6),
                _statRow('مصاريف التشغيل للشهر',
                    _fmtMoney(data.monthExpensesTotal, symbol),
                    AppColors.statusExpired),
                const Divider(height: 18),
                _statRow(
                  'صافي الربح النهائي',
                  _fmtMoney(data.netMonthProfit, symbol),
                  data.netMonthProfit >= 0
                      ? AppColors.statusActive
                      : AppColors.statusExpired,
                  bold: true,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const SettingsSectionTitle('المصاريف التجارية'),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: merchantAccent,
                visualDensity: VisualDensity.compact,
              ),
              onPressed: _showExpenseDialog,
              icon: const Icon(Icons.add, size: 16),
              label: const Text('إضافة مصروف'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (data.expenses.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'لا توجد مصاريف مسجلة بعد (مثل الإيجار أو النقل).',
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
              ),
            ),
          )
        else
          ...data.expenses.take(10).map((e) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(Icons.receipt_outlined, color: merchantAccent),
                  title: Text(e.title,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${e.category} · ${_fmtDate(e.spentAt)}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _fmtMoney(e.amount, symbol),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.statusExpired,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 18),
                        onPressed: () => ref
                            .read(merchantWorkspaceProvider.notifier)
                            .deleteExpense(e.id),
                      ),
                    ],
                  ),
                ),
              )),

        const SizedBox(height: 20),
        const Divider(),
        const SizedBox(height: 14),

        const SettingsSectionTitle('إعدادات المتجر والعملة'),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: merchantAccent.withValues(alpha: 0.14),
              child: const Icon(Icons.storefront, color: merchantAccent),
            ),
            title: Text(settings.storeName,
                style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(
              settings.contactPhone.isNotEmpty
                  ? settings.contactPhone
                  : (user?.identifier ?? ''),
            ),
            trailing: const Icon(Icons.edit_outlined, color: merchantAccent),
            onTap: () => _showStoreInfoDialog(settings),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.currency_exchange, color: merchantAccent),
          title: const Text('العملة الافتراضية'),
          trailing: DropdownButton<String>(
            value: pharmacistCurrencies.any((c) => c.code == settings.currency)
                ? settings.currency
                : 'YER',
            items: pharmacistCurrencies
                .map((c) =>
                    DropdownMenuItem(value: c.code, child: Text(c.label)))
                .toList(),
            onChanged: (code) {
              if (code != null) notifier.setCurrency(code);
            },
          ),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.notifications_active_outlined,
              color: merchantAccent),
          title: const Text('تنبيهات مواعيد تحصيل الديون'),
          value: settings.notificationsEnabled,
          activeThumbColor: merchantAccent,
          onChanged: notifier.setNotificationsEnabled,
        ),
        ListTile(
          leading: const Icon(Icons.music_note, color: merchantAccent),
          title: const Text('نغمة التنبيه'),
          subtitle: Text(
            AppNotificationSounds.getById(settings.notificationSound).title,
          ),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          enabled: settings.notificationsEnabled,
          onTap: settings.notificationsEnabled
              ? () => NotificationSoundPickerSheet.show(
                    context,
                    settings.notificationSound,
                    accentColor: merchantAccent,
                    onSoundSelected: notifier.setNotificationSound,
                  )
              : null,
        ),
        const BatteryOptimizationTile(accentColor: merchantAccent),
        AlarmSoundTestTile(
          soundId: settings.notificationSound,
          accentColor: merchantAccent,
          enabled: settings.notificationsEnabled,
        ),
        SwitchListTile(
          secondary: Icon(
            isDarkMode ? Icons.dark_mode : Icons.light_mode,
            color: merchantAccent,
          ),
          title: const Text('الوضع الليلي'),
          value: isDarkMode,
          activeThumbColor: merchantAccent,
          onChanged: (v) => ref.read(themeProvider.notifier).toggleTheme(v),
        ),

        const SizedBox(height: 20),
        const Divider(),
        const SizedBox(height: 14),

        const BackupSettingsSection(accentColor: merchantAccent),

        const SizedBox(height: 20),
        const Divider(),
        const SizedBox(height: 14),

        const AppLockSettingsSection(),

        const SizedBox(height: 20),
        const Divider(),
        const SizedBox(height: 14),

        const SettingsSectionTitle('المساحات والخصوصية'),
        ListTile(
          leading: const Icon(Icons.tune_rounded, color: merchantAccent),
          title: const Text('تخصيص المساحات الظاهرة'),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          onTap: () => showWorkspaceManagerSheet(context, ref),
        ),
        ListTile(
          leading: const Icon(Icons.menu_book_outlined, color: merchantAccent),
          title: const Text('كيف تستخدم التطبيق؟'),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          onTap: () => openAppUserGuide(context),
        ),
        ListTile(
          leading:
              const Icon(Icons.verified_user_outlined, color: merchantAccent),
          title: const Text('عن التطبيق والمطور والخصوصية'),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          onTap: () => showPrivacyAndAboutDialog(context),
        ),
      ],
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: selected ? Colors.white : null,
        ),
      ),
      selected: selected,
      selectedColor: merchantAccent,
      onSelected: (_) => onTap(),
    );
  }

  Widget _statRow(String label, String value, Color color, {bool bold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: bold ? 14 : 13,
            fontWeight: bold ? FontWeight.bold : FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: bold ? 15.5 : 13.5,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _KpiBox extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData icon;

  const _KpiBox({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: color,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _EmptyCard({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 38, color: AppColors.textSecondary),
          const SizedBox(height: 8),
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
