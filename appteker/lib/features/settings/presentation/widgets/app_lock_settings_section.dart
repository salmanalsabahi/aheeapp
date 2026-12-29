import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/providers/app_lock_state_provider.dart';
import 'package:aheeapp/core/providers/service_providers.dart';
import 'package:aheeapp/core/services/app_lock_service.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/core/workspaces/workspace_registry.dart';
import 'settings_section_title.dart';

/// Controls for enabling the app lock, changing the PIN and biometrics.
class AppLockSettingsSection extends ConsumerStatefulWidget {
  const AppLockSettingsSection({super.key});

  @override
  ConsumerState<AppLockSettingsSection> createState() => _AppLockSettingsSectionState();
}

class _AppLockSettingsSectionState extends ConsumerState<AppLockSettingsSection> {
  bool _biometricsAvailable = false;

  @override
  void initState() {
    super.initState();
    _checkBiometrics();
  }

  Future<void> _checkBiometrics() async {
    final available = await ref.read(appLockServiceProvider).canUseBiometrics();
    if (!mounted) return;
    setState(() => _biometricsAvailable = available);
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.statusExpired : null,
      ),
    );
  }

  Future<void> _toggleLock(bool enabled) async {
    final lockService = ref.read(appLockServiceProvider);

    if (!enabled) {
      await lockService.setLockEnabled(false);
      if (!mounted) return;
      ref.read(appLockStateProvider.notifier).unlock();
      setState(() {});
      return;
    }

    if (!lockService.isPinSet()) {
      final pin = await _askForPin(isSetup: true);
      if (pin == null) return;

      // The recovery word is the only way back in if the PIN is forgotten,
      // so it is collected together with the first PIN.
      final word = await _askForRecoveryWord();
      if (word == null || !mounted) return;

      await lockService.setPin(pin);
      await lockService.setRecoveryWord(word);
      await lockService.setLockEnabled(true);
      if (!mounted) return;
      ref.read(appLockStateProvider.notifier).lock();
      setState(() {});
      await _showRecoveryWordOnce(word);
      _showMessage('تم تفعيل القفل بنجاح.');
      return;
    }

    // A PIN can exist without a recovery word (for example after an update
    // from a version that did not have one). Enabling the lock in that state
    // would lock the user out with no way back, so the word is required here
    // too.
    if (!lockService.isRecoveryWordSet()) {
      final word = await _askForRecoveryWord();
      if (word == null || !mounted) return;

      await lockService.setRecoveryWord(word);
      await lockService.setLockEnabled(true);
      if (!mounted) return;
      ref.read(appLockStateProvider.notifier).lock();
      setState(() {});
      await _showRecoveryWordOnce(word);
      _showMessage('تم تفعيل القفل بنجاح.');
      return;
    }

    await lockService.setLockEnabled(true);
    if (!mounted) return;
    ref.read(appLockStateProvider.notifier).lock();
    setState(() {});
  }

  /// Replaces the recovery word and shows it once so the user can write it down.
  Future<void> _changeRecoveryWord() async {
    final lockService = ref.read(appLockServiceProvider);

    if (lockService.isPinSet()) {
      final current = await _askForPin(title: 'أدخل رمز الدخول للتأكيد');
      if (current == null) return;

      if (!lockService.verifyPin(current)) {
        _showMessage('رمز الدخول غير صحيح.', isError: true);
        return;
      }
    }

    final word = await _askForRecoveryWord();
    if (word == null || !mounted) return;

    await lockService.setRecoveryWord(word);
    await _showRecoveryWordOnce(word);
  }

  Future<String?> _askForRecoveryWord() {
    return showDialog<String>(
      context: context,
      builder: (context) => const _RecoveryWordInputDialog(),
    );
  }

  Future<void> _showRecoveryWordOnce(String word) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('احتفظ بالرمز الاحتياطي'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'هذا هو الرمز الاحتياطي. سيظهر مرة واحدة فقط، '
              'الرجاء حفظه في مكان آمن.',
            ),
            const SizedBox(height: 16),
            SelectableText(
              word,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('حفظت الرمز'),
          ),
        ],
      ),
    );
  }

  Future<void> _changePin() async {
    final lockService = ref.read(appLockServiceProvider);

    if (lockService.isPinSet()) {
      final current = await _askForPin(title: 'أدخل الرمز الحالي');
      if (current == null) return;

      if (!lockService.verifyPin(current)) {
        _showMessage('الرمز الحالي غير صحيح.', isError: true);
        return;
      }
    }

    final newPin = await _askForPin(isSetup: true, title: 'أدخل الرمز الجديد');
    if (newPin == null) return;

    await lockService.setPin(newPin);
    await lockService.setLockEnabled(true);
    _showMessage('تم تغيير رمز الدخول.');
  }

  Future<String?> _askForPin({
    bool isSetup = false,
    String title = 'أدخل رمز الدخول',
  }) {
    return showDialog<String>(
      context: context,
      builder: (context) => _PinInputDialog(title: title, isSetup: isSetup),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lockService = ref.watch(appLockServiceProvider);
    final isEnabled = lockService.isLockEnabled();
    final isPinSet = lockService.isPinSet();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SettingsSectionTitle('قفل التطبيق'),
        const SizedBox(height: AppSpacing.s16),
        SwitchListTile(
          title: const Text('قفل التطبيق برمز'),
          subtitle: Text(isPinSet ? 'القفل مفعل' : 'لم يتم تعيين رمز بعد'),
          value: isEnabled,
          onChanged: _toggleLock,
          activeTrackColor: AppColors.primary.withValues(alpha: 0.3),
          activeThumbColor: AppColors.primary,
          secondary: const Icon(Icons.lock_outline, color: AppColors.primary),
        ),
        ListTile(
          leading: const Icon(Icons.pin, color: AppColors.primary),
          title: const Text('تغيير رمز الدخول'),
          subtitle: const Text('من 4 إلى 6 أرقام'),
          onTap: _changePin,
        ),
        ListTile(
          leading: const Icon(Icons.key, color: AppColors.primary),
          title: const Text('الرمز الاحتياطي'),
          subtitle: Text(
            lockService.isRecoveryWordSet()
                ? 'يُستخدم عند نسيان رمز الدخول'
                : 'لم يتم تعيينه بعد',
          ),
          onTap: _changeRecoveryWord,
        ),
        SwitchListTile(
          title: const Text('الدخول بالبصمة'),
          subtitle: Text(
            _biometricsAvailable
                ? 'استخدام البصمة أو التعرف على الوجه'
                : 'البصمة غير متوفرة على هذا الجهاز',
          ),
          value: lockService.isBiometricEnabled() && _biometricsAvailable,
          onChanged: _biometricsAvailable
              ? (value) async {
                  await lockService.setBiometricEnabled(value);
                  if (!mounted) return;
                  setState(() {});
                }
              : null,
          activeTrackColor: AppColors.primary.withValues(alpha: 0.3),
          activeThumbColor: AppColors.primary,
          secondary: const Icon(Icons.fingerprint, color: AppColors.primary),
        ),
        const SizedBox(height: 14),
        const Text(
          'قفل المساحات المستقل (إخفاء الأرباح أو الملفات الحساسة عند مشاركة الهاتف):',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.bold,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        ...WorkspaceRegistry.all.map((ws) {
          final wsId = ws.workspace.id;
          final wsLocked = lockService.isWorkspaceLockEnabled(wsId);
          final hasCustomPin = lockService.isWorkspacePinSet(wsId);
          return Card(
            margin: const EdgeInsets.only(bottom: 6),
            child: SwitchListTile(
              secondary: Icon(ws.icon, color: ws.accentColor),
              title: Text(
                ws.title,
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                wsLocked
                    ? (hasCustomPin ? 'مقفلة برمز مخصص لهذه المساحة' : 'مقفلة برمز/بصمة التطبيق')
                    : 'مفتوحة دون رمز إضافي',
                style: const TextStyle(fontSize: 11.5),
              ),
              value: wsLocked,
              activeThumbColor: ws.accentColor,
              onChanged: (val) async {
                if (!val) {
                  await lockService.setWorkspaceLockEnabled(wsId, false);
                  if (!mounted) return;
                  setState(() {});
                  return;
                }
                if (!hasCustomPin && !lockService.isPinSet()) {
                  final pin = await _askForPin(
                    isSetup: true,
                    title: 'تعيين رمز خاص لمساحة ${ws.shortTitle}',
                  );
                  if (pin == null || !mounted) return;
                  await lockService.setWorkspacePin(wsId, pin);
                } else if (!hasCustomPin) {
                  final pin = await _askForPin(
                    isSetup: true,
                    title: 'رمز مخصص لـ ${ws.shortTitle} (أو إلغاء لاستخدام الرمز العام)',
                  );
                  if (!mounted) return;
                  if (pin != null) {
                    await lockService.setWorkspacePin(wsId, pin);
                  }
                }
                await lockService.setWorkspaceLockEnabled(wsId, true);
                if (!mounted) return;
                ref
                    .read(workspaceUnlockSessionProvider.notifier)
                    .lockWorkspace(wsId);
                setState(() {});
              },
            ),
          );
        }),
      ],
    );
  }
}

