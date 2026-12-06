import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import '../../core/auth/role_guard.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/video_item.dart';
import '../../models/video_note.dart';
import '../../repositories/video_repository.dart';
import '../../services/ai_service.dart';
import '../../services/auth_provider.dart';
import '../../services/video_notes_service.dart';
import '../common/error_view.dart';
import '../common/loading_indicator.dart';
import '../widgets/desktop_subpage_header.dart';
import '../widgets/responsive_container.dart';
import 'edit_video_dialog.dart';

class VideoPlayerScreen extends StatefulWidget {
  final String videoId;
  final VideoItem? initialVideo;
  final VideoRepository? videoRepository;
  final AiService? aiService;
  final VideoNotesService? videoNotesService;

  const VideoPlayerScreen({
    super.key,
    required this.videoId,
    this.initialVideo,
    this.videoRepository,
    this.aiService,
    this.videoNotesService,
  });

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  late final VideoRepository _videoRepository;
  late final AiService _aiService;
  late final VideoNotesService _videoNotesService;
  final TransformationController _transformationController = TransformationController();
  double _currentZoom = 1.0;
  List<VideoNote> _notes = [];

  VideoItem? _video;
  bool _isLoading = true;
  String? _errorMessage;
  String? _errorKey;
  String? _errorParam;

  void _setError(String key, [String? param]) {
    setState(() {
      _errorKey = key;
      _errorParam = param;
      _isLoading = false;
    });
  }

  String _resolveErrorMessage(AppLocalizations l10n) {
    if (_errorKey != null) {
      switch (_errorKey) {
        case 'not_found':
          return l10n.videoNotFound;
        case 'load_failed':
          return l10n.videoLoadFailed(_errorParam ?? '');
        case 'youtube_invalid':
          return l10n.videoYoutubeUrlInvalid;
        case 'cloudinary_failed':
          return l10n.videoPlaybackFailed(_errorParam ?? '');
      }
    }
    return _errorMessage ?? l10n.videoNotFound;
  }

  // YouTube Controller
  YoutubePlayerController? _youtubeController;

  // Cloudinary / Direct Video Controller
  VideoPlayerController? _cloudinaryController;
  bool _isCloudinaryPlaying = false;

