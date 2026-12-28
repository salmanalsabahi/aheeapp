import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/providers/app_lock_state_provider.dart';
import 'package:aheeapp/core/providers/database_provider.dart';
import 'package:aheeapp/core/workspaces/workspace_provider.dart';
import 'package:aheeapp/core/workspaces/workspace_registry.dart';
import 'package:aheeapp/features/auth/data/repositories/auth_repository.dart';
import 'package:aheeapp/features/auth/domain/entities/app_user.dart';
import 'package:aheeapp/features/main_layout/presentation/screens/main_layout_screen.dart';
import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';

const String _currentUserIdPrefKey = 'auth_current_user_id';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return AuthRepository(db);
});

final hasRegisteredAccountsProvider = FutureProvider<bool>((ref) async {
  ref.watch(authProvider);
  final count =
      await ref.read(authRepositoryProvider).getRegisteredAccountsCount();
  return count > 0;
});

final authProvider = AsyncNotifierProvider<AuthNotifier, AppUser?>(() {
  return AuthNotifier();
});

class AuthNotifier extends AsyncNotifier<AppUser?> {
  @override
  Future<AppUser?> build() async {
    final prefs = ref.read(sharedPreferencesProvider);
    final savedUserId = prefs.getString(_currentUserIdPrefKey);
    if (savedUserId == null || savedUserId.isEmpty) {
      return null;
    }
    final repo = ref.read(authRepositoryProvider);
    final user = await repo.getUserById(savedUserId);
    if (user == null) {
      await prefs.remove(_currentUserIdPrefKey);
      return null;
    }
    return user;
  }

  Future<AppUser> register({
    required String fullName,
    required String identifier,
    String? phone,
    required String password,
    UserRole role = UserRole.client,
    AppWorkspace initialWorkspace = AppWorkspace.documents,
    List<AppWorkspace>? enabledWorkspaces,
  }) async {
    final repo = ref.read(authRepositoryProvider);
    final selectedWorkspaces = (enabledWorkspaces == null || enabledWorkspaces.isEmpty)
        ? <AppWorkspace>[initialWorkspace]
        : enabledWorkspaces;
    final startWorkspace = selectedWorkspaces.contains(initialWorkspace)
        ? initialWorkspace
        : selectedWorkspaces.first;

    final effectiveRole = selectedWorkspaces.contains(AppWorkspace.doctor) ||
            startWorkspace == AppWorkspace.doctor
        ? UserRole.doctor
        : role;
    final user = await repo.registerAccount(
      fullName: fullName,
      identifier: identifier,
      phone: phone,
      password: password,
      role: effectiveRole,
    );

    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_currentUserIdPrefKey, user.id);
    await ref
        .read(enabledWorkspacesProvider.notifier)
        .setWorkspacesForUser(user.id, selectedWorkspaces);
    await prefs.setString('active_workspace_v1_${user.id}', startWorkspace.id);

    if (user.isDoctor || startWorkspace == AppWorkspace.doctor) {
      await ref.read(settingsProvider.notifier).updateDoctorName(user.fullName);
    }

    ref.read(mainLayoutTabProvider.notifier).setTab(0);
    ref.read(appLockStateProvider.notifier).unlock();
    state = AsyncValue.data(user);
    await ref.read(activeWorkspaceProvider.notifier).setWorkspace(startWorkspace);
    return user;
  }

  Future<AppUser> login({
    required String identifier,
    required String password,
  }) async {
    final repo = ref.read(authRepositoryProvider);
    final user = await repo.login(
      identifier: identifier,
      password: password,
    );

    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_currentUserIdPrefKey, user.id);

    if (user.isDoctor) {
      await ref.read(settingsProvider.notifier).updateDoctorName(user.fullName);
    }

    ref.read(mainLayoutTabProvider.notifier).setTab(0);
    ref.read(appLockStateProvider.notifier).unlock();
    state = AsyncValue.data(user);
    return user;
  }

  Future<void> updateFullName(String newFullName) async {
    final current = state.asData?.value;
    if (current == null) return;
    final repo = ref.read(authRepositoryProvider);
    await repo.updateFullName(current.id, newFullName);
    final updated = current.copyWith(
      fullName: newFullName.trim(),
      updatedAt: DateTime.now(),
    );
    state = AsyncValue.data(updated);
  }

  Future<void> logout() async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.remove(_currentUserIdPrefKey);
    ref.read(mainLayoutTabProvider.notifier).setTab(0);
    ref.read(appLockStateProvider.notifier).unlock();
    state = const AsyncValue.data(null);
  }
}
