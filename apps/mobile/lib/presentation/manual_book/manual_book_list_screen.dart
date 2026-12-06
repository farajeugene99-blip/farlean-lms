import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/auth/role_guard.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/manual_book.dart';
import '../../repositories/manual_book_repository.dart';
import '../../services/auth_provider.dart';
import '../../services/cloudinary_upload_service.dart';
import '../common/error_view.dart';
import '../common/loading_indicator.dart';
import '../widgets/responsive_container.dart';
import 'create_manual_book_dialog.dart';

class ManualBookListScreen extends StatefulWidget {
  final String? classId;
  final ManualBookRepository? manualBookRepository;

  const ManualBookListScreen({
    super.key,
    this.classId,
    this.manualBookRepository,
  });

  @override
  State<ManualBookListScreen> createState() => _ManualBookListScreenState();
}

class _ManualBookListScreenState extends State<ManualBookListScreen> {
  late final ManualBookRepository _manualBookRepository;
  List<ManualBook> _books = [];
  bool _isLoading = true;
  String? _errorMessage;

  String get _effectiveClassId {
    final raw = widget.classId?.trim() ?? '';
    if (raw.isEmpty || raw == 'default_class') return 'SYSTEM';
    return raw;
  }

  bool get _isSystem => _effectiveClassId == 'SYSTEM';

  @override
  void initState() {
    super.initState();
    _manualBookRepository = widget.manualBookRepository ?? ManualBookRepository();
    _loadBooks();
  }

