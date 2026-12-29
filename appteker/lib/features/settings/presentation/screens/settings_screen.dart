import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aheeapp/core/localization/app_strings.dart';
import 'package:aheeapp/core/services/currency_converter.dart';
import 'package:aheeapp/core/widgets/app_user_guide_screen.dart';
import 'package:aheeapp/core/widgets/brand_logo_picker.dart';
import 'package:aheeapp/core/widgets/exit_confirmation_dialog.dart';
import 'package:aheeapp/core/widgets/home_widget_preview_sheet.dart';
import 'package:aheeapp/core/workspaces/workspace_manager_sheet.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import '../../../../core/constants/notification_sounds.dart';
import '../providers/settings_provider.dart';
import '../widgets/notification_sound_picker_sheet.dart';
import '../widgets/settings_section_title.dart';
import '../widgets/backup_settings_section.dart';
import '../widgets/alarm_sound_test_tile.dart';
import '../widgets/battery_optimization_tile.dart';
import '../widgets/app_lock_settings_section.dart';
import '../../../../core/providers/theme_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final themeMode = ref.watch(themeProvider);
    final isDarkMode = themeMode == ThemeMode.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('الإعدادات'),
      ),
      body: ListView(
        padding: AppSpacing.edgeInsetsAll16,
        children: [
          const SettingsSectionTitle('بيانات الطبيب والعيادة'),
          const SizedBox(height: AppSpacing.s12),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: AppColors.primary.withValues(alpha: 0.2)),
            ),
            child: ListTile(
              leading: BrandLogoAvatar(
                logoBase64: settings.clinicLogoBase64,
                fallbackIcon: Icons.person,
                accentColor: AppColors.primary,
                size: 44,
              ),
              title: const Text(
                'اسم الطبيب / العيادة والشعار',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                settings.doctorName,
                style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600),
              ),
              trailing: const Icon(Icons.edit_outlined, color: AppColors.primary),
              onTap: () => _showDoctorNameDialog(context, ref, settings),
            ),
          ),

          const SizedBox(height: AppSpacing.s24),
          const Divider(),
          const SizedBox(height: AppSpacing.s16),

          const SettingsSectionTitle('المظهر واللغة والجاهزية العالمية'),
          const SizedBox(height: AppSpacing.s16),
          SwitchListTile(
            title: const Text('الوضع الليلي'),
            subtitle: const Text('تفعيل الواجهة الداكنة للتطبيق'),
            value: isDarkMode,
            onChanged: (value) {
              ref.read(themeProvider.notifier).toggleTheme(value);
            },
            activeTrackColor: AppColors.primary.withValues(alpha: 0.3),
            activeThumbColor: AppColors.primary,
            secondary: Icon(isDarkMode ? Icons.dark_mode : Icons.light_mode, color: AppColors.primary),
          ),
          ListTile(
            leading: const Icon(Icons.translate_rounded, color: AppColors.primary),
            title: const Text('لغة التطبيق'),
            subtitle: const Text('العربية / English / Français'),
            trailing: DropdownButton<AppLanguage>(
              value: ref.watch(appLocaleProvider),
              items: AppLanguage.values
                  .map((l) => DropdownMenuItem(value: l, child: Text(l.nativeLabel)))
                  .toList(),
              onChanged: (lang) {
                if (lang != null) {
                  ref.read(appLocaleProvider.notifier).setLanguage(lang);
                }
              },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.currency_exchange_rounded, color: AppColors.primary),
            title: const Text('محول العملات الذكي'),
            subtitle: const Text('تحويل فوري بين الريال والدولار والدرهم واليورو'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => showCurrencyConverterSheet(
              context,
              ref,
              currentCurrency: 'YER',
            ),
          ),
          ListTile(
            leading: const Icon(Icons.widgets_outlined, color: AppColors.primary),
            title: const Text('ويدجت الشاشة الرئيسية'),
            subtitle: const Text('عرض مبيعات اليوم والمهمة القادمة وأقرب وثيقة منتهية'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => showHomeWidgetPreviewSheet(context),
          ),

          const SizedBox(height: AppSpacing.s32),
          const Divider(),
          const SizedBox(height: AppSpacing.s16),

          const SettingsSectionTitle('التنبيهات'),
          const SizedBox(height: AppSpacing.s16),
          SwitchListTile(
            title: const Text('تفعيل التنبيهات'),
            subtitle: const Text('تلقي إشعارات قبل انتهاء العلاج'),
            value: settings.notificationsEnabled,
            onChanged: (value) {
              ref.read(settingsProvider.notifier).updateNotificationsEnabled(value);
            },
            activeTrackColor: AppColors.primary.withValues(alpha: 0.3),
            activeThumbColor: AppColors.primary,
          ),
          const SizedBox(height: AppSpacing.s16),
          ListTile(
            title: const Text('التنبيه قبل'),
            subtitle: const Text('عدد الأيام قبل انتهاء العلاج للتنبيه'),
            trailing: DropdownButton<int>(
              value: settings.reminderDaysBefore,
              items: const [
                DropdownMenuItem(value: 1, child: Text('1 يوم')),
                DropdownMenuItem(value: 2, child: Text('2 يومان')),
                DropdownMenuItem(value: 3, child: Text('3 أيام')),
                DropdownMenuItem(value: 5, child: Text('5 أيام')),
                DropdownMenuItem(value: 7, child: Text('7 أيام')),
              ],
              onChanged: settings.notificationsEnabled
                  ? (value) {
                      if (value != null) {
                        ref.read(settingsProvider.notifier).updateReminderDays(value);
                      }
                    }
                  : null,
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          ListTile(
            title: const Text('تكرار التذكير'),
            subtitle: const Text('إعادة التذكير كل عدة ساعات في نفس اليوم'),
            trailing: DropdownButton<int>(
              value: settings.repeatIntervalHours,
              items: const [
                DropdownMenuItem(value: 4, child: Text('كل 4 ساعات')),
                DropdownMenuItem(value: 6, child: Text('كل 6 ساعات')),
                DropdownMenuItem(value: 8, child: Text('كل 8 ساعات')),
                DropdownMenuItem(value: 12, child: Text('كل 12 ساعة')),
              ],
              onChanged: settings.notificationsEnabled
                  ? (value) {
                      if (value != null) {
                        ref.read(settingsProvider.notifier).updateRepeatIntervalHours(value);
                      }
                    }
                  : null,
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          ListTile(
            leading: const Icon(Icons.alarm, color: AppColors.primary),
            title: const Text('وقت التنبيه الأول'),
            subtitle: Text(_formatHour(settings.alarmHour)),
            enabled: settings.notificationsEnabled,
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: settings.notificationsEnabled
                ? () => _showAlarmHourPicker(context, ref, settings.alarmHour)
                : null,
          ),
          const SizedBox(height: AppSpacing.s16),
          ListTile(
            leading: const Icon(Icons.music_note, color: AppColors.primary),
            title: const Text('نغمة التنبيه'),
            subtitle: Text(
              '${AppNotificationSounds.getById(settings.notificationSound).title} (تخترق الصامت)',
            ),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            enabled: settings.notificationsEnabled,
            onTap: settings.notificationsEnabled
                ? () => NotificationSoundPickerSheet.show(
                      context,
                      settings.notificationSound,
                    )
                : null,
          ),
          const SizedBox(height: AppSpacing.s16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.save_outlined),
              label: const Text('حفظ إعدادات التنبيهات'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('✓ تم حفظ الإعدادات بنجاح'),
                    backgroundColor: Colors.green,
                    duration: Duration(seconds: 2),
                  ),
                );
              },
            ),
          ),
          const BatteryOptimizationTile(),
          AlarmSoundTestTile(
            soundId: settings.notificationSound,
            enabled: settings.notificationsEnabled,
          ),
          const SizedBox(height: AppSpacing.s32),
          const Divider(),
          const SizedBox(height: AppSpacing.s16),

          const BackupSettingsSection(),

          const SizedBox(height: AppSpacing.s32),
          const Divider(),
          const SizedBox(height: AppSpacing.s16),

          const AppLockSettingsSection(),

          const SizedBox(height: AppSpacing.s24),
          const Divider(),
          const SizedBox(height: AppSpacing.s16),

          const SettingsSectionTitle('المساحات والخصوصية'),
          const SizedBox(height: AppSpacing.s8),
          ListTile(
            leading: const Icon(Icons.tune_rounded, color: AppColors.primary),
            title: const Text('تخصيص المساحات الظاهرة'),
            subtitle: const Text('إظهار أو إخفاء وثائقي والعيادة والصيدلي وإدارة الوقت'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => showWorkspaceManagerSheet(context, ref),
          ),
          ListTile(
            leading: const Icon(Icons.menu_book_outlined, color: AppColors.primary),
            title: const Text('كيف تستخدم التطبيق؟ (الدليل التفاعلي)'),
            subtitle: const Text('خطوات مرقّمة لشرح كل المساحات + الجولة الترحيبية'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => openAppUserGuide(context),
          ),
          ListTile(
            leading: const Icon(Icons.verified_user_outlined, color: AppColors.primary),
            title: const Text('عن التطبيق والمطور والخصوصية'),
            subtitle: const Text('تطوير سلمان الصباحي · الخصوصية والحفظ المحلي'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => showPrivacyAndAboutDialog(context),
          ),
          ListTile(
            leading: const Icon(Icons.share_outlined, color: AppColors.primary),
            title: const Text('مشاركة التطبيق'),
            subtitle: const Text('شارك تطبيق مُنظّم مع زملائك وأصدقائك'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: shareMunazzamApp,
          ),
          ListTile(
            leading: const Icon(Icons.star_outline_rounded, color: Colors.amber),
            title: const Text('تقييم التطبيق وإرسال رأيك'),
            subtitle: const Text('قيّم تجربتك أو تواصل مباشرة مع المطور'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => showAppRatingDialog(context),
          ),

          const SizedBox(height: AppSpacing.s24),
          const Divider(),
          const SizedBox(height: AppSpacing.s16),

          ListTile(
            onTap: () => _confirmLogout(context, ref),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: AppColors.primary.withValues(alpha: 0.25)),
            ),
            leading: const Icon(Icons.logout_rounded, color: AppColors.primary),
            title: const Text(
              'تسجيل الخروج / تبديل الحساب',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              ref.watch(authProvider).asData?.value?.identifier ?? 'التبديل بين حساب الطبيب وحساب وثائقي',
              style: const TextStyle(fontSize: 12),
            ),
          ),

          const SizedBox(height: AppSpacing.s12),

          ListTile(
            onTap: () => showExitConfirmationDialog(context),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: AppColors.statusExpired.withValues(alpha: 0.3)),
            ),
            tileColor: AppColors.statusExpired.withValues(alpha: 0.05),
            leading: const Icon(Icons.exit_to_app_rounded, color: AppColors.statusExpired),
            title: const Text(
              'الخروج من التطبيق',
              style: TextStyle(
                color: AppColors.statusExpired,
                fontWeight: FontWeight.bold,
              ),
            ),
            subtitle: const Text(
              'إغلاق التطبيق وتأكيد الخروج',
              style: TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تسجيل الخروج'),
        content: const Text(
          'ستبقى جميع بيانات العيادة محفوظة، ويمكنك تسجيل الدخول مرة أخرى أو إنشاء/فتح حساب وثائقي.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تسجيل الخروج'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(authProvider.notifier).logout();
    }
  }

  void _showDoctorNameDialog(
    BuildContext context,
    WidgetRef ref,
    NotificationSettings current,
  ) {
    showDialog<void>(
      context: context,
      builder: (_) => _DoctorClinicIdentityDialog(current: current),
    );
  }

  String _formatHour(int hour) {
    final period = hour >= 12 ? 'م' : 'ص';
    final displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
    return '$displayHour:00 $period';
  }

  Future<void> _showAlarmHourPicker(BuildContext context, WidgetRef ref, int currentHour) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: currentHour, minute: 0),
      helpText: 'اختر وقت التنبيه الأول',
      confirmText: 'تأكيد',
      cancelText: 'إلغاء',
    );
    if (picked != null) {
      await ref.read(settingsProvider.notifier).updateAlarmHour(picked.hour);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✓ وقت التنبيه: ${_formatHour(picked.hour)}'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }
}

class _DoctorClinicIdentityDialog extends ConsumerStatefulWidget {
  final NotificationSettings current;

  const _DoctorClinicIdentityDialog({required this.current});

  @override
  ConsumerState<_DoctorClinicIdentityDialog> createState() =>
      _DoctorClinicIdentityDialogState();
}

class _DoctorClinicIdentityDialogState
    extends ConsumerState<_DoctorClinicIdentityDialog> {
  late final TextEditingController _controller;
  late String _logo;
  late String _stamp;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.current.doctorName);
    _logo = widget.current.clinicLogoBase64;
    _stamp = widget.current.clinicStampBase64;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final newName = _controller.text.trim();
      final notifier = ref.read(settingsProvider.notifier);
      if (newName.isNotEmpty) {
        await notifier.updateDoctorName(newName);
      }
      await notifier.updateClinicLogo(_logo);
      await notifier.updateClinicStamp(_stamp);
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حفظ هوية العيادة: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('هوية العيادة والختم الرقمي'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Column(
                  children: [
                    BrandLogoAvatar(
                      logoBase64: _logo,
                      fallbackIcon: Icons.local_hospital_outlined,
                      accentColor: AppColors.primary,
                      size: 56,
                    ),
                    const SizedBox(height: 4),
                    const Text('الشعار', style: TextStyle(fontSize: 11)),
                  ],
                ),
                Column(
                  children: [
                    DigitalStampBadge(
                      stampBase64: _stamp,
                      entityName: _controller.text,
                      accentColor: AppColors.primary,
                      size: 58,
                    ),
                    const SizedBox(height: 4),
                    const Text('الختم الرقمي', style: TextStyle(fontSize: 11)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              alignment: WrapAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: () async {
                    final picked = await pickBrandLogoBase64(context);
                    if (picked != null && mounted) {
                      setState(() => _logo = picked);
                    }
                  },
                  icon: const Icon(Icons.image_outlined, size: 17),
                  label: Text(_logo.isEmpty ? 'رفع الشعار' : 'تغيير الشعار'),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final picked = await pickBrandLogoBase64(context);
                    if (picked != null && mounted) {
                      setState(() => _stamp = picked);
                    }
                  },
                  icon: const Icon(Icons.approval_outlined, size: 17),
                  label: Text(_stamp.isEmpty ? 'رفع صورة ختم' : 'تغيير الختم'),
                ),
                if (_logo.isNotEmpty || _stamp.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(() {
                      _logo = '';
                      _stamp = '';
                    }),
                    child: const Text(
                      'إعادة الافتراضي',
                      style: TextStyle(
                        color: AppColors.statusExpired,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _controller,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'اسم الطبيب أو العيادة',
                hintText: 'مثال: عاهد الشاوش',
                border: OutlineInputBorder(),
              ),
              autofocus: true,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving
              ? null
              : () {
                  FocusScope.of(context).unfocus();
                  Navigator.pop(context);
                },
          child: const Text('إلغاء'),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('حفظ'),
        ),
      ],
    );
  }
}
