import 'dart:convert';
import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:googleapis_auth/googleapis_auth.dart' as gapis;

import '../../data/models/backup_snapshot.dart';
import 'backup_service.dart';

/// Metadata about a cloud backup stored on Google Drive.
class DriveBackupMetadata {
  final String id;
  final String name;
  final DateTime? modifiedTime;
  final int sizeBytes;
  final String? description;

  const DriveBackupMetadata({
    required this.id,
    required this.name,
    this.modifiedTime,
    required this.sizeBytes,
    this.description,
  });
}

/// Service handling uploading and restoring backups from Google Drive AppData folder.
class GoogleDriveBackupService {
  final BackupService _backupService;

  static const List<String> _scopes = <String>[
    drive.DriveApi.driveAppdataScope,
  ];

  static const String _backupFileName = 'aheeapp_cloud_backup.json';

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: _scopes,
  );

  GoogleSignInAccount? _currentUser;

  GoogleDriveBackupService(this._backupService);

  GoogleSignInAccount? get currentUser => _currentUser ?? _googleSignIn.currentUser;
  bool get isSignedIn => currentUser != null;

  /// Attempts to restore existing session silently.
  Future<GoogleSignInAccount?> initialize() async {
    try {
      _currentUser = await _googleSignIn.signInSilently();
    } catch (_) {
      _currentUser = null;
    }
    return _currentUser;
  }

  /// Triggers interactive Google sign-in.
  Future<GoogleSignInAccount> signIn() async {
    final account = await _googleSignIn.signIn();
    if (account == null) {
      throw Exception('تم إلغاء تسجيل الدخول من قبل المستخدم.');
    }
    _currentUser = account;
    return account;
  }

  /// Signs out of Google account.
  Future<void> signOut() async {
    await _googleSignIn.signOut();
    _currentUser = null;
  }

  /// Obtains an authenticated HTTP client for Google APIs.
  Future<gapis.AuthClient> _getAuthClient() async {
    final client = await _googleSignIn.authenticatedClient();
    if (client != null) {
      return client;
    }
    await signIn();
    final newClient = await _googleSignIn.authenticatedClient();
    if (newClient == null) {
      throw Exception('تعذر الحصول على تصريح الوصول إلى Google Drive.');
    }
    return newClient;
  }

  /// Uploads or updates the cloud backup in Google Drive's private AppData folder.
  Future<DriveBackupMetadata> uploadBackup(BackupSnapshot snapshot) async {
    final authClient = await _getAuthClient();
    final driveApi = drive.DriveApi(authClient);

    final jsonString = _backupService.encodeSnapshot(snapshot);
    final bytes = utf8.encode(jsonString);
    final media = drive.Media(
      Stream.value(bytes),
      bytes.length,
      contentType: 'application/json',
    );

    // Check if an existing backup file already exists in appDataFolder
    final existingList = await driveApi.files.list(
      spaces: 'appDataFolder',
      q: "name = '$_backupFileName' and trashed = false",
      $fields: 'files(id, name, modifiedTime, size, description)',
    );

    final description = 'نسخة احتياطية شاملة لتطبيق مُنظّم '
        '(${snapshot.totalAllRecords} سجل) - '
        'بتاريخ ${snapshot.exportedAt.toLocal()}';

    drive.File uploadedFile;

    if (existingList.files != null && existingList.files!.isNotEmpty) {
      final existing = existingList.files!.first;
      final patchFile = drive.File()
        ..description = description;

      uploadedFile = await driveApi.files.update(
        patchFile,
        existing.id!,
        uploadMedia: media,
        $fields: 'id, name, modifiedTime, size, description',
      );
    } else {
      final newFile = drive.File()
        ..name = _backupFileName
        ..parents = ['appDataFolder']
        ..description = description;

      uploadedFile = await driveApi.files.create(
        newFile,
        uploadMedia: media,
        $fields: 'id, name, modifiedTime, size, description',
      );
    }

    return DriveBackupMetadata(
      id: uploadedFile.id ?? '',
      name: uploadedFile.name ?? _backupFileName,
      modifiedTime: uploadedFile.modifiedTime,
      sizeBytes: int.tryParse(uploadedFile.size ?? '0') ?? bytes.length,
      description: uploadedFile.description,
    );
  }

  /// Retrieves metadata of the latest backup in Google Drive AppData folder, if any.
  Future<DriveBackupMetadata?> getLatestBackupMetadata() async {
    try {
      final authClient = await _getAuthClient();
      final driveApi = drive.DriveApi(authClient);

      final result = await driveApi.files.list(
        spaces: 'appDataFolder',
        q: "name = '$_backupFileName' and trashed = false",
        $fields: 'files(id, name, modifiedTime, size, description)',
      );

      if (result.files == null || result.files!.isEmpty) {
        return null;
      }

      final file = result.files!.first;
      return DriveBackupMetadata(
        id: file.id ?? '',
        name: file.name ?? _backupFileName,
        modifiedTime: file.modifiedTime,
        sizeBytes: int.tryParse(file.size ?? '0') ?? 0,
        description: file.description,
      );
    } catch (_) {
      return null;
    }
  }

  /// Downloads and restores the cloud backup from Google Drive.
  Future<BackupImportResult> restoreBackup({
    BackupImportMode mode = BackupImportMode.merge,
  }) async {
    final authClient = await _getAuthClient();
    final driveApi = drive.DriveApi(authClient);

    final result = await driveApi.files.list(
      spaces: 'appDataFolder',
      q: "name = '$_backupFileName' and trashed = false",
      $fields: 'files(id, name)',
    );

    if (result.files == null || result.files!.isEmpty) {
      throw const BackupFormatException('لم يتم العثور على أي نسخة احتياطية في Google Drive.');
    }

    final fileId = result.files!.first.id!;
    final downloadedMedia = await driveApi.files.get(
      fileId,
      downloadOptions: drive.DownloadOptions.fullMedia,
    ) as drive.Media;

    final List<int> byteList = <int>[];
    await for (final chunk in downloadedMedia.stream) {
      byteList.addAll(chunk);
    }

    final jsonContent = utf8.decode(byteList);
    final snapshot = _backupService.decodeSnapshot(jsonContent);

    return _backupService.importSnapshot(snapshot, mode: mode);
  }
}
