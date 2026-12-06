import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/content_status.dart';
import '../../models/delta_sanitizer.dart';
import '../../models/material_content.dart';
import '../../repositories/material_repository.dart';
import '../../services/auth_provider.dart';
import '../../services/cloudinary_upload_service.dart';
import '../common/error_view.dart';
import '../common/loading_indicator.dart';
import '../meeting/meeting_status_localization.dart';
import '../widgets/app_liquid_glass.dart';
import '../widgets/desktop_subpage_header.dart';
import '../widgets/responsive_container.dart';

class MaterialEditorScreen extends StatefulWidget {
  final String? materiId;
  final MaterialContent? initialMaterial;
  final String classId;
  final String meetingId;
  final String? materialType; // 'article' | 'document'
  final MaterialRepository? materialRepository;
  final CloudinaryUploadService? cloudinaryUploadService;

  const MaterialEditorScreen({
    super.key,
    this.materiId,
    this.initialMaterial,
    this.classId = '',
    this.meetingId = '',
    this.materialType,
    this.materialRepository,
    this.cloudinaryUploadService,
  });

  @override
  State<MaterialEditorScreen> createState() => _MaterialEditorScreenState();
}

class _MaterialEditorScreenState extends State<MaterialEditorScreen> {
  late final MaterialRepository _materialRepository;
  late final CloudinaryUploadService _uploadService;
  late final TextEditingController _titleController;
  late final TextEditingController _instructionsController;
  late QuillController _quillController;
  final FocusNode _focusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  bool _isSaving = false;
  bool _isLoadingInitial = false;
  bool _isUploadingFile = false;
  String? _initError;
  MaterialContent? _existingMaterial;
  late List<String> _attachments;
  int? _fileSize;
  String? _fileName;
  String? _mimeType;
  String? _publicId;
  bool _isDirty = false;

  static const String _templateDeltaJson =
      '[{"insert":"Pendahuluan\\n"},{"insert":"Tujuan Pembelajaran\\n"},{"insert":"Pembahasan\\n"},{"insert":"Contoh\\n"},{"insert":"Rangkuman\\n"}]';

  String get _effectiveType {
    if (_existingMaterial != null) {
      return _existingMaterial!.type;
    }
    return widget.materialType ?? 'article';
  }

  int get _charCount {
    try {
      return _quillController.document.toPlainText().trim().length;
    } catch (_) {
      return 0;
    }
  }

  void _markDirty() {
    if (!_isDirty && mounted) {
      setState(() => _isDirty = true);
    }
  }

  void _attachDirtyListeners() {
    _titleController.removeListener(_markDirty);
    _titleController.addListener(_markDirty);
    _instructionsController.removeListener(_markDirty);
    _instructionsController.addListener(_markDirty);
    _quillController.removeListener(_markDirty);
    _quillController.addListener(_markDirty);
  }

  @override
  void initState() {
    super.initState();
    _materialRepository = widget.materialRepository ?? MaterialRepository();
    _uploadService =
        widget.cloudinaryUploadService ?? CloudinaryUploadService();

    final initial = widget.initialMaterial;
    _existingMaterial = initial;
    _attachments = List<String>.from(initial?.attachments ?? []);
    _titleController = TextEditingController(text: initial?.title ?? '');
    _instructionsController = TextEditingController(
      text: initial?.plainTextInstructions ?? '',
    );
    _fileSize = initial?.fileSize ?? initial?.resolvedFileSize;
    _fileName =
        initial?.fileName ??
        (initial?.resolvedFileName);
    _mimeType = initial?.mimeType;
    _publicId = initial?.publicId;

    Document doc;
    if (initial != null && initial.content is List) {
      try {
        doc = Document.fromJson(initial.content as List);
      } catch (_) {
        doc = Document()..insert(0, '\n');
      }
    } else {
      doc = Document()..insert(0, '\n');
    }

    _quillController = QuillController(
      document: doc,
      selection: const TextSelection.collapsed(offset: 0),
    );
    _attachDirtyListeners();

    // Deep-link / Reload recovery guard: Ambil data lama agar tidak tertimpa kosong
    final isExisting =
        widget.materiId != null &&
        widget.materiId!.isNotEmpty &&
        widget.materiId != 'new';

    if (isExisting && widget.initialMaterial == null) {
      _fetchExistingMaterial(widget.materiId!);
    }
  }

