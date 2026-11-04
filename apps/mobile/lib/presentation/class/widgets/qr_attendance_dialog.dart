import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/attendance_session.dart';
import '../../../repositories/attendance_repository.dart';
import '../../common/loading_indicator.dart';
import 'qr_widget.dart';

class QrAttendanceDialog extends StatefulWidget {
  final String classId;
  final String meetingId;
  final int meetingNumber;
  final String meetingTitle;
  final String lecturerUid;
  final AttendanceRepository attendanceRepository;

  const QrAttendanceDialog({
    super.key,
    required this.classId,
    required this.meetingId,
    required this.meetingNumber,
    required this.meetingTitle,
    required this.lecturerUid,
    required this.attendanceRepository,
  });

  @override
  State<QrAttendanceDialog> createState() => _QrAttendanceDialogState();
}

class _QrAttendanceDialogState extends State<QrAttendanceDialog> {
  AttendanceSession? _session;
  bool _isLoading = true;
  String? _errorMessage;
  Timer? _countdownTimer;
  Duration _remainingTime = Duration.zero;

  @override
  void initState() {
    super.initState();
    _startNewSession();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _startNewSession() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final session = await widget.attendanceRepository.createAttendanceSession(
        classId: widget.classId,
        meetingId: widget.meetingId,
        lecturerUid: widget.lecturerUid,
        durationMinutes: 15,
      );

      if (!mounted) return;

      setState(() {
        _session = session;
        _isLoading = false;
        _updateRemainingTime();
      });

      _startTimer();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal membuat sesi absensi: $e';
        _isLoading = false;
      });
    }
  }

  void _startTimer() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      _updateRemainingTime();
    });
  }

  void _updateRemainingTime() {
    final session = _session;
    if (session == null) return;

    final diff = session.expiresAt.difference(DateTime.now());
    if (diff.isNegative) {
      _countdownTimer?.cancel();
      setState(() {
        _remainingTime = Duration.zero;
      });
    } else {
      setState(() {
        _remainingTime = diff;
      });
    }
  }

  Future<void> _closeSession() async {
    final session = _session;
    if (session != null && session.isActive) {
      try {
        await widget.attendanceRepository.deactivateAttendanceSession(session.id);
      } catch (_) {}
    }
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: context.surfaceColor,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
                    child: const Icon(Icons.qr_code_2_rounded, color: AppTheme.primary, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sesi Absensi Pertemuan ${widget.meetingNumber}',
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
                    onPressed: _closeSession,
                  ),
                ],
              ),
              const SizedBox(height: 20),

              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: LoadingIndicator(message: 'Membuat sesi absensi QR...'),
                )
              else if (_errorMessage != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Column(
                    children: [
                      const Icon(Icons.error_outline_rounded, size: 40, color: AppTheme.error),
                      const SizedBox(height: 12),
                      Text(
                        _errorMessage!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppTheme.error, fontSize: 13),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: _startNewSession,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                )
              else if (_session != null) ...[
                // QR Display
                QrWidget(
                  data: jsonEncode({
                    'type': 'attendance_session',
                    'sessionId': _session!.id,
                    'classId': widget.classId,
                    'meetingId': widget.meetingId,
                    'code': _session!.sessionCode,
                  }),
                  size: 200,
                  backgroundColor: Colors.white,
                  color: const Color(0xFF0F172A),
                ),
                const SizedBox(height: 16),

                // Short Code Display Card (Large 6-character Code)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: isDark ? AppTheme.surfaceVariantDark : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.primary.withAlpha(50)),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'KODE SESI MAHASISWA',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.2,
                          color: AppTheme.primary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            _session!.sessionCode,
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 6,
                              fontFamily: 'monospace',
                              color: AppTheme.primary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            icon: const Icon(Icons.copy_rounded, size: 20, color: AppTheme.primary),
                            tooltip: 'Salin Kode Sesi',
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: _session!.sessionCode));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Kode sesi berhasil disalin.'),
                                  duration: Duration(seconds: 1),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Timer & Status Indicator
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _remainingTime > Duration.zero ? Icons.timer_outlined : Icons.timer_off_outlined,
                      size: 16,
                      color: _remainingTime > Duration.zero ? AppTheme.warning : AppTheme.error,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _remainingTime > Duration.zero
                          ? 'Masa berlaku: ${_formatDuration(_remainingTime)}'
                          : 'Sesi Telah Kedaluwarsa',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _remainingTime > Duration.zero ? AppTheme.warning : AppTheme.error,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                Text(
                  'Mahasiswa dapat memindai QR di atas atau memasukkan Kode Sesi 6-karakter ini.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
                ),
                const SizedBox(height: 20),

                // Actions
                Row(
                  children: [
                    if (_remainingTime == Duration.zero) ...[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _startNewSession,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Buat Sesi Baru'),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _remainingTime > Duration.zero ? AppTheme.error : AppTheme.primary,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _closeSession,
                        icon: const Icon(Icons.stop_circle_outlined),
                        label: Text(_remainingTime > Duration.zero ? 'Akhiri Sesi' : 'Tutup'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
