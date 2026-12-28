import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/providers/app_lock_state_provider.dart';
import 'package:aheeapp/core/providers/service_providers.dart';
import 'package:aheeapp/core/services/daily_brief_scheduler.dart';
import 'package:aheeapp/core/services/local_notification_service.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/widgets/about_developer_dialog.dart';
import 'package:aheeapp/core/widgets/app_user_guide_screen.dart';
import 'package:aheeapp/core/widgets/global_search_sheet.dart';
import 'package:aheeapp/core/widgets/smart_daily_brief_sheet.dart';
import 'package:aheeapp/core/workspaces/workspace_manager_sheet.dart';
import 'package:aheeapp/core/workspaces/workspace_provider.dart';
import 'package:aheeapp/core/workspaces/workspace_registry.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/main_layout/presentation/screens/main_layout_screen.dart';
import 'package:aheeapp/features/merchant/presentation/screens/merchant_workspace_screen.dart';
import 'package:aheeapp/features/pharmacist/presentation/screens/pharmacist_workspace_screen.dart';
import 'package:aheeapp/features/settings/presentation/widgets/backup_settings_section.dart';
import 'package:aheeapp/features/time_management/presentation/screens/time_management_workspace_screen.dart';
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

  @override
  void initState() {
    super.initState();
    LocalNotificationService.onCustomPayload = _handleCustomNotificationPayload;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showWelcomeTourIfNeeded(context);
      ref.read(dailyBriefReminderProvider.notifier).syncSchedule();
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

  @override
  Widget build(BuildContext context) {
    final enabledWorkspaces = ref.watch(enabledWorkspacesProvider);
    final activeWorkspace = ref.watch(activeWorkspaceProvider);
    final descriptor = WorkspaceRegistry.of(activeWorkspace);
    final visibleDescriptors = WorkspaceRegistry.all
        .where((d) => enabledWorkspaces.contains(d.workspace))
        .toList();
    final user = ref.watch(authProvider).asData?.value;
    final lockService = ref.watch(appLockServiceProvider);
    final canQuickLock =
        lockService.isLockEnabled() && lockService.isPinSet();
    final theme = Theme.of(context);

    final Widget activeBody = switch (activeWorkspace) {
      AppWorkspace.documents => const WathaiqiMainLayoutScreen(),
      AppWorkspace.doctor => const MainLayoutScreen(),
      AppWorkspace.timeManagement => const TimeManagementWorkspaceScreen(),
      AppWorkspace.pharmacist => const PharmacistWorkspaceScreen(),
      AppWorkspace.merchant => const MerchantWorkspaceScreen(),
    };

    return Scaffold(
      body: Column(
        children: [
          // Persistent App Header with Filtered Workspace Switcher Menu
          Material(
            color: theme.scaffoldBackgroundColor,
            child: SafeArea(
              bottom: false,
              child: Container(
                height: 54,
                padding: const EdgeInsets.symmetric(horizontal: 14),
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
                          final isSelected = item.workspace == activeWorkspace;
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
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: descriptor.accentColor.withValues(alpha: 0.1),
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
                            const SizedBox(width: 7),
                            Flexible(
                              child: Text(
                                descriptor.title,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: descriptor.accentColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 18,
                              color: descriptor.accentColor,
                            ),
                          ],
                        ),
                      ),
                    ),
                    ),

                    const Spacer(),

                    IconButton(
                      tooltip: 'بحث في ${descriptor.shortTitle}',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => showGlobalSearchSheet(
                        context,
                        scopeWorkspace: activeWorkspace,
                      ),
                      icon: Icon(
                        Icons.search_rounded,
                        size: 21,
                        color: descriptor.accentColor,
                      ),
                    ),

                    IconButton(
                      tooltip: 'ملخص اليوم — ${descriptor.shortTitle}',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => showSmartDailyBriefSheet(
                        context,
                        scopeWorkspace: activeWorkspace,
                      ),
                      icon: Icon(
                        Icons.today_rounded,
                        size: 21,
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
                          if (action == 'daily_brief') {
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
                                  user.identifier,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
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
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 110),
                              child: Text(
                                user.fullName,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            CircleAvatar(
                              radius: 14,
                              backgroundColor: descriptor.accentColor
                                  .withValues(alpha: 0.14),
                              child: Icon(
                                Icons.person_outline,
                                size: 16,
                                color: descriptor.accentColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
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
