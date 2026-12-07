import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

final mainLayoutTabProvider = NotifierProvider<MainLayoutTabNotifier, int>(MainLayoutTabNotifier.new);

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

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;

        // If on another tab, go to Dashboard first
        if (currentIndex != 0) {
          ref.read(mainLayoutTabProvider.notifier).setTab(0);
          return;
        }

        // Show confirmation dialog when on Dashboard
        await showExitConfirmationDialog(context);
      },
      child: Scaffold(
        body: IndexedStack(
          index: currentIndex,
          children: _screens,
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
