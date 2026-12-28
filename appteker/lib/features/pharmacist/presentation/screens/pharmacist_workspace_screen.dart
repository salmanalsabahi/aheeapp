import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/widgets/exit_confirmation_dialog.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';

const Color _pharmacyAccent = Color(0xFF0D9488);

class PharmacyDrugItem {
  final String id;
  final String tradeName;
  final String genericName;
  final String batchNumber;
  final int stockCount;
  final int minStockAlert;
  final DateTime expiryDate;
  final bool requiresPrescription;
  final String supplier;

  const PharmacyDrugItem({
    required this.id,
    required this.tradeName,
    required this.genericName,
    required this.batchNumber,
    required this.stockCount,
    required this.minStockAlert,
    required this.expiryDate,
    required this.requiresPrescription,
    required this.supplier,
  });

  int get daysRemaining {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final exp = DateTime(expiryDate.year, expiryDate.month, expiryDate.day);
    return exp.difference(today).inDays;
  }

  bool get isExpired => daysRemaining < 0;
  bool get isExpiringSoon => daysRemaining >= 0 && daysRemaining <= 30;
  bool get isLowStock => stockCount <= minStockAlert;

  String get formattedExpiry =>
      '${expiryDate.year}-${expiryDate.month.toString().padLeft(2, '0')}-${expiryDate.day.toString().padLeft(2, '0')}';

  PharmacyDrugItem copyWith({
    String? tradeName,
    String? genericName,
    String? batchNumber,
    int? stockCount,
    int? minStockAlert,
    DateTime? expiryDate,
    bool? requiresPrescription,
    String? supplier,
  }) {
    return PharmacyDrugItem(
      id: id,
      tradeName: tradeName ?? this.tradeName,
      genericName: genericName ?? this.genericName,
      batchNumber: batchNumber ?? this.batchNumber,
      stockCount: stockCount ?? this.stockCount,
      minStockAlert: minStockAlert ?? this.minStockAlert,
      expiryDate: expiryDate ?? this.expiryDate,
      requiresPrescription: requiresPrescription ?? this.requiresPrescription,
      supplier: supplier ?? this.supplier,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'tradeName': tradeName,
        'genericName': genericName,
        'batchNumber': batchNumber,
        'stockCount': stockCount,
        'minStockAlert': minStockAlert,
        'expiryDate': expiryDate.toIso8601String(),
        'requiresPrescription': requiresPrescription,
        'supplier': supplier,
      };

  factory PharmacyDrugItem.fromJson(Map<String, dynamic> json) {
    return PharmacyDrugItem(
      id: json['id'] as String? ?? const Uuid().v4(),
      tradeName: json['tradeName'] as String? ?? '',
      genericName: json['genericName'] as String? ?? '',
      batchNumber: json['batchNumber'] as String? ?? '',
      stockCount: (json['stockCount'] as num?)?.toInt() ?? 0,
      minStockAlert: (json['minStockAlert'] as num?)?.toInt() ?? 5,
      expiryDate: DateTime.tryParse(json['expiryDate'] as String? ?? '') ??
          DateTime.now().add(const Duration(days: 180)),
      requiresPrescription: json['requiresPrescription'] as bool? ?? false,
      supplier: json['supplier'] as String? ?? '',
    );
  }
}

class DispenseRecord {
  final String id;
  final String patientName;
  final String drugName;
  final String dosageInstruction;
  final int durationDays;
  final DateTime dispensedAt;

