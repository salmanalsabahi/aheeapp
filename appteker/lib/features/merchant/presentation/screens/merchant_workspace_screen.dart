import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import 'package:aheeapp/core/constants/notification_sounds.dart';
import 'package:aheeapp/core/localization/app_strings.dart';
import 'package:aheeapp/core/providers/team_sync_provider.dart';
import 'package:aheeapp/core/providers/theme_provider.dart';
import 'package:aheeapp/core/services/ai_assistant_service.dart';
import 'package:aheeapp/core/services/currency_converter.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/core/widgets/app_user_guide_screen.dart';
import 'package:aheeapp/core/widgets/brand_logo_picker.dart';
import 'package:aheeapp/core/widgets/exit_confirmation_dialog.dart';
import 'package:aheeapp/core/widgets/home_widget_preview_sheet.dart';
import 'package:aheeapp/core/widgets/inventory_forecast_sheet.dart';
import 'package:aheeapp/core/widgets/supplier_invoice_scanner_sheet.dart';
import 'package:aheeapp/core/workspaces/workspace_manager_sheet.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/merchant/data/merchant_pdf_exporter.dart';
import 'package:aheeapp/features/merchant/domain/entities/merchant_models.dart';
import 'package:aheeapp/features/merchant/presentation/providers/merchant_provider.dart';
import 'package:aheeapp/features/merchant/presentation/providers/merchant_settings_provider.dart';
import 'package:aheeapp/features/merchant/presentation/widgets/merchant_dialogs.dart';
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
    extends ConsumerState<MerchantWorkspaceScreen> {
  int _selectedTabIndex = 0;

  String _invoiceFilter = 'all'; // all | sale | purchase | credit
  String _stockQuery = '';
  String _stockFilter = 'all'; // all | low | out
  String _debtFilter = 'all'; // all | customer | supplier | due

  String _fmtMoney(double value, String symbol) {
    final clean = value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2);
    return '$clean $symbol';
  }

  String _fmtDate(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  Future<AiBarcodeResult?> _pickAndScanBarcode() =>
      scanMerchantBarcodeImage(context, ref);

  // --- Dialogs ---

  Future<void> _showProductDialog({
    MerchantProduct? existing,
    String initialBarcode = '',
    required int defaultMinStock,
  }) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => MerchantProductDialog(
        existing: existing,
        initialBarcode: initialBarcode,
        defaultMinStock: defaultMinStock,
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حفظ الصنف في المخزون.')),
      );
    }
  }

  Future<void> _showPartyDialog({
    MerchantParty? existing,
    MerchantPartyType initialType = MerchantPartyType.customer,
  }) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => MerchantPartyDialog(
        existing: existing,
        initialType: initialType,
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حفظ بيانات الحساب.')),
      );
    }
  }

  Future<void> _showPartyPaymentDialog(
    MerchantParty party,
    String symbol,
  ) async {
    final paid = await showDialog<double>(
      context: context,
      builder: (_) => MerchantPartyPaymentDialog(
        party: party,
        symbol: symbol,
      ),
    );
    if (paid != null && paid > 0 && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم تسجيل دفعة ${_fmtMoney(paid, symbol)}.')),
      );
    }
  }

  Future<void> _showInvoiceDialog({
    required MerchantInvoiceType invoiceType,
    required List<MerchantProduct> products,
    required List<MerchantParty> parties,
    required String symbol,
  }) async {
    final total = await showDialog<double>(
      context: context,
      builder: (_) => MerchantInvoiceDialog(
        invoiceType: invoiceType,
        products: products,
        parties: parties,
        symbol: symbol,
      ),
    );
    if (total != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تم حفظ ${invoiceType.label} (${_fmtMoney(total, symbol)}) وتحديث المخزون.',
          ),
        ),
      );
    }
  }

  Future<void> _showExpenseDialog() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => const MerchantExpenseDialog(),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم تسجيل المصروف.')),
      );
    }
  }

  Future<void> _showStoreInfoDialog(MerchantSettings current) async {
    await showDialog<bool>(
      context: context,
      builder: (_) => MerchantStoreInfoDialog(current: current),
    );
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
    final teamState = ref.watch(teamSyncProvider);
    final isCashier = teamState.isCashier;
    final symbol = settings.currencySymbol;

    final tabDefs = <({String label, IconData icon, Widget body})>[
      (
        label: 'البيع والفواتير',
        icon: Icons.point_of_sale_rounded,
        body: _buildSalesTab(theme, data, settings, symbol, isCashier: isCashier),
      ),
      (
        label: 'المخزون',
        icon: Icons.inventory_2_outlined,
        body: _buildInventoryTab(theme, data, settings, symbol, isCashier: isCashier),
      ),
      if (!isCashier)
        (
          label: 'الديون (لنا/علينا)',
          icon: Icons.account_balance_wallet_outlined,
          body: _buildDebtsTab(theme, data, settings, symbol),
        ),
      if (!isCashier)
        (
          label: 'التقارير والإعدادات',
          icon: Icons.analytics_outlined,
          body: _buildReportsAndSettingsTab(theme, data, settings, symbol),
        ),
    ];

    final activeIdx = _selectedTabIndex.clamp(0, tabDefs.length - 1);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop) await showExitConfirmationDialog(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              const Text('التاجر والمبيعات'),
              if (isCashier) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: merchantAccent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'صلاحية كاشير',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: merchantAccent,
                    ),
                  ),
                ),
              ],
            ],
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(48),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: List.generate(tabDefs.length, (i) {
                  final tab = tabDefs[i];
                  final selected = i == activeIdx;
                  return Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setState(() => _selectedTabIndex = i),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? merchantAccent
                              : merchantAccent.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              tab.icon,
                              size: 16,
                              color: selected ? Colors.white : merchantAccent,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              tab.label,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: selected ? Colors.white : merchantAccent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
        body: IndexedStack(
          index: activeIdx,
          children: tabDefs.map((t) => t.body).toList(),
        ),
      ),
    );
  }

  // --- Tab 1: Sales & Invoices ---
  Widget _buildSalesTab(
    ThemeData theme,
    MerchantWorkspaceData data,
    MerchantSettings settings,
    String symbol, {
    bool isCashier = false,
  }) {
    final filteredInvoices = data.invoices.where((i) {
      if (isCashier && i.invoiceType != MerchantInvoiceType.sale) {
        return false;
      }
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
            if (!isCashier) ...[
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
          ],
        ),
        if (!isCashier) ...[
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
        ],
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
            if (!isCashier) ...[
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
          ],
        ),
        if (!isCashier) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: BorderSide(color: AppColors.primary.withValues(alpha: 0.45)),
              padding: const EdgeInsets.symmetric(vertical: 10),
            ),
            onPressed: () => showSupplierInvoiceScannerSheet(
              context,
              targetWorkspace: 'merchant',
            ),
            icon: const Icon(Icons.document_scanner_rounded, size: 18),
            label: const Text('مسح فاتورة مورد بالكاميرا (AI OCR) وتوريد الأصناف'),
          ),
        ],
        const SizedBox(height: 14),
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
                      tooltip: 'تصدير فاتورة PDF بشعار المتجر',
                      icon: const Icon(Icons.picture_as_pdf_outlined,
                          size: 20, color: merchantAccent),
                      onPressed: () => exportAndShareMerchantInvoicePdf(
                        context: context,
                        invoice: inv,
                        settings: settings,
                      ),
                    ),
                    IconButton(
                      tooltip: 'مشاركة عبر واتساب',
                      icon: const Icon(Icons.share_outlined, size: 20),
                      onPressed: () => _shareInvoiceWhatsApp(inv, settings),
                    ),
                    if (!isCashier)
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
    String symbol, {
    bool isCashier = false,
  }) {
    final q = _stockQuery.trim().toLowerCase();
    final filtered = data.products.where((p) {
      final matchesQ = q.isEmpty ||
          p.name.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q) ||
          p.supplierName.toLowerCase().contains(q) ||
          p.barcode.toLowerCase().contains(q);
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
                  suffixIcon: IconButton(
                    tooltip: 'بحث بالباركود عبر الكاميرا (AI)',
                    icon: const Icon(Icons.qr_code_scanner_rounded,
                        color: merchantAccent),
                    onPressed: () async {
                      final res = await _pickAndScanBarcode();
                      if (res == null || !mounted) return;
                      if (res.barcode.isNotEmpty) {
                        final found = data.products.any(
                          (p) => p.barcode == res.barcode,
                        );
                        setState(() => _stockQuery = res.barcode);
                        if (!found && mounted) {
                          await _showProductDialog(
                            initialBarcode: res.barcode,
                            defaultMinStock: settings.defaultMinStockAlert,
                          );
                        }
                      }
                    },
                  ),
                  hintText: 'بحث بالاسم أو الباركود أو المورد...',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (!isCashier)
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
        if (!isCashier) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => showSupplierInvoiceScannerSheet(
                    context,
                    targetWorkspace: 'merchant',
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
                    targetWorkspace: 'merchant',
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
        ],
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
                      '${isCashier ? '' : 'شراء: ${_fmtMoney(p.costPrice, symbol)} · '}بيع: ${_fmtMoney(p.sellPrice, symbol)}'
                      '${p.wholesalePrice > 0 ? ' · جملة: ${_fmtMoney(p.wholesalePrice, symbol)}' : ''}'
                      '${p.barcode.isNotEmpty ? ' · باركود: ${p.barcode}' : ''}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        if (!isCashier)
                          Text(
                            'الربح/وحدة: ${_fmtMoney(p.unitProfit, symbol)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.statusActive,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        const Spacer(),
                        if (!isCashier) ...[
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

        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: merchantAccent.withValues(alpha: 0.14),
              child: const Icon(Icons.auto_graph_rounded, color: merchantAccent),
            ),
            title: const Text(
              'التنبؤ بنفاد المخزون والأصناف الراكدة',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: const Text(
              'تحليل سرعة السحب واقتراح كمية الطلب لمدة 14 يوماً',
              style: TextStyle(fontSize: 12),
            ),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => showInventoryForecastSheet(
              context,
              targetWorkspace: 'merchant',
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Divider(),
        const SizedBox(height: 14),

        const SettingsSectionTitle('إعدادات المتجر والشعار والعملة'),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: BrandLogoAvatar(
              logoBase64: settings.storeLogoBase64,
              fallbackIcon: Icons.storefront,
              accentColor: merchantAccent,
              size: 44,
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
        ListTile(
          leading: const Icon(Icons.calculate_outlined, color: merchantAccent),
          title: const Text('محول العملات الذكي وتحويل الأسعار'),
          subtitle: const Text('حساب فوري وتحويل تلقائي لأسعار المتجر بين العملات'),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          onTap: () => showCurrencyConverterSheet(
            context,
            ref,
            currentCurrency: settings.currency,
            onSwitchStoreCurrency: (targetCode, factor) async {
              final mNotifier = ref.read(merchantWorkspaceProvider.notifier);
              for (final p in data.products) {
                await mNotifier.upsertProduct(
                  p.copyWith(
                    costPrice: double.parse((p.costPrice * factor).toStringAsFixed(2)),
                    sellPrice: double.parse((p.sellPrice * factor).toStringAsFixed(2)),
                    wholesalePrice:
                        double.parse((p.wholesalePrice * factor).toStringAsFixed(2)),
                    updatedAt: DateTime.now(),
                  ),
                );
              }
              await notifier.setCurrency(targetCode);
            },
          ),
        ),
        ListTile(
          leading: const Icon(Icons.translate_rounded, color: merchantAccent),
          title: const Text('لغة التطبيق'),
          trailing: DropdownButton<AppLanguage>(
            value: ref.watch(appLocaleProvider),
            items: AppLanguage.values
                .map((l) => DropdownMenuItem(value: l, child: Text(l.nativeLabel)))
                .toList(),
            onChanged: (lang) {
              if (lang != null) {
                ref.read(appLocaleProvider.notifier).setLanguage(lang);
              }
            },
          ),
        ),
        ListTile(
          leading: const Icon(Icons.widgets_outlined, color: merchantAccent),
          title: const Text('ويدجت الشاشة الرئيسية'),
          subtitle: const Text('متابعة المبيعات والمهام والوثائق من خارج التطبيق'),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          onTap: () => showHomeWidgetPreviewSheet(context),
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
