import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/localization/app_strings.dart';
import 'package:aheeapp/core/providers/app_lock_state_provider.dart';
import 'package:aheeapp/core/providers/repository_providers.dart';
import 'package:aheeapp/core/providers/service_providers.dart';
import 'package:aheeapp/core/providers/team_sync_provider.dart';
import 'package:aheeapp/core/services/currency_converter.dart';
import 'package:aheeapp/core/services/daily_brief_scheduler.dart';
import 'package:aheeapp/core/services/ecosystem_bridge_service.dart';
import 'package:aheeapp/core/services/home_widget_service.dart';
import 'package:aheeapp/core/services/local_notification_service.dart';
import 'package:aheeapp/core/services/team_sync_service.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/widgets/app_user_guide_screen.dart';
import 'package:aheeapp/core/widgets/global_search_sheet.dart';
import 'package:aheeapp/core/widgets/home_widget_preview_sheet.dart';
import 'package:aheeapp/core/widgets/smart_daily_brief_sheet.dart';
import 'package:aheeapp/core/widgets/team_sync_sheet.dart';
import 'package:aheeapp/core/widgets/universal_ai_command_sheet.dart';
import 'package:aheeapp/core/widgets/workspace_lock_gate.dart';
import 'package:aheeapp/core/workspaces/workspace_manager_sheet.dart';
import 'package:aheeapp/core/workspaces/workspace_provider.dart';
import 'package:aheeapp/core/workspaces/workspace_registry.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/main_layout/presentation/screens/main_layout_screen.dart';
import 'package:aheeapp/features/merchant/presentation/providers/merchant_provider.dart';
import 'package:aheeapp/features/merchant/presentation/providers/merchant_settings_provider.dart';
import 'package:aheeapp/features/merchant/presentation/screens/merchant_workspace_screen.dart';
import 'package:aheeapp/features/pharmacist/presentation/screens/pharmacist_workspace_screen.dart';
import 'package:aheeapp/features/settings/presentation/widgets/backup_settings_section.dart';
import 'package:aheeapp/features/time_management/presentation/providers/time_management_provider.dart';
import 'package:aheeapp/features/time_management/presentation/screens/time_management_workspace_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/providers/wathaiqi_provider.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_main_layout_screen.dart';

/// Unified shell for a single signed-in account, rendering the persistent
/// header with only the user's enabled workspaces and quick customization access.
class WorkspaceShellScreen extends ConsumerStatefulWidget {
  const WorkspaceShellScreen({super.key});

  @override
  ConsumerState<WorkspaceShellScreen> createState() =>
      _WorkspaceShellScreenState();
}

class _WorkspaceShellScreenState extends ConsumerState<WorkspaceShellScreen> {
  bool _widgetSyncScheduled = false;
  bool _ecosystemSyncRequested = false;