  @override
  void initState() {
    super.initState();
    _videoRepository = widget.videoRepository ?? VideoRepository();
    _aiService = widget.aiService ?? AiService();
    _videoNotesService = widget.videoNotesService ?? VideoNotesService();
    _transformationController.addListener(_onZoomChanged);
    _video = widget.initialVideo;
    if (_video == null) {
      _loadVideo();
    } else {
      _initializePlayer(_video!);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadNotes();
    });
  }

  @override
  void dispose() {
    _transformationController.removeListener(_onZoomChanged);
    _transformationController.dispose();
    _youtubeController?.close();
    _cloudinaryController?.dispose();
    super.dispose();
  }

  void _onZoomChanged() {
    final zoom = _transformationController.value.getMaxScaleOnAxis();
    if ((zoom - _currentZoom).abs() > 0.05) {
      setState(() => _currentZoom = zoom);
    }
  }

  void _resetZoom() {
    _transformationController.value = Matrix4.identity();
    setState(() => _currentZoom = 1.0);
  }

  Future<void> _seekRelative(int seconds) async {
    if (_video?.provider == VideoProvider.youtube) {
      if (_youtubeController == null) return;
      try {
        final current = await _youtubeController!.currentTime;
        final duration = await _youtubeController!.duration;
        double target = current + seconds;
        if (target < 0) target = 0;
        if (duration > 0 && target > duration) target = duration;
        _youtubeController!.seekTo(seconds: target, allowSeekAhead: true);
      } catch (e) {
        debugPrint('Seek error: $e');
      }
    } else if (_cloudinaryController != null && _cloudinaryController!.value.isInitialized) {
      final current = _cloudinaryController!.value.position;
      final duration = _cloudinaryController!.value.duration;
      var target = current + Duration(seconds: seconds);
      if (target < Duration.zero) target = Duration.zero;
      if (target > duration) target = duration;
      _cloudinaryController!.seekTo(target);
    }
  }

  Future<void> _seekToSecond(int seconds) async {
    if (_video?.provider == VideoProvider.youtube) {
      if (_youtubeController == null) return;
      try {
        final duration = await _youtubeController!.duration;
        double target = seconds.toDouble();
        if (target < 0) target = 0;
        if (duration > 0 && target > duration) target = duration;
        _youtubeController!.seekTo(seconds: target, allowSeekAhead: true);
      } catch (e) {
        debugPrint('Seek error: $e');
      }
    } else if (_cloudinaryController != null && _cloudinaryController!.value.isInitialized) {
      final duration = _cloudinaryController!.value.duration;
      var target = Duration(seconds: seconds);
      if (target < Duration.zero) target = Duration.zero;
      if (target > duration) target = duration;
      _cloudinaryController!.seekTo(target);
    }
  }

  Future<void> _togglePlayPause() async {
    if (_video?.provider == VideoProvider.youtube) {
      if (_youtubeController == null) return;
      try {
        final isPlaying = _youtubeController!.value.playerState == PlayerState.playing;
        if (isPlaying) {
          _youtubeController!.pauseVideo();
        } else {
          _youtubeController!.playVideo();
        }
      } catch (_) {}
    } else if (_cloudinaryController != null && _cloudinaryController!.value.isInitialized) {
      setState(() {
        if (_cloudinaryController!.value.isPlaying) {
          _cloudinaryController!.pause();
        } else {
          _cloudinaryController!.play();
        }
      });
    }
  }

  Future<int> _getCurrentSeconds() async {
    if (_video?.provider == VideoProvider.youtube && _youtubeController != null) {
      try {
        final sec = await _youtubeController!.currentTime;
        return sec.toInt();
      } catch (_) {
        return 0;
      }
    } else if (_cloudinaryController != null && _cloudinaryController!.value.isInitialized) {
      return _cloudinaryController!.value.position.inSeconds;
    }
    return 0;
  }

  String _formatSeconds(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _loadNotes() async {
    if (!mounted) return;
    try {
      AuthProvider? auth;
      try {
        auth = Provider.of<AuthProvider?>(context, listen: false);
      } catch (_) {}
      final uid = auth?.appUser?.uid ?? 'guest';
      final notes = await _videoNotesService.getNotes(userId: uid, videoId: widget.videoId);
      if (mounted) {
        setState(() => _notes = notes);
      }
    } catch (_) {}
  }

  Future<void> _showAddNoteDialog() async {
    final l10n = AppLocalizations.of(context);
    final sec = await _getCurrentSeconds();
    final timeStr = _formatSeconds(sec);
    final textController = TextEditingController();

    if (!mounted) return;
    final noteText = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.videoNoteAddDialogTitle(timeStr)),
        content: TextField(
          controller: textController,
          autofocus: true,
          maxLines: 3,
          decoration: InputDecoration(
            hintText: l10n.videoNoteHint,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.btnCancel),
          ),
          ElevatedButton(
            onPressed: () {
              final text = textController.text.trim();
              if (text.isNotEmpty) {
                Navigator.pop(ctx, text);
              }
            },
            child: Text(l10n.btnSave),
          ),
        ],
      ),
    );

    if (noteText != null && noteText.isNotEmpty && mounted) {
      AuthProvider? auth;
      try {
        auth = Provider.of<AuthProvider?>(context, listen: false);
      } catch (_) {}
      final uid = auth?.appUser?.uid ?? 'guest';
      final newNote = VideoNote(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        timestampSeconds: sec,
        text: noteText,
        createdAt: DateTime.now(),
      );
      final updated = await _videoNotesService.addNote(userId: uid, videoId: widget.videoId, note: newNote);
      if (mounted) {
        setState(() => _notes = updated);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.videoNoteSaved), backgroundColor: AppTheme.success),
        );
      }
    }
  }

  Future<void> _deleteNote(String noteId) async {
    final l10n = AppLocalizations.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.videoDeleteNoteConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.btnCancel)),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.btnDelete),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      AuthProvider? auth;
      try {
        auth = Provider.of<AuthProvider?>(context, listen: false);
      } catch (_) {}
      final uid = auth?.appUser?.uid ?? 'guest';
      final updated = await _videoNotesService.deleteNote(userId: uid, videoId: widget.videoId, noteId: noteId);
      if (mounted) {
        setState(() => _notes = updated);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.videoNoteDeleted), backgroundColor: AppTheme.success),
        );
      }
    }
  }

  Future<void> _loadVideo() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _errorKey = null;
      _errorParam = null;
    });

    try {
      final video = await _videoRepository.getVideo(widget.videoId);
      if (!mounted) return;

      if (video == null) {
        _setError('not_found');
        return;
      }

      _video = video;
      _initializePlayer(video);
    } catch (e) {
      if (mounted) {
        _setError('load_failed', e.toString());
      }
    }
  }

  void _initializePlayer(VideoItem video) {
    if (video.provider == VideoProvider.youtube) {
      final videoId = YoutubePlayerController.convertUrlToId(video.url);
      if (videoId == null) {
        _setError('youtube_invalid');
        return;
      }

      try {
        _youtubeController = YoutubePlayerController.fromVideoId(
          videoId: videoId,
          autoPlay: false,
          params: const YoutubePlayerParams(
            showControls: true,
            showFullscreenButton: true,
            captionLanguage: 'id',
          ),
        );
      } catch (e) {
        // Fallback aman untuk platform/lingkungan test tanpa WebViewPlatform native
        debugPrint('YouTube controller init error: $e');
      }

      setState(() => _isLoading = false);
    } else {
      // Cloudinary / direct MP4
      _cloudinaryController = VideoPlayerController.networkUrl(Uri.parse(video.url))
        ..initialize().then((_) {
          if (mounted) {
            setState(() => _isLoading = false);
          }
        }).catchError((error) {
          if (mounted) {
            _setError('cloudinary_failed', error.toString());
          }
        });

      _cloudinaryController?.addListener(() {
        if (mounted && _cloudinaryController != null) {
          final isPlaying = _cloudinaryController!.value.isPlaying;
          if (isPlaying != _isCloudinaryPlaying) {
            setState(() => _isCloudinaryPlaying = isPlaying);
          }
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    if (_isLoading) {
      return Scaffold(
        body: LoadingIndicator(message: l10n.videoLoadingPlayer),
      );
    }

    if (_video == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.meetingModuleVideoTitle)),
        body: ErrorView(
          message: _resolveErrorMessage(l10n),
          onRetry: _loadVideo,
        ),
      );
    }

    final video = _video!;
    AuthProvider? authProvider;
    try {
      authProvider = Provider.of<AuthProvider?>(context);
    } catch (_) {
      authProvider = null;
    }
    final isStaff = authProvider != null && RoleGuard.isStaff(authProvider.appUser);
    final isKeyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    final isDesktop = ResponsiveContainer.isDesktop(context);

    if (isDesktop) {
      return Scaffold(
        backgroundColor: context.backgroundColor,
        body: ResponsiveContainer(
          maxWidth: 880,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DesktopSubpageHeader(
                title: video.title,
                badgeLabel: video.provider.value.toUpperCase(),
                subtitle: l10n.meetingModuleVideoTitle,
                padding: const EdgeInsets.fromLTRB(28, 24, 28, 12),
                actions: [
                  if (isStaff)
                    OutlinedButton.icon(
                      onPressed: _showEditVideoDialog,
                      icon: const Icon(Icons.edit_note_rounded, size: 17),
                      label: Text(l10n.videoEditTitle),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: context.textPrimaryColor,
                        side: BorderSide(color: context.borderColor),
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                ],
              ),
              if (!isKeyboardVisible)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: context.borderColor, width: 1),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: _buildStickyVideoSection(video, l10n),
                  ),
                ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(28, 16, 28, 28),
                  child: _buildVideoDetailsAndNotes(video, l10n),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.meetingModuleVideoTitle),
        actions: [
          if (isStaff)
            IconButton(
              icon: const Icon(Icons.edit_note_rounded),
              tooltip: l10n.videoEditTitle,
              onPressed: _showEditVideoDialog,
            ),
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: context.primaryAccent.withAlpha(20),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              video.provider.value.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: context.primaryAccent,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. STICKY HEADER: Video Player + Control Bar (Tidak ikut ter-scroll)
          // Ciutkan sementara saat keyboard aktif agar TextField dialog/catatan tidak terhimpit
          if (!isKeyboardVisible) ...[
            _buildStickyVideoSection(video, l10n),
            const Divider(height: 1),
          ],

          // 2. SCROLLABLE BODY: Metadata, Tombol YouTube, Deskripsi, & Catatan Waktu
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ResponsiveContainer(
                maxWidth: 880,
                child: _buildVideoDetailsAndNotes(video, l10n),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStickyVideoSection(VideoItem video, AppLocalizations l10n) {
    final isYoutubeOnWeb = kIsWeb && video.provider == VideoProvider.youtube;
    final playerContent = video.provider == VideoProvider.youtube
        ? (_youtubeController != null
            ? YoutubePlayer(
                controller: _youtubeController!,
              )
            : const Center(child: Icon(Icons.play_circle_outline, size: 64, color: Colors.white54)))
        : _buildCloudinaryPlayer();

    Widget videoPlayerBox = AspectRatio(
      aspectRatio: 16 / 9,
      child: Container(
        color: Colors.black,
        child: _errorKey != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline_rounded, color: Colors.white70, size: 36),
                      const SizedBox(height: 8),
                      Text(
                        _resolveErrorMessage(l10n),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              )
            : (isYoutubeOnWeb
                ? playerContent
                : ClipRect(
                    child: InteractiveViewer(
                      transformationController: _transformationController,
                      minScale: 1.0,
                      maxScale: 3.5,
                      clipBehavior: Clip.hardEdge,
                      child: playerContent,
                    ),
                  )),
      ),
    );

    if (kIsWeb) {
      videoPlayerBox = Container(
        color: Colors.black,
        width: double.infinity,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: videoPlayerBox,
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Player Container (Pinch-to-Zoom dipertahankan pada native/non-iframe)
        videoPlayerBox,

        // Native Control Toolbar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            color: context.backgroundColor,
            border: Border(bottom: BorderSide(color: context.borderColor)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    style: IconButton.styleFrom(
                      minimumSize: const Size(30, 30),
                      padding: EdgeInsets.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    tooltip: 'Play / Pause',
                    icon: const Icon(Icons.play_circle_fill_rounded, size: 24),
                    color: context.primaryColor,
                    onPressed: _togglePlayPause,
                  ),
                  const SizedBox(width: 2),
                  IconButton(
                    style: IconButton.styleFrom(
                      minimumSize: const Size(30, 30),
                      padding: EdgeInsets.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    tooltip: l10n.videoRewind10,
                    icon: const Icon(Icons.replay_10_rounded, size: 20),
                    onPressed: () => _seekRelative(-10),
                  ),
                  const SizedBox(width: 2),
                  IconButton(
                    style: IconButton.styleFrom(
                      minimumSize: const Size(30, 30),
                      padding: EdgeInsets.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    tooltip: l10n.videoForward10,
                    icon: const Icon(Icons.forward_10_rounded, size: 20),
                    onPressed: () => _seekRelative(10),
                  ),
                ],
              ),
              if (!isYoutubeOnWeb) ...[
                if (_currentZoom > 1.05) ...[
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: _resetZoom,
                    icon: const Icon(Icons.zoom_out_map_rounded, size: 16),
                    label: Text(l10n.videoResetZoom),
                  ),
                ] else ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: context.borderColor.withAlpha(50),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.zoom_in_rounded, size: 14, color: context.textSecondaryColor),
                        const SizedBox(width: 3),
                        Text(
                          'Pinch Zoom (1x)',
                          style: TextStyle(fontSize: 11, color: context.textSecondaryColor),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVideoDetailsAndNotes(VideoItem video, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppTheme.secondary.withAlpha(20),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                l10n.videoProviderLabel(video.provider.value),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.secondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (video.duration != null) ...[
              const SizedBox(width: 8),
              Text(
                l10n.videoDurationLabel(video.duration! ~/ 60, video.duration! % 60),
                style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        Text(
          video.title.isNotEmpty ? video.title : l10n.videoIntegratedTitle,
          style: Theme.of(context).textTheme.titleLarge,
        ),

        // Deep link action for YouTube native app or source URL
        if (video.provider == VideoProvider.youtube) ...[
          const SizedBox(height: 12),
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () async {
                try {
                  final uri = Uri.parse(video.url);
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Gagal membuka URL: $e'), backgroundColor: AppTheme.error),
                  );
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.red.withAlpha(15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.withAlpha(60)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.videoOpenInYoutubeApp,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: Colors.red,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            l10n.videoOpenInYoutubeAppSub,
                            style: TextStyle(
                              fontSize: 11,
                              color: context.textSecondaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.open_in_new_rounded, size: 18, color: Colors.red),
                  ],
                ),
              ),
            ),
          ),
        ] else ...[
          const SizedBox(height: 8),
          Text(
            l10n.videoSourceUrlLabel(video.url),
            style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
          ),
        ],

        if (video.description.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            l10n.videoDescLabel,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          const SizedBox(height: 6),
          Card(
            elevation: 0.5,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: context.borderColor),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                video.description,
                style: TextStyle(fontSize: 13, height: 1.4, color: context.textPrimaryColor),
              ),
            ),
          ),
        ],

        // Timestamped Notes Section
        const SizedBox(height: 20),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.bookmark_border_rounded, size: 20, color: context.primaryColor),
                const SizedBox(width: 8),
                Text(
                  l10n.videoNotesTitle,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                if (_notes.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: context.primaryColor.withAlpha(25),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${_notes.length}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: context.primaryColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: _showAddNoteDialog,
              icon: const Icon(Icons.add_rounded, size: 16),
              label: FutureBuilder<int>(
                future: _getCurrentSeconds(),
                builder: (ctx, snapshot) {
                  final sec = snapshot.data ?? 0;
                  return Text(l10n.videoTimestampMarkShort(_formatSeconds(sec)));
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_notes.isEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.backgroundColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: context.borderColor),
            ),
            child: Row(
              children: [
                Icon(Icons.notes_rounded, size: 24, color: context.textSecondaryColor),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.videoNoNotes,
                    style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          ..._notes.map((note) {
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: context.backgroundColor,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: context.borderColor),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => _seekToSecond(note.timestampSeconds),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: context.primaryColor.withAlpha(20),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.play_arrow_rounded, size: 14, color: context.primaryColor),
                          const SizedBox(width: 2),
                          Text(
                            note.formattedTimestamp,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: context.primaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      note.text,
                      style: const TextStyle(fontSize: 13, height: 1.3),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    color: context.textSecondaryColor,
                    visualDensity: VisualDensity.compact,
                    tooltip: l10n.btnDelete,
                    onPressed: () => _deleteNote(note.id),
                  ),
                ],
              ),
            );
          }),
        ],

        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, color: context.primaryColor, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.videoStorageNote,
                    style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _showEditVideoDialog() async {
    final video = _video;
    if (video == null) return;
    final l10n = AppLocalizations.of(context);

    final formData = await showDialog<VideoFormData>(
      context: context,
      builder: (ctx) => EditVideoDialog(
        initialTitle: video.title,
        initialDescription: video.description,
        videoUrl: video.url,
        aiService: _aiService,
      ),
    );

    if (formData != null && mounted) {
      final updatedVideo = video.copyWith(
        title: formData.title,
        description: formData.description,
      );
      try {
        await _videoRepository.updateVideo(updatedVideo);
        if (mounted) {
          setState(() => _video = updatedVideo);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.videoEditSuccess), backgroundColor: AppTheme.success),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.error),
          );
        }
      }
    }
  }

  Widget _buildCloudinaryPlayer() {
    final controller = _cloudinaryController;
    if (controller == null || !controller.value.isInitialized) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }

    return Stack(
      alignment: Alignment.center,
      children: [
        VideoPlayer(controller),
        // Overlay Controls
        GestureDetector(
          onTap: () {
            setState(() {
              if (controller.value.isPlaying) {
                controller.pause();
              } else {
                controller.play();
              }
            });
          },
          child: Container(
            color: Colors.transparent,
            child: Center(
              child: AnimatedOpacity(
                opacity: controller.value.isPlaying ? 0.0 : 1.0,
                duration: const Duration(milliseconds: 200),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: const BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 48,
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: VideoProgressIndicator(
            controller,
            allowScrubbing: true,
            colors: const VideoProgressColors(
              playedColor: AppTheme.primary,
              bufferedColor: Colors.white24,
              backgroundColor: Colors.black26,
            ),
          ),
        ),
      ],
    );
  }
}
