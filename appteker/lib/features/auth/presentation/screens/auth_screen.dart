import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/features/auth/data/repositories/auth_repository.dart';
import 'package:aheeapp/features/auth/domain/entities/app_user.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';

const Color _wathaiqiEmerald = Color(0xFF0F5132);

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _identifierController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool? _isRegisterModeOverride;
  bool? _showCustomAccountFormOverride;
  bool? _showQuickCardsOverride;
  UserRole _selectedRole = UserRole.client;
  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _fullNameController.dispose();
    _identifierController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Color _activeAccentFor(bool isRegisterMode) =>
      isRegisterMode && _selectedRole == UserRole.client
          ? _wathaiqiEmerald
          : AppColors.primary;

  Future<void> _quickEnter(UserRole role) async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      await ref.read(authProvider.notifier).quickSwitchToRole(role);
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'تعذر الدخول السريع. يرجى المحاولة مرة أخرى.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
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
        await notifier.register(
          fullName: _fullNameController.text,
          identifier: _identifierController.text,
          phone: _phoneController.text,
          password: _passwordController.text,
          role: _selectedRole,
        );
      } else {
        await notifier.login(
          identifier: _identifierController.text,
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
    final hasCustomAccounts =
        ref.watch(hasCustomAuthAccountsProvider).asData?.value ?? false;
    final showCustomAccountForm =
        _showCustomAccountFormOverride ?? hasCustomAccounts;
    final isRegisterMode = _isRegisterModeOverride ?? !hasCustomAccounts;
    final showQuickCards = _showQuickCardsOverride ?? !hasCustomAccounts;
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
                  Text(
                    hasCustomAccounts
                        ? 'تسجيل الدخول إلى حسابك'
                        : 'مرحباً بك! اختر النظام الذي تريد فتحه',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    hasCustomAccounts
                        ? 'أدخل اسم المستخدم أو البريد وكلمة المرور لفتح حسابك، أو أنشئ حساباً جديداً مستقلاً.'
                        : 'اضغط على أي بطاقة للدخول السريع، أو أنشئ حساباً محمياً بكلمة مرور.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s20),

                  if (!hasCustomAccounts && showQuickCards) ...[
                    // 1-Tap Quick Launch Card: Wathaiqi
                    _QuickLaunchBannerCard(
                      title: 'وثائقي — متابعة الوثائق والمصاريف',
                      subtitle:
                          'تذكير انتهاء الهوية، الجواز، تأمين السيارة، عقد الإيجار، التقويم الهجري والميلادي، وحاسبة الادخار الشهري.',
                      buttonLabel: 'فتح تطبيق وثائقي الآن',
                      icon: Icons.verified_user_rounded,
                      color: _wathaiqiEmerald,
                      isLoading: _isSubmitting,
                      onTap: () => _quickEnter(UserRole.client),
                    ),
                    const SizedBox(height: AppSpacing.s12),

                    // 1-Tap Quick Launch Card: Doctor Clinic
                    _QuickLaunchBannerCard(
                      title: 'عيادتي — نظام الطبيب والمرضى',
                      subtitle:
                          'إدارة ملفات المرضى، الخطط العلاجية، الجلسات، والمواعيد والتنبيهات الطبية.',
                      buttonLabel: 'فتح نظام العيادة الآن',
                      icon: Icons.medical_services_rounded,
                      color: AppColors.primary,
                      isLoading: _isSubmitting,
                      onTap: () => _quickEnter(UserRole.doctor),
                    ),
                    const SizedBox(height: AppSpacing.s20),
                  ],

                  if (!hasCustomAccounts)
                    OutlinedButton.icon(
                      onPressed: () {
                        setState(() {
                          _showCustomAccountFormOverride =
                              !showCustomAccountForm;
                        });
                      },
                      icon: Icon(
                        showCustomAccountForm
                            ? Icons.keyboard_arrow_up
                            : Icons.person_add_alt_1_outlined,
                      ),
                      label: Text(
                        showCustomAccountForm
                            ? 'إخفاء نموذج الحساب المخصص'
                            : 'أو الدخول / إنشاء حساب خاص بكلمة مرور',
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),

                  if (showCustomAccountForm) ...[
                    const SizedBox(height: AppSpacing.s16),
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
                            Text(
                              'اختر نوع الحساب:',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.s8),
                            Row(
                              children: [
                                Expanded(
                                  child: _RoleSelectorCard(
                                    title: 'حساب وثائقي',
                                    subtitle: 'لمتابعة الوثائق والالتزامات',
                                    icon: Icons.folder_shared_outlined,
                                    color: _wathaiqiEmerald,
                                    selected: _selectedRole == UserRole.client,
                                    onTap: () => setState(
                                        () => _selectedRole = UserRole.client),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.s12),
                                Expanded(
                                  child: _RoleSelectorCard(
                                    title: 'حساب طبيب',
                                    subtitle: 'لإدارة المرضى والعيادة',
                                    icon: Icons.local_hospital_outlined,
                                    color: AppColors.primary,
                                    selected: _selectedRole == UserRole.doctor,
                                    onTap: () => setState(
                                        () => _selectedRole = UserRole.doctor),
                                  ),
                                ),
                              ],
                            ),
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
                                      labelText: _selectedRole == UserRole.doctor
                                          ? 'اسم الطبيب أو العيادة'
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
                                  controller: _identifierController,
                                  textInputAction: TextInputAction.next,
                                  keyboardType: TextInputType.emailAddress,
                                  decoration: InputDecoration(
                                    labelText:
                                        'اسم المستخدم أو البريد الإلكتروني',
                                    prefixIcon:
                                        const Icon(Icons.alternate_email),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  validator: (val) {
                                    if (val == null || val.trim().length < 3) {
                                      return 'الرجاء إدخال اسم مستخدم صالح (3 أحرف على الأقل)';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: AppSpacing.s12),
                                if (isRegisterMode) ...[
                                  TextFormField(
                                    controller: _phoneController,
                                    textInputAction: TextInputAction.next,
                                    keyboardType: TextInputType.phone,
                                    decoration: InputDecoration(
                                      labelText: 'رقم الجوال (اختياري)',
                                      prefixIcon:
                                          const Icon(Icons.phone_outlined),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.s12),
                                ],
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
                                        ? (_selectedRole == UserRole.client
                                            ? 'إنشاء حساب وثائقي والدخول'
                                            : 'إنشاء حساب طبيب والدخول')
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
                  ],

                  if (hasCustomAccounts) ...[
                    const SizedBox(height: AppSpacing.s16),
                    TextButton.icon(
                      onPressed: () {
                        setState(() {
                          _showQuickCardsOverride = !showQuickCards;
                        });
                      },
                      icon: Icon(
                        showQuickCards
                            ? Icons.keyboard_arrow_up
                            : Icons.flash_on_outlined,
                        size: 18,
                      ),
                      label: Text(
                        showQuickCards
                            ? 'إخفاء الدخول التجريبي السريع'
                            : 'أو فتح وضع تجريبي منفصل (بدون حساب)',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                    if (showQuickCards) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _isSubmitting
                                  ? null
                                  : () => _quickEnter(UserRole.client),
                              child: const Text('تجربة وثائقي'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _isSubmitting
                                  ? null
                                  : () => _quickEnter(UserRole.doctor),
                              child: const Text('تجربة العيادة'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],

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
                      child: Row(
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

class _QuickLaunchBannerCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String buttonLabel;
  final IconData icon;
  final Color color;
  final bool isLoading;
  final VoidCallback onTap;

  const _QuickLaunchBannerCard({
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    required this.icon,
    required this.color,
    required this.isLoading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: isLoading ? null : onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.45), width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: Colors.white, size: 26),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: isLoading ? null : onTap,
              style: FilledButton.styleFrom(
                backgroundColor: color,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: Text(
                buttonLabel,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
          ],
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
