import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/providers/service_providers.dart';
import 'package:aheeapp/core/services/ai_assistant_service.dart';
import 'package:aheeapp/core/services/daily_brief_scheduler.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/workspaces/workspace_provider.dart';
import 'package:aheeapp/core/workspaces/workspace_registry.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:aheeapp/features/merchant/domain/entities/merchant_models.dart';
import 'package:aheeapp/features/merchant/presentation/providers/merchant_provider.dart';
import 'package:aheeapp/features/merchant/presentation/providers/merchant_settings_provider.dart';
import 'package:aheeapp/features/pharmacist/domain/entities/pharmacy_models.dart';
import 'package:aheeapp/features/pharmacist/presentation/providers/pharmacist_provider.dart';
import 'package:aheeapp/features/pharmacist/presentation/providers/pharmacist_settings_provider.dart';
import 'package:aheeapp/features/time_management/domain/entities/time_management_models.dart';
import 'package:aheeapp/features/time_management/presentation/providers/time_management_provider.dart';
import 'package:aheeapp/features/treatments/domain/entities/treatment.dart';
import 'package:aheeapp/features/wathaiqi/domain/entities/wathaiqi_document.dart';
import 'package:aheeapp/features/wathaiqi/presentation/providers/wathaiqi_provider.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_main_layout_screen.dart';

Future<void> showSmartDailyBriefSheet(
  BuildContext context, {
  AppWorkspace? scopeWorkspace,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _SmartDailyBriefSheet(scopeWorkspace: scopeWorkspace),
  );
}

class _SmartDailyBriefSheet extends ConsumerStatefulWidget {
  final AppWorkspace? scopeWorkspace;

  const _SmartDailyBriefSheet({this.scopeWorkspace});

  @override
  ConsumerState<_SmartDailyBriefSheet> createState() =>
      _SmartDailyBriefSheetState();
}

class _SmartDailyBriefSheetState extends ConsumerState<_SmartDailyBriefSheet> {
  bool _aiBusy = false;
  AiDailyBrief? _aiBrief;
  String? _aiError;
  late bool _onlyScopedWorkspace = widget.scopeWorkspace != null;

  Future<void> _runAiPrioritizer({
    required String userName,
    required List<Map<String, dynamic>> docsDue,
    required List<Map<String, dynamic>> pendingTasks,
    required List<Map<String, dynamic>> clinicAlerts,
    required List<Map<String, dynamic>> pharmacyAlerts,
    required List<Map<String, dynamic>> merchantAlerts,
  }) async {
    if (_aiBusy) return;
    setState(() {
      _aiBusy = true;
      _aiError = null;
    });
    try {
      final result =
          await ref.read(aiAssistantServiceProvider).generateDailyBrief(
                userName: userName,
                docsDue: docsDue,
                pendingTasks: pendingTasks,
                clinicAlerts: clinicAlerts,
                pharmacyAlerts: pharmacyAlerts,
                merchantAlerts: merchantAlerts,
              );
      if (mounted) {
        setState(() => _aiBrief = result);
      }
    } on AiAssistantException catch (e) {
      if (mounted) {
        setState(() => _aiError = e.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _aiError = 'تعذر ترتيب الأولويات بالذكاء الاصطناعي.');
      }
    } finally {
      if (mounted) {
        setState(() => _aiBusy = false);
      }
    }
  }

  void _jumpToWorkspace(AppWorkspace ws) {
    ref.read(activeWorkspaceProvider.notifier).setWorkspace(ws);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).asData?.value;
    final enabled = ref.watch(enabledWorkspacesProvider);
    final activeScope = _onlyScopedWorkspace ? widget.scopeWorkspace : null;
    final scopedDescriptor =
        activeScope != null ? WorkspaceRegistry.of(activeScope) : null;
    final accentColor = scopedDescriptor?.accentColor ?? AppColors.primary;

    bool includes(AppWorkspace ws) =>
        activeScope != null ? activeScope == ws : enabled.contains(ws);

