import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/auth/role_guard.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/delta_pdf_converter.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/material_content.dart';
import '../../repositories/material_repository.dart';
import '../../services/auth_provider.dart';
import '../../services/cloudinary_upload_service.dart';
import '../../services/file_download_service.dart';
import '../ai/ai_tutor_screen.dart';
import '../common/error_view.dart';
import '../common/skeleton_box.dart';
import '../widgets/app_liquid_glass.dart';
import '../widgets/desktop_subpage_header.dart';
import '../widgets/responsive_container.dart';
import '../widgets/web_smooth_scroll.dart';

class MaterialReaderScreen extends StatefulWidget {
  final String materiId;
  final String classId;
  final String meetingId;
  final MaterialRepository? materialRepository;
  final FileDownloadService? fileDownloadService;

  const MaterialReaderScreen({
    super.key,
    required this.materiId,
    this.classId = '',
    this.meetingId = '',
    this.materialRepository,
    this.fileDownloadService,
  });

  @override
  State<MaterialReaderScreen> createState() => _MaterialReaderScreenState();
}

class _MaterialReaderScreenState extends State<MaterialReaderScreen> {
  late final MaterialRepository _materialRepository;
  late final FileDownloadService _fileDownloadService;
  MaterialContent? _material;
  QuillController? _quillController;
  final FocusNode _focusNode = FocusNode();
  final WebSmoothScrollController _scrollController =
      WebSmoothScrollController();
  bool _isLoading = true;
  String? _errorMessage;
  bool _isRecordingView = false;
  bool _recordSuccess = false;
  String? _recordError;
  bool _isExportingPdf = false;
  bool _isDownloading = false;
  double? _downloadProgressPercent;

  @override
  void initState() {
    super.initState();
    _materialRepository = widget.materialRepository ?? MaterialRepository();
    _fileDownloadService = widget.fileDownloadService ?? FileDownloadService();
    _loadMaterial();
  }

