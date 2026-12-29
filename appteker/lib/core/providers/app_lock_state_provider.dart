import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'clock_provider.dart';
import 'service_providers.dart';

/// How long the app may stay in the background before the lock re-arms.
///
/// Short interruptions (pulling down the notification shade, opening the
/// recent-apps list, answering a call) must not ask for the fingerprint again,
/// so only a longer absence re-locks the app.
const Duration appLockGracePeriod = Duration(minutes: 3);

/// Whether the lock screen is currently covering the app.
///
/// Starts locked when a PIN is configured, and is cleared once the user
/// authenticates. Re-armed when the app has been away for longer than
/// [appLockGracePeriod], or immediately when the user explicitly exits.
class AppLockStateNotifier extends Notifier<bool> {
  /// When the app went to the background, or null while it is visible.
  DateTime? _backgroundedAt;

  @override
  bool build() {
    final lockService = ref.watch(appLockServiceProvider);
    return lockService.isLockEnabled() && lockService.isPinSet();
  }

  void unlock() {
    _backgroundedAt = null;
    state = false;
  }

  /// Re-arms the lock only when the lock is actually configured.
  void lock() {
    _backgroundedAt = null;
    final lockService = ref.read(appLockServiceProvider);
    state = lockService.isLockEnabled() && lockService.isPinSet();
  }

  /// Called when the app is no longer visible. The lock is not armed yet: it
  /// is only armed on return if the absence exceeded the grace period.
  void onBackgrounded() {
    if (state) return; // Already locked; nothing to remember.
    _backgroundedAt = ref.read(clockProvider)();
  }

  /// Called when the app becomes visible again.
  ///
  /// Returns true when the lock was re-armed.
  bool onResumed() {
    final leftAt = _backgroundedAt;
    _backgroundedAt = null;
    if (leftAt == null) return false;

    final away = ref.read(clockProvider)().difference(leftAt);
    if (away < appLockGracePeriod) return false;

    lock();
    return state;
  }

  /// Arms the lock immediately, ignoring the grace period.
  ///
  /// Used when the user confirms the exit dialog: coming back after leaving on
  /// purpose must always require authentication.
  void lockImmediately() {
    lock();
    ref.read(workspaceUnlockSessionProvider.notifier).lockAll();
  }
}

final appLockStateProvider = NotifierProvider<AppLockStateNotifier, bool>(
  AppLockStateNotifier.new,
);

/// Tracks which individually-locked workspaces are unlocked for the current session.
class WorkspaceUnlockSessionNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => const <String>{};

  void unlockWorkspace(String workspaceId) {
    state = {...state, workspaceId};
  }

  void lockWorkspace(String workspaceId) {
    final next = {...state}..remove(workspaceId);
    state = next;
  }

  void lockAll() {
    if (state.isNotEmpty) {
      state = const <String>{};
    }
  }
}

final workspaceUnlockSessionProvider =
    NotifierProvider<WorkspaceUnlockSessionNotifier, Set<String>>(
  WorkspaceUnlockSessionNotifier.new,
);