  void _scheduleSync({bool includeEcosystem = false}) {
    if (includeEcosystem) {
      _ecosystemSyncRequested = true;
    }
    if (_widgetSyncScheduled) return;
    _widgetSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _widgetSyncScheduled = false;
      final runEcosystem = _ecosystemSyncRequested;
      _ecosystemSyncRequested = false;
      if (!mounted) return;
      if (runEcosystem) {
        unawaited(_syncEcosystemAndHomeWidget());
      } else {
        unawaited(_pushHomeWidgetSnapshotOnly());
      }
    });
  }

  Future<void> _pushHomeWidgetSnapshotOnly() async {
    if (!mounted) return;
    try {
      final snap = buildLiveHomeWidgetSnapshot(ref);
      await ref.read(homeWidgetServiceProvider).pushToNativeWidget(snap);
    } catch (_) {}
  }

  void _handleCustomNotificationPayload(String payload) {
    if (!mounted) return;
    if (payload == 'daily_brief') {
      showSmartDailyBriefSheet(context);
    } else if (payload.startsWith('time_')) {
      ref
          .read(activeWorkspaceProvider.notifier)
          .setWorkspace(AppWorkspace.timeManagement);
    } else if (payload.startsWith('merchant_')) {
      ref
          .read(activeWorkspaceProvider.notifier)
          .setWorkspace(AppWorkspace.merchant);
    }
  }

  Future<void> _syncEcosystemAndHomeWidget() async {
    if (!mounted) return;
    final userId = ref.read(authProvider).asData?.value?.id ?? '';
    if (userId.isEmpty) return;

    try {
      final treatments = await ref.read(treatmentRepositoryProvider).getAllTreatments();
      final changed = await EcosystemBridgeService.syncPatientFollowUpTasks(
        userId: userId,
        treatments: treatments,
        timeRepo: ref.read(timeManagementRepositoryProvider),
      );
      if (changed > 0 && mounted) {
        ref.invalidate(timeManagementWorkspaceProvider);
      }
    } catch (_) {}

    if (!mounted) return;
    try {
      final snap = buildLiveHomeWidgetSnapshot(ref);
      await ref.read(homeWidgetServiceProvider).pushToNativeWidget(snap);
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    LocalNotificationService.onCustomPayload = _handleCustomNotificationPayload;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showWelcomeTourIfNeeded(context);
      ref.read(dailyBriefReminderProvider.notifier).syncSchedule();
      unawaited(_syncEcosystemAndHomeWidget());
      final pending = LocalNotificationService.takePendingCustomPayload();
      if (pending != null) {
        _handleCustomNotificationPayload(pending);
      }
    });
  }

  @override
  void dispose() {
    if (LocalNotificationService.onCustomPayload ==
        _handleCustomNotificationPayload) {
      LocalNotificationService.onCustomPayload = null;
    }
    super.dispose();
  }

  List<AppWorkspace> _allowedWorkspacesForRole(TeamRole role) => switch (role) {
        TeamRole.cashier => const [AppWorkspace.merchant],
        TeamRole.rep => const [AppWorkspace.pharmacist],
        TeamRole.secretary => const [AppWorkspace.doctor],
        _ => AppWorkspace.values,
      };

  @override
  Widget build(BuildContext context) {
    final enabledWorkspaces = ref.watch(enabledWorkspacesProvider);
    final rawActiveWorkspace = ref.watch(activeWorkspaceProvider);
    final teamState = ref.watch(teamSyncProvider);
    final appLang = ref.watch(appLocaleProvider);

    // Push live widget refresh quietly after the frame completes so listener
    // callbacks never read/invalidate providers synchronously during a build.
    ref.listen(merchantWorkspaceProvider, (_, _) {
      _scheduleSync(includeEcosystem: true);
    });
    ref.listen(timeManagementWorkspaceProvider, (_, _) {
      _scheduleSync();
    });
    ref.listen(wathaiqiDocumentsProvider, (_, _) {
      _scheduleSync();
    });

    final roleAllowed = _allowedWorkspacesForRole(teamState.role);
    final effectiveWorkspace = roleAllowed.contains(rawActiveWorkspace)
        ? rawActiveWorkspace
        : roleAllowed.first;

    if (effectiveWorkspace != rawActiveWorkspace) {
      Future.microtask(() {
        if (mounted) {
          ref
              .read(activeWorkspaceProvider.notifier)
              .setWorkspace(effectiveWorkspace);
        }
      });
    }

    final descriptor = WorkspaceRegistry.of(effectiveWorkspace);
    final visibleDescriptors = WorkspaceRegistry.all
        .where(
          (d) =>
              enabledWorkspaces.contains(d.workspace) &&
              roleAllowed.contains(d.workspace),
        )
        .toList();
    if (visibleDescriptors.isEmpty) {
      visibleDescriptors.add(descriptor);
    }

    final user = ref.watch(authProvider).asData?.value;
    final lockService = ref.watch(appLockServiceProvider);
    final unlockedWorkspaces = ref.watch(workspaceUnlockSessionProvider);
    final isWorkspaceLocked =
        lockService.isWorkspaceLockEnabled(effectiveWorkspace.id) &&
            (lockService.isWorkspacePinSet(effectiveWorkspace.id) ||
                lockService.isPinSet()) &&
            !unlockedWorkspaces.contains(effectiveWorkspace.id);
    final canQuickLock =
        lockService.isLockEnabled() && lockService.isPinSet();
    final theme = Theme.of(context);

    final Widget activeBody = isWorkspaceLocked
        ? WorkspaceLockGate(descriptor: descriptor)
        : switch (effectiveWorkspace) {
            AppWorkspace.documents => const WathaiqiMainLayoutScreen(),
            AppWorkspace.doctor => const MainLayoutScreen(),
            AppWorkspace.timeManagement => const TimeManagementWorkspaceScreen(),
            AppWorkspace.pharmacist => const PharmacistWorkspaceScreen(),
            AppWorkspace.merchant => const MerchantWorkspaceScreen(),
          };

    final isRestrictedEmployee = teamState.isInTeam && !teamState.isOwner;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Column(
        children: [
          // Persistent App Header with Filtered Workspace Switcher Menu
          Material(
            color: theme.scaffoldBackgroundColor,
            child: SafeArea(
              bottom: false,
              child: Container(
                height: 54,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: Colors.grey.withValues(alpha: 0.18),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Flexible(
                      child: PopupMenuButton<String>(
                        tooltip: 'تبديل أو تخصيص المساحات',
                        offset: const Offset(0, 44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        onSelected: (value) {
                          if (value == '__manage__') {
                            showWorkspaceManagerSheet(context, ref);
                            return;
                          }
                          ref
                              .read(activeWorkspaceProvider.notifier)
                              .setWorkspace(AppWorkspace.fromId(value));
                        },
                        itemBuilder: (ctx) => [
                          ...visibleDescriptors.map((item) {
                            final isSelected =
                                item.workspace == effectiveWorkspace;
                            return PopupMenuItem<String>(
                              value: item.workspace.id,
                              child: Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: item.accentColor
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                    child: Icon(
                                      item.icon,
                                      color: item.accentColor,
                                      size: 18,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          item.title,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13.5,
                                            color: isSelected
                                                ? item.accentColor
                                                : null,
                                          ),
                                        ),
                                        Text(
                                          item.subtitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (isSelected)
                                    Icon(
                                      Icons.check_circle_rounded,
                                      color: item.accentColor,
                                      size: 18,
                                    ),
                                ],
                              ),
                            );
                          }),
                          if (!isRestrictedEmployee) ...[
                            const PopupMenuDivider(),
                            const PopupMenuItem<String>(
                              value: '__manage__',
                              child: Row(
                                children: [
                                  Icon(Icons.tune_rounded, size: 18),
                                  SizedBox(width: 8),
                                  Text(
                                    'تخصيص المساحات الظاهرة',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color:
                                descriptor.accentColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color:
                                  descriptor.accentColor.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                descriptor.icon,
                                size: 18,
                                color: descriptor.accentColor,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  descriptor.shortTitle,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                    color: descriptor.accentColor,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 3),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 17,
                                color: descriptor.accentColor,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    const Spacer(),

                    // Team & Live Sync Button
                    IconButton(
                      tooltip: AppStrings.tr(appLang, 'team_sync'),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => showTeamSyncSheet(context),
                      icon: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Icon(
                            Icons.groups_rounded,
                            size: 21,
                            color: teamState.isInTeam
                                ? const Color(0xFF0F766E)
                                : descriptor.accentColor,
                          ),
                          if (teamState.isInTeam)
                            Positioned(
                              right: -2,
                              top: -2,
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: teamState.isConnected
                                      ? AppColors.statusActive
                                      : AppColors.statusWarning,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),

                    IconButton(
                      tooltip: 'أمر صوتي أو نصي ذكي (AI)',
                      visualDensity: VisualDensity.compact,
                      onPressed: isWorkspaceLocked
                          ? null
                          : () => showUniversalAiCommandSheet(
                                context,
                                activeWorkspace: effectiveWorkspace,
                              ),
                      icon: Icon(
                        Icons.mic_rounded,
                        size: 20,
                        color: descriptor.accentColor,
                      ),
                    ),

                    IconButton(
                      tooltip: 'بحث في ${descriptor.shortTitle}',
                      visualDensity: VisualDensity.compact,
                      onPressed: isWorkspaceLocked
                          ? null
                          : () => showGlobalSearchSheet(
                                context,
                                scopeWorkspace: effectiveWorkspace,
                              ),
                      icon: Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: descriptor.accentColor,
                      ),
                    ),

                    IconButton(
                      tooltip: 'ملخص اليوم — ${descriptor.shortTitle}',
                      visualDensity: VisualDensity.compact,
                      onPressed: isWorkspaceLocked
                          ? null
                          : () => showSmartDailyBriefSheet(
                                context,
                                scopeWorkspace: effectiveWorkspace,
                              ),
                      icon: Icon(
                        Icons.today_rounded,
                        size: 20,
                        color: descriptor.accentColor,
                      ),
                    ),

                    // Signed-in User Name + Account Actions Menu
                    if (user != null)
                      PopupMenuButton<String>(
                        tooltip: 'الحساب',
                        offset: const Offset(0, 42),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        onSelected: (action) async {
                          if (action == 'team_sync') {
                            await showTeamSyncSheet(context);
                          } else if (action == 'home_widget') {
                            await showHomeWidgetPreviewSheet(context);
                          } else if (action == 'currency') {
                            final cur =
                                ref.read(merchantSettingsProvider).currency;
                            await showCurrencyConverterSheet(
                              context,
                              ref,
                              currentCurrency: cur,
                            );
                          } else if (action == 'lang_cycle') {
                            final values = AppLanguage.values;
                            final next = values[
                                (values.indexOf(appLang) + 1) % values.length];
                            await ref
                                .read(appLocaleProvider.notifier)
                                .setLanguage(next);
                          } else if (action == 'daily_brief') {
                            await showSmartDailyBriefSheet(context);
                          } else if (action == 'backup') {
                            await showBackupSettingsSheet(
                              context,
                              accentColor: descriptor.accentColor,
                            );
                          } else if (action == 'manage_workspaces') {
                            await showWorkspaceManagerSheet(context, ref);
                          } else if (action == 'user_guide') {
                            await openAppUserGuide(context);
                          } else if (action == 'privacy') {
                            await showPrivacyAndAboutDialog(context);
                          } else if (action == 'share_app') {
                            await shareMunazzamApp();
                          } else if (action == 'rate_app') {
                            await showAppRatingDialog(context);
                          } else if (action == 'lock') {
                            ref
                                .read(appLockStateProvider.notifier)
                                .lockImmediately();
                          } else if (action == 'logout') {
                            await ref.read(authProvider.notifier).logout();
                          }
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem<String>(
                            enabled: false,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  user.fullName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                                Text(
                                  teamState.isInTeam
                                      ? '${teamState.role.arabicLabel} · ${teamState.businessName}'
                                      : user.identifier,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const PopupMenuDivider(),
                          PopupMenuItem<String>(
                            value: 'team_sync',
                            child: Row(
                              children: [
                                const Icon(Icons.groups_rounded, size: 18),
                                const SizedBox(width: 8),
                                Text(AppStrings.tr(appLang, 'team_sync')),
                              ],
                            ),
                          ),
                          PopupMenuItem<String>(
                            value: 'home_widget',
                            child: Row(
                              children: [
                                const Icon(Icons.widgets_outlined, size: 18),
                                const SizedBox(width: 8),
                                Text(AppStrings.tr(appLang, 'home_widget')),
                              ],
                            ),
                          ),
                          PopupMenuItem<String>(
                            value: 'currency',
                            child: Row(
                              children: [
                                const Icon(Icons.currency_exchange_rounded,
                                    size: 18),
                                const SizedBox(width: 8),
                                Text(
                                  AppStrings.tr(appLang, 'currency_converter'),
                                ),
                              ],
                            ),
                          ),
                          PopupMenuItem<String>(
                            value: 'lang_cycle',
                            child: Row(
                              children: [
                                const Icon(Icons.translate_rounded, size: 18),
                                const SizedBox(width: 8),
                                Text(
                                  '${AppStrings.tr(appLang, 'language')}: ${appLang.nativeLabel}',
                                ),
                              ],
                            ),
                          ),
                          const PopupMenuDivider(),
                          const PopupMenuItem<String>(
                            value: 'daily_brief',
                            child: Row(
                              children: [
                                Icon(Icons.today_rounded, size: 18),
                                SizedBox(width: 8),
                                Text('ملخص يومي الذكي'),
                              ],
                            ),
                          ),
                          if (!isRestrictedEmployee) ...[
                            const PopupMenuItem<String>(
                              value: 'backup',
                              child: Row(
                                children: [
                                  Icon(Icons.cloud_upload_outlined, size: 18),
                                  SizedBox(width: 8),
                                  Text('النسخ الاحتياطي (Google Drive)'),
                                ],
                              ),
                            ),
                            const PopupMenuItem<String>(
                              value: 'manage_workspaces',
                              child: Row(
                                children: [
                                  Icon(Icons.tune_rounded, size: 18),
                                  SizedBox(width: 8),
                                  Text('تخصيص المساحات'),
                                ],
                              ),
                            ),
                          ],
                          const PopupMenuItem<String>(
                            value: 'user_guide',
                            child: Row(
                              children: [
                                Icon(Icons.menu_book_outlined, size: 18),
                                SizedBox(width: 8),
                                Text('كيف تستخدم التطبيق؟'),
                              ],
                            ),
                          ),
                          const PopupMenuItem<String>(
                            value: 'privacy',
                            child: Row(
                              children: [
                                Icon(Icons.verified_user_outlined, size: 18),
                                SizedBox(width: 8),
                                Text('عن التطبيق والمطور'),
                              ],
                            ),
                          ),
                          const PopupMenuItem<String>(
                            value: 'share_app',
                            child: Row(
                              children: [
                                Icon(Icons.share_outlined, size: 18),
                                SizedBox(width: 8),
                                Text('مشاركة التطبيق'),
                              ],
                            ),
                          ),
                          const PopupMenuItem<String>(
                            value: 'rate_app',
                            child: Row(
                              children: [
                                Icon(Icons.star_outline_rounded, size: 18),
                                SizedBox(width: 8),
                                Text('تقييم التطبيق'),
                              ],
                            ),
                          ),
                          if (canQuickLock)
                            const PopupMenuItem<String>(
                              value: 'lock',
                              child: Row(
                                children: [
                                  Icon(Icons.lock_outline, size: 18),
                                  SizedBox(width: 8),
                                  Text('قفل التطبيق الآن'),
                                ],
                              ),
                            ),
                          const PopupMenuItem<String>(
                            value: 'logout',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.logout,
                                  size: 18,
                                  color: AppColors.statusExpired,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'تسجيل الخروج',
                                  style: TextStyle(
                                    color: AppColors.statusExpired,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        child: CircleAvatar(
                          radius: 15,
                          backgroundColor: descriptor.accentColor
                              .withValues(alpha: 0.14),
                          child: Icon(
                            Icons.person_outline,
                            size: 17,
                            color: descriptor.accentColor,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),

          // Live Remote Update Banner (Feature 4 Multi-User Sync)
          if (teamState.lastBannerMessage != null)
            Material(
              color: const Color(0xFF0F766E).withValues(alpha: 0.12),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(
                  children: [
                    const Icon(
                      Icons.sync_rounded,
                      size: 16,
                      color: Color(0xFF0F766E),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        teamState.lastBannerMessage!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF0F766E),
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () =>
                          ref.read(teamSyncProvider.notifier).dismissBanner(),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 17,
                        color: Color(0xFF0F766E),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Active Workspace Content (with top padding removed since header already handles SafeArea)
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: activeBody,
            ),
          ),
        ],
      ),
    );
  }
}
