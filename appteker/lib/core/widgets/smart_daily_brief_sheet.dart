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
import 'package:aheeapp/features/pharmacist/domain/entities/pharmacy_models.dart';
import 'package:aheeapp/features/pharmacist/presentation/providers/pharmacist_provider.dart';
import 'package:aheeapp/features/time_management/domain/entities/time_management_models.dart';
import 'package:aheeapp/features/time_management/presentation/providers/time_management_provider.dart';
import 'package:aheeapp/features/treatments/domain/entities/treatment.dart';
import 'package:aheeapp/features/wathaiqi/domain/entities/wathaiqi_document.dart';
import 'package:aheeapp/features/wathaiqi/presentation/providers/wathaiqi_provider.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_main_layout_screen.dart';

Future<void> showSmartDailyBriefSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => const _SmartDailyBriefSheet(),
  );
}

class _SmartDailyBriefSheet extends ConsumerStatefulWidget {
  const _SmartDailyBriefSheet();

  @override
  ConsumerState<_SmartDailyBriefSheet> createState() =>
      _SmartDailyBriefSheetState();
}

class _SmartDailyBriefSheetState extends ConsumerState<_SmartDailyBriefSheet> {
  bool _aiBusy = false;
  AiDailyBrief? _aiBrief;
  String? _aiError;

  Future<void> _runAiPrioritizer({
    required String userName,
    required List<Map<String, dynamic>> docsDue,
    required List<Map<String, dynamic>> pendingTasks,
    required List<Map<String, dynamic>> clinicAlerts,
    required List<Map<String, dynamic>> pharmacyAlerts,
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
    final wathaiqiDocs = ref.watch(wathaiqiDocumentsProvider).asData?.value ?? [];
    final wathaiqiSettings = ref.watch(wathaiqiSettingsProvider);
    final clinicData = ref.watch(dashboardProvider).asData?.value;
    final pharmacyData = ref.watch(pharmacistWorkspaceProvider).asData?.value;
    final timeData = ref.watch(timeManagementWorkspaceProvider).asData?.value;
    final briefAlarm = ref.watch(dailyBriefReminderProvider);

    final urgentDocs = enabled.contains(AppWorkspace.documents)
        ? wathaiqiDocs
            .where((d) =>
                d.statusWithThreshold(wathaiqiSettings.urgentThresholdDays) !=
                WathaiqiStatus.safe)
            .toList()
        : const <WathaiqiDocument>[];

    final pendingTasks = enabled.contains(AppWorkspace.timeManagement)
        ? (timeData?.tasks ?? const <TimeTaskItem>[])
            .where((t) => !t.isDone)
            .toList()
        : const <TimeTaskItem>[];

    final clinicEndingTreatments = enabled.contains(AppWorkspace.doctor) &&
            clinicData != null
        ? [...clinicData.expiredTreatments, ...clinicData.endingSoonTreatments]
        : const <Treatment>[];

    final pharmacyUrgentDrugs = enabled.contains(AppWorkspace.pharmacist) &&
            pharmacyData != null
        ? pharmacyData.drugs
            .where((d) => d.isExpired || d.isExpiringSoon || d.isLowStock)
            .toList()
        : const <PharmacyDrugItem>[];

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

    final pharmacyPayload = pharmacyUrgentDrugs
        .take(10)
        .map((d) => {
              'name': d.tradeName,
              'stock': d.stockCount,
              'daysToExpiry': d.daysRemaining,
            })
        .toList();

    final totalUrgentCount = urgentDocs.length +
        pendingTasks.length +
        clinicEndingTreatments.length +
        pharmacyUrgentDrugs.length;

    final firstName =
        (user?.fullName ?? 'بك').trim().split(RegExp(r'\s+')).first;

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
                        color: AppColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.today_rounded,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ملخص يومك الذكي، $firstName',
                            style: const TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.bold,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            totalUrgentCount == 0
                                ? 'كل مساحاتك هادئة ومنظمة اليوم ✓'
                                : 'لديك $totalUrgentCount بند يتطلب انتباهك اليوم',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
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
                            ),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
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
                          ? 'جارٍ ترتيب أولويات يومك بالذكاء الاصطناعي...'
                          : _aiBrief == null
                              ? 'رتّب أولويات يومي بالذكاء الاصطناعي (AI)'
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

                // Unified Workspace Overview Cards (only enabled workspaces)
                if (enabled.contains(AppWorkspace.documents))
                  _BriefWorkspaceCard(
                    title: 'وثائقي والالتزامات',
                    icon: Icons.folder_special_outlined,
                    accentColor: wathaiqiPrimaryColor,
                    badge: urgentDocs.isEmpty
                        ? 'كل الوثائق سارية'
                        : '${urgentDocs.length} عاجل / منتهي',
                    items: urgentDocs
                        .take(3)
                        .map((d) => '${d.title} (${d.daysRemainingArabicLabel})')
                        .toList(),
                    emptyText: 'لا توجد التزامات عاجلة اليوم.',
                    onOpen: () => _jumpToWorkspace(AppWorkspace.documents),
                  ),

                if (enabled.contains(AppWorkspace.doctor))
                  _BriefWorkspaceCard(
                    title: 'الدكتور والعيادة',
                    icon: Icons.medical_services_outlined,
                    accentColor: AppColors.primary,
                    badge: clinicEndingTreatments.isEmpty
                        ? '${clinicData?.activeTreatmentsCount ?? 0} علاج نشط'
                        : '${clinicEndingTreatments.length} علاج للمتابعة',
                    items: clinicEndingTreatments
                        .take(3)
                        .map(
                          (t) =>
                              '${t.name} (${t.remainingDays <= 0 ? 'منتهي' : 'متبقي ${t.remainingDays}ي'})',
                        )
                        .toList(),
                    emptyText: 'لا توجد علاجات منتهية أو قريبة الانتهاء.',
                    onOpen: () => _jumpToWorkspace(AppWorkspace.doctor),
                  ),

                if (enabled.contains(AppWorkspace.pharmacist))
                  _BriefWorkspaceCard(
                    title: 'مساحة الصيدلي',
                    icon: Icons.local_pharmacy_outlined,
                    accentColor: const Color(0xFF7C3AED),
                    badge: pharmacyUrgentDrugs.isEmpty
                        ? 'المخزون مستقر'
                        : '${pharmacyUrgentDrugs.length} تنبيه دوائي',
                    items: pharmacyUrgentDrugs
                        .take(3)
                        .map((d) {
                          final reason = d.isExpired
                              ? 'منتهي الصلاحية'
                              : d.isExpiringSoon
                                  ? 'ينتهي خلال ${d.daysRemaining}ي'
                                  : 'مخزون منخفض (${d.stockCount})';
                          return '${d.tradeName} — $reason';
                        })
                        .toList(),
                    emptyText: 'المخزون وتواريخ الصلاحية بحالة ممتازة.',
                    onOpen: () => _jumpToWorkspace(AppWorkspace.pharmacist),
                  ),

                if (enabled.contains(AppWorkspace.timeManagement))
                  _BriefWorkspaceCard(
                    title: 'إدارة الوقت والتركيز',
                    icon: Icons.timer_outlined,
                    accentColor: timeWorkspaceAccent,
                    badge:
                        '${pendingTasks.length} مهمة · ${timeData?.completedSessions ?? 0} جلسة',
                    items: pendingTasks
                        .take(3)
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
