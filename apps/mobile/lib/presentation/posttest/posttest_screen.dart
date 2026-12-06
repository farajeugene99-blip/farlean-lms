import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/auth/role_guard.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/content_status.dart';
import '../../models/posttest.dart';
import '../../models/question.dart';
import '../../models/test_attempt.dart';
import '../../repositories/attempt_repository.dart';
import '../../repositories/material_repository.dart';
import '../../repositories/meeting_repository.dart';
import '../../repositories/posttest_repository.dart';
import '../../services/auth_provider.dart';
import '../../services/grade_service.dart';
import '../common/error_view.dart';
import '../common/loading_indicator.dart';
import '../widgets/app_liquid_glass.dart';
import '../widgets/desktop_subpage_header.dart';
import '../widgets/responsive_container.dart';

class PosttestScreen extends StatefulWidget {
  final String posttestId;
  final String classId;
  final String meetingId;
  final PosttestRepository? posttestRepository;
  final AttemptRepository? attemptRepository;
  final MaterialRepository? materialRepository;
  final MeetingRepository? meetingRepository;
  final DateTime Function()? nowProvider;

  const PosttestScreen({
    super.key,
    required this.posttestId,
    this.classId = '',
    this.meetingId = '',
    this.posttestRepository,
    this.attemptRepository,
    this.materialRepository,
    this.meetingRepository,
    this.nowProvider,
  });

  @override
  State<PosttestScreen> createState() => _PosttestScreenState();
}

class _PosttestScreenState extends State<PosttestScreen> {
  late final PosttestRepository _posttestRepository;
  late final AttemptRepository _attemptRepository;
  late final MaterialRepository _materialRepository;
  late final MeetingRepository _meetingRepository;

  Posttest? _posttest;
  List<Question> _questions = [];
  TestAttempt? _currentAttempt;
  final Map<String, dynamic> _answers = {};

  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _hasOpenedMateri = true;
  String? _errorMessage;
  String? _errorKey;
  String? _errorParam1;
  String? _errorParam2;

  void _setError(String key, [String? param1, String? param2]) {
    setState(() {
      _errorKey = key;
      _errorParam1 = param1;
      _errorParam2 = param2;
      _isLoading = false;
    });
  }

  String _resolveErrorMessage(AppLocalizations l10n) {
    if (_errorKey != null) {
      switch (_errorKey) {
        case 'session_not_active':
          return l10n.quizSessionNotActive;
        case 'not_found':
          return l10n.quizPosttestNotFound;
        case 'draft_blocked':
          return l10n.quizDraftBlocked(_errorParam1 ?? '');
        case 'invalid_class':
          return l10n.quizInvalidClass;
        case 'no_questions_configured':
          return l10n.quizNoQuestionsConfigured;
        case 'max_attempts':
          return l10n.quizPosttestMaxAttemptsReached(_errorParam1 ?? '0', _errorParam2 ?? '1');
        case 'stale_session':
          return l10n.quizStaleSessionEnded;
        case 'load_failed':
          return l10n.quizPosttestLoadFailed(_errorParam1 ?? '');
      }
    }
    return _errorMessage ?? l10n.quizPosttestUnavailable;
  }

  // Timer State
  Timer? _countdownTimer;
  int _remainingSeconds = 0;
  Timer? _autosaveDebounce;

  int _currentQuestionIndex = 0;

  @override
  void initState() {
    super.initState();
    _posttestRepository = widget.posttestRepository ?? PosttestRepository();
    _attemptRepository = widget.attemptRepository ?? AttemptRepository();
    _materialRepository = widget.materialRepository ?? MaterialRepository();
    _meetingRepository = widget.meetingRepository ?? MeetingRepository();
    _loadPosttestSession();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _autosaveDebounce?.cancel();
    super.dispose();
  }

