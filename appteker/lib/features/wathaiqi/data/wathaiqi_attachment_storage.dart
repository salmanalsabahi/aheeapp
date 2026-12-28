import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class WathaiqiAttachmentStorage {
  static const String _folderName = 'wathaiqi_attachments';

  static Future<String> saveImageBytes(
    Uint8List bytes, {
    String extension = 'jpg',
  }) async {
    final safeExt = extension
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
    final finalExt = safeExt.isEmpty ? 'jpg' : safeExt;
    final baseDir = await getApplicationDocumentsDirectory();
    final targetDir = Directory(p.join(baseDir.path, _folderName));
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }
    final fileName =
        'doc_${DateTime.now().microsecondsSinceEpoch}.$finalExt';
    final file = File(p.join(targetDir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  static Future<void> deleteAttachmentIfManaged(String? filePath) async {
    if (filePath == null || filePath.trim().isEmpty) return;
    try {
      final baseDir = await getApplicationDocumentsDirectory();
      final managedPrefix = p.join(baseDir.path, _folderName);
      if (!filePath.startsWith(managedPrefix)) return;
      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Best-effort cleanup only.
    }
  }
}