/// Collects the recovery word (for example the user's own name) that unlocks
/// the app when the PIN is forgotten.
class _RecoveryWordInputDialog extends StatefulWidget {
  const _RecoveryWordInputDialog();

  @override
  State<_RecoveryWordInputDialog> createState() => _RecoveryWordInputDialogState();
}

class _RecoveryWordInputDialogState extends State<_RecoveryWordInputDialog> {
  final TextEditingController _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final word = _controller.text.trim();

    if (!AppLockService.isValidRecoveryWord(word)) {
      setState(() => _error = 'الرمز يجب أن يكون من 3 إلى 32 حرفاً');
      return;
    }

    FocusScope.of(context).unfocus();
    Navigator.of(context).pop(word);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('الرمز الاحتياطي'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'اختر كلمة سهلة التذكر ولا يعرفها غيرك (مثل اسمك أو اسم العائلة). '
            'ستحتاجها إذا نسيت رمز الدخول.',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            textAlign: TextAlign.center,
            maxLength: AppLockService.maxRecoveryWordLength,
            decoration: InputDecoration(
              hintText: 'الرمز الاحتياطي',
              errorText: _error,
              counterText: '',
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            FocusScope.of(context).unfocus();
            Navigator.of(context).pop();
          },
          child: const Text('إلغاء'),
        ),
        FilledButton(onPressed: _submit, child: const Text('تعيين')),
      ],
    );
  }
}

class _PinInputDialog extends StatefulWidget {
  final String title;
  final bool isSetup;

  const _PinInputDialog({required this.title, required this.isSetup});

  @override
  State<_PinInputDialog> createState() => _PinInputDialogState();
}

class _PinInputDialogState extends State<_PinInputDialog> {
  final TextEditingController _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final pin = _controller.text.trim();

    if (!AppLockService.isValidPinLength(pin)) {
      setState(() => _error = 'الرمز يجب أن يكون من 4 إلى 6 أرقام');
      return;
    }
    if (!RegExp(r'^\d+$').hasMatch(pin)) {
      setState(() => _error = 'الرمز يجب أن يحتوي على أرقام فقط');
      return;
    }

    FocusScope.of(context).unfocus();
    Navigator.of(context).pop(pin);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        obscureText: true,
        keyboardType: TextInputType.number,
        maxLength: AppLockService.maxPinLength,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 24, letterSpacing: 8),
        decoration: InputDecoration(
          hintText: '••••',
          errorText: _error,
          counterText: '',
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () {
            FocusScope.of(context).unfocus();
            Navigator.of(context).pop();
          },
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(widget.isSetup ? 'تعيين' : 'تأكيد'),
        ),
      ],
    );
  }
}