  Future<void> _fetchExistingMaterial(String id) async {
    setState(() {
      _isLoadingInitial = true;
      _initError = null;
    });

    try {
      final fetched = await _materialRepository.getMaterial(id);
      if (!mounted) return;

      if (fetched == null) {
        final l10n = AppLocalizations.of(context);
        setState(() {
          _isLoadingInitial = false;
          _initError = l10n.materialNotFoundOrDeleted;
        });
        return;
      }

      Document doc;
      try {
        if (fetched.content is List) {
          doc = Document.fromJson(fetched.content as List);
        } else {
          doc = Document()..insert(0, '\n');
        }
      } catch (_) {
        doc = Document()..insert(0, '\n');
      }

      _titleController.text = fetched.title;
      _instructionsController.text = fetched.plainTextInstructions;
      _quillController.dispose();
      _quillController = QuillController(
        document: doc,
        selection: const TextSelection.collapsed(offset: 0),
      );
      _attachDirtyListeners();

      setState(() {
        _existingMaterial = fetched;
        _attachments = List<String>.from(fetched.attachments);
        _fileSize = fetched.fileSize ?? fetched.resolvedFileSize;
        _fileName = fetched.fileName ?? fetched.resolvedFileName;
        _mimeType = fetched.mimeType;
        _publicId = fetched.publicId;
        _isLoadingInitial = false;
        _isDirty = false;
      });
    } catch (e) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        setState(() {
          _isLoadingInitial = false;
          _initError = l10n.materialLoadFailed(e.toString());
        });
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _instructionsController.dispose();
    _quillController.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _showInsertImageDialog() async {
    final l10n = AppLocalizations.of(context);
    final urlController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool isUploadingImage = false;
    String? uploadError;

    final inserted =
        await showDialog<bool>(
          context: context,
          builder: (ctx) => StatefulBuilder(
            builder: (ctx, setDialogState) => AlertDialog(
              title: Text(l10n.materialInsertImageTitle),
              content: SizedBox(
                width: 440,
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.materialInsertImageSecurityNote,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        icon: isUploadingImage
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.photo_library_outlined,
                                size: 18,
                              ),
                        label: Text(l10n.materialPickImageDevice),
                        onPressed: isUploadingImage
                            ? null
                            : () async {
                                try {
                                  final file = await _uploadService
                                      .pickImageFile();
                                  if (file == null) return;
                                  setDialogState(() {
                                    isUploadingImage = true;
                                    uploadError = null;
                                  });
                                  final effectiveClassId =
                                      widget.classId.isNotEmpty
                                      ? widget.classId
                                      : (_existingMaterial
                                                    ?.classId
                                                    .isNotEmpty ==
                                                true
                                            ? _existingMaterial!.classId
                                            : null);
                                  final result = await _uploadService
                                      .uploadFile(
                                        file: file,
                                        folderType: 'images',
                                        classId: effectiveClassId,
                                      );
                                  urlController.text = result.secureUrl;
                                  setDialogState(
                                    () => isUploadingImage = false,
                                  );
                                } catch (e) {
                                  setDialogState(() {
                                    isUploadingImage = false;
                                    uploadError = e.toString().replaceFirst(
                                      'Exception: ',
                                      '',
                                    );
                                  });
                                }
                              },
                      ),
                      if (uploadError != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          uploadError!,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: urlController,
                        autofocus: false,
                        decoration: InputDecoration(
                          labelText: l10n.materialImageUrlLabel,
                          prefixIcon: const Icon(
                            Icons.image_outlined,
                            size: 20,
                          ),
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return l10n.materialImageUrlRequired;
                          }
                          final trimmed = v.trim().toLowerCase();
                          if (trimmed.startsWith('data:image')) {
                            return l10n.materialImageBase64Forbidden;
                          }
                          if (!trimmed.startsWith('https://')) {
                            return l10n.materialImageUrlInvalid;
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isUploadingImage
                      ? null
                      : () => Navigator.pop(ctx, false),
                  child: Text(l10n.btnCancel),
                ),
                ElevatedButton(
                  onPressed: isUploadingImage
                      ? null
                      : () {
                          if (formKey.currentState!.validate()) {
                            Navigator.pop(ctx, true);
                          }
                        },
                  child: Text(l10n.materialInsertBtn),
                ),
              ],
            ),
          ),
        ).whenComplete(() {
          urlController.dispose();
        });

    if (inserted == true) {
      final index = _quillController.selection.baseOffset;
      final safeIndex = index < 0 ? 0 : index;
      _quillController.document.insert(
        safeIndex,
        BlockEmbed.image(urlController.text.trim()),
      );
      _markDirty();
    }
  }

