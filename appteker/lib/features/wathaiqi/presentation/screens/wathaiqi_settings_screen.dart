import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:aheeapp/core/constants/notification_sounds.dart';
import 'package:aheeapp/core/providers/theme_provider.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/core/widgets/about_developer_dialog.dart';
import 'package:aheeapp/core/widgets/app_user_guide_screen.dart';
import 'package:aheeapp/core/workspaces/workspace_manager_sheet.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/settings/presentation/widgets/alarm_sound_test_tile.dart';
import 'package:aheeapp/features/settings/presentation/widgets/app_lock_settings_section.dart';
import 'package:aheeapp/features/settings/presentation/widgets/backup_settings_section.dart';
import 'package:aheeapp/features/settings/presentation/widgets/battery_optimization_tile.dart';
import 'package:aheeapp/features/settings/presentation/widgets/notification_sound_picker_sheet.dart';
import 'package:aheeapp/features/settings/presentation/widgets/settings_section_title.dart';
import 'package:aheeapp/features/wathaiqi/data/device_calendar_bridge.dart';
import 'package:aheeapp/features/wathaiqi/data/wathaiqi_presets.dart';
import 'package:aheeapp/features/wathaiqi/presentation/providers/wathaiqi_provider.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_main_layout_screen.dart';

class WathaiqiSettingsScreen extends ConsumerWidget {
  const WathaiqiSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).asData?.value;
    final settings = ref.watch(wathaiqiSettingsProvider);
    final docs = ref.watch(wathaiqiDocumentsProvider).asData?.value ?? const [];
    final docsCount = docs.length;
    final timedDocsCount = docs.where((d) => d.reminderEnabled).length;
    final isDarkMode = ref.watch(themeProvider) == ThemeMode.dark;

    const reminderDayOptions = [0, 1, 2, 3, 5, 7, 14, 21, 30, 45, 60, 90];
    final safeReminderDays = reminderDayOptions.contains(settings.defaultReminderDays)
        ? settings.defaultReminderDays
        : 30;

    const repeatHourOptions = [0, 2, 4, 6, 8, 12];
    final safeRepeatHours = repeatHourOptions.contains(settings.repeatIntervalHours)
        ? settings.repeatIntervalHours
        : 0;

    return Scaffold(
      appBar: AppBar(title: const Text('حسابي وإعدادات وثائقي')),
      body: ListView(
        padding: AppSpacing.edgeInsetsAll16,
        children: [
          // Account Card
          const SettingsSectionTitle('بيانات الحساب'),
          const SizedBox(height: AppSpacing.s12),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: wathaiqiPrimaryColor.withValues(alpha: 0.3),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor:
                            wathaiqiPrimaryColor.withValues(alpha: 0.14),
                        child: const Icon(
                          Icons.person_outline,
                          color: wathaiqiPrimaryColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.fullName ?? 'مستخدم وثائقي',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${user?.identifier ?? ''} · حساب موحّد متعدد المساحات',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _confirmLogout(context, ref),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.statusExpired,
                        side: BorderSide(
                          color: AppColors.statusExpired.withValues(alpha: 0.4),
                        ),
                      ),
                      icon: const Icon(Icons.logout),
                      label: const Text('تسجيل الخروج / تبديل الحساب'),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: AppSpacing.s24),
          const Divider(),
          const SizedBox(height: AppSpacing.s16),

          // Notifications & Timing (matching Doctor Settings layout & precision)
          const SettingsSectionTitle('التنبيهات وتوقيت التذكير'),
          const SizedBox(height: AppSpacing.s8),
          SwitchListTile(
            secondary: const Icon(
              Icons.notifications_active_outlined,
              color: wathaiqiPrimaryColor,
            ),
            title: const Text('تفعيل التنبيهات'),
            subtitle: Text(
              !settings.notificationsEnabled
                  ? 'الإشعارات متوقفة — لن يصل أي إشعار'
                  : timedDocsCount == 0
                      ? 'لا توجد مهام موقّتة حالياً — لن يتم إرسال أي إشعار'
                      : 'يرسل تنبيهات لـ $timedDocsCount مهمة/وثيقة موقّتة فقط',
              style: const TextStyle(fontSize: 12),
            ),
            value: settings.notificationsEnabled,
            activeTrackColor: wathaiqiPrimaryColor.withValues(alpha: 0.3),
            activeThumbColor: wathaiqiPrimaryColor,
            onChanged: (val) => ref
                .read(wathaiqiSettingsProvider.notifier)
                .setNotificationsEnabled(val),
          ),
          const SizedBox(height: AppSpacing.s8),
          ListTile(
            title: const Text('التنبيه قبل'),
            subtitle: const Text('عدد الأيام الافتراضي قبل الموعد للتذكير'),
            trailing: DropdownButton<int>(
              value: safeReminderDays,
              items: reminderDayOptions
                  .map(
                    (d) => DropdownMenuItem(
                      value: d,
                      child: Text(d == 0 ? 'نفس اليوم' : '$d يوم'),
                    ),
                  )
                  .toList(),
              onChanged: settings.notificationsEnabled
                  ? (val) {
                      if (val != null) {
                        ref
                            .read(wathaiqiSettingsProvider.notifier)
                            .setDefaultReminderDays(val);
                      }
                    }
                  : null,
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
          ListTile(
            title: const Text('تكرار التذكير بالساعة'),
            subtitle: const Text('إعادة التذكير كل عدة ساعات في نفس اليوم'),
            trailing: DropdownButton<int>(
              value: safeRepeatHours,
              items: const [
                DropdownMenuItem(value: 0, child: Text('مرة واحدة (بدون تكرار)')),
                DropdownMenuItem(value: 2, child: Text('كل ساعتين')),
                DropdownMenuItem(value: 4, child: Text('كل 4 ساعات')),
                DropdownMenuItem(value: 6, child: Text('كل 6 ساعات')),
                DropdownMenuItem(value: 8, child: Text('كل 8 ساعات')),
                DropdownMenuItem(value: 12, child: Text('كل 12 ساعة')),
              ],
              onChanged: settings.notificationsEnabled
                  ? (val) {
                      if (val != null) {
                        ref
                            .read(wathaiqiSettingsProvider.notifier)
                            .setRepeatIntervalHours(val);
                      }
                    }
                  : null,
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
          ListTile(
            leading: const Icon(Icons.alarm, color: wathaiqiPrimaryColor),
            title: const Text('وقت التنبيه الأول'),
            subtitle: Text(settings.formattedAlarmTime),
            enabled: settings.notificationsEnabled,
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: settings.notificationsEnabled
                ? () => _showAlarmTimePicker(
                      context,
                      ref,
                      settings.alarmHour,
                      settings.alarmMinute,
                    )
                : null,
          ),
          const SizedBox(height: AppSpacing.s8),
          ListTile(
            leading: const Icon(Icons.music_note, color: wathaiqiPrimaryColor),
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
                      accentColor: wathaiqiPrimaryColor,
                      onSoundSelected: (soundId) {
                        ref
                            .read(wathaiqiSettingsProvider.notifier)
                            .setNotificationSound(soundId);
                      },
                    )
                : null,
          ),
          const SizedBox(height: AppSpacing.s12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.save_outlined),
              label: const Text('حفظ إعدادات التنبيهات'),
              style: ElevatedButton.styleFrom(
                backgroundColor: wathaiqiPrimaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () async {
                await ref
                    .read(wathaiqiDocumentsProvider.notifier)
                    .rescheduleAll();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('✓ تم حفظ إعدادات التنبيهات وتحديث المواعيد'),
                      backgroundColor: Colors.green,
                      duration: Duration(seconds: 2),
                    ),
                  );
                }
              },
            ),
          ),
          const BatteryOptimizationTile(accentColor: wathaiqiPrimaryColor),
          AlarmSoundTestTile(
            soundId: settings.notificationSound,
            accentColor: wathaiqiPrimaryColor,
            enabled: settings.notificationsEnabled,
          ),

          const SizedBox(height: AppSpacing.s24),
          const Divider(),
          const SizedBox(height: AppSpacing.s16),

          // Display Preferences
          const SettingsSectionTitle('تفضيلات العرض'),
          const SizedBox(height: AppSpacing.s8),
          ListTile(
            leading:
                const Icon(Icons.payments_outlined, color: wathaiqiPrimaryColor),
            title: const Text('العملة الأساسية'),
            trailing: DropdownButton<String>(
              value: settings.currency,
              items: wathaiqiCurrencies
                  .map(
                    (c) => DropdownMenuItem(
                      value: c.code,
                      child: Text(c.symbol),
                    ),
                  )
                  .toList(),
              onChanged: (code) {
                if (code != null) {
                  ref.read(wathaiqiSettingsProvider.notifier).setCurrency(code);
                }
              },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.warning_amber_outlined,
                color: wathaiqiPrimaryColor),
            title: const Text('عتبة الحالة العاجلة'),
            trailing: DropdownButton<int>(
              value: settings.urgentThresholdDays,
              items: const [3, 7, 10, 14, 21, 30]
                  .map((d) => DropdownMenuItem(value: d, child: Text('$d يوم')))
                  .toList(),
              onChanged: (val) {
                if (val != null) {
                  ref
                      .read(wathaiqiSettingsProvider.notifier)
                      .setUrgentThresholdDays(val);
                }
              },
            ),
          ),
          SwitchListTile(
            secondary: const Icon(
              Icons.calendar_today_outlined,
              color: wathaiqiPrimaryColor,
            ),
            title: const Text('إظهار التاريخ الهجري'),
            subtitle: const Text('عرض التاريخ الهجري بجانب الميلادي في التقويم والوثائق'),
            value: settings.showHijriDates,
            activeThumbColor: wathaiqiPrimaryColor,
            onChanged: (val) =>
                ref.read(wathaiqiSettingsProvider.notifier).setShowHijriDates(val),
          ),
          SwitchListTile(
            secondary: Icon(
              isDarkMode ? Icons.dark_mode : Icons.light_mode,
              color: wathaiqiPrimaryColor,
            ),
            title: const Text('الوضع الليلي'),
            value: isDarkMode,
            activeThumbColor: wathaiqiPrimaryColor,
            onChanged: (val) =>
                ref.read(themeProvider.notifier).toggleTheme(val),
          ),

          const SizedBox(height: AppSpacing.s24),
          const Divider(),
          const SizedBox(height: AppSpacing.s16),

          const BackupSettingsSection(accentColor: wathaiqiPrimaryColor),

          const SizedBox(height: AppSpacing.s24),
          const Divider(),
          const SizedBox(height: AppSpacing.s16),

          // Wathaiqi-only Export & Sample Data
          SettingsSectionTitle('تصدير وثائقي الخاص ($docsCount وثيقة)'),
          const SizedBox(height: AppSpacing.s8),
          ListTile(
            leading: const Icon(Icons.event_available_outlined,
                color: wathaiqiPrimaryColor),
            title: const Text('تصدير تذكيرات التقويم (.ics)'),
            subtitle: const Text('مزامنة مواعيد التجديد مع تقويم الهاتف'),
            onTap: () => _exportICS(context, ref),
          ),
          ListTile(
            leading: const Icon(Icons.upload_file, color: wathaiqiPrimaryColor),
            title: const Text('تصدير نسخة احتياطية (JSON)'),
            subtitle: const Text('حفظ ومشاركة وثائق حسابك الحالي'),
            onTap: () => _exportBackup(context, ref),
          ),
          ListTile(
            leading: const Icon(Icons.file_download, color: wathaiqiPrimaryColor),
            title: const Text('استيراد نسخة احتياطية'),
            subtitle: const Text('استعادة الوثائق من ملف JSON'),
            onTap: () => _importBackup(context, ref),
          ),
          ListTile(
            leading: const Icon(Icons.auto_awesome_outlined,
                color: wathaiqiPrimaryColor),
            title: const Text('تحميل أمثلة جاهزة للتجربة'),
            onTap: () async {
              await ref.read(wathaiqiDocumentsProvider.notifier).loadSampleData();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('تم تحميل البيانات التجريبية.')),
                );
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline,
                color: AppColors.statusExpired),
            title: const Text(
              'مسح جميع وثائق هذا الحساب',
              style: TextStyle(color: AppColors.statusExpired),
            ),
            onTap: () => _confirmClearAll(context, ref),
          ),

          const SizedBox(height: AppSpacing.s24),
          const Divider(),
          const SizedBox(height: AppSpacing.s16),

          // Reuse existing App Lock section (PIN + Biometrics + Recovery Word)
          const AppLockSettingsSection(),

          const SizedBox(height: AppSpacing.s24),
          const Divider(),
          const SizedBox(height: AppSpacing.s16),

          const SettingsSectionTitle('المساحات والخصوصية'),
          const SizedBox(height: AppSpacing.s8),
          ListTile(
            leading:
                const Icon(Icons.tune_rounded, color: wathaiqiPrimaryColor),
            title: const Text('تخصيص المساحات الظاهرة'),
            subtitle: const Text(
                'إظهار أو إخفاء وثائقي والعيادة والصيدلي وإدارة الوقت'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => showWorkspaceManagerSheet(context, ref),
          ),
          ListTile(
            leading: const Icon(Icons.menu_book_outlined,
                color: wathaiqiPrimaryColor),
            title: const Text('كيف تستخدم التطبيق؟ (الدليل التفاعلي)'),
            subtitle:
                const Text('خطوات مرقّمة لشرح كل المساحات + الجولة الترحيبية'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => openAppUserGuide(context),
          ),
          ListTile(
            leading: const Icon(Icons.verified_user_outlined,
                color: wathaiqiPrimaryColor),
            title: const Text('عن التطبيق والمطور والخصوصية'),
            subtitle: const Text('تطوير سلمان الصباحي · الخصوصية والحفظ المحلي'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => showPrivacyAndAboutDialog(context),
          ),
          ListTile(
            leading:
                const Icon(Icons.share_outlined, color: wathaiqiPrimaryColor),
            title: const Text('مشاركة التطبيق'),
            subtitle: const Text('شارك تطبيق مُنظّم مع عائلتك وأصدقائك'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: shareMunazzamApp,
          ),
          ListTile(
            leading:
                const Icon(Icons.star_outline_rounded, color: Colors.amber),
            title: const Text('تقييم التطبيق وإرسال رأيك'),
            subtitle: const Text('قيّم تجربتك أو تواصل مباشرة مع المطور'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => showAppRatingDialog(context),
          ),
        ],
      ),
    );
  }

  Future<void> _showAlarmTimePicker(
    BuildContext context,
    WidgetRef ref,
    int currentHour,
    int currentMinute,
  ) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: currentHour, minute: currentMinute),
      helpText: 'اختر وقت التنبيه الأول',
      confirmText: 'تأكيد',
      cancelText: 'إلغاء',
    );
    if (picked != null) {
      await ref
          .read(wathaiqiSettingsProvider.notifier)
          .setAlarmTime(picked.hour, picked.minute);
      if (context.mounted) {
        final period = picked.hour >= 12 ? 'م' : 'ص';
        final dh = picked.hour == 0
            ? 12
            : (picked.hour > 12 ? picked.hour - 12 : picked.hour);
        final mm = picked.minute.toString().padLeft(2, '0');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✓ وقت التنبيه: $dh:$mm $period'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Future<void> _exportICS(BuildContext context, WidgetRef ref) async {
    try {
      final docs = ref.read(wathaiqiDocumentsProvider).asData?.value ?? [];
      if (docs.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('لا توجد وثائق أو مواعيد لتصديرها.')),
        );
        return;
      }
      final settings = ref.read(wathaiqiSettingsProvider);
      final opened = await DeviceCalendarBridge.openAllEventsInDeviceCalendar(
        docs,
        settings,
      );
      if (!opened && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر فتح تقويم الجهاز.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر تصدير ملف التذكيرات.')),
        );
      }
    }
  }

  Future<void> _exportBackup(BuildContext context, WidgetRef ref) async {
    try {
      final json =
          ref.read(wathaiqiDocumentsProvider.notifier).exportBackupJson();
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/wathaiqi_backup_${DateTime.now().millisecondsSinceEpoch}.json',
      );
      await file.writeAsString(json);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: 'نسخة احتياطية — وثائقي',
        ),
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر تصدير النسخة الاحتياطية.')),
        );
      }
    }
  }

  Future<void> _importBackup(BuildContext context, WidgetRef ref) async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (files.isEmpty) return;
      final bytes = await files.first.readAsBytes();
      final content = utf8.decode(bytes);
      final count = await ref
          .read(wathaiqiDocumentsProvider.notifier)
          .importBackupJson(content);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم استيراد $count وثيقة بنجاح.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ملف النسخة الاحتياطية غير صالح.')),
        );
      }
    }
  }

  Future<void> _confirmClearAll(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('مسح جميع الوثائق'),
        content: const Text(
          'هل أنت متأكد من حذف جميع وثائق هذا الحساب نهائياً؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.statusExpired,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('نعم، امسح الكل'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(wathaiqiDocumentsProvider.notifier).clearAll();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم مسح جميع الوثائق وإلغاء التنبيهات.')),
        );
      }
    }
  }

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تسجيل الخروج'),
        content: const Text(
          'ستبقى بياناتك محفوظة بأمان في قاعدة البيانات، ويمكنك العودة إليها أو الدخول بحساب آخر (طبيب أو عميل) في أي وقت.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.statusExpired,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تسجيل الخروج'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(authProvider.notifier).logout();
    }
  }
}
