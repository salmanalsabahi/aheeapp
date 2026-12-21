import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aheeapp/features/auth/data/repositories/auth_repository.dart';
import 'package:aheeapp/features/auth/domain/entities/app_user.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:aheeapp/features/patients/presentation/screens/patients_screen.dart';
import 'package:aheeapp/features/notifications/presentation/screens/notifications_screen.dart';
import 'package:aheeapp/features/settings/presentation/screens/settings_screen.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/widgets/exit_confirmation_dialog.dart';

class MainLayoutTabNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void setTab(int index) => state = index;
}

final mainLayoutTabProvider =
    NotifierProvider<MainLayoutTabNotifier, int>(MainLayoutTabNotifier.new);

class MainLayoutScreen extends ConsumerWidget {
  const MainLayoutScreen({super.key});

  static const List<Widget> _screens = [
    DashboardScreen(),
    PatientsScreen(),
    NotificationsScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentIndex = ref.watch(mainLayoutTabProvider);
    final currentUser = ref.watch(authProvider).asData?.value;
    final showRoleSwitcher = currentUser != null &&
        AuthRepository.isQuickProfileIdentifier(currentUser.identifier);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;

        if (currentIndex != 0) {
          ref.read(mainLayoutTabProvider.notifier).setTab(0);
          return;
        }

        await showExitConfirmationDialog(context);
      },
      child: Scaffold(
        body: Column(
          children: [
            if (showRoleSwitcher)
              // 1-Tap Top Switcher Strip to Wathaiqi (only for quick guest profiles)
              SafeArea(
                bottom: false,
                child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F5132).withValues(alpha: 0.1),
                  border: Border(
                    bottom: BorderSide(
                      color: const Color(0xFF0F5132).withValues(alpha: 0.25),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.local_hospital_rounded,
                      size: 17,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'الوضع الحالي: نظام العيادة (طبيب)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: () {
                        ref
                            .read(authProvider.notifier)
                            .quickSwitchToRole(UserRole.client);
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0F5132),
                        foregroundColor: Colors.white,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      icon: const Icon(Icons.swap_horiz_rounded, size: 16),
                      label: const Text(
                        'فتح تطبيق وثائقي',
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
          onTap: (index) {
            ref.read(mainLayoutTabProvider.notifier).setTab(index);
          },
          type: BottomNavigationBarType.fixed,
          selectedItemColor: AppColors.primary,
          unselectedItemColor: AppColors.textSecondary,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.dashboard_outlined),
              activeIcon: Icon(Icons.dashboard),
              label: 'الرئيسية',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.people_outline),
              activeIcon: Icon(Icons.people),
              label: 'المرضى',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.notifications_none_outlined),
              activeIcon: Icon(Icons.notifications),
              label: 'التنبيهات',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.settings_outlined),
              activeIcon: Icon(Icons.settings),
              label: 'الإعدادات',
            ),
          ],
        ),
      ),
    );
  }
}
