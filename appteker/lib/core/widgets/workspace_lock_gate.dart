import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/providers/app_lock_state_provider.dart';
import 'package:aheeapp/core/providers/service_providers.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/workspaces/workspace_registry.dart';

class WorkspaceLockGate extends ConsumerStatefulWidget {
  final WorkspaceDescriptor descriptor;

  const WorkspaceLockGate({super.key, required this.descriptor});

  @override
  ConsumerState<WorkspaceLockGate> createState() => _WorkspaceLockGateState();
}

class _WorkspaceLockGateState extends ConsumerState<WorkspaceLockGate> {
  final TextEditingController _pinCtrl = TextEditingController();
  bool _bioAvailable = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tryAutoBio();
  }

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _tryAutoBio() async {
    final lock = ref.read(appLockServiceProvider);
    final available = await lock.canUseBiometrics();
    if (!mounted) return;
    setState(() => _bioAvailable = available && lock.isBiometricEnabled());
    if (_bioAvailable) {
      await _authBio();
    }
  }

  Future<void> _authBio() async {
    final ok = await ref.read(appLockServiceProvider).authenticateWithBiometrics(
          reason: 'تحقق لفتح مساحة ${widget.descriptor.title}',
        );
    if (ok && mounted) {
      ref
          .read(workspaceUnlockSessionProvider.notifier)
          .unlockWorkspace(widget.descriptor.workspace.id);
    }
  }

  void _verifyPin() {
    final pin = _pinCtrl.text.trim();
    final lock = ref.read(appLockServiceProvider);
    if (lock.verifyWorkspacePin(widget.descriptor.workspace.id, pin)) {
      ref
          .read(workspaceUnlockSessionProvider.notifier)
          .unlockWorkspace(widget.descriptor.workspace.id);
    } else {
      setState(() {
        _error = 'رمز الدخول غير صحيح';
        _pinCtrl.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.descriptor.accentColor;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Card(
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 32,
                    backgroundColor: accent.withValues(alpha: 0.14),
                    child: Icon(Icons.lock_rounded, color: accent, size: 32),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'مساحة «${widget.descriptor.title}» مقفلة',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'أدخل رمز الخصوصية أو استخدم البصمة لحماية الأرباح والبيانات الحساسة.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _pinCtrl,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 22, letterSpacing: 8),
                    decoration: InputDecoration(
                      hintText: '••••',
                      counterText: '',
                      errorText: _error,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onChanged: (v) {
                      final expectedLen = ref
                          .read(appLockServiceProvider)
                          .workspacePinLength(widget.descriptor.workspace.id);
                      if (expectedLen != null && v.length == expectedLen) {
                        _verifyPin();
                      }
                    },
                    onSubmitted: (_) => _verifyPin(),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: accent),
                      onPressed: _verifyPin,
                      icon: const Icon(Icons.lock_open_rounded, size: 18),
                      label: const Text('فتح المساحة'),
                    ),
                  ),
                  if (_bioAvailable) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _authBio,
                        icon: Icon(Icons.fingerprint, color: accent),
                        label: const Text('الدخول بالبصمة'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
