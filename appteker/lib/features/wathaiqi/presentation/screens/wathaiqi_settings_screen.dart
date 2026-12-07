import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:aheeapp/core/providers/theme_provider.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/settings/presentation/widgets/app_lock_settings_section.dart';
import 'package:aheeapp/features/settings/presentation/widgets/settings_section_title.dart';
import 'package:aheeapp/features/wathaiqi/data/hijri_converter.dart';
import 'package:aheeapp/features/wathaiqi/data/wathaiqi_presets.dart';
import 'package:aheeapp/features/wathaiqi/presentation/providers/wathaiqi_provider.dart';
import 'package:aheeapp/features/wathaiqi/presentation/screens/wathaiqi_main_layout_screen.dart';

class WathaiqiSettingsScreen extends ConsumerWidget {
  const WathaiqiSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).asData?.value;
    final settings = ref.watch(wathaiqiSettingsProvider);
    final docsCount = ref.watch(wathaiqiDocumentsProvider).asData?.value.length ?? 0;
    final isDarkMode = ref.watch(themeProvider) == ThemeMode.dark;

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
                            ),
                            Text(
                              '${user?.identifier ?? ''} · ${user?.role.arabicTitle ?? ''}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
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

          // Display & Reminder Preferences
          const SettingsSectionTitle('تفضيلات وثائقي'),
          const SizedBox(height: AppSpacing.s8),
          ListTile(
            leading: const Icon(Icons.payments_outlined, color: wathaiqiPrimaryColor),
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
            leading: const Icon(Icons.notifications_outlined,
                color: wathaiqiPrimaryColor),
            title: const Text('التذكير الافتراضي قبل'),
            trailing: DropdownButton<int>(
              value: settings.defaultReminderDays,
              items: const [7, 14, 21, 30, 45, 60, 90]
                  .map((d) => DropdownMenuItem(value: d, child: Text('$d يوم')))
                  .toList(),
              onChanged: (val) {
                if (val != null) {
                  ref
                      .read(wathaiqiSettingsProvider.notifier)
                      .setDefaultReminderDays(val);
                }
              },
            ),
          ),
          ListTile(
            leading:
                const Icon(Icons.warning_amber_outlined, color: wathaiqiPrimaryColor),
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

          // Local Backup & Sample Data
          SettingsSectionTitle('النسخ الاحتياطي والبيانات ($docsCount وثيقة)'),
          const SizedBox(height: AppSpacing.s8),
          ListTile(
            leading: const Icon(Icons.event_available_outlined, color: wathaiqiPrimaryColor),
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
        ],
      ),
    );
  }

  Future<void> _exportICS(BuildContext context, WidgetRef ref) async {
    try {
      final docs = ref.read(wathaiqiDocumentsProvider).asData?.value ?? [];
      if (docs.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('لا توجد وثائق لتصديرها.')),
        );
        return;
      }
      final settings = ref.read(wathaiqiSettingsProvider);
      final ics = generateWathaiqiICS(
        docs,
        settings.currency,
        includeHijri: settings.showHijriDates,
      );
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/wathaiqi_reminders_${DateTime.now().millisecondsSinceEpoch}.ics',
      );
      await file.writeAsString(ics);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: 'تذكيرات وثائقي (.ics)',
        ),
      );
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
          const SnackBar(content: Text('تم مسح جميع الوثائق.')),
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
