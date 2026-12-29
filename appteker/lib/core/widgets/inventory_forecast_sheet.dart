import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/features/merchant/domain/entities/merchant_models.dart';
import 'package:aheeapp/features/merchant/presentation/providers/merchant_provider.dart';
import 'package:aheeapp/features/merchant/presentation/providers/merchant_settings_provider.dart';
import 'package:aheeapp/features/pharmacist/presentation/providers/pharmacist_provider.dart';

class StockForecastEntry {
  final String name;
  final String supplier;
  final int currentStock;
  final String unit;
  final int soldLast30Days;
  final double dailyVelocity;
  final int? daysUntilStockout;
  final int suggestedOrderQty;
  final double tiedCapital;
  final bool isDeadStock;

  const StockForecastEntry({
    required this.name,
    required this.supplier,
    required this.currentStock,
    required this.unit,
    required this.soldLast30Days,
    required this.dailyVelocity,
    this.daysUntilStockout,
    required this.suggestedOrderQty,
    this.tiedCapital = 0,
    this.isDeadStock = false,
  });
}

List<StockForecastEntry> computeMerchantForecast(MerchantWorkspaceData data) {
  final cutoff = DateTime.now().subtract(const Duration(days: 30));
  final soldByProductId = <String, int>{};
  final soldByName = <String, int>{};

  for (final inv in data.invoices) {
    if (inv.invoiceType != MerchantInvoiceType.sale) continue;
    if (inv.createdAt.isBefore(cutoff)) continue;
    for (final line in inv.items) {
      if (line.productId != null && line.productId!.isNotEmpty) {
        soldByProductId[line.productId!] =
            (soldByProductId[line.productId!] ?? 0) + line.qty;
      }
      final key = line.productName.trim().toLowerCase();
      if (key.isNotEmpty) {
        soldByName[key] = (soldByName[key] ?? 0) + line.qty;
      }
    }
  }

  final now = DateTime.now();
  final list = <StockForecastEntry>[];
  for (final p in data.products) {
    final sold = soldByProductId[p.id] ?? soldByName[p.name.trim().toLowerCase()] ?? 0;
    final velocity = sold / 30.0;
    final daysLeft = velocity > 0 ? (p.stockQty / velocity).floor() : null;
    final target14d = (velocity * 14).ceil();
    final minNeed = p.minStockAlert > target14d ? p.minStockAlert : target14d;
    final suggested = (minNeed - p.stockQty).clamp(0, 999999);
    final ageDays = now.difference(p.createdAt).inDays;
    final isDead = p.stockQty > 0 && sold == 0 && ageDays >= 14;

    list.add(
      StockForecastEntry(
        name: p.name,
        supplier: p.supplierName,
        currentStock: p.stockQty,
        unit: p.unit,
        soldLast30Days: sold,
        dailyVelocity: velocity,
        daysUntilStockout: daysLeft,
        suggestedOrderQty: suggested,
        tiedCapital: p.stockQty * p.costPrice,
        isDeadStock: isDead,
      ),
    );
  }

  list.sort((a, b) {
    final ad = a.daysUntilStockout ?? 9999;
    final bd = b.daysUntilStockout ?? 9999;
    return ad.compareTo(bd);
  });
  return list;
}

List<StockForecastEntry> computePharmacistForecast(
  PharmacistWorkspaceData data,
) {
  final cutoff = DateTime.now().subtract(const Duration(days: 30));
  final soldByName = <String, int>{};

  for (final disp in data.dispenses) {
    if (disp.dispensedAt.isBefore(cutoff)) continue;
    final key = disp.drugName.trim().toLowerCase();
    soldByName[key] = (soldByName[key] ?? 0) + 1;
  }
  for (final drop in data.repDrops) {
    if (drop.droppedAt.isBefore(cutoff)) continue;
    final key = drop.drugName.trim().toLowerCase();
    soldByName[key] = (soldByName[key] ?? 0) + drop.soldQty;
  }

  final list = <StockForecastEntry>[];
  for (final d in data.drugs) {
    final sold = soldByName[d.tradeName.trim().toLowerCase()] ?? 0;
    final velocity = sold / 30.0;
    final daysLeft = velocity > 0 ? (d.stockCount / velocity).floor() : null;
    final target14d = (velocity * 14).ceil();
    final minNeed = d.minStockAlert > target14d ? d.minStockAlert : target14d;
    final suggested = (minNeed - d.stockCount).clamp(0, 999999);
    final isDead = d.stockCount > 0 && sold == 0;

    list.add(
      StockForecastEntry(
        name: d.tradeName,
        supplier: d.supplier,
        currentStock: d.stockCount,
        unit: 'عبوة',
        soldLast30Days: sold,
        dailyVelocity: velocity,
        daysUntilStockout: daysLeft,
        suggestedOrderQty: suggested,
        isDeadStock: isDead,
      ),
    );
  }

  list.sort((a, b) {
    final ad = a.daysUntilStockout ?? 9999;
    final bd = b.daysUntilStockout ?? 9999;
    return ad.compareTo(bd);
  });
  return list;
}

Future<void> showInventoryForecastSheet(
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
        _InventoryForecastSheet(targetWorkspace: targetWorkspace),
  );
}

class _InventoryForecastSheet extends ConsumerWidget {
  final String targetWorkspace;

