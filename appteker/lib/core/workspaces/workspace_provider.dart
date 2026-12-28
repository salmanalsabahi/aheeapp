import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/workspaces/workspace_registry.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';

const String _workspacePrefPrefix = 'active_workspace_v1_';
const String _enabledWorkspacesPrefPrefix = 'enabled_workspaces_v1_';

final enabledWorkspacesProvider =
    NotifierProvider<EnabledWorkspacesNotifier, List<AppWorkspace>>(
  EnabledWorkspacesNotifier.new,
);

class EnabledWorkspacesNotifier extends Notifier<List<AppWorkspace>> {
  @override
  List<AppWorkspace> build() {
    final user = ref.watch(authProvider).asData?.value;
    if (user == null) {
      return AppWorkspace.values;
    }

    final prefs = ref.read(sharedPreferencesProvider);
    final savedIds = prefs.getStringList('$_enabledWorkspacesPrefPrefix${user.id}');
    if (savedIds == null || savedIds.isEmpty) {
      // Backward compatibility for existing accounts created before customization.
      return AppWorkspace.values;
    }

    final parsed = <AppWorkspace>[];
    for (final raw in savedIds) {
      final ws = AppWorkspace.fromId(raw);
      if (!parsed.contains(ws)) {
        parsed.add(ws);
      }
    }
    return parsed.isEmpty ? AppWorkspace.values : parsed;
  }

  Future<void> setWorkspacesForUser(
    String userId,
    List<AppWorkspace> workspaces,
  ) async {
    final clean = <AppWorkspace>[];
    for (final ws in workspaces) {
      if (!clean.contains(ws)) clean.add(ws);
    }
    if (clean.isEmpty) {
      clean.add(AppWorkspace.documents);
    }
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setStringList(
      '$_enabledWorkspacesPrefPrefix$userId',
      clean.map((w) => w.id).toList(),
    );
    if (ref.read(authProvider).asData?.value?.id == userId) {
      state = clean;
    }
  }

  Future<bool> toggleWorkspace(AppWorkspace workspace, bool enabled) async {
    final user = ref.read(authProvider).asData?.value;
    if (user == null) return false;

    final current = [...state];
    if (enabled) {
      if (!current.contains(workspace)) {
        current.add(workspace);
      }
    } else {
      if (current.length <= 1 && current.contains(workspace)) {
        // Keep at least one workspace active so the user is never stranded.
        return false;
      }
      current.remove(workspace);
    }

    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setStringList(
      '$_enabledWorkspacesPrefPrefix${user.id}',
      current.map((w) => w.id).toList(),
    );
    state = current;

    final active = ref.read(activeWorkspaceProvider);
    if (!current.contains(active)) {
      await ref
          .read(activeWorkspaceProvider.notifier)
          .setWorkspace(current.first);
    }
    return true;
  }
}

final activeWorkspaceProvider =
    NotifierProvider<ActiveWorkspaceNotifier, AppWorkspace>(
  ActiveWorkspaceNotifier.new,
);

class ActiveWorkspaceNotifier extends Notifier<AppWorkspace> {
  @override
  AppWorkspace build() {
    final user = ref.watch(authProvider).asData?.value;
    final enabled = ref.watch(enabledWorkspacesProvider);
    if (user == null) {
      return AppWorkspace.documents;
    }

    final prefs = ref.read(sharedPreferencesProvider);
    final saved = prefs.getString('$_workspacePrefPrefix${user.id}');
    if (saved != null && saved.isNotEmpty) {
      final ws = AppWorkspace.fromId(saved);
      if (enabled.contains(ws)) {
        return ws;
      }
    }

    final fallback = user.isDoctor ? AppWorkspace.doctor : AppWorkspace.documents;
    if (enabled.contains(fallback)) {
      return fallback;
    }
    return enabled.first;
  }

  Future<void> setWorkspace(AppWorkspace workspace) async {
    final enabled = ref.read(enabledWorkspacesProvider);
    final target = enabled.contains(workspace) ? workspace : enabled.first;
    state = target;
    final user = ref.read(authProvider).asData?.value;
    if (user != null) {
      final prefs = ref.read(sharedPreferencesProvider);
      await prefs.setString('$_workspacePrefPrefix${user.id}', target.id);
    }
  }
}
