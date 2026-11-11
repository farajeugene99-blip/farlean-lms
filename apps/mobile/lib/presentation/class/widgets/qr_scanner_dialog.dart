import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../repositories/attendance_repository.dart';
import '../../../services/auth_provider.dart';

/// Struktur data hasil parsing QR Code absensi
class QrCodePayload {
  final String raw;
  final String sessionCode;
  final String? sessionId;
  final String? classId;
  final String? meetingId;

  const QrCodePayload({
    required this.raw,
    required this.sessionCode,
    this.sessionId,
    this.classId,
    this.meetingId,
  });

  /// Mengurai string mentah dari QR Code ke dalam [QrCodePayload]
  /// Mendukung 3 format:
  /// 1. JSON payload: {"type":"attendance_session","sessionId":"...","classId":"...","meetingId":"...","code":"..."}
  /// 2. URL: https://...?code=A7K9P2 atau ?sessionCode=...
  /// 3. String 6-12 karakter alfanumerik manual
  static QrCodePayload? parse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    // 1. Format JSON
    if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map<String, dynamic>) {
          final code = (decoded['code'] ?? decoded['sessionCode'] ?? decoded['session_code'])
              ?.toString()
              .trim();
          final sessionId = (decoded['sessionId'] ?? decoded['session_id'] ?? decoded['id'])
              ?.toString()
              .trim();
          final classId = (decoded['classId'] ?? decoded['class_id'])?.toString().trim();
          final meetingId = (decoded['meetingId'] ?? decoded['meeting_id'])?.toString().trim();

          if (code != null && code.isNotEmpty) {
            return QrCodePayload(
              raw: trimmed,
              sessionCode: code.toUpperCase(),
              sessionId: sessionId,
              classId: classId,
              meetingId: meetingId,
            );
          }
        }
      } catch (_) {}
    }

    // 2. Format URL
    if (trimmed.toLowerCase().startsWith('http://') || trimmed.toLowerCase().startsWith('https://')) {
      try {
        final uri = Uri.parse(trimmed);
        final codeParam = uri.queryParameters['code'] ??
            uri.queryParameters['sessionCode'] ??
            uri.queryParameters['session_code'] ??
            uri.queryParameters['c'];
        final sessionId = uri.queryParameters['sessionId'] ?? uri.queryParameters['session_id'];
        final classId = uri.queryParameters['classId'] ?? uri.queryParameters['class_id'];
        final meetingId = uri.queryParameters['meetingId'] ?? uri.queryParameters['meeting_id'];

        if (codeParam != null && codeParam.trim().isNotEmpty) {
          return QrCodePayload(
            raw: trimmed,
            sessionCode: codeParam.trim().toUpperCase(),
            sessionId: sessionId,
            classId: classId,
            meetingId: meetingId,
          );
        }

        // Cek segmen path terakhir jika berupa 6 karakter alfanumerik
        final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
        if (segments.isNotEmpty) {
          final last = segments.last.trim().toUpperCase();
          if (RegExp(r'^[A-Z0-9]{6}$').hasMatch(last)) {
            return QrCodePayload(
              raw: trimmed,
              sessionCode: last,
              sessionId: sessionId,
              classId: classId,
              meetingId: meetingId,
            );
          }
        }
      } catch (_) {}
    }

    // 3. String kode sesi alfanumerik langsung (6 - 12 karakter)
    final cleaned = trimmed.toUpperCase();
    if (RegExp(r'^[A-Z0-9]{6,12}$').hasMatch(cleaned)) {
      return QrCodePayload(
        raw: trimmed,
        sessionCode: cleaned,
      );
    }

    return null;
  }
}

class QrScannerDialog extends StatefulWidget {
  final String classId;
  final String meetingId;
  final int meetingNumber;
  final String meetingTitle;
  final AttendanceRepository attendanceRepository;
  final VoidCallback? onAttendanceSuccess;

  const QrScannerDialog({
    super.key,
    required this.classId,
    required this.meetingId,
    required this.meetingNumber,
    required this.meetingTitle,
    required this.attendanceRepository,
    this.onAttendanceSuccess,
  });

  @override
  State<QrScannerDialog> createState() => _QrScannerDialogState();
}

class _QrScannerDialogState extends State<QrScannerDialog> {
  final TextEditingController _codeController = TextEditingController();
  bool _isSubmitting = false;
  String? _errorMessage;
  String? _successMessage;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  /// Membuka Modal Bottom Sheet pemindai kamera live
  Future<void> _openCameraScanner() async {
    setState(() {
      _errorMessage = null;
    });

    final scannedRaw = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _QrScannerBottomSheet(
        classId: widget.classId,
        meetingId: widget.meetingId,
        meetingNumber: widget.meetingNumber,
      ),
    );

