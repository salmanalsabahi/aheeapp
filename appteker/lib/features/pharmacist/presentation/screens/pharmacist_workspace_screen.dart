import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import 'package:aheeapp/core/providers/service_providers.dart';
import 'package:aheeapp/core/providers/team_sync_provider.dart';
import 'package:aheeapp/core/services/ai_assistant_service.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/widgets/drug_interaction_sheet.dart';
import 'package:aheeapp/core/widgets/exit_confirmation_dialog.dart';
import 'package:aheeapp/core/widgets/inventory_forecast_sheet.dart';
import 'package:aheeapp/core/widgets/supplier_invoice_scanner_sheet.dart';
import 'package:aheeapp/features/pharmacist/domain/entities/pharmacy_models.dart';
import 'package:aheeapp/features/pharmacist/presentation/providers/pharmacist_provider.dart';
import 'package:aheeapp/features/pharmacist/presentation/providers/pharmacist_settings_provider.dart';
import 'package:aheeapp/features/pharmacist/presentation/screens/pharmacist_settings_screen.dart';
import 'package:aheeapp/features/wathaiqi/data/rx_pdf_exporter.dart';
import 'package:aheeapp/features/wathaiqi/data/rx_share_codec.dart';

const Color _pharmacyAccent = Color(0xFF0D9488);

enum _PharmacistTab {
  inventory,
  dispense,
  rep,
  settings,
}

class PharmacistWorkspaceScreen extends ConsumerStatefulWidget {
  const PharmacistWorkspaceScreen({super.key});

  @override
  ConsumerState<PharmacistWorkspaceScreen> createState() =>
      _PharmacistWorkspaceScreenState();
}

