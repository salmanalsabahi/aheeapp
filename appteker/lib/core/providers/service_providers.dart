import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/ai_assistant_service.dart';
import '../services/app_lock_service.dart';
import '../services/backup_service.dart';
import '../services/google_drive_backup_service.dart';
import 'repository_providers.dart';
import '../../features/auth/presentation/providers/auth_provider.dart';
import '../../features/merchant/presentation/providers/merchant_provider.dart';
import '../../features/pharmacist/presentation/providers/pharmacist_provider.dart';
import '../../features/settings/presentation/providers/settings_provider.dart';
import '../../features/time_management/presentation/providers/time_management_provider.dart';
import '../../features/wathaiqi/presentation/providers/wathaiqi_provider.dart';

final aiAssistantServiceProvider = Provider<AiAssistantService>((ref) {
  return AiAssistantService();
});

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(
    ref.watch(patientRepositoryProvider),
    ref.watch(treatmentPlanRepositoryProvider),
    ref.watch(treatmentRepositoryProvider),
    wathaiqiRepository: ref.watch(wathaiqiRepositoryProvider),
    pharmacistRepository: ref.watch(pharmacistRepositoryProvider),
    timeManagementRepository: ref.watch(timeManagementRepositoryProvider),
    merchantRepository: ref.watch(merchantRepositoryProvider),
    activeUserIdReader: () => ref.read(authProvider).asData?.value?.id,
  );
});

final googleDriveBackupServiceProvider = Provider<GoogleDriveBackupService>((ref) {
  final backupService = ref.watch(backupServiceProvider);
  return GoogleDriveBackupService(backupService);
});

final appLockServiceProvider = Provider<AppLockService>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return AppLockService(prefs);
});
