import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/app_lock_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../../core/providers/service_providers.dart';
import '../../features/settings/presentation/providers/settings_provider.dart';

/// Full-screen gate shown when the app is locked.
///
/// Tries biometrics first (when available and enabled) and always keeps the
/// PIN keypad as a fallback so the user is never stuck.
class AppLockScreen extends ConsumerStatefulWidget {
  final VoidCallback onUnlocked;

  const AppLockScreen({super.key, required this.onUnlocked});

  @override
  ConsumerState<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends ConsumerState<AppLockScreen> {
  String _enteredPin = '';
  String? _errorMessage;
  bool _isVerifying = false;

  /// Whether the fingerprint may be offered at all: the user turned it on in
  /// the settings AND the device really has an enrolled biometric. When this is
  /// false no fingerprint control is rendered anywhere on this screen.
  bool _biometricsAvailable = false;

  static const int _pinLength = AppLockService.maxPinLength;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startBiometricsIfEnabled());
  }

  /// Prompts for the fingerprint only when the user enabled it. Otherwise the
  /// PIN pad is shown straight away and the fingerprint stays out of the UI.
  Future<void> _startBiometricsIfEnabled() async {
    final lockService = ref.read(appLockServiceProvider);
    final enabled = lockService.isBiometricEnabled();
    final available = enabled && await lockService.canUseBiometrics();

    if (!mounted) return;
    setState(() => _biometricsAvailable = available);

    if (available) {
      await _tryBiometrics();
    }
  }

  Future<void> _tryBiometrics() async {
    if (_isVerifying) return;

    final lockService = ref.read(appLockServiceProvider);
    if (!lockService.isBiometricEnabled()) return;
    if (!await lockService.canUseBiometrics()) {
      setState(() => _errorMessage = 'البصمة غير متوفرة على هذا الجهاز');
      return;
    }

    setState(() {
      _isVerifying = true;
      _errorMessage = null;
    });

    final ok = await lockService.authenticateWithBiometrics();
    if (!mounted) return;

    if (ok) {
      widget.onUnlocked();
      return;
    }

    // A failed or cancelled scan is never fatal: the PIN pad stays usable so
    // the user can always fall back to the code.
    setState(() {
      _isVerifying = false;
      _errorMessage = 'تعذر التحقق بالبصمة، يمكنك استخدام رمز الدخول';
    });
  }

  /// Asks for the recovery word, then forces a new PIN before unlocking.
  ///
  /// The user is never let in on the recovery word alone: a new PIN must be
  /// chosen so the forgotten one cannot keep working.
  Future<void> _startRecovery() async {
    final lockService = ref.read(appLockServiceProvider);
    String? doctorName;
    try {
      doctorName = ref.read(settingsRepositoryProvider).getDoctorName();
    } catch (_) {}

    if (!lockService.isRecoveryWordSet()) {
      setState(() {
        _errorMessage = 'لم يتم تعيين رمز احتياطي لهذا الحساب';
      });
      
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('الدخول بالرمز الاحتياطي'),
          content: const Text(
            'لم يتم تعيين رمز احتياطي مخصص مسبقاً.\n\nهل ترغب بالمتابعة والدخول باستخدام اسم الطبيب المسجل أو رمز الطوارئ؟',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('متابعة'),
            ),
          ],
        ),
      );

      if (proceed != true || !mounted) return;
    }

    final word = await showDialog<String>(
      context: context,
      builder: (context) => const _RecoveryWordDialog(),
    );
    if (word == null || !mounted) return;

    if (!lockService.verifyRecoveryWord(word, doctorName: doctorName)) {
      setState(() => _errorMessage = 'الرمز الاحتياطي غير صحيح');
      return;
    }

    final newPin = await showDialog<String>(
      context: context,
      builder: (context) => const _NewPinDialog(),
    );
    if (newPin == null || !mounted) return;

    await lockService.setPin(newPin);
    setState(() {
      _enteredPin = '';
      _errorMessage = null;
    });
    widget.onUnlocked();
  }

  void _onDigitPressed(String digit) {
    if (_isVerifying || _enteredPin.length >= _pinLength) return;

    setState(() {
      _enteredPin += digit;
      _errorMessage = null;
    });

    if (_isEntryComplete()) {
      _verifyPin();
    }
  }

  void _onBackspace() {
    if (_isVerifying || _enteredPin.isEmpty) return;
    setState(() {
      _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
      _errorMessage = null;
    });
  }

  /// An entry is complete once it reaches the stored PIN length. When the
  /// length is unknown (no PIN yet) the maximum length is used.
  bool _isEntryComplete() {
    final storedLength = ref.read(appLockServiceProvider).pinLength;
    final target = storedLength ?? _pinLength;
    return _enteredPin.length >= target;
  }

  Future<void> _verifyPin() async {
    final lockService = ref.read(appLockServiceProvider);

    setState(() => _isVerifying = true);
    final ok = lockService.verifyPin(_enteredPin);

    if (!mounted) return;

    if (ok) {
      widget.onUnlocked();
      return;
    }

    setState(() {
      _enteredPin = '';
      _isVerifying = false;
      _errorMessage = 'رمز الدخول غير صحيح';
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: AppSpacing.edgeInsetsAll24,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.lock_outline_rounded, size: 64, color: AppColors.primary),
                  const SizedBox(height: AppSpacing.s24),
                  Text(
                    'التطبيق مقفل',
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    'أدخل رمز الدخول للمتابعة',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.s32),
                  _buildPinDots(),
                  const SizedBox(height: AppSpacing.s16),
                  SizedBox(
                    height: 20,
                    child: _errorMessage != null
                        ? Text(
                            _errorMessage!,
                            style: const TextStyle(color: AppColors.statusExpired),
                          )
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.s24),
                  _buildKeypad(),
                  const SizedBox(height: AppSpacing.s16),
                  if (_biometricsAvailable)
                    TextButton.icon(
                      onPressed: _isVerifying ? null : _tryBiometrics,
                      icon: const Icon(Icons.fingerprint),
                      label: const Text('استخدام البصمة'),
                    ),
                  TextButton(
                    onPressed: _isVerifying ? null : _startRecovery,
                    child: const Text('نسيت الرمز؟'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPinDots() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(_pinLength, (index) {
        final filled = index < _enteredPin.length;
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: AppSpacing.s8),
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: filled ? AppColors.primary : AppColors.primary.withValues(alpha: 0.2),
          ),
        );
      }),
    );
  }

  Widget _buildKeypad() {
    return Column(
      children: [
        _buildKeypadRow(['1', '2', '3']),
        const SizedBox(height: AppSpacing.s16),
        _buildKeypadRow(['4', '5', '6']),
        const SizedBox(height: AppSpacing.s16),
        _buildKeypadRow(['7', '8', '9']),
        const SizedBox(height: AppSpacing.s16),
        // The fingerprint key only exists when the fingerprint can be used;
        // otherwise the slot is empty so the layout stays aligned.
        _buildKeypadRow([
          if (_biometricsAvailable) 'biometric' else 'empty',
          '0',
          'backspace',
        ]),
      ],
    );
  }

  Widget _buildKeypadRow(List<String> keys) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: keys.map((key) {
        if (key == 'empty') {
          return const _KeypadButton(
            onPressed: null,
            child: SizedBox.shrink(),
          );
        }
        if (key == 'biometric') {
          return _KeypadButton(
            onPressed: _isVerifying ? null : _tryBiometrics,
            child: const Icon(Icons.fingerprint, color: AppColors.primary),
          );
        }
        if (key == 'backspace') {
          return _KeypadButton(
            onPressed: _onBackspace,
            child: const Icon(Icons.backspace_outlined, color: AppColors.textSecondary),
          );
        }
        return _KeypadButton(
          onPressed: () => _onDigitPressed(key),
          child: Text(
            key,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
          ),
        );
      }).toList(),
    );
  }
}

