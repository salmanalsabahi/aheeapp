import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/localization/app_strings.dart';
import 'package:aheeapp/core/services/home_widget_service.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/features/merchant/presentation/providers/merchant_provider.dart';
import 'package:aheeapp/features/merchant/presentation/providers/merchant_settings_provider.dart';
import 'package:aheeapp/features/time_management/presentation/providers/time_management_provider.dart';
import 'package:aheeapp/features/wathaiqi/presentation/providers/wathaiqi_provider.dart';

HomeWidgetSnapshot buildLiveHomeWidgetSnapshot(WidgetRef ref) {
  final mData = ref.read(merchantWorkspaceProvider).asData?.value;
  final mSettings = ref.read(merchantSettingsProvider);
  final tData = ref.read(timeManagementWorkspaceProvider).asData?.value;
  final docs = ref.read(wathaiqiDocumentsProvider).asData?.value ?? const [];
  final hide = ref.read(homeWidgetServiceProvider).isHideSalesEnabled;

  final salesVal = mData?.todaySalesTotal ?? 0;
  final salesStr =
      '${salesVal.toStringAsFixed(salesVal == salesVal.roundToDouble() ? 0 : 2)} ${mSettings.currencySymbol}';

  final pendingTasks = (tData?.tasks ?? const []).where((t) => !t.isDone).toList();
  final nextTaskStr = pendingTasks.isNotEmpty
      ? '${pendingTasks.first.scheduledTime} · ${pendingTasks.first.title}'
      : 'لا توجد مهام معلقة اليوم';

  final sortedDocs = [...docs]
    ..sort((a, b) => a.daysRemaining.compareTo(b.daysRemaining));
  final nearestDocStr = sortedDocs.isNotEmpty
      ? '${sortedDocs.first.title} · ${sortedDocs.first.daysRemainingArabicLabel}'
      : 'جميع الوثائق آمنة';

  final now = DateTime.now();
  final updated =
      '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

  return HomeWidgetSnapshot(
    todaySales: salesStr,
    nextTask: nextTaskStr,
    nearestDoc: nearestDocStr,
    updatedAt: updated,
    hideSalesAmount: hide,
  );
}

Future<void> showHomeWidgetPreviewSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => const _HomeWidgetPreviewSheet(),
  );
}

class _HomeWidgetPreviewSheet extends ConsumerStatefulWidget {
  const _HomeWidgetPreviewSheet();

  @override
  ConsumerState<_HomeWidgetPreviewSheet> createState() =>
      _HomeWidgetPreviewSheetState();
}

class _HomeWidgetPreviewSheetState
    extends ConsumerState<_HomeWidgetPreviewSheet> {
  bool _syncedNative = false;

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(appLocaleProvider);
    final svc = ref.watch(homeWidgetServiceProvider);
    final snap = buildLiveHomeWidgetSnapshot(ref);
    final hideSales = svc.isHideSalesEnabled;

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            AppStrings.tr(lang, 'home_widget'),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          const Text(
            'أضف ويدجت «مُنظّم» إلى شاشة هاتفك الرئيسية لمتابعة مبيعات اليوم والمهمة القادمة وأقرب وثيقة منتهية دون فتح التطبيق.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.widgets_rounded,
                        color: Color(0xFF38BDF8), size: 18),
                    const SizedBox(width: 6),
                    Text(
                      AppStrings.tr(lang, 'app_title'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'تحديث ${snap.updatedAt}',
                      style: const TextStyle(color: Colors.white60, fontSize: 11),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _WidgetRow(
                  icon: Icons.point_of_sale_rounded,
                  color: const Color(0xFFFBBF24),
                  label: AppStrings.tr(lang, 'today_sales'),
                  value: hideSales ? '•••••• (مخفي)' : snap.todaySales,
                ),
                const SizedBox(height: 8),
                _WidgetRow(
                  icon: Icons.task_alt_rounded,
                  color: const Color(0xFF818CF8),
                  label: AppStrings.tr(lang, 'next_task'),
                  value: snap.nextTask,
                ),
                const SizedBox(height: 8),
                _WidgetRow(
                  icon: Icons.verified_user_outlined,
                  color: const Color(0xFF34D399),
                  label: AppStrings.tr(lang, 'nearest_doc'),
                  value: snap.nearestDoc,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('إخفاء أرقام المبيعات على الشاشة الرئيسية'),
            subtitle: const Text(
              'لحماية خصوصية المتجر عند قفل الهاتف أو ظهوره للآخرين',
              style: TextStyle(fontSize: 11.5),
            ),
            value: hideSales,
            onChanged: (v) async {
              await svc.setHideSalesEnabled(v);
              final updated = buildLiveHomeWidgetSnapshot(ref);
              await svc.pushToNativeWidget(updated);
              if (!mounted) return;
              setState(() {});
            },
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: () async {
              final ok = await svc.pushToNativeWidget(snap);
              if (!mounted) return;
              setState(() => _syncedNative = ok);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    ok
                        ? '✓ تم تحديث ويدجت الشاشة الرئيسية بنجاح'
                        : 'تم حفظ بيانات الويدجت (أضف الويدجت من شاشة الهاتف الرئيسية)',
                  ),
                ),
              );
            },
            icon: Icon(
              _syncedNative ? Icons.check_circle_outline : Icons.sync_rounded,
              size: 18,
            ),
            label: const Text('تحديث ويدجت الشاشة الرئيسية الآن'),
          ),
        ],
      ),
    );
  }
}

class _WidgetRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;

  const _WidgetRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 8),
        Text(
          '$label:',
          style: const TextStyle(color: Colors.white70, fontSize: 11.5),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 12.5,
            ),
          ),
        ),
      ],
    );
  }
}