  /// Lampirkan berkas dokumen pada mode Artikel (tanpa injeksi string '📎 Lampiran:' ke Delta)
  Future<void> _pickAndAttachDocumentFile() async {
    try {
      final file = await _uploadService.pickDocumentFile();
      if (file == null) return;

      setState(() => _isUploadingFile = true);
      final effectiveClassId = widget.classId.isNotEmpty
          ? widget.classId
          : (_existingMaterial?.classId.isNotEmpty == true
                ? _existingMaterial!.classId
                : null);

      final result = await _uploadService.uploadFile(
        file: file,
        folderType: 'materials',
        classId: effectiveClassId,
      );

      final encodedUrl = result.toEncodedUrl();
      setState(() {
        _attachments.add(encodedUrl);
        _isUploadingFile = false;
      });
      _markDirty();

      if (mounted) {
        final l10n = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.materialAttachmentSuccess),
            backgroundColor: AppTheme.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUploadingFile = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    }
  }

  /// Unggah atau ganti berkas utama pada mode Dokumen
  Future<void> _pickDocumentForDocumentType() async {
    try {
      final file = await _uploadService.pickDocumentFile();
      if (file == null) return;

      setState(() => _isUploadingFile = true);
      final effectiveClassId = widget.classId.isNotEmpty
          ? widget.classId
          : (_existingMaterial?.classId.isNotEmpty == true
                ? _existingMaterial!.classId
                : null);

      final result = await _uploadService.uploadFile(
        file: file,
        folderType: 'materials',
        classId: effectiveClassId,
      );

      final encodedUrl = result.toEncodedUrl();
      setState(() {
        _attachments = [encodedUrl];
        _fileSize = result.sizeBytes;
        _fileName = result.fileName;
        _mimeType = result.format;
        _publicId = result.publicId;
        _isUploadingFile = false;
      });
      _markDirty();

      if (mounted) {
        final l10n = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.materialAttachmentSuccess),
            backgroundColor: AppTheme.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUploadingFile = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    }
  }

  void _removeDocumentFile() {
    setState(() {
      _attachments.clear();
      _fileSize = null;
      _fileName = null;
      _mimeType = null;
      _publicId = null;
    });
    _markDirty();
  }

