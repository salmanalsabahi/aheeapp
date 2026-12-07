import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/widgets/exit_confirmation_dialog.dart';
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
        body: IndexedStack(
          index: currentIndex,
          children: _screens,
        ),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: currentIndex,
          onTap: (idx) => ref.read(wathaiqiTabProvider.notifier).setTab(idx),
          type: BottomNavigationBarType.fixed,
          selectedItemColor: wathaiqiPrimaryColor,
          unselectedItemColor: AppColors.textSecondary,
          selectedFontSize: 10,
          unselectedFontSize: 10,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.dashboard_outlined),
              activeIcon: Icon(Icons.dashboard),
              label: 'المتابعة',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.folder_outlined),
              activeIcon: Icon(Icons.folder),
              label: 'الوثائق',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.verified_user_outlined),
              activeIcon: Icon(Icons.verified_user),
              label: 'الجاهزية',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.calendar_month_outlined),
              activeIcon: Icon(Icons.calendar_month),
              label: 'التقويم',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.account_balance_wallet_outlined),
              activeIcon: Icon(Icons.account_balance_wallet),
              label: 'الصندوق',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.settings_outlined),
              activeIcon: Icon(Icons.settings),
              label: 'حسابي',
            ),
          ],
        ),
      ),
    );
  }
}
