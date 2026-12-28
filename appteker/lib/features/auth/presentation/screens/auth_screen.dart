import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/core/workspaces/workspace_registry.dart';
import 'package:aheeapp/features/auth/data/repositories/auth_repository.dart';
import 'package:aheeapp/features/auth/domain/entities/app_user.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool? _isRegisterModeOverride;
  final Set<AppWorkspace> _selectedWorkspaces = {AppWorkspace.documents};
  AppWorkspace _primaryWorkspace = AppWorkspace.documents;
  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Color _activeAccentFor(bool isRegisterMode) => isRegisterMode
      ? WorkspaceRegistry.of(_primaryWorkspace).accentColor
      : AppColors.primary;

  void _toggleWorkspace(AppWorkspace ws) {
    setState(() {
      if (_selectedWorkspaces.contains(ws)) {
        if (_selectedWorkspaces.length <= 1) {
          return;
        }
        _selectedWorkspaces.remove(ws);
        if (_primaryWorkspace == ws) {
          _primaryWorkspace = _selectedWorkspaces.first;
        }
      } else {
        _selectedWorkspaces.add(ws);
        if (_selectedWorkspaces.length == 1) {
          _primaryWorkspace = ws;
        }
      }
    });
  }

  Future<void> _submit(bool isRegisterMode) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final notifier = ref.read(authProvider.notifier);
      if (isRegisterMode) {
        final orderedEnabled = WorkspaceRegistry.all
            .map((d) => d.workspace)
            .where(_selectedWorkspaces.contains)
            .toList();
        await notifier.register(
          fullName: _fullNameController.text,
          identifier: _phoneController.text,
          phone: _phoneController.text,
          password: _passwordController.text,
          role: orderedEnabled.contains(AppWorkspace.doctor)
              ? UserRole.doctor
              : UserRole.client,
          initialWorkspace: _primaryWorkspace,
          enabledWorkspaces: orderedEnabled,
        );
      } else {
        await notifier.login(
          identifier: _phoneController.text,
          password: _passwordController.text,
        );
      }
    } on AuthException catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'حدث خطأ غير متوقع. يرجى المحاولة مرة أخرى.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hasAccountsAsync = ref.watch(hasRegisteredAccountsProvider);
    if (_isRegisterModeOverride == null && hasAccountsAsync.isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final hasAccounts = hasAccountsAsync.asData?.value ?? false;
    final isRegisterMode = _isRegisterModeOverride ?? !hasAccounts;
    final accent = _activeAccentFor(isRegisterMode);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            accent,
                            accent.withValues(alpha: 0.78),
                          ],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: accent.withValues(alpha: 0.25),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Icon(
                        isRegisterMode
                            ? Icons.auto_awesome_mosaic_rounded
                            : Icons.lock_person_rounded,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  Text(
                    'مُنظّم',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: accent,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isRegisterMode ? 'إنشاء حساب مخصّص' : 'تسجيل الدخول',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isRegisterMode
                        ? 'اختر الأنظمة التي تناسب استخدامك لتظهر لك فقط بدون أي ازدحام، ويمكنك تعديلها لاحقاً من الإعدادات.'
                        : 'أدخل رقم الهاتف وكلمة المرور لفتح حسابك.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s20),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.grey.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Mode Toggle (Login / Register)
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.06)
                                  : Colors.black.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _ModeTabButton(
                                    label: 'إنشاء حساب جديد',
                                    selected: isRegisterMode,
                                    accent: accent,
                                    onTap: () => setState(() {
                                      _isRegisterModeOverride = true;
                                      _errorMessage = null;
                                    }),
                                  ),
                                ),
                                Expanded(
                                  child: _ModeTabButton(
                                    label: 'تسجيل الدخول',
                                    selected: !isRegisterMode,
                                    accent: accent,
                                    onTap: () => setState(() {
                                      _isRegisterModeOverride = false;
                                      _errorMessage = null;
                                    }),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.s16),

                          if (isRegisterMode) ...[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'اختر المساحات التي تحتاجها:',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  '${_selectedWorkspaces.length} مفعّلة',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: accent,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.s8),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (int i = 0; i < 2; i++) ...[
                                  if (i > 0) const SizedBox(width: AppSpacing.s8),
                                  Expanded(
                                    child: _RoleSelectorCard(
                                      title: WorkspaceRegistry.all[i].shortTitle,
                                      subtitle:
                                          WorkspaceRegistry.all[i].subtitle,
                                      icon: WorkspaceRegistry.all[i].icon,
                                      color:
                                          WorkspaceRegistry.all[i].accentColor,
                                      selected: _selectedWorkspaces.contains(
                                        WorkspaceRegistry.all[i].workspace,
                                      ),
                                      onTap: () => _toggleWorkspace(
                                        WorkspaceRegistry.all[i].workspace,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: AppSpacing.s8),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (int i = 2;
                                    i < WorkspaceRegistry.all.length;
                                    i++) ...[
                                  if (i > 2) const SizedBox(width: AppSpacing.s8),
                                  Expanded(
                                    child: _RoleSelectorCard(
                                      title: WorkspaceRegistry.all[i].shortTitle,
                                      subtitle:
                                          WorkspaceRegistry.all[i].subtitle,
                                      icon: WorkspaceRegistry.all[i].icon,
                                      color:
                                          WorkspaceRegistry.all[i].accentColor,
                                      selected: _selectedWorkspaces.contains(
                                        WorkspaceRegistry.all[i].workspace,
                                      ),
                                      onTap: () => _toggleWorkspace(
                                        WorkspaceRegistry.all[i].workspace,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (_selectedWorkspaces.length > 1) ...[
                              const SizedBox(height: AppSpacing.s12),
                              Text(
                                'الشاشة الافتراضية عند الدخول:',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: WorkspaceRegistry.all
                                    .where((d) =>
                                        _selectedWorkspaces.contains(d.workspace))
                                    .map((d) {
                                  final isPrimary =
                                      _primaryWorkspace == d.workspace;
                                  return ChoiceChip(
                                    label: Text(
                                      d.shortTitle,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: isPrimary ? Colors.white : null,
                                      ),
                                    ),
                                    selected: isPrimary,
                                    selectedColor: d.accentColor,
                                    onSelected: (_) => setState(
                                      () => _primaryWorkspace = d.workspace,
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                            const SizedBox(height: AppSpacing.s16),
                          ],

                          Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (isRegisterMode) ...[
                                  TextFormField(
                                    controller: _fullNameController,
                                    textInputAction: TextInputAction.next,
                                    decoration: InputDecoration(
                                      labelText: _selectedWorkspaces
                                              .contains(AppWorkspace.doctor)
                                          ? 'اسم الطبيب أو صاحب الحساب'
                                          : 'الاسم الكامل',
                                      prefixIcon:
                                          const Icon(Icons.person_outline),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    validator: (val) {
                                      if (val == null ||
                                          val.trim().length < 2) {
                                        return 'الرجاء إدخال الاسم (حرفان على الأقل)';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: AppSpacing.s12),
                                ],
                                TextFormField(
                                  controller: _phoneController,
                                  textInputAction: TextInputAction.next,
                                  keyboardType: TextInputType.phone,
                                  autofillHints: const [
                                    AutofillHints.telephoneNumber,
                                  ],
                                  decoration: InputDecoration(
                                    labelText: 'رقم الهاتف',
                                    hintText: 'مثال: 771234567',
                                    prefixIcon: const Icon(
                                      Icons.phone_android_rounded,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  validator: (val) {
                                    if (val == null ||
                                        !AuthRepository.isValidPhone(val)) {
                                      return 'الرجاء إدخال رقم هاتف صحيح (7 إلى 15 رقماً)';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: AppSpacing.s12),
                                TextFormField(
                                  controller: _passwordController,
                                  obscureText: _obscurePassword,
                                  textInputAction: isRegisterMode
                                      ? TextInputAction.next
                                      : TextInputAction.done,
                                  onFieldSubmitted: (_) {
                                    if (!isRegisterMode) _submit(isRegisterMode);
                                  },
                                  decoration: InputDecoration(
                                    labelText: 'كلمة المرور',
                                    prefixIcon: const Icon(Icons.lock_outline),
                                    suffixIcon: IconButton(
                                      onPressed: () => setState(
                                        () => _obscurePassword =
                                            !_obscurePassword,
                                      ),
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                      ),
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  validator: (val) {
                                    if (val == null || val.length < 6) {
                                      return 'كلمة المرور يجب أن تكون 6 أحرف على الأقل';
                                    }
                                    return null;
                                  },
                                ),
                                if (isRegisterMode) ...[
                                  const SizedBox(height: AppSpacing.s12),
                                  TextFormField(
                                    controller: _confirmPasswordController,
                                    obscureText: _obscurePassword,
                                    textInputAction: TextInputAction.done,
                                    onFieldSubmitted: (_) =>
                                        _submit(isRegisterMode),
                                    decoration: InputDecoration(
                                      labelText: 'تأكيد كلمة المرور',
                                      prefixIcon:
                                          const Icon(Icons.lock_reset_outlined),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    validator: (val) {
                                      if (val != _passwordController.text) {
                                        return 'كلمتا المرور غير متطابقتين';
                                      }
                                      return null;
                                    },
                                  ),
                                ],
                                const SizedBox(height: AppSpacing.s16),
                                FilledButton(
                                  onPressed: _isSubmitting
                                      ? null
                                      : () => _submit(isRegisterMode),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: accent,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 14),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: Text(
                                    isRegisterMode
                                        ? 'إنشاء الحساب والدخول'
                                        : 'تسجيل الدخول',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                    ),
                  ),

                  if (_errorMessage != null) ...[
                    const SizedBox(height: AppSpacing.s12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.statusExpired.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color:
                              AppColors.statusExpired.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.error_outline,
                                color: AppColors.statusExpired,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _errorMessage!,
                                  style: const TextStyle(
                                    color: AppColors.statusExpired,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (isRegisterMode &&
                              _errorMessage!.contains('مسجّل مسبقاً')) ...[
                            const SizedBox(height: 8),
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: TextButton.icon(
                                onPressed: () => setState(() {
                                  _isRegisterModeOverride = false;
                                  _errorMessage = null;
                                }),
                                icon: const Icon(Icons.login_rounded, size: 18),
                                label: const Text('تسجيل الدخول بهذا الرقم'),
                              ),
                            ),
                          ],
                        ],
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

class _ModeTabButton extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _ModeTabButton({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? accent : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13,
            color: selected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _RoleSelectorCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _RoleSelectorCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.1)
              : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? color : Colors.grey.withValues(alpha: 0.28),
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, color: color, size: 22),
                Icon(
                  selected ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: selected ? color : Colors.grey,
                  size: 18,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: selected ? color : null,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
