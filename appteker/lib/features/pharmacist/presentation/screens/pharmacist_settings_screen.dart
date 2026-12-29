import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/core/constants/notification_sounds.dart';
import 'package:aheeapp/core/localization/app_strings.dart';
import 'package:aheeapp/core/providers/theme_provider.dart';
import 'package:aheeapp/core/services/currency_converter.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/core/widgets/app_user_guide_screen.dart';
import 'package:aheeapp/core/widgets/brand_logo_picker.dart';
import 'package:aheeapp/core/widgets/home_widget_preview_sheet.dart';
import 'package:aheeapp/core/workspaces/workspace_manager_sheet.dart';
import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/pharmacist/presentation/providers/pharmacist_provider.dart';
import 'package:aheeapp/features/pharmacist/presentation/providers/pharmacist_settings_provider.dart';
import 'package:aheeapp/features/settings/presentation/widgets/alarm_sound_test_tile.dart';
import 'package:aheeapp/features/settings/presentation/widgets/app_lock_settings_section.dart';
import 'package:aheeapp/features/settings/presentation/widgets/backup_settings_section.dart';
import 'package:aheeapp/features/settings/presentation/widgets/battery_optimization_tile.dart';
import 'package:aheeapp/features/settings/presentation/widgets/notification_sound_picker_sheet.dart';
import 'package:aheeapp/features/settings/presentation/widgets/settings_section_title.dart';

const Color pharmacistSettingsAccent = Color(0xFF0D9488);

class PharmacistSettingsBody extends ConsumerWidget {
  final ValueChanged<PharmacistRoleMode>? onRoleModeChanged;