    final wathaiqiDocs = includes(AppWorkspace.documents)
        ? (ref.watch(wathaiqiDocumentsProvider).asData?.value ??
            const <WathaiqiDocument>[])
        : const <WathaiqiDocument>[];
    final wathaiqiSettings = ref.watch(wathaiqiSettingsProvider);
    final clinicData =
        includes(AppWorkspace.doctor) ? ref.watch(dashboardProvider).asData?.value : null;
    final pharmacyData = includes(AppWorkspace.pharmacist)
        ? ref.watch(pharmacistWorkspaceProvider).asData?.value
        : null;
    final pSettings = ref.watch(pharmacistSettingsProvider);
    final merchantData = includes(AppWorkspace.merchant)
        ? ref.watch(merchantWorkspaceProvider).asData?.value
        : null;
    final mSettings = ref.watch(merchantSettingsProvider);
    final timeData = includes(AppWorkspace.timeManagement)
        ? ref.watch(timeManagementWorkspaceProvider).asData?.value
        : null;
    final briefAlarm = ref.watch(dailyBriefReminderProvider);

    final urgentDocs = includes(AppWorkspace.documents)
        ? wathaiqiDocs
            .where((d) =>
                d.statusWithThreshold(wathaiqiSettings.urgentThresholdDays) !=
                WathaiqiStatus.safe)
            .toList()
        : const <WathaiqiDocument>[];

    final pendingTasks = includes(AppWorkspace.timeManagement)
        ? (timeData?.tasks ?? const <TimeTaskItem>[])
            .where((t) => !t.isDone)
            .toList()
        : const <TimeTaskItem>[];

    final clinicEndingTreatments = includes(AppWorkspace.doctor) &&
            clinicData != null
        ? [...clinicData.expiredTreatments, ...clinicData.endingSoonTreatments]
        : const <Treatment>[];

    final pharmacyUrgentDrugs = includes(AppWorkspace.pharmacist) &&
            pharmacyData != null
        ? pharmacyData.drugs
            .where(
              (d) =>
                  d.isExpired ||
                  (d.daysRemaining >= 0 &&
                      d.daysRemaining <= pSettings.expiryAlertDays) ||
                  d.isLowStock,
            )
            .toList()
        : const <PharmacyDrugItem>[];

    final urgentRepDrops = includes(AppWorkspace.pharmacist) &&
            pharmacyData != null
        ? pharmacyData.repDrops
            .where(
              (r) =>
                  r.isExpired ||
                  r.isExpiringSoon(pSettings.expiryAlertDays) ||
                  r.remainingBalance > 0,
            )
            .toList()
        : const <RepStockDrop>[];

    final merchantLowStock = includes(AppWorkspace.merchant) &&
            merchantData != null
        ? merchantData.products.where((p) => p.isLowStock).toList()
        : const <MerchantProduct>[];

    final merchantDueParties = includes(AppWorkspace.merchant) &&
            merchantData != null
        ? merchantData.parties
            .where((p) =>
                p.balance > 0 && p.isDueSoon(mSettings.debtReminderDays))
            .toList()
        : const <MerchantParty>[];

    final docsPayload = urgentDocs
        .take(10)
        .map((d) => {
              'title': d.title,
              'daysRemaining': d.daysRemaining,
              'category': d.categoryDisplayLabel,
            })
        .toList();

    final tasksPayload = pendingTasks
        .take(10)
        .map((t) => {
              'title': t.title,
              'priority': t.priority.label,
              'scheduledTime': t.scheduledTime,
            })
        .toList();

    final clinicPayload = clinicEndingTreatments
        .take(10)
        .map((t) => {
              'treatmentName': t.name,
              'remainingDays': t.remainingDays,
            })
        .toList();

    final pharmacyPayload = [
      ...pharmacyUrgentDrugs.take(6).map((d) => {
            'name': d.tradeName,
            'stock': d.stockCount,
            'daysToExpiry': d.daysRemaining,
          }),
      ...urgentRepDrops.take(4).map((r) => {
            'name': '${r.pharmacyName} - ${r.drugName}',
            'stock': r.remainingQty,
            'remainingBalance': r.remainingBalance,
          }),
    ];

