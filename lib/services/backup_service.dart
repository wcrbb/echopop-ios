import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'storage_service.dart';

class BackupService {
  /// Exports all learning progress into a single .zip file in Download/ or app docs.
  Future<String> exportZip(
    StorageService storage, {
    bool includeApiKeys = false,
  }) async {
    final payload = storage.exportAllData(includeApiKeys: includeApiKeys);
    final jsonBytes = utf8.encode(const JsonEncoder.withIndent('  ').convert(payload));

    final archive = Archive()
      ..addFile(ArchiveFile('echopop_backup.json', jsonBytes.length, jsonBytes));
    final zipBytes = ZipEncoder().encode(archive);

    final now = DateTime.now();
    final stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    final fileName = 'EchoPop_Backup_$stamp.zip';

    // Try public Download folder first so user can easily share via WeChat
    Directory targetDir = Directory('/storage/emulated/0/Download');
    if (!targetDir.existsSync()) {
      targetDir = await getApplicationDocumentsDirectory();
    }

    try {
      final file = File('${targetDir.path}/$fileName');
      await file.writeAsBytes(zipBytes, flush: true);
      return file.path;
    } catch (_) {
      final fallbackDir = await getApplicationDocumentsDirectory();
      final file = File('${fallbackDir.path}/$fileName');
      await file.writeAsBytes(zipBytes, flush: true);
      return file.path;
    }
  }

  /// Picks a .zip backup file and restores all learning progress!
  Future<bool> importZip(StorageService storage) async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['zip'],
    );
    if (picked == null || picked.files.single.path == null) {
      return false;
    }

    final file = File(picked.files.single.path!);
    final bytes = await file.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    ArchiveFile? dataFile;
    for (final f in archive) {
      if (f.name.endsWith('.json')) {
        dataFile = f;
        break;
      }
    }
    if (dataFile == null) {
      throw Exception('压缩包里没有找到有效的备份文件 (.json)');
    }

    final content = utf8.decode(dataFile.content as List<int>);
    final map = jsonDecode(content) as Map<String, dynamic>;
    await storage.importAllData(map);
    return true;
  }
}
