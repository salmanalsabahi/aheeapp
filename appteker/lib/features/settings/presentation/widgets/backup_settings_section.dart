import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:share_plus/share_plus.dart';

import 'package:aheeapp/core/providers/service_providers.dart';
import 'package:aheeapp/core/services/backup_service.dart';
import 'package:aheeapp/core/services/google_drive_backup_service.dart';
import 'package:aheeapp/core/theme/app_colors.dart';
import 'package:aheeapp/core/theme/app_spacing.dart';
import 'package:aheeapp/data/models/backup_snapshot.dart';
import 'package:aheeapp/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:aheeapp/features/merchant/presentation/providers/merchant_provider.dart';
import 'package:aheeapp/features/notifications/presentation/providers/notifications_provider.dart';
import 'package:aheeapp/features/patients/presentation/providers/patients_provider.dart';
import 'package:aheeapp/features/pharmacist/presentation/providers/pharmacist_provider.dart';
import 'package:aheeapp/features/time_management/presentation/providers/time_management_provider.dart';
import 'package:aheeapp/features/treatment_plans/presentation/providers/treatment_plans_provider.dart';
import 'package:aheeapp/features/treatments/presentation/providers/treatments_provider.dart';
import 'package:aheeapp/features/wathaiqi/presentation/providers/wathaiqi_provider.dart';
import '../providers/settings_provider.dart';
import 'settings_section_title.dart';