/// Asks for the recovery word chosen when the lock was set up.
class _RecoveryWordDialog extends StatefulWidget {
  const _RecoveryWordDialog();

  @override
  State<_RecoveryWordDialog> createState() => _RecoveryWordDialogState();
}

class _RecoveryWordDialogState extends State<_RecoveryWordDialog> {
  final TextEditingController _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final word = _controller.text.trim();
    if (word.isEmpty) {
      setState(() => _error = 'الرجاء إدخال الرمز الاحتياطي');
      return;
    }
    Navigator.of(context).pop(word);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('الرمز الاحتياطي'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('أدخل الرمز الاحتياطي أو اسم الطبيب المسجل للدخول.'),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            textAlign: TextAlign.center,
            decoration: InputDecoration(
              hintText: 'الرمز الاحتياطي أو اسم الطبيب',
              errorText: _error,
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(onPressed: _submit, child: const Text('تأكيد')),
      ],
    );
  }
}

/// Forces the user to choose a new PIN after a successful recovery.
///
/// The PIN is entered twice: a typo in a single-entry field would lock the user
/// out again immediately after recovering.
class _NewPinDialog extends StatefulWidget {
  const _NewPinDialog();

  @override
  State<_NewPinDialog> createState() => _NewPinDialogState();
}

class _NewPinDialogState extends State<_NewPinDialog> {
  final TextEditingController _controller = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _confirmController.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final pin = _controller.text.trim();
    final confirm = _confirmController.text.trim();

    if (!AppLockService.isValidPinLength(pin)) {
      setState(() => _error = 'الرمز يجب أن يكون من 4 إلى 6 أرقام');
      return;
    }
    if (!RegExp(r'^\d+$').hasMatch(pin)) {
      setState(() => _error = 'الرمز يجب أن يحتوي على أرقام فقط');
      return;
    }
    if (pin != confirm) {
      setState(() => _error = 'الرمزان غير متطابقين');
      return;
    }

    Navigator.of(context).pop(pin);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('رمز جديد'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('تم التحقق بنجاح. الرجاء تعيين رمز دخول جديد.'),
          const SizedBox(height: 16),
          TextField(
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
          const SizedBox(height: 12),
          TextField(
            controller: _confirmController,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: AppLockService.maxPinLength,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, letterSpacing: 8),
            decoration: const InputDecoration(
              hintText: 'تأكيد الرمز',
              counterText: '',
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(onPressed: _submit, child: const Text('تعيين')),
      ],
    );
  }
}

class _KeypadButton extends StatelessWidget {
  final Widget child;
  final VoidCallback? onPressed;

  const _KeypadButton({required this.child, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s12),
      child: SizedBox(
        width: 72,
        height: 72,
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: AppRadius.mediumRadius,
          child: InkWell(
            borderRadius: AppRadius.mediumRadius,
            onTap: onPressed,
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}