  const _InventoryForecastSheet({required this.targetWorkspace});

  bool get _isPharmacist => targetWorkspace == 'pharmacist';
  Color get _accent =>
      _isPharmacist ? const Color(0xFF0D9488) : merchantAccent;

  Future<void> _sendSupplierWhatsApp(
    List<StockForecastEntry> restockItems,
    String senderName,
  ) async {
    final lines = restockItems
        .map((e) =>
            '• ${e.name}: المطلوب ${e.suggestedOrderQty} ${e.unit} (المتوفر حالياً: ${e.currentStock})')
        .join('\n');
    final text = '''
طلب توريد بضاعة مقترح من $senderName:
$lines
يرجى تأكيد التوفر والأسعار.
''';
    final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text.trim())}');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mData = ref.watch(merchantWorkspaceProvider).asData?.value ??
        const MerchantWorkspaceData();
    final mSettings = ref.watch(merchantSettingsProvider);
    final pData = ref.watch(pharmacistWorkspaceProvider).asData?.value ??
        const PharmacistWorkspaceData();

    final entries = _isPharmacist
        ? computePharmacistForecast(pData)
        : computeMerchantForecast(mData);

    final urgent = entries
        .where(
          (e) =>
              e.suggestedOrderQty > 0 ||
              (e.daysUntilStockout != null && e.daysUntilStockout! <= 10),
        )
        .toList();
    final deadStock = entries.where((e) => e.isDeadStock).toList();
    final deadCapital =
        deadStock.fold<double>(0, (s, e) => s + e.tiedCapital);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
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
                  child: Icon(Icons.auto_graph_rounded, color: _accent),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'التنبؤ الذكي بنفاد المخزون والأصناف الراكدة',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'تحليل سرعة السحب خلال آخر 30 يوماً واقتراح كمية الطلب لـ 14 يوماً',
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
            Row(
              children: [
                Expanded(
                  child: _ForecastStat(
                    label: 'تحتاج إعادة تعبئة',
                    value: '${urgent.length} صنف',
                    color: urgent.isEmpty
                        ? AppColors.statusActive
                        : AppColors.statusWarning,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ForecastStat(
                    label: 'أصناف راكدة',
                    value: _isPharmacist
                        ? '${deadStock.length} صنف'
                        : '${deadStock.length} (${deadCapital.toStringAsFixed(0)} ${mSettings.currencySymbol})',
                    color: deadStock.isEmpty
                        ? AppColors.statusActive
                        : AppColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 340),
              child: entries.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'أضف أصنافاً للمخزون وسجّل مبيعات أو صرفاً لتفعيل التوقعات الذكية.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    )
                  : ListView(
                      shrinkWrap: true,
                      children: [
                        if (urgent.isNotEmpty) ...[
                          const Text(
                            'أولويات الطلب قبل النفاد:',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ...urgent.map((e) {
                            final daysTxt = e.daysUntilStockout == null
                                ? 'تحت الحد الأدنى'
                                : (e.daysUntilStockout == 0
                                    ? 'نفد الآن!'
                                    : 'يكفي ~${e.daysUntilStockout} يوم');
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                dense: true,
                                leading: CircleAvatar(
                                  backgroundColor: AppColors.statusWarning
                                      .withValues(alpha: 0.14),
                                  child: const Icon(
                                    Icons.trending_down_rounded,
                                    color: AppColors.statusWarning,
                                  ),
                                ),
                                title: Text(
                                  e.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                subtitle: Text(
                                  'متوفر: ${e.currentStock} · مباع/30 يوم: ${e.soldLast30Days} · $daysTxt',
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                trailing: e.suggestedOrderQty > 0
                                    ? Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _accent.withValues(alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          'اطلب +${e.suggestedOrderQty}',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.bold,
                                            color: _accent,
                                          ),
                                        ),
                                      )
                                    : null,
                              ),
                            );
                          }),
                        ],
                        if (deadStock.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          const Text(
                            'أصناف بطيئة الحركة / راكدة (تحتاج عرضاً ترويجياً):',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ...deadStock.take(8).map(
                                (e) => Card(
                                  margin: const EdgeInsets.only(bottom: 6),
                                  child: ListTile(
                                    dense: true,
                                    leading: const Icon(
                                      Icons.hourglass_empty_rounded,
                                      color: AppColors.textSecondary,
                                    ),
                                    title: Text(e.name),
                                    subtitle: Text(
                                      'المخزون: ${e.currentStock} ${e.unit} · 0 مبيعات آخر 30 يوم',
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
                                  ),
                                ),
                              ),
                        ],
                        if (urgent.isEmpty && deadStock.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(20),
                            child: Text(
                              'ممتاز! جميع الأصناف في مستويات آمنة وتتحرك بانتظام.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.statusActive,
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
            if (urgent.any((e) => e.suggestedOrderQty > 0)) ...[
              const SizedBox(height: 10),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () => _sendSupplierWhatsApp(
                  urgent.where((e) => e.suggestedOrderQty > 0).toList(),
                  _isPharmacist ? 'الصيدلية' : mSettings.storeName,
                ),
                icon: const Icon(Icons.share_rounded),
                label: const Text('إرسال قائمة الطلب للمورد عبر واتساب'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ForecastStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _ForecastStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13.5,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