class _PharmacistWorkspaceScreenState
    extends ConsumerState<PharmacistWorkspaceScreen> {
  static const _uuid = Uuid();

  _PharmacistTab _activeTab = _PharmacistTab.inventory;
  bool _initializedTabFromRole = false;

  String _search = '';
  String _filter = 'all'; // all | expiring | low | rx

  String _repSearch = '';
  String _repFilter = 'all'; // all | has_stock | unpaid | expiring

  List<_PharmacistTab> _tabsForMode(PharmacistRoleMode mode) => switch (mode) {
        PharmacistRoleMode.both => const [
            _PharmacistTab.inventory,
            _PharmacistTab.dispense,
            _PharmacistTab.rep,
            _PharmacistTab.settings,
          ],
        PharmacistRoleMode.pharmacist => const [
            _PharmacistTab.inventory,
            _PharmacistTab.dispense,
            _PharmacistTab.settings,
          ],
        PharmacistRoleMode.rep => const [
            _PharmacistTab.rep,
            _PharmacistTab.inventory,
            _PharmacistTab.settings,
          ],
      };

  String _formatDate(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  String _formatMoney(double value) {
    if (value == value.roundToDouble()) {
      return value.toStringAsFixed(0);
    }
    return value.toStringAsFixed(2);
  }

  Future<AiBarcodeResult?> _pickAndScanBarcode() async {
    try {
      final files = await FilePicker.pickFiles(type: FileType.image);
      if (files.isEmpty) return null;
      final picked = files.first;
      final bytes = await picked.readAsBytes();
      if (bytes.lengthInBytes > 6 * 1024 * 1024) {
        if (mounted) {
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
      if (mounted) {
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
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
      return null;
    }
  }

  Future<void> _showDrugDialog({
    PharmacyDrugItem? existing,
    String initialBarcode = '',
    required int defaultMinStockAlert,
  }) async {
    final tradeCtrl = TextEditingController(text: existing?.tradeName ?? '');
    final genericCtrl =
        TextEditingController(text: existing?.genericName ?? '');
    final batchCtrl = TextEditingController(text: existing?.batchNumber ?? '');
    final barcodeCtrl = TextEditingController(
      text: existing?.barcode.isNotEmpty == true
          ? existing!.barcode
          : initialBarcode,
    );
    final stockCtrl =
        TextEditingController(text: '${existing?.stockCount ?? 20}');
    final minCtrl = TextEditingController(
      text: '${existing?.minStockAlert ?? defaultMinStockAlert}',
    );
    final supplierCtrl = TextEditingController(text: existing?.supplier ?? '');
    DateTime expiry =
        existing?.expiryDate ?? DateTime.now().add(const Duration(days: 180));
    bool requiresRx = existing?.requiresPrescription ?? false;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final expStr = _formatDate(expiry);
            return AlertDialog(
              title: Text(existing == null ? 'إضافة صنف دوائي' : 'تعديل الدواء'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: tradeCtrl,
                      decoration: InputDecoration(
                        labelText: 'الاسم التجاري *',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: genericCtrl,
                      decoration: InputDecoration(
                        labelText: 'الاسم العلمي / المادة الفعالة',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: barcodeCtrl,
                      decoration: InputDecoration(
                        labelText: 'الباركود (قارئ أو كاميرا AI)',
                        prefixIcon: const Icon(Icons.qr_code_2_rounded),
                        suffixIcon: IconButton(
                          tooltip: 'مسح باركود الدواء (AI)',
                          icon: const Icon(Icons.camera_alt_outlined,
                              color: _pharmacyAccent),
                          onPressed: () async {
                            final res = await _pickAndScanBarcode();
                            if (res == null) return;
                            setDialogState(() {
                              if (res.barcode.isNotEmpty) {
                                barcodeCtrl.text = res.barcode;
                              }
                              if (tradeCtrl.text.trim().isEmpty &&
                                  res.productName.isNotEmpty) {
                                tradeCtrl.text = res.productName;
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
                            controller: stockCtrl,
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
                    OutlinedButton.icon(
                      onPressed: () async {
                        final d = await showDatePicker(
                          context: ctx,
                          initialDate: expiry,
                          firstDate: DateTime(2022),
                          lastDate: DateTime(2040),
                        );
                        if (d != null) setDialogState(() => expiry = d);
                      },
                      icon: const Icon(Icons.event_outlined),
                      label: Text('تاريخ الانتهاء: $expStr'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: batchCtrl,
                      decoration: InputDecoration(
                        labelText: 'رقم التشغيلة (Batch) - اختياري',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: supplierCtrl,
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
                      value: requiresRx,
                      activeThumbColor: _pharmacyAccent,
                      onChanged: (v) => setDialogState(() => requiresRx = v),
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
                  onPressed: () {
                    if (tradeCtrl.text.trim().isEmpty) return;
                    Navigator.of(ctx).pop(true);
                  },
                  style:
                      FilledButton.styleFrom(backgroundColor: _pharmacyAccent),
                  child: const Text('حفظ الصنف'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed == true && tradeCtrl.text.trim().isNotEmpty) {
      final item = PharmacyDrugItem(
        id: existing?.id ?? _uuid.v4(),
        tradeName: tradeCtrl.text.trim(),
        genericName: genericCtrl.text.trim(),
        batchNumber: batchCtrl.text.trim(),
        stockCount: int.tryParse(stockCtrl.text.trim()) ?? 0,
        minStockAlert:
            int.tryParse(minCtrl.text.trim()) ?? defaultMinStockAlert,
        expiryDate: expiry,
        requiresPrescription: requiresRx,
        supplier: supplierCtrl.text.trim(),
        barcode: barcodeCtrl.text.trim(),
      );
      await ref.read(pharmacistWorkspaceProvider.notifier).upsertDrug(item);
    }

    tradeCtrl.dispose();
    genericCtrl.dispose();
    batchCtrl.dispose();
    barcodeCtrl.dispose();
    stockCtrl.dispose();
    minCtrl.dispose();
    supplierCtrl.dispose();
  }

  Future<void> _showDispenseDialog(
    List<PharmacyDrugItem> drugs, {
    required bool defaultAutoDeduct,
  }) async {
    final patientCtrl = TextEditingController();
    final drugCtrl = TextEditingController(
      text: drugs.isNotEmpty ? drugs.first.tradeName : '',
    );
    final dosageCtrl = TextEditingController(text: 'قرص كل 8 ساعات بعد الأكل');
    final daysCtrl = TextEditingController(text: '7');
    bool deductFromStock = drugs.isNotEmpty && defaultAutoDeduct;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('صرف وصفة وتعليمات الجرعة'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: patientCtrl,
                      decoration: InputDecoration(
                        labelText: 'اسم المريض *',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (drugs.isNotEmpty) ...[
                      DropdownButtonFormField<String>(
                        initialValue: drugs.first.tradeName,
                        decoration: InputDecoration(
                          labelText: 'اختيار من المخزون',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        items: drugs
                            .map((d) => DropdownMenuItem(
                                  value: d.tradeName,
                                  child: Text(
                                      '${d.tradeName} (متبقي ${d.stockCount})'),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            drugCtrl.text = v;
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                    ],
                    TextField(
                      controller: drugCtrl,
                      decoration: InputDecoration(
                        labelText: 'اسم الدواء *',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: dosageCtrl,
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
                          label:
                              Text(preset, style: const TextStyle(fontSize: 11)),
                          onPressed: () => dosageCtrl.text = preset,
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: daysCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'المدة (بالأيام)',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    if (drugs.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'خصم عبوة واحدة من المخزون تلقائياً',
                          style: TextStyle(fontSize: 13),
                        ),
                        value: deductFromStock,
                        activeThumbColor: _pharmacyAccent,
                        onChanged: (v) =>
                            setDialogState(() => deductFromStock = v),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('إلغاء'),
                ),
                FilledButton(
                  onPressed: () {
                    if (patientCtrl.text.trim().isEmpty ||
                        drugCtrl.text.trim().isEmpty) {
                      return;
                    }
                    Navigator.of(ctx).pop(true);
                  },
                  style:
                      FilledButton.styleFrom(backgroundColor: _pharmacyAccent),
                  child: const Text('تسجيل الصرف'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed == true) {
      final drugName = drugCtrl.text.trim();
      final record = DispenseRecord(
        id: _uuid.v4(),
        patientName: patientCtrl.text.trim(),
        drugName: drugName,
        dosageInstruction: dosageCtrl.text.trim(),
        durationDays: int.tryParse(daysCtrl.text.trim()) ?? 7,
        dispensedAt: DateTime.now(),
      );

      await ref.read(pharmacistWorkspaceProvider.notifier).recordDispense(
            record,
            deductFromStock: deductFromStock,
          );
    }

    patientCtrl.dispose();
    drugCtrl.dispose();
    dosageCtrl.dispose();
    daysCtrl.dispose();
  }

  Future<void> _showRepDropDialog({
    RepStockDrop? existing,
    required List<PharmacyDrugItem> drugs,
    required List<RepStockDrop> previousDrops,
    required PharmacistSettings pSettings,
  }) async {
    final pharmacyCtrl =
        TextEditingController(text: existing?.pharmacyName ?? '');
    final phoneCtrl =
        TextEditingController(text: existing?.pharmacyPhone ?? '');
    final drugCtrl = TextEditingController(
      text: existing?.drugName ?? (drugs.isNotEmpty ? drugs.first.tradeName : ''),
    );
    final batchCtrl = TextEditingController(
      text: existing?.batchNumber ??
          (drugs.isNotEmpty ? drugs.first.batchNumber : ''),
    );
    final deliveredCtrl = TextEditingController(
      text: '${existing?.deliveredQty ?? 10}',
    );
    final bonusCtrl = TextEditingController(
      text: '${existing?.bonusQty ?? 0}',
    );
    final soldCtrl = TextEditingController(
      text: '${existing?.soldQty ?? 0}',
    );
    final returnedCtrl = TextEditingController(
      text: '${existing?.returnedQty ?? 0}',
    );
    final unitPriceCtrl = TextEditingController(
      text: existing != null && existing.unitPrice > 0
          ? _formatMoney(existing.unitPrice)
          : '',
    );
    final paidCtrl = TextEditingController(
      text: existing != null && existing.paidAmount > 0
          ? _formatMoney(existing.paidAmount)
          : '',
    );
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');

    DateTime? expiry =
        existing?.expiryDate ?? (drugs.isNotEmpty ? drugs.first.expiryDate : null);
    bool deductWarehouse =
        existing == null && drugs.isNotEmpty && pSettings.autoDeductOnRepDrop;

    // Recent unique pharmacy quick picks when creating a new drop
    final recentPharmacies = <String, String>{};
    for (final d in previousDrops) {
      final key = d.pharmacyName.trim();
      if (key.isNotEmpty && !recentPharmacies.containsKey(key)) {
        recentPharmacies[key] = d.pharmacyPhone.trim();
        if (recentPharmacies.length >= 6) break;
      }
    }

    final showBonus = pSettings.enableBonusField || (existing?.bonusQty ?? 0) > 0;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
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
                    if (existing == null && recentPharmacies.isNotEmpty) ...[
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
                        children: recentPharmacies.entries.map((entry) {
                          return ActionChip(
                            avatar: const Icon(Icons.storefront, size: 15),
                            label: Text(
                              entry.key,
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            onPressed: () {
                              pharmacyCtrl.text = entry.key;
                              if (entry.value.isNotEmpty) {
                                phoneCtrl.text = entry.value;
                              }
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 10),
                    ],
                    TextField(
                      controller: pharmacyCtrl,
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
                      controller: phoneCtrl,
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
                    if (drugs.isNotEmpty) ...[
                      DropdownButtonFormField<String>(
                        initialValue: drugs.any(
                          (d) => d.tradeName == drugCtrl.text.trim(),
                        )
                            ? drugCtrl.text.trim()
                            : null,
                        decoration: InputDecoration(
                          labelText: 'اختيار من مخزن المندوب',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        items: drugs
                            .map(
                              (d) => DropdownMenuItem(
                                value: d.tradeName,
                                child: Text(
                                  '${d.tradeName} (متبقي ${d.stockCount})',
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          final picked = drugs.firstWhere((d) => d.tradeName == v);
                          setDialogState(() {
                            drugCtrl.text = picked.tradeName;
                            if (picked.batchNumber.isNotEmpty) {
                              batchCtrl.text = picked.batchNumber;
                            }
                            expiry = picked.expiryDate;
                          });
                        },
                      ),
                      const SizedBox(height: 10),
                    ],
                    TextField(
                      controller: drugCtrl,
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
                            controller: deliveredCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'الكمية المنزلة *',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                        if (showBonus) ...[
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: bonusCtrl,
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
                              controller: soldCtrl,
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
                              controller: returnedCtrl,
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
                            controller: unitPriceCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: 'سعر العبوة (${pSettings.currencySymbol})',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: paidCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: 'المحصّل (${pSettings.currencySymbol})',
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
                                context: ctx,
                                initialDate: expiry ??
                                    DateTime.now().add(const Duration(days: 180)),
                                firstDate: DateTime(2022),
                                lastDate: DateTime(2040),
                              );
                              if (d != null) setDialogState(() => expiry = d);
                            },
                            icon: const Icon(Icons.event_outlined, size: 18),
                            label: Text(
                              expiry == null
                                  ? 'تاريخ الانتهاء (اختياري)'
                                  : 'الانتهاء: ${_formatDate(expiry!)}',
                            ),
                          ),
                        ),
                        if (expiry != null)
                          IconButton(
                            tooltip: 'مسح التاريخ',
                            onPressed: () =>
                                setDialogState(() => expiry = null),
                            icon: const Icon(Icons.clear, size: 18),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: batchCtrl,
                      decoration: InputDecoration(
                        labelText: 'رقم التشغيلة (اختياري)',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: notesCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: 'ملاحظات (اختياري)',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    if (existing == null && drugs.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'خصم الكمية من مخزن المندوب تلقائياً',
                          style: TextStyle(fontSize: 13),
                        ),
                        value: deductWarehouse,
                        activeThumbColor: _pharmacyAccent,
                        onChanged: (v) =>
                            setDialogState(() => deductWarehouse = v),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('إلغاء'),
                ),
                FilledButton(
                  style:
                      FilledButton.styleFrom(backgroundColor: _pharmacyAccent),
                  onPressed: () {
                    if (pharmacyCtrl.text.trim().isEmpty ||
                        drugCtrl.text.trim().isEmpty) {
                      return;
                    }
                    Navigator.of(ctx).pop(true);
                  },
                  child: Text(existing == null ? 'حفظ الدفعة' : 'تحديث الدفعة'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed == true) {
      final now = DateTime.now();
      final delivered = (int.tryParse(deliveredCtrl.text.trim()) ?? 0)
          .clamp(0, 999999);
      final bonus = showBonus
          ? (int.tryParse(bonusCtrl.text.trim()) ?? 0).clamp(0, 999999)
          : (existing?.bonusQty ?? 0);
      final returned = existing != null
          ? (int.tryParse(returnedCtrl.text.trim()) ?? 0).clamp(0, 999999)
          : 0;
      final maxSold = (delivered + bonus - returned).clamp(0, 999999);
      final sold = existing != null
          ? (int.tryParse(soldCtrl.text.trim()) ?? 0).clamp(0, maxSold)
          : 0;
      final price = double.tryParse(
            unitPriceCtrl.text.trim().replaceAll(',', '.'),
          ) ??
          0;
      final paid = double.tryParse(
            paidCtrl.text.trim().replaceAll(',', '.'),
          ) ??
          0;

      final drop = RepStockDrop(
        id: existing?.id ?? _uuid.v4(),
        pharmacyName: pharmacyCtrl.text.trim(),
        pharmacyPhone: phoneCtrl.text.trim(),
        drugName: drugCtrl.text.trim(),
        batchNumber: batchCtrl.text.trim(),
        expiryDate: expiry,
        deliveredQty: delivered,
        bonusQty: bonus,
        soldQty: sold,
        returnedQty: returned,
        unitPrice: price < 0 ? 0 : price,
        paidAmount: paid < 0 ? 0 : paid,
        notes: notesCtrl.text.trim(),
        droppedAt: existing?.droppedAt ?? now,
        updatedAt: now,
      );

      if (existing == null) {
        await ref.read(pharmacistWorkspaceProvider.notifier).recordRepDrop(
              drop,
              deductFromWarehouse: deductWarehouse,
            );
      } else {
        await ref.read(pharmacistWorkspaceProvider.notifier).upsertRepDrop(drop);
      }
    }

    pharmacyCtrl.dispose();
    phoneCtrl.dispose();
    drugCtrl.dispose();
    batchCtrl.dispose();
    deliveredCtrl.dispose();
    bonusCtrl.dispose();
    soldCtrl.dispose();
    returnedCtrl.dispose();
    unitPriceCtrl.dispose();
    paidCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _showRepPaymentDialog(
    RepStockDrop drop,
    PharmacistSettings pSettings,
  ) async {
    final addPaymentCtrl = TextEditingController();
    final soldCtrl = TextEditingController(text: '${drop.soldQty}');
    final returnedCtrl = TextEditingController(text: '${drop.returnedQty}');
    final cur = pSettings.currencySymbol;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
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
                            controller: soldCtrl,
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
                            controller: returnedCtrl,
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
                          'قيمة المباع الحالية: ${_formatMoney(drop.soldValue)} $cur\n'
                          'المحصّل سابقاً: ${_formatMoney(drop.paidAmount)} $cur\n'
                          'المتبقي للتحصيل: ${_formatMoney(drop.remainingBalance)} $cur',
                          style: const TextStyle(fontSize: 12.5, height: 1.5),
                        ),
                      ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: addPaymentCtrl,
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
                            'تحصيل المتبقي بالكامل (${_formatMoney(drop.remainingBalance)} $cur)',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          onPressed: () {
                            addPaymentCtrl.text =
                                _formatMoney(drop.remainingBalance);
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('إلغاء'),
                ),
                FilledButton(
                  style:
                      FilledButton.styleFrom(backgroundColor: _pharmacyAccent),
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('تحديث وحفظ'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed == true) {
      final returned = (int.tryParse(returnedCtrl.text.trim()) ?? drop.returnedQty)
          .clamp(0, drop.totalDeliveredWithBonus);
      final maxSold =
          (drop.totalDeliveredWithBonus - returned).clamp(0, 999999);
      final sold =
          (int.tryParse(soldCtrl.text.trim()) ?? drop.soldQty).clamp(0, maxSold);
      final addedPay = double.tryParse(
            addPaymentCtrl.text.trim().replaceAll(',', '.'),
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
    }

    addPaymentCtrl.dispose();
    soldCtrl.dispose();
    returnedCtrl.dispose();
  }

  Future<void> _shareRepStatementWhatsApp(
    RepStockDrop drop,
    PharmacistSettings pSettings,
  ) async {
    final cur = pSettings.currencySymbol;
    final senderLine = pSettings.entityName.trim().isNotEmpty
        ? 'من: ${pSettings.entityName.trim()}\n'
        : '';
    final buffer = StringBuffer()
      ..writeln('📦 *كشف حساب ومبيعات أدوية*')
      ..write(senderLine)
      ..writeln('🏥 الصيدلية: ${drop.pharmacyName}')
      ..writeln('💊 الصنف: ${drop.drugName}')
      ..writeln('📅 تاريخ التنزيل: ${drop.formattedDroppedAt}')
      ..writeln('━━━━━━━━━━━━━━')
      ..writeln('• الكمية المنزلة: ${drop.deliveredQty} عبوة');
    if (drop.bonusQty > 0) {
      buffer.writeln('• البونص المجاني: ${drop.bonusQty} عبوة');
    }
    buffer
      ..writeln('• المصروف / المباع: ${drop.soldQty} عبوة')
      ..writeln(
        drop.returnedQty > 0 ? '• المرتجع: ${drop.returnedQty} عبوة' : '',
      );
    final lines = buffer
        .toString()
        .split('\n')
        .where((l) => l.isNotEmpty)
        .join('\n');
    final finalBuffer = StringBuffer(lines)
      ..writeln()
      ..writeln('• المتبقي بالصيدلية: ${drop.remainingQty} عبوة');

    if (drop.unitPrice > 0) {
      finalBuffer
        ..writeln('━━━━━━━━━━━━━━')
        ..writeln('• سعر العبوة: ${_formatMoney(drop.unitPrice)} $cur')
        ..writeln('• قيمة المباع: ${_formatMoney(drop.soldValue)} $cur')
        ..writeln('• المدفوع: ${_formatMoney(drop.paidAmount)} $cur')
        ..writeln(
          '• المتبقي المالي: ${_formatMoney(drop.remainingBalance)} $cur',
        );
    }

    final digits = drop.pharmacyPhone.replaceAll(RegExp(r'[^\d+]'), '');
    final encoded = Uri.encodeComponent(finalBuffer.toString().trim());
    final uri = digits.length >= 7
        ? Uri.parse('https://wa.me/$digits?text=$encoded')
        : Uri.parse('https://wa.me/?text=$encoded');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _shareDispenseWhatsApp(DispenseRecord record) async {
    final pSettings = ref.read(pharmacistSettingsProvider);
    final msg = RxShareCodec.buildShareMessage(
      patientName: record.patientName,
      drugTitle: record.drugName,
      dosage: record.dosageInstruction,
      durationDays: record.durationDays,
      sourceLabel: pSettings.entityName.isNotEmpty
          ? pSettings.entityName
          : 'الصيدلي',
      sourcePhone: pSettings.contactPhone,
    );
    final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(msg)}');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _shareDispensePdfQr(DispenseRecord record) async {
    try {
      final pSettings = ref.read(pharmacistSettingsProvider);
      await exportAndShareRxPdf(
        context: context,
        patientName: record.patientName,
        drugTitle: record.drugName,
        dosage: record.dosageInstruction,
        durationDays: record.durationDays,
        sourceLabel: pSettings.entityName.isNotEmpty
            ? pSettings.entityName
            : 'الصيدلي',
        sourcePhone: pSettings.contactPhone,
        logoBase64: pSettings.entityLogoBase64,
        stampBase64: pSettings.entityStampBase64,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر إنشاء ملف روشتة PDF.')),
        );
      }
    }
  }

  String _titleForTab(_PharmacistTab tab, PharmacistRoleMode mode) =>
      switch (tab) {
        _PharmacistTab.inventory => mode == PharmacistRoleMode.rep
            ? 'مندوب التوزيع — مخزن المندوب'
            : 'الصيدلي — المخزون والصلاحية',
        _PharmacistTab.dispense => 'الصيدلي — سجل الصرف والجرعات',
        _PharmacistTab.rep => 'مندوب التوزيع — جرد الصيدليات',
        _PharmacistTab.settings => 'إعدادات الصيدلي والمندوب',
      };

  BottomNavigationBarItem _navItemForTab(
    _PharmacistTab tab,
    PharmacistRoleMode mode,
  ) =>
      switch (tab) {
        _PharmacistTab.inventory => BottomNavigationBarItem(
            icon: const Icon(Icons.inventory_2_outlined),
            activeIcon: const Icon(Icons.inventory_2_rounded),
            label: mode == PharmacistRoleMode.rep ? 'مخزن المندوب' : 'المخزون',
          ),
        _PharmacistTab.dispense => const BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long_outlined),
            activeIcon: Icon(Icons.receipt_long_rounded),
            label: 'صرف الجرعات',
          ),
        _PharmacistTab.rep => const BottomNavigationBarItem(
            icon: Icon(Icons.local_shipping_outlined),
            activeIcon: Icon(Icons.local_shipping_rounded),
            label: 'مندوب التوزيع',
          ),
        _PharmacistTab.settings => const BottomNavigationBarItem(
            icon: Icon(Icons.settings_outlined),
            activeIcon: Icon(Icons.settings_rounded),
            label: 'الإعدادات',
          ),
      };

  @override
  Widget build(BuildContext context) {
    final workspaceAsync = ref.watch(pharmacistWorkspaceProvider);
    final pSettings = ref.watch(pharmacistSettingsProvider);
    final teamState = ref.watch(teamSyncProvider);
    final isRepOnly = teamState.isRep;
    final data =
        workspaceAsync.asData?.value ?? const PharmacistWorkspaceData();
    final drugs = data.drugs;
    final dispenses = data.dispenses;
    final repDrops = data.repDrops;

    final visibleTabs = isRepOnly
        ? const [_PharmacistTab.rep]
        : _tabsForMode(pSettings.roleMode);
    if (!_initializedTabFromRole) {
      _initializedTabFromRole = true;
      _activeTab = visibleTabs.first;
    } else if (!visibleTabs.contains(_activeTab)) {
      _activeTab = visibleTabs.first;
    }
    final currentTabIndex = visibleTabs.indexOf(_activeTab).clamp(
          0,
          visibleTabs.length - 1,
        );

    final expiryThreshold = pSettings.expiryAlertDays;
    final expiringCount = drugs
        .where(
          (d) =>
              d.isExpired ||
              (d.daysRemaining >= 0 && d.daysRemaining <= expiryThreshold),
        )
        .length;
    final lowStockCount = drugs.where((d) => d.isLowStock).length;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop) await showExitConfirmationDialog(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_titleForTab(_activeTab, pSettings.roleMode)),
          actions: [
            if (_activeTab != _PharmacistTab.settings)
              IconButton(
                tooltip: 'فحص تعارضات الأدوية (AI)',
                onPressed: () {
                  final suggested = {
                    ...drugs.map((d) => d.tradeName),
                    ...repDrops.map((r) => r.drugName),
                  }
                      .where((n) => n.trim().isNotEmpty)
                      .toList();
                  final recentMeds = dispenses
                      .take(3)
                      .map(
                        (r) => DrugInteractionInputItem(
                          name: r.drugName,
                          dosage: r.dosageInstruction,
                        ),
                      )
                      .toList();
                  showDrugInteractionSheet(
                    context,
                    initialMedications: recentMeds,
                    suggestedDrugNames: suggested,
                    title: 'فاحص تعارضات الصيدلية (AI)',
                  );
                },
                icon: const Icon(
                  Icons.health_and_safety_outlined,
                  color: _pharmacyAccent,
                ),
              ),
            if (_activeTab != _PharmacistTab.settings)
              Padding(
                padding: const EdgeInsets.only(left: 10),
                child: FilledButton.icon(
                  onPressed: switch (_activeTab) {
                    _PharmacistTab.inventory => () => _showDrugDialog(
                          defaultMinStockAlert: pSettings.defaultMinStockAlert,
                        ),
                    _PharmacistTab.dispense => () => _showDispenseDialog(
                          drugs,
                          defaultAutoDeduct: pSettings.autoDeductOnDispense,
                        ),
                    _PharmacistTab.rep => () => _showRepDropDialog(
                          drugs: drugs,
                          previousDrops: repDrops,
                          pSettings: pSettings,
                        ),
                    _PharmacistTab.settings => null,
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: _pharmacyAccent,
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.add, size: 16),
                  label: Text(
                    switch (_activeTab) {
                      _PharmacistTab.inventory => 'إضافة دواء',
                      _PharmacistTab.dispense => 'صرف وصفة',
                      _PharmacistTab.rep => 'تسجيل دفعة',
                      _PharmacistTab.settings => '',
                    },
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),
        body: workspaceAsync.isLoading &&
                data.drugs.isEmpty &&
                data.dispenses.isEmpty &&
                data.repDrops.isEmpty &&
                _activeTab != _PharmacistTab.settings
            ? const Center(
                child: CircularProgressIndicator(color: _pharmacyAccent),
              )
            : switch (_activeTab) {
                _PharmacistTab.inventory => _buildInventoryBody(
                    drugs,
                    expiringCount,
                    lowStockCount,
                    pSettings,
                  ),
                _PharmacistTab.dispense => _buildDispenseBody(
                    drugs,
                    dispenses,
                    pSettings,
                  ),
                _PharmacistTab.rep => _buildRepBody(
                    drugs,
                    repDrops,
                    pSettings,
                  ),
                _PharmacistTab.settings => PharmacistSettingsBody(
                    onRoleModeChanged: (_) {
                      setState(() {
                        _activeTab = _PharmacistTab.settings;
                      });
                    },
                  ),
              },
        bottomNavigationBar: visibleTabs.length <= 1
            ? null
            : BottomNavigationBar(
                type: BottomNavigationBarType.fixed,
                currentIndex: currentTabIndex,
                onTap: (idx) => setState(() => _activeTab = visibleTabs[idx]),
                selectedItemColor: _pharmacyAccent,
                unselectedItemColor: AppColors.textSecondary,
                items: visibleTabs
                    .map((t) => _navItemForTab(t, pSettings.roleMode))
                    .toList(),
              ),
      ),
    );
  }

  Widget _buildInventoryBody(
    List<PharmacyDrugItem> drugs,
    int expiringCount,
    int lowStockCount,
    PharmacistSettings pSettings,
  ) {
    final theme = Theme.of(context);
    final q = _search.trim().toLowerCase();
    final thresholdDays = pSettings.expiryAlertDays;
    final filtered = drugs.where((d) {
      final expiringSoon =
          d.daysRemaining >= 0 && d.daysRemaining <= thresholdDays;
      if (_filter == 'expiring' && !(d.isExpired || expiringSoon)) {
        return false;
      }
      if (_filter == 'low' && !d.isLowStock) return false;
      if (_filter == 'rx' && !d.requiresPrescription) return false;
      if (q.isNotEmpty) {
        return d.tradeName.toLowerCase().contains(q) ||
            d.genericName.toLowerCase().contains(q) ||
            d.batchNumber.toLowerCase().contains(q) ||
            d.barcode.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: _PharmacyStatCard(
                label: 'الأصناف المسجلة',
                value: '${drugs.length}',
                color: _pharmacyAccent,
                icon: Icons.medication_outlined,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PharmacyStatCard(
                label: 'انتهاء خلال $thresholdDays يوم',
                value: '$expiringCount',
                color: expiringCount > 0
                    ? AppColors.statusExpired
                    : AppColors.statusActive,
                icon: Icons.event_busy_outlined,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PharmacyStatCard(
                label: 'نقص مخزون',
                value: '$lowStockCount',
                color: lowStockCount > 0
                    ? AppColors.statusWarning
                    : AppColors.statusActive,
                icon: Icons.warning_amber_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TextField(
          onChanged: (v) => setState(() => _search = v),
          decoration: InputDecoration(
            hintText: 'ابحث بالاسم أو المادة الفعالة أو التشغيلة أو الباركود...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(
              tooltip: 'قراءة الباركود بالكاميرا (AI)',
              icon: const Icon(Icons.qr_code_scanner_rounded,
                  color: _pharmacyAccent),
              onPressed: () async {
                final res = await _pickAndScanBarcode();
                if (res == null || !mounted) return;
                if (res.barcode.isNotEmpty) {
                  final found = drugs.any((d) => d.barcode == res.barcode);
                  setState(() => _search = res.barcode);
                  if (!found && mounted) {
                    await _showDrugDialog(
                      initialBarcode: res.barcode,
                      defaultMinStockAlert: pSettings.defaultMinStockAlert,
                    );
                  }
                }
              },
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            isDense: true,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => showSupplierInvoiceScannerSheet(
                  context,
                  targetWorkspace: 'pharmacist',
                ),
                icon: const Icon(Icons.document_scanner_rounded, size: 17),
                label: const Text(
                  'مسح فاتورة مورد',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => showInventoryForecastSheet(
                  context,
                  targetWorkspace: 'pharmacist',
                ),
                icon: const Icon(Icons.auto_graph_rounded, size: 17),
                label: const Text(
                  'توقعات النفاد والراكد',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _PharmacyFilterChip(
                label: 'الكل',
                selected: _filter == 'all',
                onTap: () => setState(() => _filter = 'all'),
              ),
              const SizedBox(width: 8),
              _PharmacyFilterChip(
                label: 'ينتهي قريباً / منتهي',
                selected: _filter == 'expiring',
                onTap: () => setState(() => _filter = 'expiring'),
              ),
              const SizedBox(width: 8),
              _PharmacyFilterChip(
                label: 'نقص المخزون',
                selected: _filter == 'low',
                onTap: () => setState(() => _filter = 'low'),
              ),
              const SizedBox(width: 8),
              _PharmacyFilterChip(
                label: 'وصفة طبية',
                selected: _filter == 'rx',
                onTap: () => setState(() => _filter = 'rx'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (filtered.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.local_pharmacy_outlined,
                  size: 40,
                  color: _pharmacyAccent,
                ),
                const SizedBox(height: 8),
                const Text(
                  'لا توجد أدوية مطابقة في السجل',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                const Text(
                  'أضف الأدوية لمتابعة الكمية وتاريخ الصلاحية والتنبيه قبل النفاد أو الانتهاء.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => _showDrugDialog(
                    defaultMinStockAlert: pSettings.defaultMinStockAlert,
                  ),
                  style:
                      FilledButton.styleFrom(backgroundColor: _pharmacyAccent),
                  icon: const Icon(Icons.add),
                  label: const Text('إضافة أول صنف دوائي'),
                ),
              ],
            ),
          )
        else
          ...filtered.map((drug) {
            final expiringSoon =
                drug.daysRemaining >= 0 && drug.daysRemaining <= thresholdDays;
            final statusColor = drug.isExpired
                ? AppColors.statusExpired
                : (expiringSoon || drug.isLowStock
                    ? AppColors.statusWarning
                    : AppColors.statusActive);
            final statusText = drug.isExpired
                ? 'منتهي الصلاحية'
                : (expiringSoon
                    ? 'ينتهي خلال ${drug.daysRemaining} يوم'
                    : (drug.isLowStock ? 'نقص مخزون' : 'متوفر وآمن'));

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: statusColor.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          drug.tradeName,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      Text(
                        statusText,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: statusColor,
                        ),
                      ),
                      PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'edit') {
                            _showDrugDialog(
                              existing: drug,
                              defaultMinStockAlert:
                                  pSettings.defaultMinStockAlert,
                            );
                          } else if (value == 'delete') {
                            ref
                                .read(pharmacistWorkspaceProvider.notifier)
                                .deleteDrug(drug.id);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('تعديل')),
                          PopupMenuItem(value: 'delete', child: Text('حذف')),
                        ],
                      ),
                    ],
                  ),
                  if (drug.genericName.isNotEmpty)
                    Text(
                      drug.genericName,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  const SizedBox(height: 6),
                  Text(
                    'الانتهاء: ${drug.formattedExpiry} · ${drug.requiresPrescription ? 'وصفة طبية' : 'صرف مباشر'}${drug.batchNumber.isNotEmpty ? ' · تشغيلة ${drug.batchNumber}' : ''}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'الكمية المتوفرة: ${drug.stockCount} عبوة',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Row(
                        children: [
                          IconButton.outlined(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'صرف عبوة (-1)',
                            onPressed: drug.stockCount > 0
                                ? () => ref
                                    .read(pharmacistWorkspaceProvider.notifier)
                                    .adjustStock(drug.id, -1)
                                : null,
                            icon: const Icon(Icons.remove, size: 18),
                          ),
                          const SizedBox(width: 6),
                          IconButton.outlined(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'توريد عبوة (+1)',
                            onPressed: () => ref
                                .read(pharmacistWorkspaceProvider.notifier)
                                .adjustStock(drug.id, 1),
                            icon: const Icon(Icons.add, size: 18),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildDispenseBody(
    List<PharmacyDrugItem> drugs,
    List<DispenseRecord> dispenses,
    PharmacistSettings pSettings,
  ) {
    final theme = Theme.of(context);
    if (dispenses.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.receipt_long_outlined,
                size: 46,
                color: _pharmacyAccent,
              ),
              const SizedBox(height: 12),
              const Text(
                'سجل صرف الوصفات والجرعات فارغ',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 6),
              const Text(
                'سجّل الوصفة وتعليمات الجرعة للمريض مع إمكانية الخصم من المخزون ومشاركتها عبر واتساب.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => _showDispenseDialog(
                  drugs,
                  defaultAutoDeduct: pSettings.autoDeductOnDispense,
                ),
                style: FilledButton.styleFrom(backgroundColor: _pharmacyAccent),
                icon: const Icon(Icons.add),
                label: const Text('تسجيل أول وصفة'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: dispenses.length,
      itemBuilder: (context, index) {
        final record = dispenses[index];
        final dateStr = _formatDate(record.dispensedAt);

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.grey.withValues(alpha: 0.22)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${record.patientName} · ${record.drugName}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14.5,
                      ),
                    ),
                  ),
                  Text(
                    dateStr,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'الجرعة: ${record.dosageInstruction} (لمدة ${record.durationDays} أيام)',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.end,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () => _shareDispensePdfQr(record),
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.qr_code_2_rounded, size: 17),
                    label: const Text('PDF + QR'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _shareDispenseWhatsApp(record),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.share_outlined, size: 16),
                    label: const Text('واتساب'),
                  ),
                  IconButton(
                    tooltip: 'حذف السجل',
                    onPressed: () => ref
                        .read(pharmacistWorkspaceProvider.notifier)
                        .deleteDispense(record.id),
                    icon: const Icon(
                      Icons.delete_outline,
                      color: AppColors.textSecondary,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRepBody(
    List<PharmacyDrugItem> drugs,
    List<RepStockDrop> repDrops,
    PharmacistSettings pSettings,
  ) {
    final theme = Theme.of(context);
    final cur = pSettings.currencySymbol;
    final thresholdDays = pSettings.expiryAlertDays;

    final distinctPharmacies = repDrops
        .map((r) => r.pharmacyName.trim())
        .where((n) => n.isNotEmpty)
        .toSet()
        .length;
    final totalRemainingUnits =
        repDrops.fold<int>(0, (acc, r) => acc + r.remainingQty);
    final totalSoldValue =
        repDrops.fold<double>(0, (acc, r) => acc + r.soldValue);
    final totalRemainingBalance =
        repDrops.fold<double>(0, (acc, r) => acc + r.remainingBalance);

    final q = _repSearch.trim().toLowerCase();
    final filtered = repDrops.where((r) {
      if (_repFilter == 'has_stock' && r.remainingQty <= 0) return false;
      if (_repFilter == 'unpaid' && r.remainingBalance <= 0) return false;
      if (_repFilter == 'expiring' &&
          !(r.isExpired || r.isExpiringSoon(thresholdDays))) {
        return false;
      }
      if (q.isNotEmpty) {
        return r.pharmacyName.toLowerCase().contains(q) ||
            r.pharmacyPhone.toLowerCase().contains(q) ||
            r.drugName.toLowerCase().contains(q) ||
            r.batchNumber.toLowerCase().contains(q) ||
            r.notes.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: _PharmacyStatCard(
                label: 'الصيدليات ($distinctPharmacies) · الدفعات',
                value: '${repDrops.length}',
                color: _pharmacyAccent,
                icon: Icons.storefront_outlined,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PharmacyStatCard(
                label: 'متبقي بالصيدليات (عبوة)',
                value: '$totalRemainingUnits',
                color: totalRemainingUnits > 0
                    ? AppColors.primary
                    : AppColors.statusActive,
                icon: Icons.inventory_2_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _PharmacyStatCard(
                label: 'إجمالي المبيعات ($cur)',
                value: _formatMoney(totalSoldValue),
                color: _pharmacyAccent,
                icon: Icons.payments_outlined,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PharmacyStatCard(
                label: 'متبقي للتحصيل ($cur)',
                value: _formatMoney(totalRemainingBalance),
                color: totalRemainingBalance > 0
                    ? AppColors.statusWarning
                    : AppColors.statusActive,
                icon: Icons.account_balance_wallet_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TextField(
          onChanged: (v) => setState(() => _repSearch = v),
          decoration: InputDecoration(
            hintText: 'ابحث باسم الصيدلية أو الدواء أو التشغيلة أو الهاتف...',
            prefixIcon: const Icon(Icons.search),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            isDense: true,
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _PharmacyFilterChip(
                label: 'الكل',
                selected: _repFilter == 'all',
                onTap: () => setState(() => _repFilter = 'all'),
              ),
              const SizedBox(width: 8),
              _PharmacyFilterChip(
                label: 'متبقي بالصيدلية',
                selected: _repFilter == 'has_stock',
                onTap: () => setState(() => _repFilter = 'has_stock'),
              ),
              const SizedBox(width: 8),
              _PharmacyFilterChip(
                label: 'متبقي مالي',
                selected: _repFilter == 'unpaid',
                onTap: () => setState(() => _repFilter = 'unpaid'),
              ),
              const SizedBox(width: 8),
              _PharmacyFilterChip(
                label: 'قرب الانتهاء / منتهي',
                selected: _repFilter == 'expiring',
                onTap: () => setState(() => _repFilter = 'expiring'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (filtered.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.local_shipping_outlined,
                  size: 42,
                  color: _pharmacyAccent,
                ),
                const SizedBox(height: 8),
                const Text(
                  'لا توجد دفعات توزيع مطابقة',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                const Text(
                  'سجّل كل دفعة أدوية تنزّلها لصيدلية لمتابعة الكمية المباعة والمتبقي والمبالغ المحصّلة بدقة.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => _showRepDropDialog(
                    drugs: drugs,
                    previousDrops: repDrops,
                    pSettings: pSettings,
                  ),
                  style:
                      FilledButton.styleFrom(backgroundColor: _pharmacyAccent),
                  icon: const Icon(Icons.add),
                  label: const Text('تسجيل أول دفعة توزيع'),
                ),
              ],
            ),
          )
        else
          ...filtered.map((drop) {
            final expiringSoon = drop.isExpiringSoon(thresholdDays);
            final expiryAlert = drop.isExpired || expiringSoon;
            final borderColor = drop.isExpired
                ? AppColors.statusExpired
                : (drop.remainingBalance > 0 || expiringSoon
                    ? AppColors.statusWarning
                    : _pharmacyAccent);

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: borderColor.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              drop.pharmacyName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${drop.drugName} · ${drop.formattedDroppedAt}',
                              style: const TextStyle(
                                fontSize: 13,
                                color: _pharmacyAccent,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: (drop.isSoldOut
                                  ? AppColors.statusActive
                                  : _pharmacyAccent)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          drop.isSoldOut
                              ? 'تم البيع بالكامل'
                              : 'متبقي ${drop.remainingQty} عبوة',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: drop.isSoldOut
                                ? AppColors.statusActive
                                : _pharmacyAccent,
                          ),
                        ),
                      ),
                      PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'edit') {
                            _showRepDropDialog(
                              existing: drop,
                              drugs: drugs,
                              previousDrops: repDrops,
                              pSettings: pSettings,
                            );
                          } else if (value == 'collect') {
                            _showRepPaymentDialog(drop, pSettings);
                          } else if (value == 'whatsapp') {
                            _shareRepStatementWhatsApp(drop, pSettings);
                          } else if (value == 'delete') {
                            ref
                                .read(pharmacistWorkspaceProvider.notifier)
                                .deleteRepDrop(drop.id);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'collect',
                            child: Text('جرد وتحصيل مالي'),
                          ),
                          PopupMenuItem(
                            value: 'edit',
                            child: Text('تعديل البيانات'),
                          ),
                          PopupMenuItem(
                            value: 'whatsapp',
                            child: Text('إرسال كشف حساب واتساب'),
                          ),
                          PopupMenuItem(value: 'delete', child: Text('حذف')),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: drop.sellThroughPercent / 100.0,
                      minHeight: 6,
                      backgroundColor: Colors.grey.withValues(alpha: 0.18),
                      color: drop.isSoldOut
                          ? AppColors.statusActive
                          : _pharmacyAccent,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      Text(
                        'منزّل: ${drop.deliveredQty}${drop.bonusQty > 0 ? ' (+${drop.bonusQty} بونص)' : ''}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      Text(
                        'مباع: ${drop.soldQty} (${drop.sellThroughPercent}%)',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (drop.returnedQty > 0)
                        Text(
                          'مرتجع: ${drop.returnedQty}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                  if (drop.formattedExpiry != null ||
                      drop.batchNumber.isNotEmpty ||
                      drop.pharmacyPhone.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      [
                        if (drop.pharmacyPhone.isNotEmpty)
                          'هاتف: ${drop.pharmacyPhone}',
                        if (drop.batchNumber.isNotEmpty)
                          'تشغيلة: ${drop.batchNumber}',
                        if (drop.formattedExpiry != null)
                          drop.isExpired
                              ? 'منتهي الصلاحية (${drop.formattedExpiry})'
                              : 'انتهاء: ${drop.formattedExpiry}',
                      ].join(' · '),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: expiryAlert
                            ? (drop.isExpired
                                ? AppColors.statusExpired
                                : AppColors.statusWarning)
                            : AppColors.textSecondary,
                        fontWeight:
                            expiryAlert ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ],
                  if (drop.unitPrice > 0 || drop.paidAmount > 0) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: (drop.remainingBalance > 0
                                ? AppColors.statusWarning
                                : AppColors.statusActive)
                            .withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'المباع: ${_formatMoney(drop.soldValue)} $cur · المدفوع: ${_formatMoney(drop.paidAmount)} $cur',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          Text(
                            'الباقي: ${_formatMoney(drop.remainingBalance)} $cur',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: drop.remainingBalance > 0
                                  ? AppColors.statusWarning
                                  : AppColors.statusActive,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (drop.notes.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      drop.notes,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton.outlined(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'إنقاص مباع (-1)',
                            onPressed: drop.soldQty > 0
                                ? () => ref
                                    .read(pharmacistWorkspaceProvider.notifier)
                                    .adjustRepSold(drop, -1)
                                : null,
                            icon: const Icon(Icons.remove, size: 17),
                          ),
                          const SizedBox(width: 4),
                          IconButton.outlined(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'تسجيل بيع عبوة (+1)',
                            onPressed: drop.remainingQty > 0
                                ? () => ref
                                    .read(pharmacistWorkspaceProvider.notifier)
                                    .adjustRepSold(drop, 1)
                                : null,
                            icon: const Icon(Icons.add, size: 17),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: () =>
                                _showRepPaymentDialog(drop, pSettings),
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.payments_outlined, size: 16),
                            label: const Text('جرد وتحصيل'),
                          ),
                          const SizedBox(width: 6),
                          OutlinedButton.icon(
                            onPressed: () =>
                                _shareRepStatementWhatsApp(drop, pSettings),
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.share_outlined, size: 16),
                            label: const Text('واتساب'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}

class _PharmacyStatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData icon;

  const _PharmacyStatCard({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _PharmacyFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PharmacyFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: selected ? Colors.white : null,
        ),
      ),
      selected: selected,
      selectedColor: _pharmacyAccent,
      onSelected: (_) => onTap(),
    );
  }
}
