import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../repositories/attendance_repository.dart';
import '../../../services/auth_provider.dart';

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

  Future<void> _handleSubmit() async {
    final rawInput = _codeController.text.trim();
    if (rawInput.isEmpty) {
      setState(() {
        _errorMessage = 'Silakan masukkan Kode Sesi Absensi.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _successMessage = null;
    });

    String? sessionCode;
    String? sessionId;

    // Deteksi jika input berupa JSON dari hasil scan QR
    if (rawInput.startsWith('{') && rawInput.endsWith('}')) {
      try {
        final decoded = jsonDecode(rawInput) as Map<String, dynamic>;
        sessionCode = decoded['code'] as String?;
        sessionId = decoded['sessionId'] as String?;
      } catch (_) {
        sessionCode = rawInput.toUpperCase();
      }
    } else {
      sessionCode = rawInput.toUpperCase();
    }

    try {
      final authProvider = context.read<AuthProvider>();
      final idToken = await authProvider.firebaseUser?.getIdToken();

      if (idToken == null || idToken.isEmpty) {
        throw Exception('Sesi login telah kedaluwarsa. Silakan login ulang.');
      }

      final result = await widget.attendanceRepository.submitQrAttendance(
        classId: widget.classId,
        meetingId: widget.meetingId,
        sessionCode: sessionCode,
        sessionId: sessionId,
        idToken: idToken,
      );

      if (!mounted) return;

      final message = result['message'] as String? ?? 'Kehadiran berhasil dicatat!';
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
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: context.surfaceColor,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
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
                          'Absensi Pertemuan ${widget.meetingNumber}',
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
                    tooltip: 'Tutup',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              const Text(
                'Masukkan 6-karakter Kode Sesi yang ditampilkan oleh pengajar di kelas:',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 16),

              TextField(
                controller: _codeController,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.characters,
                maxLength: 12,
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
                onPressed: _isSubmitting ? null : _handleSubmit,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.how_to_reg_rounded),
                label: Text(_isSubmitting ? 'Memproses...' : 'Catat Kehadiran'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