/// Opens the unified Google Drive & local backup controls in a modal bottom sheet.
Future<void> showBackupSettingsSheet(
  BuildContext context, {
  Color accentColor = AppColors.primary,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      expand: false,
      builder: (_, scrollCtrl) => Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Icon(Icons.cloud_done_outlined, color: accentColor),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'النسخ الاحتياطي والمزامنة (Google Drive)',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'إغلاق',
                  onPressed: () => Navigator.of(ctx).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              controller: scrollCtrl,
              padding: AppSpacing.edgeInsetsAll16,
              children: [
                BackupSettingsSection(accentColor: accentColor),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Export / import / Google Drive / automatic snapshot controls.
class BackupSettingsSection extends ConsumerStatefulWidget {
  final Color accentColor;

  const BackupSettingsSection({
    super.key,
    this.accentColor = AppColors.primary,
  });

  @override
  ConsumerState<BackupSettingsSection> createState() =>
      _BackupSettingsSectionState();
}

class _BackupSettingsSectionState extends ConsumerState<BackupSettingsSection> {
  bool _isBusy = false;
  GoogleSignInAccount? _googleUser;
  DriveBackupMetadata? _cloudBackup;
  bool _isCheckingDrive = false;
  String? _cachedEmail;
  String? _cachedName;
  DateTime? _cachedBackupDate;

  @override
  void initState() {
    super.initState();
    _loadCachedDriveInfo();
    _initGoogleDrive();
  }

  void _loadCachedDriveInfo() {
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      final email = prefs.getString('google_drive_user_email');
      final name = prefs.getString('google_drive_user_name');
      final dateStr = prefs.getString('google_drive_last_backup');
      if (email != null && email.isNotEmpty) {
        _cachedEmail = email;
        _cachedName = name;
        if (dateStr != null) {
          _cachedBackupDate = DateTime.tryParse(dateStr);
        }
      }
    } catch (_) {}
  }

  Future<void> _initGoogleDrive() async {
    try {
      final driveService = ref.read(googleDriveBackupServiceProvider);
      final user = await driveService.initialize();
      if (mounted) {
        setState(() {
          _googleUser = user;
          _isCheckingDrive = false;
        });
        if (user != null) {
          final prefs = ref.read(sharedPreferencesProvider);
          await prefs.setString('google_drive_user_email', user.email);
          if (user.displayName != null) {
            await prefs.setString('google_drive_user_name', user.displayName!);
          }
          _fetchCloudMetadata();
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isCheckingDrive = false);
      }
    }
  }

  Future<void> _fetchCloudMetadata() async {
    try {
      final driveService = ref.read(googleDriveBackupServiceProvider);
      final meta = await driveService.getLatestBackupMetadata();
      if (mounted) {
        setState(() => _cloudBackup = meta);
      }
    } catch (_) {
      // Ignored
    }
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

  String _formatDriveError(Object e, {required String fallback}) {
    if (e is BackupFormatException) return e.message;
    final raw = e.toString();
    final lower = raw.toLowerCase();
    if (lower.contains('apiexception: 10') ||
        lower.contains('developer_error') ||
        lower.contains('sign_in_failed')) {
      return 'يلزم ربط بصمة التطبيق (SHA-1) وتفعيل Google Drive API في Google Cloud Console لهذا الإصدار.';
    }
    if (lower.contains('socketexception') ||
        lower.contains('network_error') ||
        lower.contains('failed host lookup') ||
        lower.contains('network is unreachable')) {
      return 'الرجاء التأكد من الاتصال بالإنترنت والمحاولة مجدداً.';
    }
    if (lower.contains('إلغاء') || lower.contains('cancel')) {
      return 'تم إلغاء العملية من قبل المستخدم.';
    }
    return fallback;
  }

  void _refreshProviders() {
    ref.invalidate(patientsProvider);
    ref.invalidate(dashboardProvider);
    ref.invalidate(treatmentsProvider);
    ref.invalidate(treatmentPlansProvider);
    ref.invalidate(notificationsProvider);
    ref.invalidate(wathaiqiDocumentsProvider);
    ref.invalidate(pharmacistWorkspaceProvider);
    ref.invalidate(timeManagementWorkspaceProvider);
    ref.invalidate(merchantWorkspaceProvider);
  }

  // --- Local Export & Import ---

  Future<void> _export() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);

    try {
      final service = ref.read(backupServiceProvider);
      final snapshot = await service.createSnapshot();

      if (snapshot.totalAllRecords == 0) {
        _showMessage('لا توجد بيانات لتصديرها.');
        return;
      }

      final file = await service.writeSnapshotToFile(snapshot);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: 'نسخة احتياطية شاملة — مُنظّم',
          text: 'نسخة احتياطية بتاريخ ${snapshot.exportedAt.toLocal()}',
        ),
      );
    } catch (e) {
      _showMessage('تعذر إنشاء النسخة الاحتياطية.', isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _importFromFile() async {
    if (_isBusy) return;

    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );

      if (files.isEmpty) return;

      final pickedFile = files.first;
      final bytes = await pickedFile.readAsBytes();
      final content = utf8.decode(bytes);

      final service = ref.read(backupServiceProvider);
      final snapshot = service.decodeSnapshot(content);

      if (!mounted) return;
      final mode = await showDialog<BackupImportMode>(
        context: context,
        builder: (context) => const _ImportModeDialog(),
      );
      if (mode == null || !mounted) return;

      setState(() => _isBusy = true);
      final importResult = await service.importSnapshot(snapshot, mode: mode);
      _refreshProviders();

      _showMessage('تم استيراد ${importResult.totalAll} سجل بنجاح من الملف.');
    } on BackupFormatException catch (e) {
      _showMessage(e.message, isError: true);
    } catch (e) {
      _showMessage('الملف غير صالح أو حدث خطأ أثناء الاستيراد.', isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _createAutoSnapshot() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);

    try {
      final service = ref.read(backupServiceProvider);
      final file = await service.createAutoSnapshot();
      if (file == null) {
        _showMessage('تعذر حفظ النسخة التلقائية.', isError: true);
      } else {
        _showMessage('تم حفظ نسخة تلقائية داخل التطبيق.');
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _showAutoSnapshots() async {
    final service = ref.read(backupServiceProvider);
    final files = await service.listAutoSnapshots();

    if (!mounted) return;

    if (files.isEmpty) {
      _showMessage('لا توجد نسخ تلقائية محفوظة.');
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      builder: (context) => _AutoSnapshotsSheet(
        files: files,
        service: service,
        onRestored: _refreshProviders,
      ),
    );
  }

  // --- Google Drive Actions ---

  Future<void> _signInGoogle() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);

    try {
      final driveService = ref.read(googleDriveBackupServiceProvider);
      final account = await driveService.signIn();
      final prefs = ref.read(sharedPreferencesProvider);
      await prefs.setString('google_drive_user_email', account.email);
      if (account.displayName != null) {
        await prefs.setString('google_drive_user_name', account.displayName!);
      }
      if (!mounted) return;

      setState(() {
        _googleUser = account;
        _cachedEmail = account.email;
        _cachedName = account.displayName;
      });
      await _fetchCloudMetadata();
      _showMessage('تم ربط حساب Google بنجاح: ${account.email}');
    } catch (e) {
      final err = e.toString().toLowerCase();
      if (err.contains('إلغاء') || err.contains('cancel')) {
        _showMessage('تم إلغاء تسجيل الدخول.');
      } else {
        _showMessage(
          _formatDriveError(
            e,
            fallback: 'تعذر تسجيل الدخول بحساب Google. تأكد من الاتصال بالإنترنت.',
          ),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _signOutGoogle() async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.remove('google_drive_user_email');
    await prefs.remove('google_drive_user_name');
    await prefs.remove('google_drive_last_backup');

    final driveService = ref.read(googleDriveBackupServiceProvider);
    await driveService.signOut();
    if (!mounted) return;
    setState(() {
      _googleUser = null;
      _cachedEmail = null;
      _cachedName = null;
      _cachedBackupDate = null;
      _cloudBackup = null;
    });
    _showMessage('تم فصل الاتصال بـ Google Drive.');
  }

  Future<void> _uploadToGoogleDrive() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);

    try {
      final backupService = ref.read(backupServiceProvider);
      final driveService = ref.read(googleDriveBackupServiceProvider);

      final snapshot = await backupService.createSnapshot();
      if (snapshot.totalAllRecords == 0) {
        _showMessage('لا توجد بيانات لنسخها احتياطياً.');
        return;
      }

      final metadata = await driveService.uploadBackup(snapshot);
      final prefs = ref.read(sharedPreferencesProvider);
      final backupTime = metadata.modifiedTime ?? DateTime.now();
      await prefs.setString('google_drive_last_backup', backupTime.toIso8601String());
      if (!mounted) return;

      setState(() {
        _cloudBackup = metadata;
        _cachedBackupDate = backupTime;
      });
      _showMessage('تم حفظ النسخة الاحتياطية على Google Drive بنجاح!');
    } catch (e) {
      _showMessage(
        _formatDriveError(
          e,
          fallback: 'تعذر رفع النسخة إلى Google Drive. تأكد من الاتصال بالإنترنت.',
        ),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _restoreFromGoogleDrive() async {
    if (_isBusy) return;

    final mode = await showDialog<BackupImportMode>(
      context: context,
      builder: (context) => const _ImportModeDialog(),
    );
    if (mode == null || !mounted) return;

    setState(() => _isBusy = true);
    try {
      final driveService = ref.read(googleDriveBackupServiceProvider);
      final result = await driveService.restoreBackup(mode: mode);
      _refreshProviders();
      _showMessage('تم استرجاع ${result.totalAll} سجل بنجاح من Google Drive!');
    } catch (e) {
      _showMessage(
        _formatDriveError(
          e,
          fallback: 'تعذر استرجاع النسخة من Google Drive. تأكد من الاتصال بالإنترنت.',
        ),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.accentColor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SettingsSectionTitle('النسخ الاحتياطي السحابي (Google Drive)'),
        const SizedBox(height: AppSpacing.s12),
        _buildGoogleDriveCard(accent),
        const SizedBox(height: AppSpacing.s24),
        const SettingsSectionTitle('النسخ الاحتياطي المحلي'),
        const SizedBox(height: AppSpacing.s12),
        ListTile(
          leading: Icon(Icons.upload_file, color: accent),
          title: const Text('تصدير البيانات ومشاركتها'),
          subtitle: const Text('إنشاء ملف نسخة احتياطية ومشاركته عبر واتساب أو البريد'),
          enabled: !_isBusy,
          onTap: _isBusy ? null : _export,
        ),
        ListTile(
          leading: Icon(Icons.file_download, color: accent),
          title: const Text('استيراد من ملف خارجي'),
          subtitle: const Text('استعادة البيانات من ملف (.json) محفوظ على جهازك'),
          enabled: !_isBusy,
          onTap: _isBusy ? null : _importFromFile,
        ),
        ListTile(
          leading: Icon(Icons.save_alt, color: accent),
          title: const Text('حفظ نسخة تلقائية الآن'),
          subtitle: const Text('تُحفظ داخل مجلد التطبيق ويُحتفظ بآخر 5 نسخ'),
          enabled: !_isBusy,
          onTap: _isBusy ? null : _createAutoSnapshot,
        ),
        ListTile(
          leading: Icon(Icons.history, color: accent),
          title: const Text('النسخ التلقائية المحفوظة'),
          subtitle: const Text('استعراض واستعادة نسخة سابقة محفوظة داخلياً'),
          enabled: !_isBusy,
          onTap: _isBusy ? null : _showAutoSnapshots,
        ),
      ],
    );
  }

  Widget _buildGoogleDriveCard(Color accent) {
    if (_isCheckingDrive) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.s16),
          child: Center(child: CircularProgressIndicator.adaptive()),
        ),
      );
    }

    final isConnected = _googleUser != null || (_cachedEmail != null && _cachedEmail!.isNotEmpty);

    if (!isConnected) {
      return Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: accent.withValues(alpha: 0.2)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.cloud_upload_outlined, color: accent, size: 28),
                  ),
                  const SizedBox(width: AppSpacing.s12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'النسخ الاحتياطي السحابي الشامل',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'اربط حساب Google لحفظ الوثائق والعيادة والصيدلي والمبيعات والمهام تلقائياً',
                          style: TextStyle(color: Colors.grey, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isBusy ? null : _signInGoogle,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(Icons.login),
                  label: const Text('تسجيل الدخول بحساب Google'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final displayName = _googleUser?.displayName ?? _cachedName ?? 'حساب Google';
    final email = _googleUser?.email ?? _cachedEmail ?? '';
    final lastTime = _cloudBackup?.modifiedTime ?? _cachedBackupDate;

    final modifiedStr = lastTime != null
        ? '${lastTime.toLocal().day}/${lastTime.toLocal().month}/${lastTime.toLocal().year} - ${lastTime.toLocal().hour}:${lastTime.toLocal().minute.toString().padLeft(2, '0')}'
        : 'لا توجد نسخة سحابية سابقة';

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: accent.withValues(alpha: 0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: accent.withValues(alpha: 0.15),
                  child: Icon(Icons.account_circle, color: accent),
                ),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      Text(
                        email,
                        style: const TextStyle(color: Colors.grey, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'فصل الحساب',
                  icon: const Icon(Icons.logout, size: 20, color: Colors.grey),
                  onPressed: _isBusy ? null : _signOutGoogle,
                ),
              ],
            ),
            const Divider(height: 24),
            Row(
              children: [
                const Icon(Icons.backup_outlined, size: 18, color: Colors.grey),
                const SizedBox(width: 8),
                const Text(
                  'آخر نسخة على Drive: ',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                Expanded(
                  child: Text(
                    modifiedStr,
                    style: const TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s16),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isBusy ? null : _uploadToGoogleDrive,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: _isBusy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.cloud_upload),
                    label: const Text('رفع نسخة الآن'),
                  ),
                ),
                const SizedBox(width: AppSpacing.s8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isBusy ? null : _restoreFromGoogleDrive,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: accent,
                      side: BorderSide(color: accent),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: const Icon(Icons.cloud_download),
                    label: const Text('استعادة النسخة'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AutoSnapshotsSheet extends StatelessWidget {
  final List<File> files;
  final BackupService service;
  final VoidCallback onRestored;

  const _AutoSnapshotsSheet({
    required this.files,
    required this.service,
    required this.onRestored,
  });

  String _name(File file) {
    final parts = file.path.split(Platform.pathSeparator);
    return parts.isEmpty ? file.path : parts.last;
  }

  Future<void> _restore(BuildContext context, File file) async {
    try {
      final content = await file.readAsString();
      final snapshot = service.decodeSnapshot(content);

      if (!context.mounted) return;
      final mode = await showDialog<BackupImportMode>(
        context: context,
        builder: (context) => const _ImportModeDialog(),
      );
      if (mode == null) return;

      final result = await service.importSnapshot(snapshot, mode: mode);
      onRestored();

      if (!context.mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم استيراد ${result.totalAll} سجل.')),
      );
    } on BackupFormatException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.statusExpired),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر استيراد النسخة.'),
          backgroundColor: AppColors.statusExpired,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView.separated(
        shrinkWrap: true,
        padding: AppSpacing.edgeInsetsAll16,
        itemCount: files.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final file = files[index];
          return ListTile(
            leading: const Icon(Icons.restore),
            title: Text(_name(file)),
            onTap: () => _restore(context, file),
          );
        },
      ),
    );
  }
}

class _ImportModeDialog extends StatelessWidget {
  const _ImportModeDialog();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('طريقة الاستيراد'),
      content: const Text(
        '• الدمج: يضيف السجلات الجديدة ويحدّث الموجودة دون مسح أي بيانات سابقة.\n\n'
        '• الاستبدال: يحذف كل البيانات الحالية أولاً ويستبدلها بالنسخة الاحتياطية تماماً.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(BackupImportMode.merge),
          child: const Text('دمج البيانات'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(BackupImportMode.replace),
          style: FilledButton.styleFrom(backgroundColor: AppColors.statusExpired),
          child: const Text('استبدال بالكامل'),
        ),
      ],
    );
  }
}
