import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/widgets/exit_confirmation_dialog.dart';
import 'package:aheeapp/features/auth/data/repositories/auth_repository.dart';
import 'package:aheeapp/features/auth/domain/entities/app_user.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_calendar_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_documents_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_financial_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_overview_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_readiness_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_settings_screen.dart';

const Color wathaiqiPrimaryColor = Color(0xFF0F5132);

class WathaiqiTabNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void setTab(int index) => state = index;
}

final wathaiqiTabProvider = NotifierProvider<WathaiqiTabNotifier, int>(
  WathaiqiTabNotifier.new,
);

class WathaiqiDocumentsFilterNotifier extends Notifier<String> {
  @override
  String build() => 'all';

  void setFilter(String filter) => state = filter;
}

final wathaiqiDocumentsFilterProvider =
    NotifierProvider<WathaiqiDocumentsFilterNotifier, String>(
  WathaiqiDocumentsFilterNotifier.new,
);

class WathaiqiMainLayoutScreen extends ConsumerWidget {
  const WathaiqiMainLayoutScreen({super.key});

  static const List<Widget> _screens = [
    WathaiqiOverviewScreen(),
    WathaiqiDocumentsScreen(),
    WathaiqiReadinessScreen(),
    WathaiqiCalendarScreen(),
    WathaiqiFinancialScreen(),
    WathaiqiSettingsScreen(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentIndex = ref.watch(wathaiqiTabProvider);
    final currentUser = ref.watch(authProvider).asData?.value;
    final showRoleSwitcher = currentUser != null &&
        AuthRepository.isQuickProfileIdentifier(currentUser.identifier);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (currentIndex != 0) {
          ref.read(wathaiqiTabProvider.notifier).setTab(0);
          return;
        }
        await showExitConfirmationDialog(context);
      },
      child: Scaffold(
        body: Column(
          children: [
            if (showRoleSwitcher)
              // 1-Tap Top Switcher Strip (only for quick guest profiles)
              SafeArea(
                bottom: false,
                child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: wathaiqiPrimaryColor.withValues(alpha: 0.1),
                  border: Border(
                    bottom: BorderSide(
                      color: wathaiqiPrimaryColor.withValues(alpha: 0.25),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.verified_user_rounded,
                      size: 17,
                      color: wathaiqiPrimaryColor,
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'الوضع الحالي: وثائقي (متابعة الوثائق)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        ref
                            .read(authProvider.notifier)
                            .quickSwitchToRole(UserRole.doctor);
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(color: AppColors.primary),
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      icon: const Icon(Icons.swap_horiz_rounded, size: 15),
                      label: const Text(
                        'نظام العيادة',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: IndexedStack(
                index: currentIndex,
                children: _screens,
              ),
            ),
          ],
        ),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: currentIndex,
          onTap: (idx) {
            if (idx == 1) {
              ref
                  .read(wathaiqiDocumentsFilterProvider.notifier)
                  .setFilter('all');
            }
            ref.read(wathaiqiTabProvider.notifier).setTab(idx);
          },
          type: BottomNavigationBarType.fixed,
          selectedItemColor: wathaiqiPrimaryColor,
          unselectedItemColor: AppColors.textSecondary,
          selectedFontSize: 11,
          unselectedFontSize: 10.5,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home_rounded),
              label: 'الرئيسية',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.folder_outlined),
              activeIcon: Icon(Icons.folder_rounded),
              label: 'وثائقي',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.shield_outlined),
              activeIcon: Icon(Icons.shield_rounded),
              label: 'الطوارئ',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.calendar_month_outlined),
              activeIcon: Icon(Icons.calendar_month_rounded),
              label: 'التقويم',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.calculate_outlined),
              activeIcon: Icon(Icons.calculate_rounded),
              label: 'المصاريف',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.settings_outlined),
              activeIcon: Icon(Icons.settings_rounded),
              label: 'الإعدادات',
            ),
          ],
        ),
      ),
    );
  }
}
