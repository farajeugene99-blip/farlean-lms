import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

Future<OpenResult> openLocalFile(String filePath) async {
  try {
    final file = File(filePath);
    if (await file.exists()) {
      return await OpenFilex.open(filePath);
    }
  } catch (e) {
    debugPrint('FileDownloadService: Gagal membuka berkas: $e');
  }
  return OpenResult(
    type: ResultType.fileNotFound,
    message: 'Berkas tidak ditemukan',
  );
}

File _resolveUniqueFile(Directory dir, String fileName) {
  var sanitizedName = fileName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
  if (sanitizedName.isEmpty) sanitizedName = 'dokumen_unduhan';

  var candidate = File('${dir.path}/$sanitizedName');
  if (!candidate.existsSync()) return candidate;

  final dotIndex = sanitizedName.lastIndexOf('.');
  final nameWithoutExt = dotIndex != -1 ? sanitizedName.substring(0, dotIndex) : sanitizedName;
  final ext = dotIndex != -1 ? sanitizedName.substring(dotIndex) : '';

  var counter = 1;
  while (candidate.existsSync()) {
    candidate = File('${dir.path}/$nameWithoutExt ($counter)$ext');
    counter++;
  }
  return candidate;
}

Future<Directory> _getPrimaryDownloadDirectory() async {
  if (!kIsWeb && Platform.isAndroid) {
    final publicDir = Directory('/storage/emulated/0/Download');
    try {
      if (publicDir.existsSync()) {
        // Uji izin tulis direktori publik Android
        final testPath = '${publicDir.path}/.test_perm_${DateTime.now().millisecondsSinceEpoch}';
        final testFile = File(testPath);
        testFile.writeAsStringSync('test');
        testFile.deleteSync();
        return publicDir;
      }
    } catch (_) {
      // Fallback jika Scoped Storage menolak akses langsung
    }
  }

  try {
    final downloadsDir = await getDownloadsDirectory();
    if (downloadsDir != null && downloadsDir.existsSync()) {
      return downloadsDir;
    }
  } catch (_) {}

  try {
    if (!kIsWeb && Platform.isAndroid) {
      final externalDirs = await getExternalStorageDirectories(type: StorageDirectory.downloads);
      if (externalDirs != null && externalDirs.isNotEmpty && externalDirs.first.existsSync()) {
        return externalDirs.first;
      }
    }
  } catch (_) {}

  try {
    final appDocDir = await getApplicationDocumentsDirectory();
    return appDocDir;
  } catch (_) {}

  return Directory.systemTemp;
}

Future<({bool success, String? filePath, int totalBytes, String? errorMessage})> saveStreamedDownload({
  required http.StreamedResponse response,
  required Uri uri,
  required String targetFileName,
  required void Function(int receivedBytes, int totalBytes, double? progressPercent)? onProgress,
  required void Function(int receivedBytes, int totalBytes) onProgressThrottle,
  required Future<void> Function(String filePath) onComplete,
}) async {
  IOSink? fileSink;
  File? destinationFile;

  try {
    final totalBytes = response.contentLength ?? -1;
    int receivedBytes = 0;

    final targetDir = await _getPrimaryDownloadDirectory();
    destinationFile = _resolveUniqueFile(targetDir, targetFileName);

    try {
      fileSink = destinationFile.openWrite();
    } catch (_) {
      // Aturan 3: Fallback Scoped Storage Android 11+
      Directory fallbackDir;
      try {
        fallbackDir = await getApplicationDocumentsDirectory();
      } catch (_) {
        fallbackDir = Directory.systemTemp;
      }
      destinationFile = _resolveUniqueFile(fallbackDir, targetFileName);
      fileSink = destinationFile.openWrite();
    }

    onProgressThrottle(0, totalBytes);

    await for (final chunk in response.stream) {
      fileSink.add(chunk);
      receivedBytes += chunk.length;

      // Aturan 1: Pencegahan Crash NaN/Infinity jika totalBytes <= 0
      final double? percent;
      if (totalBytes > 0) {
        final calculated = (receivedBytes / totalBytes) * 100.0;
        percent = calculated.clamp(0.0, 100.0);
      } else {
        percent = null;
      }

      onProgress?.call(receivedBytes, totalBytes, percent);
      onProgressThrottle(receivedBytes, totalBytes);
    }

    await fileSink.flush();
    await fileSink.close();
    fileSink = null;

    onProgress?.call(receivedBytes, totalBytes, 100.0);

    // Aturan 2: Jeda singkat 250ms sebelum notifikasi selesai agar tidak kena rate-limit OS
    await Future.delayed(const Duration(milliseconds: 250));

    await onComplete(destinationFile.path);

    return (
      success: true,
      filePath: destinationFile.path,
      totalBytes: receivedBytes,
      errorMessage: null,
    );
  } catch (e) {
    try {
      await fileSink?.close();
    } catch (_) {}

    if (destinationFile != null && destinationFile.existsSync()) {
      try {
        destinationFile.deleteSync();
      } catch (_) {}
    }

    return (
      success: false,
      filePath: null,
      totalBytes: 0,
      errorMessage: e.toString().replaceFirst('Exception: ', ''),
    );
  }
}