  const PharmacistSettingsBody({
    super.key,
    this.onRoleModeChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).asData?.value;
    final pSettings = ref.watch(pharmacistSettingsProvider);
    final notifier = ref.read(pharmacistSettingsProvider.notifier);
    final data =
        ref.watch(pharmacistWorkspaceProvider).asData?.value ??
            const PharmacistWorkspaceData();
    final isDarkMode = ref.watch(themeProvider) == ThemeMode.dark;

    const expiryDayOptions = [15, 30, 60, 90, 180];
    final safeExpiryDays = expiryDayOptions.contains(pSettings.expiryAlertDays)
        ? pSettings.expiryAlertDays
        : 30;

    const minStockOptions = [3, 5, 10, 15, 20];
    final safeMinStock = minStockOptions.contains(pSettings.defaultMinStockAlert)
        ? pSettings.defaultMinStockAlert
        : 5;

    return ListView(
      padding: AppSpacing.edgeInsetsAll16,
      children: [
        const SettingsSectionTitle('بيانات الصيدلي أو مندوب التوزيع'),
        const SizedBox(height: AppSpacing.s12),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: pharmacistSettingsAccent.withValues(alpha: 0.3),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    BrandLogoAvatar(
                      logoBase64: pSettings.entityLogoBase64,
                      fallbackIcon: Icons.local_shipping_outlined,
                      accentColor: pharmacistSettingsAccent,
                      size: 48,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pSettings.entityName,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15.5,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '${pSettings.contactPhone.isNotEmpty ? pSettings.contactPhone : (user?.identifier ?? '')} · ${data.drugs.length} صنف · ${data.repDrops.length} عملية توزيع',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'تعديل الاسم والهاتف',
                      onPressed: () =>
                          _showEntityDialog(context, ref, pSettings),
                      icon: const Icon(
                        Icons.edit_outlined,
                        color: pharmacistSettingsAccent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'وضع العمل الافتراضي في المساحة:',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.textSecondary,
                      ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: PharmacistRoleMode.values.map((mode) {
                    final selected = pSettings.roleMode == mode;
                    return ChoiceChip(
                      label: Text(
                        mode.label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: selected ? Colors.white : null,
                        ),
                      ),
                      selected: selected,
                      selectedColor: pharmacistSettingsAccent,
                      onSelected: (_) async {
                        await notifier.setRoleMode(mode);
                        onRoleModeChanged?.call(mode);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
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
              ],
            ),
          ),
        ),

        const SizedBox(height: AppSpacing.s24),
        const Divider(),
        const SizedBox(height: AppSpacing.s16),

        const SettingsSectionTitle('قواعد المخزون والتوزيع (المندوب)'),
        const SizedBox(height: AppSpacing.s8),
        ListTile(
          leading: const Icon(
            Icons.payments_outlined,
            color: pharmacistSettingsAccent,
          ),
          title: const Text('العملة في كشوفات المندوب'),
          subtitle: const Text('تظهر في إجمالي المبيعات والمتبقي المالي'),
          trailing: DropdownButton<String>(
            value: pharmacistCurrencies.any((c) => c.code == pSettings.currency)
                ? pSettings.currency
                : 'YER',
            items: pharmacistCurrencies
                .map(
                  (c) => DropdownMenuItem(
                    value: c.code,
                    child: Text(c.symbol),
                  ),
                )
                .toList(),
            onChanged: (code) {
              if (code != null) notifier.setCurrency(code);
            },
          ),
        ),
        ListTile(
          leading: const Icon(
            Icons.currency_exchange_rounded,
            color: pharmacistSettingsAccent,
          ),
          title: const Text('محول العملات الذكي'),
          subtitle: const Text('تحويل فوري بين الريال والدولار والدرهم واليورو'),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          onTap: () => showCurrencyConverterSheet(
            context,
            ref,
            currentCurrency: pSettings.currency,
          ),
        ),
        ListTile(
          leading: const Icon(
            Icons.event_busy_outlined,
            color: pharmacistSettingsAccent,
          ),
          title: const Text('تنبيه قرب انتهاء الصلاحية'),
          subtitle: const Text('تمييز الأصناف القريبة من الانتهاء قبل هذا الحد'),
          trailing: DropdownButton<int>(
            value: safeExpiryDays,
            items: expiryDayOptions
                .map(
                  (d) => DropdownMenuItem(
                    value: d,
                    child: Text('$d يوم'),
                  ),
                )
                .toList(),
            onChanged: (val) {
              if (val != null) notifier.setExpiryAlertDays(val);
            },
          ),
        ),
        ListTile(
          leading: const Icon(
            Icons.warning_amber_rounded,
            color: pharmacistSettingsAccent,
          ),
          title: const Text('حد تنبيه نقص المخزون الافتراضي'),
          subtitle: const Text('يُطبق تلقائياً عند إضافة دواء جديد'),
          trailing: DropdownButton<int>(
            value: safeMinStock,
            items: minStockOptions
                .map(
                  (n) => DropdownMenuItem(
                    value: n,
                    child: Text('$n عبوات'),
                  ),
                )
                .toList(),
            onChanged: (val) {
              if (val != null) notifier.setDefaultMinStockAlert(val);
            },
          ),
        ),
        SwitchListTile(
          secondary: const Icon(
            Icons.inventory_2_outlined,
            color: pharmacistSettingsAccent,
          ),
          title: const Text('خصم تلقائي عند صرف الوصفة'),
          subtitle: const Text('تفعيل خصم عبوة من المخزون افتراضياً عند الصرف'),
          value: pSettings.autoDeductOnDispense,
          activeThumbColor: pharmacistSettingsAccent,
          onChanged: (v) => notifier.setAutoDeductOnDispense(v),
        ),
        SwitchListTile(
          secondary: const Icon(
            Icons.local_shipping_outlined,
            color: pharmacistSettingsAccent,
          ),
          title: const Text('خصم تلقائي من المخزن عند تنزيل المندوب'),
          subtitle: const Text(
            'عند تسجيل دفعة جديدة لصيدلية يُخصم عددها من مخزن المندوب تلقائياً',
          ),
          value: pSettings.autoDeductOnRepDrop,
          activeThumbColor: pharmacistSettingsAccent,
          onChanged: (v) => notifier.setAutoDeductOnRepDrop(v),
        ),
        SwitchListTile(
          secondary: const Icon(
            Icons.card_giftcard_outlined,
            color: pharmacistSettingsAccent,
          ),
          title: const Text('إظهار خانة البونص (المجاني) للمندوب'),
          subtitle: const Text('تتبّع العبوات المجانية ضمن إجمالي ما نزل للصيدلية'),
          value: pSettings.enableBonusField,
          activeThumbColor: pharmacistSettingsAccent,
          onChanged: (v) => notifier.setEnableBonusField(v),
        ),

        const SizedBox(height: AppSpacing.s24),
        const Divider(),
        const SizedBox(height: AppSpacing.s16),

        const SettingsSectionTitle('التنبيهات والصوت'),
        const SizedBox(height: AppSpacing.s8),
        SwitchListTile(
          secondary: const Icon(
            Icons.notifications_active_outlined,
            color: pharmacistSettingsAccent,
          ),
          title: const Text('تفعيل تنبيهات الصيدلي والمندوب'),
          value: pSettings.notificationsEnabled,
          activeThumbColor: pharmacistSettingsAccent,
          onChanged: (v) => notifier.setNotificationsEnabled(v),
        ),
        ListTile(
          leading: const Icon(
            Icons.music_note,
            color: pharmacistSettingsAccent,
          ),
          title: const Text('نغمة التنبيه'),
          subtitle: Text(
            '${AppNotificationSounds.getById(pSettings.notificationSound).title} (تخترق الصامت)',
          ),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          enabled: pSettings.notificationsEnabled,
          onTap: pSettings.notificationsEnabled
              ? () => NotificationSoundPickerSheet.show(
                    context,
                    pSettings.notificationSound,
                    accentColor: pharmacistSettingsAccent,
                    onSoundSelected: (id) => notifier.setNotificationSound(id),
                  )
              : null,
        ),
        const BatteryOptimizationTile(accentColor: pharmacistSettingsAccent),
        AlarmSoundTestTile(
          soundId: pSettings.notificationSound,
          accentColor: pharmacistSettingsAccent,
          enabled: pSettings.notificationsEnabled,
        ),

        const SizedBox(height: AppSpacing.s24),
        const Divider(),
        const SizedBox(height: AppSpacing.s16),

        const SettingsSectionTitle('المظهر واللغة والويدجت'),
        SwitchListTile(
          secondary: Icon(
            isDarkMode ? Icons.dark_mode : Icons.light_mode,
            color: pharmacistSettingsAccent,
          ),
          title: const Text('الوضع الليلي'),
          value: isDarkMode,
          activeThumbColor: pharmacistSettingsAccent,
          onChanged: (val) => ref.read(themeProvider.notifier).toggleTheme(val),
        ),
        ListTile(
          leading: const Icon(Icons.translate_rounded, color: pharmacistSettingsAccent),
          title: const Text('لغة التطبيق'),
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
          leading: const Icon(Icons.widgets_outlined, color: pharmacistSettingsAccent),
          title: const Text('ويدجت الشاشة الرئيسية'),
          subtitle: const Text('متابعة المبيعات والمهام والوثائق من خارج التطبيق'),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          onTap: () => showHomeWidgetPreviewSheet(context),
        ),

        const SizedBox(height: AppSpacing.s24),
        const Divider(),
        const SizedBox(height: AppSpacing.s16),

        const BackupSettingsSection(accentColor: pharmacistSettingsAccent),

        const SizedBox(height: AppSpacing.s24),
        const Divider(),
        const SizedBox(height: AppSpacing.s16),

        const AppLockSettingsSection(),

        const SizedBox(height: AppSpacing.s24),
        const Divider(),
        const SizedBox(height: AppSpacing.s16),

        const SettingsSectionTitle('المساحات والخصوصية'),
        const SizedBox(height: AppSpacing.s8),
        ListTile(
          leading: const Icon(Icons.tune_rounded, color: pharmacistSettingsAccent),
          title: const Text('تخصيص المساحات الظاهرة'),
          subtitle:
              const Text('إظهار أو إخفاء وثائقي والعيادة والصيدلي وإدارة الوقت'),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          onTap: () => showWorkspaceManagerSheet(context, ref),
        ),
        ListTile(
          leading:
              const Icon(Icons.menu_book_outlined, color: pharmacistSettingsAccent),
          title: const Text('كيف تستخدم التطبيق؟ (الدليل التفاعلي)'),
          subtitle:
              const Text('خطوات مرقّمة لشرح كل المساحات + الجولة الترحيبية'),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          onTap: () => openAppUserGuide(context),
        ),
        ListTile(
          leading: const Icon(
            Icons.verified_user_outlined,
            color: pharmacistSettingsAccent,
          ),
          title: const Text('عن التطبيق والمطور والخصوصية'),
          subtitle: const Text('تطوير سلمان الصباحي · الخصوصية والحفظ المحلي'),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          onTap: () => showPrivacyAndAboutDialog(context),
        ),
        ListTile(
          leading:
              const Icon(Icons.share_outlined, color: pharmacistSettingsAccent),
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
      ],
    );
  }

  Future<void> _showEntityDialog(
    BuildContext context,
    WidgetRef ref,
    PharmacistSettings current,
  ) async {
    await showDialog<bool>(
      context: context,
      builder: (_) => _PharmacyEntityDialog(current: current),
    );
  }

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تسجيل الخروج'),
        content: const Text(
          'ستبقى جميع بيانات المخزون وجرد المندوب محفوظة بأمان، ويمكنك تسجيل الدخول مرة أخرى في أي وقت.',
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

class _PharmacyEntityDialog extends ConsumerStatefulWidget {
  final PharmacistSettings current;

  const _PharmacyEntityDialog({required this.current});

  @override
  ConsumerState<_PharmacyEntityDialog> createState() =>
      _PharmacyEntityDialogState();
}

class _PharmacyEntityDialogState extends ConsumerState<_PharmacyEntityDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late String _logo;
  late String _stamp;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.current.entityName);
    _phoneCtrl = TextEditingController(text: widget.current.contactPhone);
    _logo = widget.current.entityLogoBase64;
    _stamp = widget.current.entityStampBase64;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await ref.read(pharmacistSettingsProvider.notifier).setEntityInfo(
            entityName: _nameCtrl.text,
            contactPhone: _phoneCtrl.text,
            entityLogoBase64: _logo,
            entityStampBase64: _stamp,
          );
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حفظ هوية الصيدلية: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('هوية الصيدلية والشعار والختم الرقمي'),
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
                      fallbackIcon: Icons.local_pharmacy_outlined,
                      accentColor: pharmacistSettingsAccent,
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
                      entityName: _nameCtrl.text,
                      accentColor: pharmacistSettingsAccent,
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
              controller: _nameCtrl,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'اسم الصيدلية / المندوب / الشركة',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'رقم الهاتف للتقارير وإعادة الطلب',
                border: OutlineInputBorder(),
              ),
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
                  Navigator.pop(context, false);
                },
          child: const Text('إلغاء'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: pharmacistSettingsAccent,
          ),
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('حفظ'),
        ),
      ],
    );
  }
}