    final merchantPayload = [
      ...merchantLowStock.take(5).map((p) => {
            'type': 'low_stock',
            'name': p.name,
            'stockQty': p.stockQty,
          }),
      ...merchantDueParties.take(5).map((p) => {
            'type': p.partyType.id,
            'name': p.name,
            'balance': p.balance,
            'daysRemaining': p.dueDaysRemaining,
          }),
    ];

    final totalUrgentCount = urgentDocs.length +
        pendingTasks.length +
        clinicEndingTreatments.length +
        pharmacyUrgentDrugs.length +
        urgentRepDrops.length +
        merchantLowStock.length +
        merchantDueParties.length;

    final firstName =
        (user?.fullName ?? 'بك').trim().split(RegExp(r'\s+')).first;

    final maxPerCard = activeScope != null ? 8 : 3;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.55,
      maxChildSize: 0.95,
      builder: (context, scrollController) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Column(
              children: [
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        scopedDescriptor?.icon ?? Icons.today_rounded,
                        color: accentColor,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            scopedDescriptor != null
                                ? 'ملخص اليوم — ${scopedDescriptor.title}'
                                : 'ملخص يومك الذكي، $firstName',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            totalUrgentCount == 0
                                ? (scopedDescriptor != null
                                    ? 'كل بنود ${scopedDescriptor.shortTitle} هادئة ومنظمة اليوم ✓'
                                    : 'كل مساحاتك هادئة ومنظمة اليوم ✓')
                                : 'لديك $totalUrgentCount بند يتطلب انتباهك اليوم',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (widget.scopeWorkspace != null && enabled.length > 1)
                      ChoiceChip(
                        label: Text(
                          _onlyScopedWorkspace ? 'كل المساحات' : 'هذا القسم',
                          style: const TextStyle(fontSize: 11),
                        ),
                        selected: !_onlyScopedWorkspace,
                        onSelected: (_) => setState(() {
                          _onlyScopedWorkspace = !_onlyScopedWorkspace;
                          _aiBrief = null;
                          _aiError = null;
                        }),
                      ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.all(16),
              children: [
                if (totalUrgentCount > 0) ...[
                  FilledButton.icon(
                    onPressed: _aiBusy
                        ? null
                        : () => _runAiPrioritizer(
                              userName: firstName,
                              docsDue: docsPayload,
                              pendingTasks: tasksPayload,
                              clinicAlerts: clinicPayload,
                              pharmacyAlerts: pharmacyPayload,
                              merchantAlerts: merchantPayload,
                            ),
                    style: FilledButton.styleFrom(
                      backgroundColor: accentColor,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: _aiBusy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.auto_awesome_rounded, size: 19),
                    label: Text(
                      _aiBusy
                          ? 'جارٍ ترتيب الأولويات بالذكاء الاصطناعي...'
                          : _aiBrief == null
                              ? (scopedDescriptor != null
                                  ? 'رتّب أولويات ${scopedDescriptor.shortTitle} بالذكاء الاصطناعي (AI)'
                                  : 'رتّب أولويات يومي بالذكاء الاصطناعي (AI)')
                              : 'تحديث خطة اليوم (AI)',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                if (_aiError != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.statusExpired.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.statusExpired.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      _aiError!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.statusExpired,
                      ),
                    ),
                  ),

                if (_aiBrief != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.auto_awesome_rounded,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                _aiBrief!.headline,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ..._aiBrief!.topPriorities.asMap().entries.map((e) {
                          final idx = e.key + 1;
                          final item = e.value;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 11,
                                  backgroundColor: AppColors.primary,
                                  child: Text(
                                    '$idx',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${item.workspace.isNotEmpty ? '[${item.workspace}] ' : ''}${item.title}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                        ),
                                      ),
                                      if (item.reason.isNotEmpty)
                                        Text(
                                          item.reason,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                        if (_aiBrief!.focusTip.isNotEmpty) ...[
                          const Divider(height: 14),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.lightbulb_outline_rounded,
                                size: 17,
                                color: AppColors.statusActive,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  _aiBrief!.focusTip,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.statusActive,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),

                // Scoped or Unified Workspace Overview Cards
                if (includes(AppWorkspace.documents))
                  _BriefWorkspaceCard(
                    title: 'وثائقي والالتزامات',
                    icon: Icons.folder_special_outlined,
                    accentColor: wathaiqiPrimaryColor,
                    badge: urgentDocs.isEmpty
                        ? 'كل الوثائق سارية'
                        : '${urgentDocs.length} عاجل / منتهي',
                    items: urgentDocs
                        .take(maxPerCard)
                        .map((d) => '${d.title} (${d.daysRemainingArabicLabel})')
                        .toList(),
                    emptyText: 'لا توجد التزامات عاجلة اليوم.',
                    onOpen: () => _jumpToWorkspace(AppWorkspace.documents),
                  ),

                if (includes(AppWorkspace.doctor))
                  _BriefWorkspaceCard(
                    title: 'الدكتور والعيادة',
                    icon: Icons.medical_services_outlined,
                    accentColor: AppColors.primary,
                    badge: clinicEndingTreatments.isEmpty
                        ? '${clinicData?.activeTreatmentsCount ?? 0} علاج نشط'
                        : '${clinicEndingTreatments.length} علاج للمتابعة',
                    items: clinicEndingTreatments
                        .take(maxPerCard)
                        .map(
                          (t) =>
                              '${t.name} (${t.remainingDays <= 0 ? 'منتهي' : 'متبقي ${t.remainingDays}ي'})',
                        )
                        .toList(),
                    emptyText: 'لا توجد علاجات منتهية أو قريبة الانتهاء.',
                    onOpen: () => _jumpToWorkspace(AppWorkspace.doctor),
                  ),

                if (includes(AppWorkspace.pharmacist))
                  _BriefWorkspaceCard(
                    title: 'الصيدلي ومندوب التوزيع',
                    icon: Icons.local_pharmacy_outlined,
                    accentColor: const Color(0xFF0D9488),
                    badge: (pharmacyUrgentDrugs.isEmpty && urgentRepDrops.isEmpty)
                        ? 'المخزون والتوزيع مستقر'
                        : '${pharmacyUrgentDrugs.length + urgentRepDrops.length} تنبيه دوائي / توزيع',
                    items: [
                      ...pharmacyUrgentDrugs.take(activeScope != null ? 5 : 2).map((d) {
                        final reason = d.isExpired
                            ? 'منتهي الصلاحية'
                            : (d.daysRemaining >= 0 &&
                                    d.daysRemaining <= pSettings.expiryAlertDays)
                                ? 'ينتهي خلال ${d.daysRemaining}ي'
                                : 'مخزون منخفض (${d.stockCount})';
                        return '${d.tradeName} — $reason';
                      }),
                      ...urgentRepDrops.take(activeScope != null ? 5 : 2).map((r) {
                        final cur = pSettings.currencySymbol;
                        final detail = r.remainingBalance > 0
                            ? 'متبقي تحصيل ${r.remainingBalance.toStringAsFixed(0)} $cur'
                            : (r.isExpired
                                ? 'منتهي بالصيدلية'
                                : 'قرب الانتهاء (${r.daysToExpiry ?? 0}ي)');
                        return '${r.pharmacyName}: ${r.drugName} — $detail';
                      }),
                    ],
                    emptyText: 'المخزون وتواريخ الصلاحية وحسابات التوزيع بحالة ممتازة.',
                    onOpen: () => _jumpToWorkspace(AppWorkspace.pharmacist),
                  ),

                if (includes(AppWorkspace.merchant))
                  _BriefWorkspaceCard(
                    title: 'التاجر والمبيعات',
                    icon: Icons.storefront_rounded,
                    accentColor: merchantAccent,
                    badge: (merchantLowStock.isEmpty && merchantDueParties.isEmpty)
                        ? 'مبيعات اليوم: ${(merchantData?.todaySalesTotal ?? 0).toStringAsFixed(0)} ${mSettings.currencySymbol}'
                        : '${merchantLowStock.length + merchantDueParties.length} تنبيه مخزون / ديون',
                    items: [
                      ...merchantDueParties
                          .take(activeScope != null ? 5 : 2)
                          .map((p) {
                        final cur = mSettings.currencySymbol;
                        final dir = p.partyType == MerchantPartyType.customer
                            ? 'لنا عند ${p.name}'
                            : 'علينا لـ ${p.name}';
                        final d = p.dueDaysRemaining;
                        final when = d == null
                            ? ''
                            : d < 0
                                ? ' (متأخر ${-d}ي)'
                                : d == 0
                                    ? ' (مستحق اليوم)'
                                    : ' (بعد ${d}ي)';
                        return '$dir: ${p.balance.toStringAsFixed(0)} $cur$when';
                      }),
                      ...merchantLowStock
                          .take(activeScope != null ? 5 : 2)
                          .map(
                            (p) => p.isOutOfStock
                                ? '${p.name} — نفد من المخزون'
                                : '${p.name} — مخزون منخفض (${p.stockQty} ${p.unit})',
                          ),
                    ],
                    emptyText:
                        'المخزون والديون مستقرة اليوم · مبيعات اليوم: ${(merchantData?.todaySalesTotal ?? 0).toStringAsFixed(0)} ${mSettings.currencySymbol}.',
                    onOpen: () => _jumpToWorkspace(AppWorkspace.merchant),
                  ),

                if (includes(AppWorkspace.timeManagement))
                  _BriefWorkspaceCard(
                    title: 'إدارة الوقت والتركيز',
                    icon: Icons.timer_outlined,
                    accentColor: timeWorkspaceAccent,
                    badge:
                        '${pendingTasks.length} مهمة · ${timeData?.completedSessions ?? 0} جلسة',
                    items: pendingTasks
                        .take(maxPerCard)
                        .map((t) => '${t.title} (${t.scheduledTime})')
                        .toList(),
                    emptyText: 'أتممت مهامك اليومية! أضف هدفاً جديداً.',
                    onOpen: () => _jumpToWorkspace(AppWorkspace.timeManagement),
                  ),

                // Morning Daily Brief Auto-Reminder Setting
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Column(
                    children: [
                      SwitchListTile(
                        secondary: const Icon(
                          Icons.notifications_active_outlined,
                          color: AppColors.primary,
                        ),
                        title: const Text(
                          'إشعار صباحي تلقائي للملخص اليومي',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Text(
                          briefAlarm.enabled
                              ? 'يرن يومياً الساعة ${briefAlarm.formattedTime} ويفتح ملخص يومك'
                              : 'فعّله ليصلك ملخص أولوياتك كل صباح',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        value: briefAlarm.enabled,
                        onChanged: (v) => ref
                            .read(dailyBriefReminderProvider.notifier)
                            .setEnabled(v),
                      ),
                      if (briefAlarm.enabled)
                        ListTile(
                          dense: true,
                          leading: const Icon(Icons.access_time, size: 19),
                          title: Text(
                            'وقت الإشعار الصباحي: ${briefAlarm.formattedTime}',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                          trailing: const Text(
                            'تغيير',
                            style: TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          onTap: () async {
                            final t = await showTimePicker(
                              context: context,
                              initialTime: TimeOfDay(
                                hour: briefAlarm.hour,
                                minute: briefAlarm.minute,
                              ),
                            );
                            if (t != null) {
                              await ref
                                  .read(dailyBriefReminderProvider.notifier)
                                  .setTime(t);
                            }
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BriefWorkspaceCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color accentColor;
  final String badge;
  final List<String> items;
  final String emptyText;
  final VoidCallback onOpen;

  const _BriefWorkspaceCard({
    required this.title,
    required this.icon,
    required this.accentColor,
    required this.badge,
    required this.items,
    required this.emptyText,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accentColor.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: accentColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (items.isEmpty)
            Text(
              emptyText,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            )
          else
            ...items.map(
              (line) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.circle, size: 6, color: accentColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        line,
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 6),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: onOpen,
              style: TextButton.styleFrom(
                foregroundColor: accentColor,
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.open_in_new_rounded, size: 15),
              label: const Text('فتح المساحة', style: TextStyle(fontSize: 12)),
            ),
          ),
        ],
      ),
    );
  }
}