  Future<void> _loadBooks({bool isSoftRefresh = false}) async {
    if (!isSoftRefresh) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    final authProvider = context.read<AuthProvider>();
    final isStaff = RoleGuard.isStaff(authProvider.appUser);
    final isAdmin = RoleGuard.canAccessAdmin(authProvider.appUser);
    final canManage = _isSystem ? isAdmin : isStaff;

    try {
      final list = await _manualBookRepository.getManualBooksByClass(
        _effectiveClassId,
        isAdmin: canManage,
      );
      if (mounted) {
        setState(() {
          _books = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        String friendlyMessage;
        final errorString = e.toString().toLowerCase();
        if (errorString.contains('permission-denied') || errorString.contains('evaluation error')) {
          friendlyMessage = isStaff
              ? l10n.manualBookErrorPermissionStaff
              : l10n.manualBookErrorPermissionStudent;
        } else if (errorString.contains('network') || errorString.contains('unavailable')) {
          friendlyMessage = l10n.meetingErrorNetwork;
        } else {
          friendlyMessage = l10n.manualBookErrorLoadFailed(e.toString());
        }

        setState(() {
          _errorMessage = friendlyMessage;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _openPdf(String fileUrl) async {
    final l10n = AppLocalizations.of(context);
    try {
      final cleanUrl = CloudinaryUploadService.getCleanUrl(fileUrl);
      final uri = Uri.parse(cleanUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.manualBookOpenPdfFailed),
              backgroundColor: AppTheme.error,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.manualBookOpenPdfError(e.toString())), backgroundColor: AppTheme.error),
        );
      }
    }
  }

  Future<void> _showAddBookDialog() async {
    final authProvider = context.read<AuthProvider>();
    final isStaff = RoleGuard.isStaff(authProvider.appUser);
    final isAdmin = RoleGuard.canAccessAdmin(authProvider.appUser);
    final canManage = _isSystem ? isAdmin : isStaff;

    if (!canManage) {
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isSystem ? l10n.manualBookOnlyAdminCanManage : l10n.manualBookErrorPermissionStaff),
          backgroundColor: AppTheme.error,
        ),
      );
      return;
    }

    final formData = await showDialog<ManualBookFormData>(
      context: context,
      builder: (ctx) => const CreateManualBookDialog(),
    );

    if (formData != null && mounted) {
      try {
        final book = ManualBook(
          id: '',
          classId: _effectiveClassId,
          title: formData.title,
          description: formData.description,
          fileUrl: formData.fileUrl,
          fileName: formData.fileName,
          fileSize: 1024 * 1024,
          status: formData.isPublished ? 'Published' : 'Draft',
          createdBy: authProvider.firebaseUser?.uid,
          createdAt: DateTime.now(),
          publishedAt: formData.isPublished ? DateTime.now() : null,
        );

        await _manualBookRepository.createManualBook(book);
        if (mounted) {
          _loadBooks(isSoftRefresh: true);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Buku panduan berhasil disimpan.'), backgroundColor: AppTheme.success),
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

  Future<void> _togglePublishStatus(ManualBook book) async {
    final newStatus = book.isPublished ? 'Draft' : 'Published';
    try {
      await _manualBookRepository.updateStatus(book.id, newStatus);
      if (mounted) {
        _loadBooks(isSoftRefresh: true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(newStatus == 'Published' ? 'Buku panduan dipublikasikan.' : 'Buku panduan diubah ke Draft.'),
            backgroundColor: AppTheme.success,
          ),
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

  Future<void> _deleteBook(ManualBook book) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Buku Panduan?'),
        content: Text("Buku panduan '${book.title}' akan dihapus secara permanen."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.btnCancel)),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.meetingDeleteAction),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await _manualBookRepository.deleteManualBook(book.id);
        if (mounted) {
          _loadBooks(isSoftRefresh: true);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Buku panduan berhasil dihapus.'), backgroundColor: AppTheme.success),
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final authProvider = context.watch<AuthProvider>();
    final isStaff = RoleGuard.isStaff(authProvider.appUser);
    final isAdmin = RoleGuard.canAccessAdmin(authProvider.appUser);
    final canManage = _isSystem ? isAdmin : isStaff;
    final isDesktop = ResponsiveContainer.isDesktop(context);

    return Scaffold(
      backgroundColor: isDesktop ? context.backgroundColor : null,
      appBar: isDesktop
          ? null
          : AppBar(
              title: Text(_isSystem ? l10n.manualBookSystemTitle : l10n.manualBookAppBarTitle),
              actions: [
                IconButton(
                  icon: const Icon(Icons.refresh_rounded),
                  tooltip: l10n.meetingRefreshTooltip,
                  onPressed: () => _loadBooks(isSoftRefresh: true),
                ),
                const SizedBox(width: 8),
              ],
            ),
      floatingActionButton: (!isDesktop && canManage)
          ? FloatingActionButton.extended(
              onPressed: _showAddBookDialog,
              icon: const Icon(Icons.upload_file_rounded),
              label: Text(l10n.manualBookAddTitle),
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
            )
          : null,
      body: isDesktop
          ? ResponsiveContainer.content(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildDesktopWorkspaceHeader(context, l10n, canManage: canManage),
                  Expanded(child: _buildBody(canManage, isDesktop: true)),
                ],
              ),
            )
          : _buildBody(canManage, isDesktop: false),
    );
  }

  Widget _buildDesktopWorkspaceHeader(
    BuildContext context,
    AppLocalizations l10n, {
    required bool canManage,
  }) {
    final title = _isSystem ? l10n.manualBookSystemTitle : l10n.manualBookAppBarTitle;
    final isDark = context.isDarkMode;

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.borderColor, width: 1),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F172A).withAlpha(isDark ? 45 : 10),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_rounded, size: 17),
              label: const Text('Kembali'),
              style: OutlinedButton.styleFrom(
                foregroundColor: context.textPrimaryColor,
                side: BorderSide(color: context.borderColor),
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      color: context.textPrimaryColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _isSystem
                        ? 'Dokumentasi resmi penggunaan platform untuk seluruh pengajar dan mahasiswa.'
                        : 'Dokumen panduan dan referensi resmi untuk kelas ini.',
                    style: TextStyle(fontSize: 13, color: context.textSecondaryColor),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _loadBooks(isSoftRefresh: true),
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: const Text('Refresh'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.textPrimaryColor,
                    side: BorderSide(color: context.borderColor),
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
                if (canManage)
                  FilledButton.icon(
                    onPressed: _showAddBookDialog,
                    icon: const Icon(Icons.upload_file_rounded, size: 17),
                    label: Text(l10n.manualBookAddTitle),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(bool canManage, {required bool isDesktop}) {
    final l10n = AppLocalizations.of(context);

    if (_isLoading) {
      return LoadingIndicator(message: l10n.manualBookLoading);
    }

    if (_errorMessage != null) {
      return ErrorView(message: _errorMessage!, onRetry: () => _loadBooks());
    }

    if (_books.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Container(
            constraints: isDesktop ? const BoxConstraints(maxWidth: 460) : null,
            padding: isDesktop ? const EdgeInsets.all(28) : EdgeInsets.zero,
            decoration: isDesktop
                ? BoxDecoration(
                    color: context.surfaceColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: context.borderColor, width: 1),
                  )
                : null,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.menu_book_outlined,
                  size: 56,
                  color: context.textSecondaryColor.withAlpha(128),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.manualBookEmptyTitle,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  _isSystem ? l10n.manualBookSystemEmpty : l10n.manualBookEmptyBody,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.textSecondaryColor),
                ),
                if (canManage) ...[
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _showAddBookDialog,
                    icon: const Icon(Icons.upload_file_rounded, size: 18),
                    label: Text(l10n.manualBookAddTitle),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    if (isDesktop) {
      final rows = <Widget>[];
      for (var i = 0; i < _books.length; i += 2) {
        final left = _books[i];
        final right = (i + 1 < _books.length) ? _books[i + 1] : null;
        rows.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _buildBookCard(left, canManage, isDesktop: true)),
                const SizedBox(width: 16),
                Expanded(
                  child: right != null
                      ? _buildBookCard(right, canManage, isDesktop: true)
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        );
      }

      return RefreshIndicator(
        onRefresh: () => _loadBooks(isSoftRefresh: true),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(28, 16, 28, 40),
          children: rows,
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _loadBooks(isSoftRefresh: true),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
        itemCount: _books.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final book = _books[index];
          return _buildBookCard(book, canManage, isDesktop: false);
        },
      ),
    );
  }

  Widget _buildBookCard(ManualBook book, bool canManage, {required bool isDesktop}) {
    final l10n = AppLocalizations.of(context);
    final sizeKb = (book.fileSize / 1024).round();
    final sizeStr = sizeKb > 1024
        ? '${(sizeKb / 1024).toStringAsFixed(1)} MB'
        : '$sizeKb KB';
    final statusColor = book.isPublished ? context.successAccent : context.warningAccent;

    final innerContent = Padding(
      padding: EdgeInsets.all(isDesktop ? 20.0 : 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: context.errorAccent.withAlpha(context.isDarkMode ? 34 : 20),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.picture_as_pdf_rounded,
                  color: context.errorAccent,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            book.title,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                          ),
                        ),
                        if (canManage) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: statusColor.withAlpha(context.isDarkMode ? 34 : 20),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              book.status.toUpperCase(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      book.description.isNotEmpty ? book.description : l10n.manualBookNoDescription,
                      style: TextStyle(fontSize: 13, color: context.textSecondaryColor, height: 1.4),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            book.fileName,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: context.textSecondaryColor),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '•  $sizeStr',
                          style: TextStyle(fontSize: 11.5, color: context.textSecondaryColor),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (canManage)
                PopupMenuButton<String>(
                  icon: Icon(Icons.more_vert_rounded, color: context.textSecondaryColor, size: 20),
                  onSelected: (val) {
                    if (val == 'toggle') _togglePublishStatus(book);
                    if (val == 'delete') _deleteBook(book);
                  },
                  itemBuilder: (ctx) => [
                    PopupMenuItem(
                      value: 'toggle',
                      child: Text(book.isPublished ? 'Ubah ke Draft' : 'Publikasikan'),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text(l10n.meetingDeleteAction, style: const TextStyle(color: AppTheme.error)),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              FilledButton.icon(
                onPressed: () => _openPdf(book.fileUrl),
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: Text(l10n.manualBookOpenPdfBtn),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(140, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (isDesktop) {
      return _DesktopHoverManualBookCard(child: innerContent);
    }

    return Card(
      elevation: 0.5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: context.borderColor),
      ),
      child: innerContent,
    );
  }
}

class _DesktopHoverManualBookCard extends StatefulWidget {
  final Widget child;

  const _DesktopHoverManualBookCard({required this.child});

  @override
  State<_DesktopHoverManualBookCard> createState() => _DesktopHoverManualBookCardState();
}

class _DesktopHoverManualBookCardState extends State<_DesktopHoverManualBookCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final activeHover = _hovered && !disableAnimations;
    final isDark = context.isDarkMode;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, activeHover ? -3 : 0, 0),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _hovered ? context.primaryAccent.withAlpha(130) : context.borderColor,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F172A).withAlpha(
                isDark ? (_hovered ? 60 : 35) : (_hovered ? 18 : 10),
              ),
              blurRadius: _hovered ? 20 : 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: widget.child,
      ),
    );
  }
}
