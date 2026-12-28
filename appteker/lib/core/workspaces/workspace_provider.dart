import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/workspaces/workspace_registry.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';

const String _workspacePrefPrefix = 'active_workspace_v1_';

final activeWorkspaceProvider =
    NotifierProvider<ActiveWorkspaceNotifier, AppWorkspace>(
  ActiveWorkspaceNotifier.new,
);

class ActiveWorkspaceNotifier extends Notifier<AppWorkspace> {
  @override
  AppWorkspace build() {
    final user = ref.watch(authProvider).asData?.value;
    if (user == null) {
      return AppWorkspace.documents;
    }

    final prefs = ref.read(sharedPreferencesProvider);
    final saved = prefs.getString('$_workspacePrefPrefix${user.id}');
    if (saved != null && saved.isNotEmpty) {
      return AppWorkspace.fromId(saved);
    }

    return user.isDoctor ? AppWorkspace.doctor : AppWorkspace.documents;
  }

  Future<void> setWorkspace(AppWorkspace workspace) async {
    state = workspace;
    final user = ref.read(authProvider).asData?.value;
    if (user != null) {
      final prefs = ref.read(sharedPreferencesProvider);
      await prefs.setString('$_workspacePrefPrefix${user.id}', workspace.id);
    }
  }
}
