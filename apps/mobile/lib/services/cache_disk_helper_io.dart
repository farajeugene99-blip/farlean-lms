import 'dart:io';
import 'package:flutter/foundation.dart';

Future<int> getDiskTempSizeBytes(bool Function(String path) isSafeTempFile) async {
  try {
    final tempDir = Directory.systemTemp;
    if (!tempDir.existsSync()) return 0;

    int totalBytes = 0;
    await for (final entity in tempDir.list(recursive: true, followLinks: false)) {
      if (entity is File && isSafeTempFile(entity.path)) {
        try {
          totalBytes += await entity.length();
        } catch (_) {}
      }
    }
    return totalBytes;
  } catch (e) {
    debugPrint('CacheManagementService: Gagal menghitung disk temp size: $e');
    return 0;
  }
}

Future<int> clearDiskTempFiles(bool Function(String path) isSafeTempFile) async {
  int deletedCount = 0;
  try {
    final tempDir = Directory.systemTemp;
    if (!tempDir.existsSync()) return 0;

    await for (final entity in tempDir.list(recursive: true, followLinks: false)) {
      if (entity is File && isSafeTempFile(entity.path)) {
        try {
          await entity.delete();
          deletedCount++;
        } catch (_) {}
      }
    }
  } catch (e) {
    debugPrint('CacheManagementService: Gagal membersihkan disk temp files: $e');
  }
  return deletedCount;
}