  Future<void> _loadPosttestSession() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _errorKey = null;
      _errorParam1 = null;
      _errorParam2 = null;
    });

    final authProvider = context.read<AuthProvider>();
    final uid = authProvider.firebaseUser?.uid;

    if (uid == null) {
      _setError('session_not_active');
      return;
    }

    try {
      final posttest = await _posttestRepository.getPosttest(widget.posttestId);
      if (posttest == null) {
        _setError('not_found');
        return;
      }
      _posttest = posttest;

      // Enforce status Published di sisi klien
      if (posttest.status != ContentStatus.published) {
        _setError('draft_blocked', posttest.status.value);
        return;
      }

      final effectiveClassId = widget.classId.isNotEmpty ? widget.classId : posttest.classId;
      if (effectiveClassId.isEmpty) {
        _setError('invalid_class');
        return;
      }

      final effectiveMeetingId = widget.meetingId.isNotEmpty ? widget.meetingId : posttest.meetingId;
      final isStaff = RoleGuard.isStaff(authProvider.appUser);

      // Gate Prasyarat Posttest:
      // Evaluasi setelah materi; jika Learning Material diunggah dan published,
      // wajib pernah dibuka terlebih dahulu.
      // Jika dosen belum mengunggah materi (material == null / Not Available), syarat dibypass.
      if (!isStaff && effectiveClassId.isNotEmpty && effectiveMeetingId.isNotEmpty) {
        try {
          final meeting = await _meetingRepository.getMeeting(effectiveMeetingId);
          if (meeting != null && meeting.materiId != null && meeting.materiId!.isNotEmpty) {
            final material = await _materialRepository.getMaterial(meeting.materiId!);
            if (material != null && material.status == ContentStatus.published) {
              final opened = await _materialRepository.hasOpenedMateri(
                classId: effectiveClassId,
                meetingId: effectiveMeetingId,
                uid: uid,
              );
              if (!opened) {
                if (mounted) {
                  setState(() {
                    _hasOpenedMateri = false;
                    _isLoading = false;
                  });
                }
                return;
              }
            }
          }
        } catch (e) {
          debugPrint('Catatan periksa prasyarat materi di posttest: $e');
        }
      }
      _hasOpenedMateri = true;

      final rawQuestions = await _posttestRepository.getQuestions(widget.posttestId);
      if (rawQuestions.isEmpty) {
        _setError('no_questions_configured');
        return;
      }

      // 1. Cek attempt in_progress yang sedang berjalan
      TestAttempt? attempt = await _attemptRepository.getInProgressAttempt(
        userId: uid,
        testId: widget.posttestId,
      );

      if (attempt == null) {
        // Cek apakah kuota attempt masih tersedia
        final attemptCount = await _attemptRepository.getAttemptCount(
          userId: uid,
          testId: widget.posttestId,
        );

        if (attemptCount >= posttest.maxAttempts) {
          _setError('max_attempts', '$attemptCount', '${posttest.maxAttempts}');
          return;
        }

        // Acak soal dan mulai attempt baru
        final shuffled = List<Question>.from(rawQuestions)..shuffle();
        final questionOrder = shuffled.map((q) => q.id).toList();

        attempt = await _attemptRepository.startAttempt(
          userId: uid,
          testId: widget.posttestId,
          classId: effectiveClassId,
          attemptNo: attemptCount + 1,
          questionOrder: questionOrder,
          kind: 'posttest',
        );

        _questions = shuffled;
      } else {
        // Cek apakah attempt recovery ini sudah kadaluarsa (expired)
        final now = (widget.nowProvider ?? DateTime.now)();
        final durationSeconds = posttest.duration * 60;
        final startedAt = attempt.startedAt ?? now;
        final elapsedSeconds = now.difference(startedAt).inSeconds;
        final remaining = durationSeconds - elapsedSeconds;

        if (remaining <= 0) {
          if (attempt.answers.isEmpty) {
            _setError('stale_session');
            return;
          }
        }

        // Pulihkan urutan soal dari attempt sebelumnya
        final questionMap = {for (final q in rawQuestions) q.id: q};
        _questions = attempt.questionOrder
            .map((id) => questionMap[id])
            .whereType<Question>()
            .toList();

        if (_questions.isEmpty) {
          _questions = rawQuestions;
        }

        // Pulihkan jawaban yang tersimpan
        _answers.addAll(attempt.answers);
      }

      _currentAttempt = attempt;

      // 2. Hitung Sisa Waktu dari started_at
      _startTimer(posttest, attempt);

      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        _setError('load_failed', e.toString());
      }
    }
  }

  void _startTimer(Posttest posttest, TestAttempt attempt) {
    _countdownTimer?.cancel();
    final now = (widget.nowProvider ?? DateTime.now)();
    final startTime = attempt.startedAt ?? now;
    final elapsedSec = now.difference(startTime).inSeconds;
    final totalAllowedSec = posttest.duration * 60;
    final left = totalAllowedSec - elapsedSec;

    if (left <= 0) {
      _remainingSeconds = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _autoSubmitOnTimeUp();
      });
      return;
    }

    _remainingSeconds = left;
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_remainingSeconds <= 1) {
        timer.cancel();
        setState(() => _remainingSeconds = 0);
        _autoSubmitOnTimeUp();
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  void _onAnswerSelected(String questionId, int optionIndex) {
    setState(() {
      _answers[questionId] = optionIndex;
    });

    _autosaveDebounce?.cancel();
    _autosaveDebounce = Timer(const Duration(milliseconds: 800), () {
      final attempt = _currentAttempt;
      if (attempt != null && attempt.status.isInProgress) {
        _attemptRepository.autosaveAnswers(
          attemptId: attempt.id,
          answers: _answers,
        );
      }
    });
  }

  Future<void> _submitAttempt({bool autoSubmit = false, String? reason}) async {
    final attempt = _currentAttempt;
    if (attempt == null || _isSubmitting) return;

    if (!autoSubmit) {
      final l10n = AppLocalizations.of(context);
      final unansweredCount = _questions.length - _answers.length;
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.quizConfirmSubmitTitle),
          content: Text(
            unansweredCount > 0
                ? l10n.quizConfirmUnansweredBody(unansweredCount)
                : l10n.quizConfirmSubmitBody,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.btnCancel),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.success),
              child: Text(l10n.quizBtnSubmit),
            ),
          ],
        ),
      );

      if (confirm != true) return;
    }

    setState(() => _isSubmitting = true);
    _countdownTimer?.cancel();
    _autosaveDebounce?.cancel();

    try {
      // Simpan jawaban terakhir sebelum submit
      await _attemptRepository.autosaveAnswers(
        attemptId: attempt.id,
        answers: _answers,
      );

      final gradeService = GradeService();
      final gradeResult = await gradeService.submitAndGrade(
        attempt.id,
        autoSubmit: autoSubmit,
        reason: reason ?? (autoSubmit ? 'timeout' : 'manual'),
      );

      if (!mounted) return;
      _showResultDialog(gradeResult);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);

      if (e is GradeException && e.code == 'DEADLINE_PASSED') {
        _showDeadlineExpiredDialog();
        return;
      }

      if (e is GradeException && e.isUncertainResult) {
        await _handleUncertainSubmitResult();
        return;
      }

      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.quizSubmitFailed(e.toString())),
          backgroundColor: AppTheme.error,
        ),
      );
    }
  }

  Future<void> _handleUncertainSubmitResult() async {
    TestAttempt? freshAttempt;
    try {
      freshAttempt = await _attemptRepository.getAttempt(_currentAttempt!.id);
    } catch (_) {}

    if (!mounted) return;

    if (freshAttempt != null && freshAttempt.status == AttemptStatus.graded) {
      _showResultDialog(
        GradeResult(
          success: true,
          attemptId: freshAttempt.id,
          score: freshAttempt.score ?? 0.0,
          pointsEarned: 0,
          totalPoints: 0,
          status: 'graded',
          message: 'Hasil kuis telah dinilai oleh server.',
          isIdempotent: true,
        ),
      );
      return;
    }

    final l10n = AppLocalizations.of(context);
    if (freshAttempt != null && freshAttempt.status == AttemptStatus.inProgress) {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.wifi_tethering_error_rounded, color: AppTheme.warning),
              const SizedBox(width: 8),
              Text(l10n.quizPendingEvaluationTitle),
            ],
          ),
          content: Text(l10n.quizPendingEvaluationBody),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.quizUnderstand),
            ),
          ],
        ),
      );
      return;
    }

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.cloud_off_rounded, color: AppTheme.error),
            const SizedBox(width: 8),
            Text(l10n.quizConnErrorTitle),
          ],
        ),
        content: Text(l10n.quizConnErrorBody),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.quizUnderstand),
          ),
        ],
      ),
    );
  }

  void _showDeadlineExpiredDialog() {
    final l10n = AppLocalizations.of(context);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.timer_off_rounded, color: AppTheme.error),
            const SizedBox(width: 8),
            Text(l10n.quizDeadlineExpiredTitle),
          ],
        ),
        content: Text(l10n.quizDeadlineExpiredBody),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: Text(l10n.quizGateBackToMeetingBtn),
          ),
        ],
      ),
    );
  }

  void _autoSubmitOnTimeUp() {
    if (_isSubmitting || !mounted) return;
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.quizTimeUpAutosubmitted),
        backgroundColor: AppTheme.warning,
      ),
    );
    _submitAttempt(autoSubmit: true, reason: 'timeout');
  }

  void _showResultDialog(GradeResult result) {
    final l10n = AppLocalizations.of(context);
    final totalQ = result.totalQuestions > 0 ? result.totalQuestions : _questions.length;
    final correctCount = result.correctCount > 0
        ? result.correctCount
        : (totalQ > 0 ? ((result.score / 100) * totalQ).round() : 0);

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: AppTheme.success),
            const SizedBox(width: 8),
            Text(l10n.quizSubmitSuccessTitle),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.quizFinalScore(result.score.toStringAsFixed(1)),
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: context.primaryColor),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.quizPointsEarned(correctCount.toString(), totalQ.toString()),
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.quizPosttestAnswersLocked,
              style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: Text(l10n.quizGateBackToMeetingBtn),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    if (_isLoading) {
      return Scaffold(
        body: LoadingIndicator(message: l10n.quizPosttestLoading),
      );
    }

    if (!_hasOpenedMateri) {
      return _buildMateriGateScreen();
    }

    if (_errorMessage != null || _errorKey != null || _posttest == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.meetingModulePosttest)),
        body: ErrorView(
          message: _resolveErrorMessage(l10n),
          onRetry: _loadPosttestSession,
        ),
      );
    }

    final posttest = _posttest!;
    final currentQ = _questions[_currentQuestionIndex];
    final selectedOption = _answers[currentQ.id];
    final isDark = context.isDarkMode;
    final accentColor = context.primaryAccent;
    final isDesktop = ResponsiveContainer.isDesktop(context);

    final minutes = _remainingSeconds ~/ 60;
    final seconds = _remainingSeconds % 60;
    final timerText = '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    final timerColor = _remainingSeconds < 180 ? context.errorAccent : context.primaryAccent;

    final timerBadge = Container(
      margin: isDesktop ? EdgeInsets.zero : const EdgeInsets.only(right: 16),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: timerColor.withAlpha(isDark ? 32 : 20),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: timerColor, width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.timer_outlined,
            size: 16,
            color: timerColor,
          ),
          const SizedBox(width: 4),
          Text(
            timerText,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: timerColor,
            ),
          ),
        ],
      ),
    );

    final quizBody = Column(
      children: [
        if (isDesktop)
          DesktopSubpageHeader(
            title: posttest.title,
            badgeLabel: l10n.quizQuestionOf(_currentQuestionIndex + 1, _questions.length),
            badgeColor: accentColor,
            subtitle: l10n.meetingModulePosttest,
            onBack: _confirmExitQuiz,
            actions: [timerBadge],
          ),

        // Question Progress Indicator
        Padding(
          padding: isDesktop ? const EdgeInsets.fromLTRB(28, 8, 28, 0) : EdgeInsets.zero,
          child: ClipRRect(
            borderRadius: isDesktop ? BorderRadius.circular(999) : BorderRadius.zero,
            child: LinearProgressIndicator(
              value: (_currentQuestionIndex + 1) / _questions.length,
              minHeight: isDesktop ? 6 : 4,
              backgroundColor: context.borderColor,
              valueColor: AlwaysStoppedAnimation<Color>(accentColor),
            ),
          ),
        ),

        Expanded(
          child: ListView(
            padding: isDesktop
                ? const EdgeInsets.fromLTRB(28, 18, 28, 24)
                : const EdgeInsets.all(20),
            children: [
              if (!isDesktop) ...[
                Row(
                  children: [
                    Text(
                      l10n.quizQuestionOf(_currentQuestionIndex + 1, _questions.length),
                      style: TextStyle(fontWeight: FontWeight.bold, color: context.textSecondaryColor),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],

              // Question Text (Solid Surface, Tegas Border, Radius 12px)
              Container(
                padding: EdgeInsets.all(isDesktop ? 22 : 18),
                decoration: BoxDecoration(
                  color: context.solidContentColor,
                  borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                  border: Border.all(
                    color: context.strongBorderColor.withValues(alpha: 0.42),
                    width: 1.2,
                  ),
                ),
                child: Text(
                  currentQ.text,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    height: 1.42,
                    color: context.textPrimaryColor,
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Options List (Solid/Tinted Surface, Radius 8px)
              ...List.generate(currentQ.options.length, (idx) {
                final isSelected = selectedOption == idx;
                final optionChar = String.fromCharCode(65 + idx); // A, B, C...
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    onTap: _isSubmitting
                        ? null
                        : () => _onAnswerSelected(currentQ.id, idx),
                    borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? context.tintedSurfaceColor
                            : context.solidContentColor,
                        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                        border: Border.all(
                          color: isSelected
                              ? AppTheme.primary
                              : context.borderColor,
                          width: isSelected ? 1.8 : 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 14,
                            backgroundColor: isSelected
                                ? AppTheme.primaryStrong
                                : context.tintedSurfaceColor,
                            child: Text(
                              optionChar,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: isSelected
                                    ? Colors.white
                                    : context.textPrimaryColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              currentQ.options[idx],
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                                color: context.textPrimaryColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              ],
            ),
          ),

          // Bottom Navigation Buttons
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.solidContentColor,
              border: Border(top: BorderSide(color: context.borderColor)),
            ),
            child: Row(
              children: [
                if (_currentQuestionIndex > 0)
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() => _currentQuestionIndex--);
                    },
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: Text(l10n.quizBtnPrev),
                  ),
                const Spacer(),
                if (_currentQuestionIndex < _questions.length - 1)
                  ElevatedButton.icon(
                    onPressed: () {
                      setState(() => _currentQuestionIndex++);
                    },
                    icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                    label: Text(l10n.quizBtnNext),
                  )
                else
                  ElevatedButton.icon(
                    onPressed: _isSubmitting ? null : () => _submitAttempt(autoSubmit: false),
                    style: ElevatedButton.styleFrom(backgroundColor: AppTheme.success),
                    icon: _isSubmitting
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Icon(Icons.check_rounded, size: 18),
                    label: Text(l10n.quizBtnSubmit),
                  ),
              ],
            ),
          ),
        ],
      );

    return Scaffold(
      backgroundColor: isDesktop ? context.backgroundColor : null,
      appBar: isDesktop
          ? null
          : AppBar(
              title: Text(posttest.title),
              actions: [timerBadge],
            ),
      body: isDesktop
          ? AppAtmosphericSkyBackdrop(
              child: ResponsiveContainer(
                maxWidth: 880,
                child: quizBody,
              ),
            )
          : quizBody,
    );
  }

  Future<void> _confirmExitQuiz() async {
    if (_isSubmitting) return;
    final l10n = AppLocalizations.of(context);
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.meetingModulePosttest),
        content: const Text(
          'Pengerjaan kuis masih berlangsung. Yakin ingin keluar dari halaman ini?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.btnCancel),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (shouldExit == true && mounted) {
      Navigator.of(context).maybePop();
    }
  }

  Widget _buildMateriGateScreen() {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.quizPosttestGateLockedTitle),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppTheme.warning.withAlpha(25),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.lock_clock_rounded, size: 56, color: AppTheme.warning),
              ),
              const SizedBox(height: 20),
              Text(
                l10n.quizGateMateriNotOpened,
                style: Theme.of(context).textTheme.headlineMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                l10n.quizPosttestGateLockedDesc,
                textAlign: TextAlign.center,
                style: TextStyle(color: context.textSecondaryColor, height: 1.4),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () async {
                  final effectiveMeetingId = widget.meetingId.isNotEmpty
                      ? widget.meetingId
                      : (_posttest?.meetingId ?? '');
                  final effectiveClassId = widget.classId.isNotEmpty
                      ? widget.classId
                      : (_posttest?.classId ?? '');

                  if (effectiveMeetingId.isNotEmpty) {
                    try {
                      final meeting = await _meetingRepository.getMeeting(effectiveMeetingId);
                      if (meeting != null && meeting.materiId != null && meeting.materiId!.isNotEmpty) {
                        if (!mounted) return;
                        await context.push(
                          '/materials/${meeting.materiId}?classId=$effectiveClassId&meetingId=$effectiveMeetingId',
                        );
                        if (mounted) {
                          _loadPosttestSession();
                        }
                        return;
                      }
                    } catch (_) {}
                  }
                  if (!mounted) return;
                  Navigator.pop(context);
                },
                icon: const Icon(Icons.menu_book_rounded, size: 20),
                label: Text(l10n.quizGateOpenMaterialBtn),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