  @override
  void dispose() {
    _quillController?.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _recordViewOnly() async {
    final authProvider = context.read<AuthProvider>();
    final uid = authProvider.firebaseUser?.uid;
    if (uid == null || widget.classId.isEmpty || widget.meetingId.isEmpty) return;

    if (mounted) {
      setState(() {
        _isRecordingView = true;
        _recordError = null;
      });
    }

    try {
      await _materialRepository.recordMateriOpened(
        classId: widget.classId,
        meetingId: widget.meetingId,
        materiId: widget.materiId,
        uid: uid,
      );
      if (mounted) {
        setState(() {
          _isRecordingView = false;
          _recordSuccess = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isRecordingView = false;
          _recordSuccess = false;
          _recordError = e.toString();
        });
      }
    }
  }

  Future<void> _loadMaterial() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final material = await _materialRepository.getMaterial(widget.materiId);
      if (!mounted) return;

      if (material == null) {
        final l10n = AppLocalizations.of(context);
        setState(() {
          _errorMessage = l10n.materialNotFound;
          _isLoading = false;
        });
        return;
      }

      // Inisialisasi QuillController dengan konten Delta JSON
      Document doc;
      try {
        if (material.content is List) {
          doc = Document.fromJson(material.content as List);
        } else {
          doc = Document()..insert(0, '\n');
        }
      } catch (_) {
        doc = Document()..insert(0, '\n');
      }

      _quillController?.dispose();
      _quillController = QuillController(
        document: doc,
        selection: const TextSelection.collapsed(offset: 0),
        readOnly: true,
      );

      setState(() {
        _material = material;
        _isLoading = false;
      });

      // Catat materi_opened_at untuk validasi pretest secara asynchronous terpantau
      await _recordViewOnly();
    } catch (e) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        setState(() {
          _errorMessage = l10n.materialLoadFailed(e.toString());
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _exportPdf() async {
    final material = _material;
    if (material == null || _isExportingPdf) return;
    final l10n = AppLocalizations.of(context);

    setState(() => _isExportingPdf = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.materialExportingPdf), duration: const Duration(seconds: 1)),
    );

    try {
      final pdfBytes = await DeltaPdfConverter.convertToPdf(
        title: material.title,
        subtitle: widget.classId.isNotEmpty ? 'Kelas: ${widget.classId}' : null,
        deltaContent: material.content,
      );

      final cleanTitle = material.title.replaceAll(RegExp(r'[^\w\s-]'), '_');
      await Printing.sharePdf(bytes: pdfBytes, filename: '$cleanTitle.pdf');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.materialExportPdfFailed(e.toString())), backgroundColor: AppTheme.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isExportingPdf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.materialAppBarTitle)),
        body: const DocumentReaderSkeleton(),
      );
    }

    if (_errorMessage != null || _material == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.materialAppBarTitle)),
        body: ErrorView(
          message: _errorMessage ?? l10n.materialNotFound,
          onRetry: _loadMaterial,
        ),
      );
    }

    final material = _material!;
    final authProvider = context.watch<AuthProvider>();
    final isStaff = RoleGuard.isStaff(authProvider.appUser);
    final isDesktop = ResponsiveContainer.isDesktop(context);

    final List<Widget> headerActions = [
      if (isDesktop)
        OutlinedButton.icon(
          onPressed: () {
            final String initialPrompt;
            if (material.isDocument) {
              final safeName = material.resolvedFileName;
              final notes = material.plainTextInstructions.trim();
              initialPrompt = notes.isNotEmpty
                  ? 'Bisa bantu jelaskan materi dokumen "${material.title}" (Berkas: $safeName) dengan catatan: "$notes" ini?'
                  : 'Bisa bantu jelaskan materi dokumen "${material.title}" (Berkas: $safeName) ini?';
            } else {
              initialPrompt = 'Bisa bantu jelaskan materi "${material.title}" ini?';
            }

            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => AiTutorScreen(
                  classId: widget.classId,
                  meetingId: widget.meetingId,
                  materiId: widget.materiId,
                  materiTitle: material.title,
                  initialPrompt: initialPrompt,
                ),
              ),
            );
          },
          icon: Icon(Icons.auto_awesome_rounded, size: 17, color: context.secondaryAccent),
          label: Text(l10n.aiTutorTitle),
          style: OutlinedButton.styleFrom(
            foregroundColor: context.textPrimaryColor,
            side: BorderSide(color: context.borderColor),
            minimumSize: const Size(0, 40),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        )
      else
        IconButton(
          icon: const Icon(Icons.auto_awesome_rounded),
          tooltip: l10n.aiTutorTitle,
          onPressed: () {
            final String initialPrompt;
            if (material.isDocument) {
              final safeName = material.resolvedFileName;
              final notes = material.plainTextInstructions.trim();
              initialPrompt = notes.isNotEmpty
                  ? 'Bisa bantu jelaskan materi dokumen "${material.title}" (Berkas: $safeName) dengan catatan: "$notes" ini?'
                  : 'Bisa bantu jelaskan materi dokumen "${material.title}" (Berkas: $safeName) ini?';
            } else {
              initialPrompt = 'Bisa bantu jelaskan materi "${material.title}" ini?';
            }

            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => AiTutorScreen(
                  classId: widget.classId,
                  meetingId: widget.meetingId,
                  materiId: widget.materiId,
                  materiTitle: material.title,
                  initialPrompt: initialPrompt,
                ),
              ),
            );
          },
        ),
      if (material.isArticle)
        IconButton(
          icon: const Icon(Icons.picture_as_pdf_rounded),
          tooltip: l10n.materialExportPdfTooltip,
          onPressed: _isExportingPdf ? null : _exportPdf,
        ),
      if (isStaff)
        IconButton(
          icon: const Icon(Icons.edit_note_rounded),
          tooltip: l10n.materialEditTooltip,
          onPressed: () async {
            final queryParams = <String, String>{};
            if (widget.classId.isNotEmpty) queryParams['classId'] = widget.classId;
            if (widget.meetingId.isNotEmpty) queryParams['meetingId'] = widget.meetingId;
            final uri = Uri(
              path: '/materials/${material.id}/edit',
              queryParameters: queryParams.isEmpty ? null : queryParams,
            );
            await context.push(uri.toString(), extra: material);
            _loadMaterial();
          },
        ),
      if (!isDesktop) const SizedBox(width: 8),
    ];

    return Scaffold(
      backgroundColor: isDesktop ? context.backgroundColor : null,
      appBar: isDesktop
          ? null
          : AppBar(
              title: Text(material.title),
              actions: headerActions,
            ),
      body: isDesktop
          ? AppAtmosphericSkyBackdrop(
              child: ResponsiveContainer(
                maxWidth: 920,
                child: _buildReaderBodyColumn(
                  context,
                  material,
                  l10n,
                  isDesktop: true,
                  headerActions: headerActions,
                ),
              ),
            )
          : ResponsiveContainer(
              maxWidth: ResponsiveContainer.contentMaxWidth,
              child: _buildReaderBodyColumn(
                context,
                material,
                l10n,
                isDesktop: false,
                headerActions: headerActions,
              ),
            ),
    );
  }

  Widget _buildReaderBodyColumn(
    BuildContext context,
    MaterialContent material,
    AppLocalizations l10n, {
    required bool isDesktop,
    required List<Widget> headerActions,
  }) {
    return Column(
      children: [
        if (isDesktop)
          DesktopSubpageHeader(
            title: material.title,
            badgeLabel: l10n.labelVersion(material.version),
            subtitle: l10n.materialFormat(
              material.isDocument
                  ? l10n.materialFormatDocument
                  : material.format.toUpperCase(),
            ),
            actions: headerActions,
          )
        else ...[
          // Header Info (Mobile)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: context.surfaceColor,
            child: Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: context.primaryAccent.withAlpha(20),
                    borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  ),
                  child: Text(
                    l10n.labelVersion(material.version),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: context.primaryAccent,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  l10n.materialFormat(
                    material.isDocument
                        ? l10n.materialFormatDocument
                        : material.format.toUpperCase(),
                  ),
                  style: TextStyle(
                    fontSize: 11,
                    color: context.textSecondaryColor,
                  ),
                ),
                const Spacer(),
                if (_isRecordingView) ...[
                  SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: context.textSecondaryColor,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    l10n.materialRecordingProgress,
                    style: TextStyle(
                      fontSize: 11,
                      color: context.textSecondaryColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ] else if (_recordSuccess) ...[
                  const Icon(
                    Icons.check_circle_outline_rounded,
                    size: 14,
                    color: AppTheme.success,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    l10n.materialRecordedOpened,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.success,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ] else if (_recordError != null) ...[
                  InkWell(
                    onTap: _recordViewOnly,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          size: 14,
                          color: AppTheme.warning,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          l10n.materialNotSyncedTapRetry,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.warning,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
        ],

        // Tampilan Konten: Dokumen vs Artikel (Permukaan Solid Kontras Tinggi)
        if (material.isDocument)
          Expanded(
            child: _buildDocumentReaderBody(context, material, l10n),
          )
        else ...[
          Expanded(
            child: Padding(
              padding: isDesktop
                  ? const EdgeInsets.fromLTRB(28, 12, 28, 24)
                  : EdgeInsets.zero,
              child: Container(
                width: double.infinity,
                decoration: isDesktop
                    ? BoxDecoration(
                        color: context.solidContentColor,
                        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                        border: Border.all(
                          color:
                              context.strongBorderColor.withValues(alpha: 0.40),
                          width: 1.2,
                        ),
                      )
                    : BoxDecoration(color: context.solidContentColor),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: isDesktop
                          ? ResponsiveContainer.readerMaxWidth
                          : double.infinity,
                    ),
                    child: Padding(
                      padding: isDesktop
                          ? const EdgeInsets.symmetric(
                              horizontal: 28,
                              vertical: 24,
                            )
                          : const EdgeInsets.all(16.0),
                      child: WebSmoothScroll(
                        controller: _scrollController,
                        child: QuillEditor(
                          controller: _quillController!,
                          focusNode: _focusNode,
                          scrollController: _scrollController,
                          config: QuillEditorConfig(
                            autoFocus: false,
                            expands: true,
                            padding: EdgeInsets.zero,
                            placeholder: l10n.materialEmptyPlaceholder,
                            customStyles: DefaultStyles(
                              paragraph: DefaultTextBlockStyle(
                                TextStyle(
                                  color: context.textPrimaryColor,
                                  fontSize: 15.5,
                                  height: 1.55,
                                ),
                                const HorizontalSpacing(0, 0),
                                const VerticalSpacing(0, 0),
                                const VerticalSpacing(0, 0),
                                null,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Seksi Lampiran Berkas Dokumen Materi
          if (material.attachments.isNotEmpty)
            Padding(
              padding: isDesktop
                  ? const EdgeInsets.fromLTRB(28, 0, 28, 20)
                  : EdgeInsets.zero,
              child: Material(
                color: context.solidContentColor,
                shape: isDesktop
                    ? RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                        side: BorderSide(color: context.borderColor),
                      )
                    : Border(top: BorderSide(color: context.borderColor)),
                child: ExpansionTile(
                  initiallyExpanded: true,
                  leading: Icon(
                    Icons.folder_shared_rounded,
                    color: context.primaryAccent,
                  ),
                  title: Text(
                    '${l10n.materialAttachmentsTitle} (${material.attachments.length})',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  children: [
                    for (final item in material.attachments)
                      Builder(
                        builder: (ctx) {
                          final parsed =
                              CloudinaryUploadResult.parseEncodedUrl(item);
                          final rawUrl = parsed['url'] as String;
                          final fileName = parsed['fileName'] as String;
                          final sizeBytes = parsed['sizeBytes'] as int?;
                          final sizeStr =
                              (sizeBytes != null && sizeBytes > 0)
                                  ? CloudinaryUploadService.formatFileSize(
                                      sizeBytes,
                                    )
                                  : null;

                          return ListTile(
                            dense: true,
                            leading: Icon(
                              Icons.description_outlined,
                              color: context.primaryAccent,
                            ),
                            title: Text(
                              fileName,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: sizeStr != null
                                ? Text(
                                    sizeStr,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: context.textSecondaryColor,
                                    ),
                                  )
                                : null,
                            trailing: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                              ),
                              icon: const Icon(
                                Icons.open_in_new_rounded,
                                size: 14,
                              ),
                              label: Text(
                                l10n.materialAttachmentOpen,
                                style: const TextStyle(fontSize: 11),
                              ),
                              onPressed: () =>
                                  _openAttachmentUrl(context, rawUrl),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }

  Future<void> _openAttachmentUrl(BuildContext context, String rawUrl) async {
    try {
      final cleanUrl = CloudinaryUploadService.getCleanUrl(rawUrl);
      final uri = Uri.tryParse(cleanUrl);
      if (uri != null && await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else if (context.mounted) {
        final l10n = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.materialAttachmentOpenFailedLink),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        final l10n = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.materialAttachmentOpenFailed(e.toString())),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    }
  }

  Future<void> _downloadDocument(BuildContext context, String rawUrl, String fileName) async {
    if (_isDownloading) return;

    setState(() {
      _isDownloading = true;
      _downloadProgressPercent = 0.0;
    });

    try {
      final result = await _fileDownloadService.downloadFile(
        rawUrl: rawUrl,
        targetFileName: fileName,
        onProgress: (received, total, percent) {
          if (mounted) {
            setState(() {
              _downloadProgressPercent = percent;
            });
          }
        },
      );

      if (!mounted) return;
      setState(() => _isDownloading = false);
      if (!context.mounted) return;

      if (result.success) {
        final l10n = AppLocalizations.of(context);
        final canOpenLocalFile = !kIsWeb && result.filePath != null;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.materialDocumentDownloadSuccess),
            backgroundColor: AppTheme.success,
            duration: const Duration(seconds: 5),
            action: canOpenLocalFile
                ? SnackBarAction(
                    label: l10n.materialAttachmentOpen,
                    textColor: Colors.white,
                    onPressed: () => FileDownloadService.openDownloadedFile(result.filePath!),
                  )
                : (kIsWeb
                    ? SnackBarAction(
                        label: l10n.materialAttachmentOpen,
                        textColor: Colors.white,
                        onPressed: () => _openAttachmentUrl(context, rawUrl),
                      )
                    : null),
          ),
        );
      } else {
        final l10n = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.materialDocumentDownloadFailed(result.errorMessage ?? 'Error')),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isDownloading = false);
      }
      if (context.mounted) {
        final l10n = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.materialDocumentDownloadFailed(e.toString())),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    }
  }

  /// Tampilan Pembaca Khusus Tipe Dokumen
  Widget _buildDocumentReaderBody(BuildContext context, MaterialContent material, AppLocalizations l10n) {
    final instructions = material.plainTextInstructions.trim();
    final fileName = material.resolvedFileName;
    final sizeBytes = material.resolvedFileSize;
    final sizeStr = (sizeBytes != null && sizeBytes > 0)
        ? CloudinaryUploadService.formatFileSize(sizeBytes)
        : null;

    final ext = fileName.split('.').last.toLowerCase();
    IconData docIcon = Icons.description_rounded;
    Color docColor = AppTheme.primary;
    if (ext == 'pdf') {
      docIcon = Icons.picture_as_pdf_rounded;
      docColor = Colors.redAccent;
    } else if (ext == 'zip' || ext == 'rar') {
      docIcon = Icons.folder_zip_rounded;
      docColor = Colors.amber.shade700;
    } else if (ext == 'doc' || ext == 'docx') {
      docIcon = Icons.article_rounded;
      docColor = Colors.blueAccent;
    }

    final String? documentUrl = material.attachments.isNotEmpty
        ? material.attachments.first
        : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Kartu Catatan Pengajar (Hanya jika ada instruksi)
          if (instructions.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.solidContentColor,
                borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                border: Border.all(
                  color: context.strongBorderColor.withValues(alpha: 0.40),
                  width: 1.2,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.speaker_notes_outlined, color: AppTheme.primary, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        l10n.materialDocumentInstructionsTitle,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    instructions,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: context.textPrimaryColor,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // 2. Kartu Preview Dokumen Utama
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: context.solidContentColor,
              borderRadius: BorderRadius.circular(AppTheme.radiusLg),
              border: Border.all(
                color: context.strongBorderColor.withValues(alpha: 0.42),
                width: 1.2,
              ),
            ),
            child: Column(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: docColor.withAlpha(24),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(docIcon, color: docColor, size: 36),
                ),
                const SizedBox(height: 16),
                Text(
                  fileName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                if (sizeStr != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    sizeStr,
                    style: TextStyle(fontSize: 13, color: context.textSecondaryColor),
                  ),
                ],
                const SizedBox(height: 20),
                if (documentUrl != null)
                  Row(
                    children: [
                      // Tombol 1: Buka / Lihat Pratinjau
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: OutlinedButton.icon(
                            key: const Key('material_document_open_btn'),
                            onPressed: () => _openAttachmentUrl(context, documentUrl),
                            icon: const Icon(Icons.visibility_outlined, size: 18),
                            label: Text(l10n.materialDocumentPreviewAction),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.primary,
                              side: BorderSide(color: AppTheme.primary.withAlpha(120), width: 1.2),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Tombol 2: Unduh PDF
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: ElevatedButton.icon(
                            key: const Key('material_document_download_btn'),
                            onPressed: _isDownloading
                                ? null
                                : () => _downloadDocument(context, documentUrl, fileName),
                            icon: _isDownloading
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  )
                                : const Icon(Icons.file_download_outlined, size: 18),
                            label: Text(
                              _isDownloading
                                  ? (_downloadProgressPercent != null
                                      ? '${_downloadProgressPercent!.toInt()}%'
                                      : '...')
                                  : l10n.materialDocumentDownloadAction,
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primary,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