  /// Menyisipkan template struktur materi (Pendahuluan → Tujuan → Pembahasan → Contoh → Rangkuman).
  void _insertTemplate() {
    final l10n = AppLocalizations.of(context);
    final plainText = _quillController.document.toPlainText().trim();
    if (plainText.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.materialTemplateOnlyEmpty),
          backgroundColor: AppTheme.warning,
        ),
      );
      return;
    }
    try {
      final ops = jsonDecode(_templateDeltaJson) as List;
      final doc = Document.fromJson(ops);
      _quillController.dispose();
      _quillController = QuillController(
        document: doc,
        selection: const TextSelection.collapsed(offset: 0),
      );
      _attachDirtyListeners();
      _markDirty();
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.materialTemplateSuccess),
          backgroundColor: AppTheme.success,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.materialTemplateFailed(e.toString())),
          backgroundColor: AppTheme.error,
        ),
      );
    }
  }

  /// Pratinjau tampilan mahasiswa
  void _showStudentPreview() {
    final l10n = AppLocalizations.of(context);
    final title = _titleController.text.trim();

    if (_effectiveType == 'document') {
      final instructions = _instructionsController.text.trim();
      final hasFile = _attachments.isNotEmpty;
      final displayFileName =
          _fileName ??
          (hasFile
              ? l10n.materialDocumentAttached
              : l10n.materialNoFileAttached);
      final sizeStr = (_fileSize != null && _fileSize! > 0)
          ? CloudinaryUploadService.formatFileSize(_fileSize!)
          : null;

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title.isEmpty ? l10n.materialPreviewTitle : title),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (instructions.isNotEmpty) ...[
                    Text(
                      l10n.materialDocumentInstructionsTitle,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      instructions,
                      style: TextStyle(
                        fontSize: 13,
                        color: context.textSecondaryColor,
                      ),
                    ),
                    const Divider(height: 24),
                  ],
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.secondary.withAlpha(20),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.borderColor),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.picture_as_pdf_outlined,
                          color: AppTheme.secondary,
                          size: 28,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                displayFileName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (sizeStr != null) ...[
                                const SizedBox(height: 2),
                                Text(
                                  sizeStr,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: context.textSecondaryColor,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.btnClose),
            ),
          ],
        ),
      );
      return;
    }

    // Preview untuk mode Artikel
    List previewOps;
    try {
      previewOps = _quillController.document.toDelta().toJson() as List;
    } catch (_) {
      previewOps = [
        {'insert': 'Konten belum dapat dipratinjau.\n'},
      ];
    }
    final previewDoc = Document.fromJson(previewOps);
    final previewController = QuillController(
      document: previewDoc,
      selection: const TextSelection.collapsed(offset: 0),
      readOnly: true,
    );
    final previewFocus = FocusNode();
    final previewScroll = ScrollController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title.isEmpty ? l10n.materialPreviewTitle : title),
        content: SizedBox(
          width: 440,
          height: 420,
          child: QuillEditor(
            controller: previewController,
            focusNode: previewFocus,
            scrollController: previewScroll,
            config: QuillEditorConfig(
              autoFocus: false,
              expands: true,
              padding: EdgeInsets.zero,
              placeholder: l10n.materialEmptyPlaceholder,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.btnClose),
          ),
        ],
      ),
    ).whenComplete(() {
      previewController.dispose();
      previewFocus.dispose();
      previewScroll.dispose();
    });
  }

  /// Konfirmasi keluar saat ada perubahan yang belum disimpan.
  Future<bool> _confirmDiscardIfDirty() async {
    if (!_isDirty || _isSaving) return true;
    final l10n = AppLocalizations.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.materialDiscardConfirmTitle),
        content: Text(l10n.materialDiscardConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.materialKeepEditingBtn),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.error),
            child: Text(l10n.materialDiscardChangesBtn),
          ),
        ],
      ),
    );
    return discard == true;
  }

  Future<void> _saveMaterial(ContentStatus status) async {
    final l10n = AppLocalizations.of(context);
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _effectiveType == 'document'
                ? l10n.materialDocumentTitleRequired
                : l10n.materialTitleRequired,
          ),
          backgroundColor: AppTheme.error,
        ),
      );
      return;
    }

    final dynamic deltaJson;
    if (_effectiveType == 'document') {
      // Validasi berkas dokumen wajib diunggah
      if (_attachments.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.materialDocumentRequired),
            backgroundColor: AppTheme.error,
          ),
        );
        return;
      }
      final instructions = _instructionsController.text.trim();
      deltaJson = instructions.isNotEmpty
          ? [
              {'insert': '$instructions\n'},
            ]
          : [
              {'insert': '\n'},
            ];
    } else {
      deltaJson = _quillController.document.toDelta().toJson();
    }

    // Validasi Sanitasi Delta
    final sanitizationError = DeltaSanitizer.validate(deltaJson);
    if (sanitizationError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(sanitizationError),
          backgroundColor: AppTheme.error,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    final authProvider = context.read<AuthProvider>();
    final uid = authProvider.firebaseUser?.uid ?? 'unknown_user';

    try {
      String? savedId;
      if (_existingMaterial != null) {
        // Update materi yang sudah ada (Anti-Overwrite data lama)
        final updated = _existingMaterial!.copyWith(
          title: title,
          content: deltaJson,
          attachments: _attachments,
          type: _effectiveType,
          fileSize: _effectiveType == 'document'
              ? _fileSize
              : _existingMaterial!.fileSize,
          fileName: _effectiveType == 'document'
              ? _fileName
              : _existingMaterial!.fileName,
          mimeType: _effectiveType == 'document'
              ? _mimeType
              : _existingMaterial!.mimeType,
          publicId: _effectiveType == 'document'
              ? _publicId
              : _existingMaterial!.publicId,
          status: status,
          updatedBy: uid,
        );
        await _materialRepository.updateMaterial(updated);
        savedId = updated.id;
      } else {
        // Buat materi baru (abaikan sentinel rute 'new' agar Firestore membuat auto-id unik aman)
        final effectiveNewId =
            (widget.materiId == null || widget.materiId == 'new')
            ? ''
            : widget.materiId!;
        final newMaterial = MaterialContent(
          id: effectiveNewId,
          meetingId: widget.meetingId,
          classId: widget.classId,
          title: title,
          content: deltaJson,
          attachments: _attachments,
          type: _effectiveType,
          fileSize: _effectiveType == 'document' ? _fileSize : null,
          fileName: _effectiveType == 'document' ? _fileName : null,
          mimeType: _effectiveType == 'document' ? _mimeType : null,
          publicId: _effectiveType == 'document' ? _publicId : null,
          status: status,
          updatedBy: uid,
        );
        savedId = await _materialRepository.createMaterial(newMaterial);
      }

      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _isDirty = false;
      });

      final statusLabel = MeetingStatusLocalization.label(status, l10n);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.materialSavedAsStatus(statusLabel)),
          backgroundColor: AppTheme.success,
        ),
      );
      Navigator.pop(context, savedId);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.materialSaveFailed(e.toString())),
          backgroundColor: AppTheme.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDesktop = ResponsiveContainer.isDesktop(context);

    if (_isLoadingInitial) {
      return Scaffold(body: LoadingIndicator(message: l10n.materialLoading));
    }

    if (_initError != null) {
      return Scaffold(
        appBar: AppBar(
          title: Text(
            l10n.materialEditTitle,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ),
        body: ErrorView(
          message: _initError!,
          onRetry: () {
            if (widget.materiId != null && widget.materiId!.isNotEmpty) {
              _fetchExistingMaterial(widget.materiId!);
            }
          },
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (await _confirmDiscardIfDirty() && context.mounted) {
          Navigator.pop(context, result);
        }
      },
      child: Scaffold(
        backgroundColor: isDesktop ? context.backgroundColor : null,
        appBar: isDesktop
            ? null
            : AppBar(
                title: Text(
                  _existingMaterial == null
                      ? l10n.materialCreateTitle
                      : l10n.materialEditTitle,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.visibility_outlined, size: 20),
                    tooltip: l10n.materialPreviewTooltip,
                    onPressed: _isSaving ? null : _showStudentPreview,
                  ),
                  IconButton(
                    icon: const Icon(Icons.save_outlined, size: 20),
                    tooltip: l10n.meetingSaveDraftBtn,
                    onPressed: _isSaving
                        ? null
                        : () => _saveMaterial(ContentStatus.draft),
                  ),
                  ElevatedButton(
                    onPressed: _isSaving
                        ? null
                        : () => _saveMaterial(ContentStatus.published),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.success,
                      minimumSize: const Size(80, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(l10n.materialPublishBtn),
                  ),
                  const SizedBox(width: 8),
                ],
              ),
        body: isDesktop
            ? _buildDesktopMaterialWorkspace(l10n)
            : _effectiveType == 'document'
            ? _buildDocumentEditorBody(l10n)
            : _buildArticleEditorBody(l10n),
      ),
    );
  }

  Widget _buildDesktopMaterialWorkspace(AppLocalizations l10n) {
    final title = _existingMaterial == null
        ? l10n.materialCreateTitle
        : l10n.materialEditTitle;
    final isDocument = _effectiveType == 'document';
    final actions = <Widget>[
      Tooltip(
        message: l10n.materialPreviewTooltip,
        child: OutlinedButton.icon(
          onPressed: _isSaving ? null : _showStudentPreview,
          icon: const Icon(Icons.visibility_outlined, size: 17),
          label: const Text('Pratinjau'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 40),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          ),
        ),
      ),
      OutlinedButton.icon(
        onPressed: _isSaving ? null : () => _saveMaterial(ContentStatus.draft),
        icon: const Icon(Icons.save_outlined, size: 17),
        label: Text(l10n.meetingSaveDraftBtn),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
      ),
      FilledButton(
        onPressed: _isSaving
            ? null
            : () => _saveMaterial(ContentStatus.published),
        style: FilledButton.styleFrom(
          backgroundColor: AppTheme.success,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusPill),
          ),
        ),
        child: _isSaving
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(l10n.materialPublishBtn),
      ),
    ];

    return AppAtmosphericSkyBackdrop(
      child: ResponsiveContainer(
        maxWidth: 980,
        child: Column(
          children: [
            DesktopSubpageHeader(
              title: title,
              subtitle: isDocument
                  ? l10n.materialFormatDocument
                  : 'Rich text • Format: Delta JSON',
              actions: actions,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 12, 28, 28),
                child: isDocument
                    ? _buildDesktopDocumentCard(l10n)
                    : _buildDesktopArticleCard(l10n),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopDocumentCard(AppLocalizations l10n) {
    return Container(
      decoration: BoxDecoration(
        color: context.solidContentColor,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(
          color: context.strongBorderColor.withValues(alpha: 0.42),
          width: 1.2,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: _buildDocumentEditorBody(l10n),
    );
  }

  Widget _buildDesktopArticleCard(AppLocalizations l10n) {
    return Container(
      decoration: BoxDecoration(
        color: context.solidContentColor,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(
          color: context.strongBorderColor.withValues(alpha: 0.42),
          width: 1.2,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 14),
            child: TextField(
              controller: _titleController,
              enabled: !_isSaving,
              style: TextStyle(
                color: context.textPrimaryColor,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
              decoration: InputDecoration(
                labelText: l10n.materialTitleLabel,
                prefixIcon: const Icon(Icons.title_rounded, size: 20),
              ),
            ),
          ),
          Divider(height: 1, color: context.borderColor),
          QuillSimpleToolbar(
            controller: _quillController,
            config: const QuillSimpleToolbarConfig(
              showFontFamily: false,
              showFontSize: false,
              showSubscript: false,
              showSuperscript: false,
              showSearchButton: false,
              showInlineCode: true,
              showCodeBlock: true,
              multiRowsDisplay: false,
            ),
          ),
          Divider(height: 1, color: context.borderColor),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _isSaving ? null : _showInsertImageDialog,
                        icon: const Icon(
                          Icons.add_photo_alternate_outlined,
                          size: 16,
                        ),
                        label: Text(l10n.materialImageBtn),
                      ),
                      OutlinedButton.icon(
                        onPressed: (_isSaving || _isUploadingFile)
                            ? null
                            : _pickAndAttachDocumentFile,
                        icon: _isUploadingFile
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.attach_file_rounded, size: 16),
                        label: Text(l10n.materialAttachFileBtn),
                      ),
                      OutlinedButton.icon(
                        onPressed: _isSaving ? null : _insertTemplate,
                        icon: const Icon(
                          Icons.dashboard_customize_outlined,
                          size: 16,
                        ),
                        label: Text(l10n.materialTemplateBtn),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                AnimatedBuilder(
                  animation: _quillController,
                  builder: (context, _) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: context.tintedSurfaceColor,
                      border: Border.all(color: context.borderColor),
                      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                    ),
                    child: Text(
                      '${l10n.materialCharCountDeltaJson(_charCount)} · Rich text',
                      style: TextStyle(
                        color: context.textSecondaryColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_attachments.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: context.borderColor)),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (int i = 0; i < _attachments.length; i++)
                    Builder(
                      builder: (_) {
                        final parsed = CloudinaryUploadResult.parseEncodedUrl(
                          _attachments[i],
                        );
                        final name =
                            parsed['fileName'] as String? ??
                            l10n.materialDefaultAttachmentName;
                        final size = parsed['sizeBytes'] as int?;
                        final sizeLabel = size != null && size > 0
                            ? ' (${CloudinaryUploadService.formatFileSize(size)})'
                            : '';
                        return InputChip(
                          avatar: Icon(
                            Icons.attach_file_rounded,
                            size: 16,
                            color: context.primaryAccent,
                          ),
                          label: Text('$name$sizeLabel'),
                          onDeleted: _isSaving
                              ? null
                              : () {
                                  setState(() {
                                    _attachments.removeAt(i);
                                    _markDirty();
                                  });
                                },
                        );
                      },
                    ),
                ],
              ),
            ),
          AnimatedBuilder(
            animation: _quillController,
            builder: (context, _) => _charCount == 0
                ? Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 9,
                    ),
                    color: context.warningAccent.withAlpha(20),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 16,
                          color: context.warningAccent,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n.materialEmptyWarning,
                            style: TextStyle(
                              fontSize: 12,
                              color: context.warningAccent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          Divider(height: 1, color: context.borderColor),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: QuillEditor(
                controller: _quillController,
                focusNode: _focusNode,
                scrollController: _scrollController,
                config: QuillEditorConfig(
                  autoFocus: true,
                  expands: true,
                  padding: EdgeInsets.zero,
                  placeholder: l10n.materialEditorPlaceholder,
                  customStyles: DefaultStyles(
                    paragraph: DefaultTextBlockStyle(
                      TextStyle(color: context.textPrimaryColor, fontSize: 15),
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
        ],
      ),
    );
  }

  /// Tampilan Form Editor Dokumen (Form ringkas: Judul, Catatan, & File Dropzone)
  Widget _buildDocumentEditorBody(AppLocalizations l10n) {
    final hasFile = _attachments.isNotEmpty;
    final displayFileName =
        _fileName ?? (hasFile ? l10n.materialDocumentAttached : '');
    final displaySize = (_fileSize != null && _fileSize! > 0)
        ? CloudinaryUploadService.formatFileSize(_fileSize!)
        : null;

    IconData fileIcon = Icons.description_outlined;
    Color fileIconColor = AppTheme.primary;
    final ext = displayFileName.split('.').last.toLowerCase();
    if (ext == 'pdf') {
      fileIcon = Icons.picture_as_pdf_outlined;
      fileIconColor = Colors.redAccent;
    } else if (ext == 'zip' || ext == 'rar') {
      fileIcon = Icons.folder_zip_outlined;
      fileIconColor = Colors.amber.shade700;
    } else if (ext == 'doc' || ext == 'docx') {
      fileIcon = Icons.article_outlined;
      fileIconColor = Colors.blueAccent;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Field Judul Dokumen
          TextField(
            controller: _titleController,
            enabled: !_isSaving,
            decoration: InputDecoration(
              labelText: l10n.materialDocumentTitleLabel,
              prefixIcon: const Icon(Icons.title_rounded, size: 20),
            ),
          ),
          const SizedBox(height: 16),

          // 2. Field Instruksi / Catatan Tambahan (Opsional)
          TextField(
            controller: _instructionsController,
            enabled: !_isSaving,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: l10n.materialDocumentInstructionsLabel,
              alignLabelWithHint: true,
              prefixIcon: const Padding(
                padding: EdgeInsets.only(bottom: 56),
                child: Icon(Icons.notes_rounded, size: 20),
              ),
            ),
          ),
          const SizedBox(height: 20),

          // 3. Area Unggah Berkas Dokumen
          if (_isUploadingFile)
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: context.surfaceColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.borderColor),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 32,
                    height: 32,
                    child: CircularProgressIndicator(strokeWidth: 3),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    l10n.materialDocumentUploading,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            )
          else if (!hasFile)
            Material(
              color: context.surfaceColor,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                onTap: _isSaving ? null : _pickDocumentForDocumentType,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 36,
                    horizontal: 20,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppTheme.secondary.withAlpha(120),
                      width: 1.5,
                      style: BorderStyle.solid,
                    ),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.secondary.withAlpha(24),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.cloud_upload_outlined,
                          size: 36,
                          color: AppTheme.secondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        l10n.materialDocumentUploadAreaTitle,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.materialDocumentUploadAreaSubtitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: context.textSecondaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            // Kartu Berkas Terunggah
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.surfaceColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.borderColor, width: 1.2),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: fileIconColor.withAlpha(24),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(fileIcon, color: fileIconColor, size: 26),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              displayFileName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (displaySize != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                displaySize,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: context.textSecondaryColor,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton.icon(
                        onPressed: _isSaving ? null : _removeDocumentFile,
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 16,
                          color: AppTheme.error,
                        ),
                        label: Text(
                          l10n.materialDocumentRemoveFile,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.error,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: _isSaving
                            ? null
                            : _pickDocumentForDocumentType,
                        icon: const Icon(Icons.sync_rounded, size: 16),
                        label: Text(
                          l10n.materialDocumentUploadChange,
                          style: const TextStyle(fontSize: 12),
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

  /// Tampilan Form Editor Artikel (Rich-text Quill)
  Widget _buildArticleEditorBody(AppLocalizations l10n) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _titleController,
            enabled: !_isSaving,
            decoration: InputDecoration(
              labelText: l10n.materialTitleLabel,
              prefixIcon: const Icon(Icons.title_rounded, size: 20),
            ),
          ),
        ),

        // Quill Toolbar
        QuillSimpleToolbar(
          controller: _quillController,
          config: const QuillSimpleToolbarConfig(
            showFontFamily: false,
            showFontSize: false,
            showSubscript: false,
            showSuperscript: false,
            showSearchButton: false,
            showInlineCode: true,
            showCodeBlock: true,
            multiRowsDisplay: false,
          ),
        ),
        const Divider(height: 1),

        // Action Toolbar tambahan untuk Gambar Cloudinary + Lampiran Berkas + Template
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          color: context.surfaceColor,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _isSaving ? null : _showInsertImageDialog,
                  icon: const Icon(
                    Icons.add_photo_alternate_outlined,
                    size: 16,
                  ),
                  label: Text(
                    l10n.materialImageBtn,
                    style: const TextStyle(fontSize: 12),
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(80, 32),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: (_isSaving || _isUploadingFile)
                      ? null
                      : _pickAndAttachDocumentFile,
                  icon: _isUploadingFile
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.attach_file_rounded, size: 16),
                  label: Text(
                    l10n.materialAttachFileBtn,
                    style: const TextStyle(fontSize: 12),
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(80, 32),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: _isSaving ? null : _insertTemplate,
                  icon: const Icon(
                    Icons.dashboard_customize_outlined,
                    size: 16,
                  ),
                  label: Text(
                    l10n.materialTemplateBtn,
                    style: const TextStyle(fontSize: 12),
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(80, 32),
                  ),
                ),
                const SizedBox(width: 16),
                Text(
                  l10n.materialCharCountDeltaJson(_charCount),
                  style: TextStyle(
                    fontSize: 11,
                    color: context.textSecondaryColor,
                  ),
                ),
              ],
            ),
          ),
        ),
        const Divider(height: 1),

        // Chips Bar Lampiran Berkas Materi (Format ukuran presisi)
        if (_attachments.isNotEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            color: context.surfaceColor,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (int i = 0; i < _attachments.length; i++) ...[
                    Builder(
                      builder: (ctx) {
                        final parsed = CloudinaryUploadResult.parseEncodedUrl(
                          _attachments[i],
                        );
                        final name =
                            parsed['fileName'] as String? ??
                            l10n.materialDefaultAttachmentName;
                        final size = parsed['sizeBytes'] as int?;
                        final sizeStr = (size != null && size > 0)
                            ? ' (${CloudinaryUploadService.formatFileSize(size)})'
                            : '';
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: InputChip(
                            avatar: const Icon(
                              Icons.attach_file_rounded,
                              size: 16,
                              color: AppTheme.primary,
                            ),
                            label: Text(
                              '$name$sizeStr',
                              style: const TextStyle(fontSize: 11),
                            ),
                            onDeleted: _isSaving
                                ? null
                                : () {
                                    setState(() {
                                      _attachments.removeAt(i);
                                      _markDirty();
                                    });
                                  },
                            deleteIconColor: AppTheme.error,
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),

        // Peringatan materi kosong
        if (_charCount == 0)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: AppTheme.warning.withAlpha(20),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: AppTheme.warning,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.materialEmptyWarning,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.warning,
                    ),
                  ),
                ),
              ],
            ),
          ),

        // Quill Editor
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: QuillEditor(
              controller: _quillController,
              focusNode: _focusNode,
              scrollController: _scrollController,
              config: QuillEditorConfig(
                autoFocus: true,
                expands: true,
                padding: EdgeInsets.zero,
                placeholder: l10n.materialEditorPlaceholder,
                customStyles: DefaultStyles(
                  paragraph: DefaultTextBlockStyle(
                    TextStyle(color: context.textPrimaryColor, fontSize: 15),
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
      ],
    );
  }
}
