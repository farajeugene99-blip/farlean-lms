import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'cache_disk_helper_stub.dart'
    if (dart.library.io) 'cache_disk_helper_io.dart' as disk_helper;

class CacheManagementService {
  static const Set<String> _safeExtensions = {
    '.tmp',
    '.temp',
    '.cache',
    '.part',
    '.pdf',
    '.doc',
    '.docx',
    '.zip',
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
    '.mp4',
  };

  static const List<String> _protectedPathKeywords = [
    'flutter',
    'shader',
    'skia',
    'code_cache',
    'v8',
    'engine',
  ];

  /// Mengambil ukuran cache RAM saat ini dalam bytes
  int getRamCacheSizeBytes() {
    try {
      return PaintingBinding.instance.imageCache.currentSizeBytes;
    } catch (_) {
      return 0;
    }
  }

  /// Mengambil jumlah item cache gambar di RAM
  int getRamCacheCount() {
    try {
      return PaintingBinding.instance.imageCache.currentSize;
    } catch (_) {
      return 0;
    }
  }

  /// Membersihkan cache gambar di RAM
  void clearRamCache() {
    try {
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
    } catch (e) {
      debugPrint('CacheManagementService: Gagal membersihkan RAM cache: $e');
    }
  }

  /// Memeriksa apakah path berkas aman untuk dihitung/dibersihkan dari systemTemp
  static bool isSafeTempFile(String path) {
    final lower = path.toLowerCase();
    for (final keyword in _protectedPathKeywords) {
      if (lower.contains(keyword)) return false;
    }
    for (final ext in _safeExtensions) {
      if (lower.endsWith(ext)) return true;
    }
    return false;
  }

  /// Mengambil total ukuran berkas sementara aman di Directory.systemTemp (dalam bytes)
  Future<int> getDiskTempSizeBytes() async {
    if (kIsWeb) return 0;
    return disk_helper.getDiskTempSizeBytes(isSafeTempFile);
  }

  /// Membersihkan berkas sementara yang aman pada Directory.systemTemp
  /// Menghindari folder shader cache atau engine internal Flutter
  Future<int> clearDiskTempFiles() async {
    if (kIsWeb) return 0;
    return disk_helper.clearDiskTempFiles(isSafeTempFile);
  }

  /// Membersihkan seluruh cache (RAM dan safe disk temp)
  Future<void> clearAllCache() async {
    clearRamCache();
    await clearDiskTempFiles();
  }
}