  const DispenseRecord({
    required this.id,
    required this.patientName,
    required this.drugName,
    required this.dosageInstruction,
    required this.durationDays,
    required this.dispensedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'patientName': patientName,
        'drugName': drugName,
        'dosageInstruction': dosageInstruction,
        'durationDays': durationDays,
        'dispensedAt': dispensedAt.toIso8601String(),
      };

  factory DispenseRecord.fromJson(Map<String, dynamic> json) {
    return DispenseRecord(
      id: json['id'] as String? ?? const Uuid().v4(),
      patientName: json['patientName'] as String? ?? '',
      drugName: json['drugName'] as String? ?? '',
      dosageInstruction: json['dosageInstruction'] as String? ?? '',
      durationDays: (json['durationDays'] as num?)?.toInt() ?? 7,
      dispensedAt: DateTime.tryParse(json['dispensedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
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

  int _tabIndex = 0; // 0: Inventory, 1: Dispensing
  String _search = '';
  String _filter = 'all'; // all | expiring | low | rx

  List<PharmacyDrugItem> _drugs = [];
  List<DispenseRecord> _dispenses = [];

  String _storageKey(String? userId) => 'pharmacist_v1_${userId ?? 'default'}';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _loadData() {
    final user = ref.read(authProvider).asData?.value;
    final prefs = ref.read(sharedPreferencesProvider);
    final raw = prefs.getString(_storageKey(user?.id));
    if (raw == null || raw.isEmpty) {
      setState(() {
        _drugs = [];
        _dispenses = [];
      });
      return;
    }

    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final drugs = (decoded['drugs'] as List<dynamic>? ?? [])
          .map((e) => PharmacyDrugItem.fromJson(e as Map<String, dynamic>))
          .toList();
      final dispenses = (decoded['dispenses'] as List<dynamic>? ?? [])
          .map((e) => DispenseRecord.fromJson(e as Map<String, dynamic>))
          .toList();
      drugs.sort((a, b) => a.daysRemaining.compareTo(b.daysRemaining));
      setState(() {
        _drugs = drugs;
        _dispenses = dispenses;
      });
    } catch (_) {
      setState(() {
        _drugs = [];
        _dispenses = [];
      });
    }
  }

  Future<void> _saveData() async {
    final user = ref.read(authProvider).asData?.value;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(
      _storageKey(user?.id),
      jsonEncode({
        'drugs': _drugs.map((d) => d.toJson()).toList(),
        'dispenses': _dispenses.map((d) => d.toJson()).toList(),
      }),
    );
  }

  Future<void> _showDrugDialog({PharmacyDrugItem? existing}) async {
    final tradeCtrl = TextEditingController(text: existing?.tradeName ?? '');
    final genericCtrl =
        TextEditingController(text: existing?.genericName ?? '');
    final batchCtrl = TextEditingController(text: existing?.batchNumber ?? '');
    final stockCtrl =
        TextEditingController(text: '${existing?.stockCount ?? 20}');
    final minCtrl =
        TextEditingController(text: '${existing?.minStockAlert ?? 5}');
    final supplierCtrl = TextEditingController(text: existing?.supplier ?? '');
    DateTime expiry =
        existing?.expiryDate ?? DateTime.now().add(const Duration(days: 180));
    bool requiresRx = existing?.requiresPrescription ?? false;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final expStr =
                '${expiry.year}-${expiry.month.toString().padLeft(2, '0')}-${expiry.day.toString().padLeft(2, '0')}';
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
        minStockAlert: int.tryParse(minCtrl.text.trim()) ?? 5,
        expiryDate: expiry,
        requiresPrescription: requiresRx,
        supplier: supplierCtrl.text.trim(),
      );
      setState(() {
        if (existing != null) {
          _drugs = _drugs.map((d) => d.id == existing.id ? item : d).toList();
        } else {
          _drugs = [item, ..._drugs];
        }
        _drugs.sort((a, b) => a.daysRemaining.compareTo(b.daysRemaining));
      });
      await _saveData();
    }

    tradeCtrl.dispose();
    genericCtrl.dispose();
    batchCtrl.dispose();
    stockCtrl.dispose();
    minCtrl.dispose();
    supplierCtrl.dispose();
  }

  Future<void> _showDispenseDialog() async {
    final patientCtrl = TextEditingController();
    final drugCtrl = TextEditingController(
      text: _drugs.isNotEmpty ? _drugs.first.tradeName : '',
    );
    final dosageCtrl = TextEditingController(text: 'قرص كل 8 ساعات بعد الأكل');
    final daysCtrl = TextEditingController(text: '7');
    bool deductFromStock = _drugs.isNotEmpty;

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
                    if (_drugs.isNotEmpty) ...[
                      DropdownButtonFormField<String>(
                        initialValue: _drugs.first.tradeName,
                        decoration: InputDecoration(
                          labelText: 'اختيار من المخزون',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        items: _drugs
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
                    if (_drugs.isNotEmpty) ...[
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

      setState(() {
        _dispenses = [record, ..._dispenses];
        if (deductFromStock) {
          _drugs = _drugs.map((d) {
            if (d.tradeName == drugName && d.stockCount > 0) {
              return d.copyWith(stockCount: d.stockCount - 1);
            }
            return d;
          }).toList();
        }
      });
      await _saveData();
    }

    patientCtrl.dispose();
    drugCtrl.dispose();
    dosageCtrl.dispose();
    daysCtrl.dispose();
  }

  Future<void> _shareDispenseWhatsApp(DispenseRecord record) async {
    final msg = 'تعليمات صرف الدواء — الصيدلي\n'
        'المريض: ${record.patientName}\n'
        'الدواء: ${record.drugName}\n'
        'الجرعة: ${record.dosageInstruction}\n'
        'المدة: ${record.durationDays} أيام\n'
        'مع تمنياتنا بالشفاء العاجل.';
    final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(msg)}');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final expiringCount =
        _drugs.where((d) => d.isExpired || d.isExpiringSoon).length;
    final lowStockCount = _drugs.where((d) => d.isLowStock).length;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop) await showExitConfirmationDialog(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_tabIndex == 0
              ? 'الصيدلي — المخزون والصلاحية'
              : 'الصيدلي — سجل الصرف والجرعات'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(left: 10),
              child: FilledButton.icon(
                onPressed:
                    _tabIndex == 0 ? () => _showDrugDialog() : _showDispenseDialog,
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
                  _tabIndex == 0 ? 'إضافة دواء' : 'صرف وصفة',
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
        body: _tabIndex == 0
            ? _buildInventoryBody(expiringCount, lowStockCount)
            : _buildDispenseBody(),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _tabIndex,
          onTap: (idx) => setState(() => _tabIndex = idx),
          selectedItemColor: _pharmacyAccent,
          unselectedItemColor: AppColors.textSecondary,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.inventory_2_outlined),
              activeIcon: Icon(Icons.inventory_2_rounded),
              label: 'المخزون والصلاحية',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.receipt_long_outlined),
              activeIcon: Icon(Icons.receipt_long_rounded),
              label: 'صرف الجرعات',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInventoryBody(int expiringCount, int lowStockCount) {
    final theme = Theme.of(context);
    final q = _search.trim().toLowerCase();
    final filtered = _drugs.where((d) {
      if (_filter == 'expiring' && !(d.isExpired || d.isExpiringSoon)) {
        return false;
      }
      if (_filter == 'low' && !d.isLowStock) return false;
      if (_filter == 'rx' && !d.requiresPrescription) return false;
      if (q.isNotEmpty) {
        return d.tradeName.toLowerCase().contains(q) ||
            d.genericName.toLowerCase().contains(q) ||
            d.batchNumber.toLowerCase().contains(q);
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
                value: '${_drugs.length}',
                color: _pharmacyAccent,
                icon: Icons.medication_outlined,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PharmacyStatCard(
                label: 'قريبة الانتهاء / منتهية',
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
            hintText: 'ابحث بالاسم التجاري أو المادة الفعالة أو التشغيلة...',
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
                  onPressed: () => _showDrugDialog(),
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
            final statusColor = drug.isExpired
                ? AppColors.statusExpired
                : (drug.isExpiringSoon || drug.isLowStock
                    ? AppColors.statusWarning
                    : AppColors.statusActive);
            final statusText = drug.isExpired
                ? 'منتهي الصلاحية'
                : (drug.isExpiringSoon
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
                            _showDrugDialog(existing: drug);
                          } else if (value == 'delete') {
                            setState(() {
                              _drugs = _drugs
                                  .where((d) => d.id != drug.id)
                                  .toList();
                            });
                            _saveData();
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
                                ? () {
                                    setState(() {
                                      _drugs = _drugs
                                          .map((d) => d.id == drug.id
                                              ? d.copyWith(
                                                  stockCount: d.stockCount - 1)
                                              : d)
                                          .toList();
                                    });
                                    _saveData();
                                  }
                                : null,
                            icon: const Icon(Icons.remove, size: 18),
                          ),
                          const SizedBox(width: 6),
                          IconButton.outlined(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'توريد عبوة (+1)',
                            onPressed: () {
                              setState(() {
                                _drugs = _drugs
                                    .map((d) => d.id == drug.id
                                        ? d.copyWith(
                                            stockCount: d.stockCount + 1)
                                        : d)
                                    .toList();
                              });
                              _saveData();
                            },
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

  Widget _buildDispenseBody() {
    final theme = Theme.of(context);
    if (_dispenses.isEmpty) {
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
                onPressed: _showDispenseDialog,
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
      itemCount: _dispenses.length,
      itemBuilder: (context, index) {
        final record = _dispenses[index];
        final dateStr =
            '${record.dispensedAt.year}-${record.dispensedAt.month.toString().padLeft(2, '0')}-${record.dispensedAt.day.toString().padLeft(2, '0')}';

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
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _shareDispenseWhatsApp(record),
                    icon: const Icon(Icons.share_outlined, size: 16),
                    label: const Text('إرسال للمريض (واتساب)'),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'حذف السجل',
                    onPressed: () {
                      setState(() {
                        _dispenses =
                            _dispenses.where((r) => r.id != record.id).toList();
                      });
                      _saveData();
                    },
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
