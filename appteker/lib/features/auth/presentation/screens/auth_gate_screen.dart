import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/features/auth/domain/entities/app_user.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/auth/presentation/screens/auth_screen.dart';
import 'package:aheeapp/features/main_layout/presentation/screens/main_layout_screen.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_main_layout_screen.dart';

/// Entry router that directs signed-in doctors to the Clinic UI,
/// signed-in regular clients to the Wathaiqi UI, and guests to AuthScreen.
class AuthGateScreen extends ConsumerWidget {
  const AuthGateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authAsync = ref.watch(authProvider);

    return authAsync.when(
      loading: () => const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      ),
      error: (_, _) => const AuthScreen(),
      data: (user) {
        if (user == null) {
          return const AuthScreen();
        }
        return switch (user.role) {
          UserRole.doctor => const MainLayoutScreen(),
          UserRole.client => const WathaiqiMainLayoutScreen(),
        };
      },
    );
  }
}