    if (!mounted || scannedRaw == null || scannedRaw.trim().isEmpty) return;

    _handleScannedResult(scannedRaw);
  }

  /// Memilih foto dari galeri langsung dari tombol dialog
  Future<void> _pickImageFromGallery() async {
    if (kIsWeb) {
      final l10n = AppLocalizations.of(context);
      setState(() {
        _errorMessage = l10n.qrAttendanceImageProcessFailed(
          'Pemindaian QR dari gambar galeri belum didukung di browser. Silakan gunakan kamera atau masukkan kode sesi manual.',
        );
      });
      return;
    }

    setState(() {
      _errorMessage = null;
    });

    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(source: ImageSource.gallery);
      if (pickedFile == null || !mounted) return;

      final controller = MobileScannerController(autoStart: false);
      try {
        final capture = await controller.analyzeImage(pickedFile.path);
        if (!mounted) return;

        if (capture == null || capture.barcodes.isEmpty) {
          final l10n = AppLocalizations.of(context);
          setState(() {
            _errorMessage = l10n.qrAttendanceNoQrFound;
          });
          return;
        }

        final barcode = capture.barcodes.first;
        final rawValue = barcode.rawValue ?? barcode.displayValue;
        if (rawValue == null || rawValue.trim().isEmpty) {
          final l10n = AppLocalizations.of(context);
          setState(() {
            _errorMessage = l10n.qrAttendanceUnreadableQr;
          });
          return;
        }

        _handleScannedResult(rawValue);
      } finally {
        await controller.dispose();
      }
    } catch (e) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _errorMessage = l10n.qrAttendanceImageProcessFailed(
          e.toString().replaceFirst('Exception: ', ''),
        );
      });
    }
  }

  /// Memproses string mentah hasil scan (kamera/galeri) dan auto-submit
  void _handleScannedResult(String raw) {
    final l10n = AppLocalizations.of(context);
    final parsed = QrCodePayload.parse(raw);
    if (parsed == null) {
      setState(() {
        _errorMessage = l10n.qrAttendanceInvalidFormat;
      });
      return;
    }

    // Validasi konteks kelas & pertemuan jika payload QR memuat metadata tersebut
    if (parsed.classId != null && parsed.classId != widget.classId) {
      setState(() {
        _errorMessage = l10n.qrAttendanceWrongClassDetail(widget.classId);
      });
      return;
    }

    if (parsed.meetingId != null && parsed.meetingId != widget.meetingId) {
      setState(() {
        _errorMessage = l10n.qrAttendanceWrongMeetingDetail(widget.meetingNumber);
      });
      return;
    }

    // Isikan controller dan langsung auto-submit
    _codeController.text = parsed.sessionCode;
    _handleSubmit(
      overrideCode: parsed.sessionCode,
      overrideSessionId: parsed.sessionId,
    );
  }

  Future<void> _handleSubmit({String? overrideCode, String? overrideSessionId}) async {
    final l10n = AppLocalizations.of(context);
    final rawInput = (overrideCode ?? _codeController.text).trim();
    if (rawInput.isEmpty) {
      setState(() {
        _errorMessage = l10n.qrAttendanceEnterCodeWarning;
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _successMessage = null;
    });

    String? sessionCode;
    String? sessionId = overrideSessionId;

    // Deteksi jika input berupa JSON dari hasil scan QR atau input langsung
    final parsed = QrCodePayload.parse(rawInput);
    if (parsed != null) {
      sessionCode = parsed.sessionCode;
      sessionId = sessionId ?? parsed.sessionId;

      if (parsed.classId != null && parsed.classId != widget.classId) {
        setState(() {
          _isSubmitting = false;
          _errorMessage = l10n.qrAttendanceWrongClass;
        });
        return;
      }
      if (parsed.meetingId != null && parsed.meetingId != widget.meetingId) {
        setState(() {
          _isSubmitting = false;
          _errorMessage = l10n.qrAttendanceWrongMeeting;
        });
        return;
      }
    } else {
      sessionCode = rawInput.toUpperCase();
    }

    try {
      final authProvider = context.read<AuthProvider>();
      final idToken = await authProvider.firebaseUser?.getIdToken();

      if (idToken == null || idToken.isEmpty) {
        throw Exception(l10n.qrAttendanceSessionExpired);
      }

      final result = await widget.attendanceRepository.submitQrAttendance(
        classId: widget.classId,
        meetingId: widget.meetingId,
        sessionCode: sessionCode,
        sessionId: sessionId,
        idToken: idToken,
      );

      if (!mounted) return;

      final message = result['message'] as String? ?? l10n.qrAttendanceSuccessDefault;
      setState(() {
        _isSubmitting = false;
        _successMessage = message;
      });

      widget.onAttendanceSuccess?.call();

      Future.delayed(const Duration(milliseconds: 1200), () {
        if (mounted) {
          Navigator.of(context).pop(true);
        }
      });
    } catch (e) {
      if (!mounted) return;
      final errStr = e.toString().replaceFirst('Exception: ', '');
      setState(() {
        _isSubmitting = false;
        _errorMessage = errStr;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: context.surfaceColor,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 390),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withAlpha(25),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.co_present_rounded, color: AppTheme.primary, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.qrAttendanceMeetingTitle(widget.meetingNumber),
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          widget.meetingTitle,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.textSecondaryColor),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    tooltip: l10n.btnClose,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Tombol Utama: Buka Kamera / Scan QR
              FilledButton.icon(
                onPressed: _isSubmitting ? null : _openCameraScanner,
                icon: const Icon(Icons.qr_code_scanner_rounded, size: 22),
                label: Text(
                  l10n.qrAttendanceScanCameraBtn,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 2,
                ),
              ),
              if (!kIsWeb) ...[
                const SizedBox(height: 8),

                // Tombol Cadangan: Pilih Foto QR dari Galeri langsung
                OutlinedButton.icon(
                  onPressed: _isSubmitting ? null : _pickImageFromGallery,
                  icon: const Icon(Icons.photo_library_rounded, size: 18),
                  label: Text(
                    l10n.qrAttendancePickGalleryBtn,
                    style: const TextStyle(fontSize: 13),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
              const SizedBox(height: 16),

              // Pemisah Divider
              Row(
                children: [
                  const Expanded(child: Divider()),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      l10n.qrAttendanceOrManual,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.textSecondaryColor,
                      ),
                    ),
                  ),
                  const Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 16),

              Text(
                l10n.qrAttendanceEnterCodeInstruction,
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 14),

              TextField(
                controller: _codeController,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.characters,
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 4,
                  fontFamily: 'monospace',
                ),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: 'A7K9P2',
                  hintStyle: TextStyle(
                    fontSize: 24,
                    color: context.textSecondaryColor.withAlpha(80),
                    letterSpacing: 4,
                  ),
                  prefixIcon: const Icon(Icons.key_rounded, color: AppTheme.primary),
                ),
                onSubmitted: (_) => _handleSubmit(),
              ),
              const SizedBox(height: 16),

              if (_errorMessage != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: AppTheme.error.withAlpha(20),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.error.withAlpha(50)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline_rounded, color: AppTheme.error, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(color: AppTheme.error, fontSize: 12.5),
                        ),
                      ),
                    ],
                  ),
                ),

              if (_successMessage != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: AppTheme.success.withAlpha(20),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.success.withAlpha(50)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle_outline_rounded, color: AppTheme.success, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _successMessage!,
                          style: const TextStyle(color: AppTheme.success, fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),

              ElevatedButton.icon(
                onPressed: _isSubmitting ? null : () => _handleSubmit(),
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.how_to_reg_rounded),
                label: Text(_isSubmitting ? l10n.qrAttendanceProcessingBtn : l10n.qrAttendanceSubmitBtn),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Modal Bottom Sheet Viewfinder Kamera & Scan Galeri
class _QrScannerBottomSheet extends StatefulWidget {
  final String classId;
  final String meetingId;
  final int meetingNumber;

  const _QrScannerBottomSheet({
    required this.classId,
    required this.meetingId,
    required this.meetingNumber,
  });

  @override
  State<_QrScannerBottomSheet> createState() => _QrScannerBottomSheetState();
}

class _QrScannerBottomSheetState extends State<_QrScannerBottomSheet> {
  late final MobileScannerController _controller;
  bool _isDispatched = false;
  bool _isProcessingGallery = false;

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_isDispatched || _isProcessingGallery) return;
    for (final barcode in capture.barcodes) {
      final rawValue = barcode.rawValue ?? barcode.displayValue;
      if (rawValue != null && rawValue.trim().isNotEmpty) {
        _isDispatched = true;
        Navigator.of(context).pop(rawValue.trim());
        break;
      }
    }
  }

  Future<void> _pickFromGallery() async {
    if (kIsWeb || _isProcessingGallery || _isDispatched) return;
    setState(() => _isProcessingGallery = true);

    try {
      // Hentikan sementara stream kamera live untuk menghindari konflik resource kamera/MLKit Android
      await _controller.stop();

      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(source: ImageSource.gallery);

      if (!mounted) return;

      if (pickedFile == null) {
        // Pengguna membatalkan pemilihan galeri, nyalakan kembali preview kamera
        await _controller.start();
        setState(() => _isProcessingGallery = false);
        return;
      }

      final capture = await _controller.analyzeImage(pickedFile.path);
      if (!mounted) return;

      if (capture == null || capture.barcodes.isEmpty) {
        final l10n = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.qrAttendanceNoQrFound),
            backgroundColor: AppTheme.warning,
          ),
        );
        await _controller.start();
        setState(() => _isProcessingGallery = false);
        return;
      }

      final barcode = capture.barcodes.first;
      final rawValue = barcode.rawValue ?? barcode.displayValue;
      if (rawValue != null && rawValue.trim().isNotEmpty) {
        _isDispatched = true;
        Navigator.of(context).pop(rawValue.trim());
        return;
      } else {
        final l10n = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.qrAttendanceUnreadableQr),
            backgroundColor: AppTheme.warning,
          ),
        );
        await _controller.start();
        setState(() => _isProcessingGallery = false);
      }
    } catch (e) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.qrAttendanceImageProcessFailed(
              e.toString().replaceFirst('Exception: ', ''),
            ),
          ),
          backgroundColor: AppTheme.error,
        ),
      );
      try {
        await _controller.start();
      } catch (_) {}
      if (mounted) setState(() => _isProcessingGallery = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final surfaceColor = context.surfaceColor;

    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      margin: EdgeInsets.only(bottom: bottomInset),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.symmetric(vertical: 10),
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: context.borderColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            child: Row(
              children: [
                const Icon(Icons.qr_code_scanner_rounded, color: AppTheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.qrAttendanceScanMeetingHeader(widget.meetingNumber),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  tooltip: l10n.btnClose,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Viewfinder Kamera
          Expanded(
            child: ClipRect(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MobileScanner(
                    controller: _controller,
                    onDetect: _onDetect,
                    overlayBuilder: (context, constraints) {
                      return Center(
                        child: Container(
                          width: 240,
                          height: 240,
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.white.withAlpha(230), width: 3),
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                      );
                    },
                    errorBuilder: (context, error) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.videocam_off_rounded, size: 48, color: AppTheme.error),
                              const SizedBox(height: 12),
                              Text(
                                l10n.qrAttendanceCameraUnavailable,
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                kIsWeb
                                    ? l10n.qrAttendanceEnterCodeInstruction
                                    : l10n.qrAttendanceCameraFallbackGalleryDesc,
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 12.5, color: Colors.grey),
                              ),
                              const SizedBox(height: 16),
                              if (kIsWeb)
                                ElevatedButton.icon(
                                  onPressed: () => Navigator.of(context).pop(),
                                  icon: const Icon(Icons.keyboard_rounded),
                                  label: Text(l10n.btnClose),
                                )
                              else
                                ElevatedButton.icon(
                                  onPressed: _pickFromGallery,
                                  icon: const Icon(Icons.photo_library_rounded),
                                  label: Text(l10n.qrAttendancePickGalleryBtn),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),

                  // Indikator Loading Galeri jika sedang membaca foto
                  if (_isProcessingGallery)
                    Container(
                      color: Colors.black.withAlpha(140),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CircularProgressIndicator(color: Colors.white),
                            const SizedBox(height: 14),
                            Text(
                              l10n.qrAttendanceReadingGallery,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Kontrol Bar di Bawah Kamera (Flash Toggle & Galeri)
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              color: surfaceColor,
              child: kIsWeb
                  ? SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.keyboard_rounded, size: 20),
                        label: Text(
                          l10n.qrAttendanceOrManual,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        // Tombol Torch/Flash
                        ValueListenableBuilder<MobileScannerState>(
                          valueListenable: _controller,
                          builder: (context, state, child) {
                            final isTorchOn = state.torchState == TorchState.on;
                            final isAvailable = state.torchState != TorchState.unavailable;

                            return IconButton.filledTonal(
                              onPressed: isAvailable ? () => _controller.toggleTorch() : null,
                              icon: Icon(
                                isTorchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                                color: isTorchOn ? Colors.amber : (isAvailable ? null : Colors.grey),
                              ),
                              tooltip: isTorchOn ? l10n.qrAttendanceTorchOnTooltip : l10n.qrAttendanceTorchOffTooltip,
                              style: IconButton.styleFrom(
                                padding: const EdgeInsets.all(14),
                              ),
                            );
                          },
                        ),

                        // Tombol Pilih Foto QR dari Galeri
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(left: 12),
                            child: ElevatedButton.icon(
                              onPressed: _isProcessingGallery ? null : _pickFromGallery,
                              icon: const Icon(Icons.photo_library_rounded, size: 20),
                              label: Text(
                                l10n.qrAttendancePickGalleryBtn,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
