import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/auth/role_guard.dart';
import '../../core/config/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/classroom.dart';
import '../../repositories/meeting_repository.dart';
import '../../services/auth_provider.dart';
import '../../services/class_provider.dart';
import '../../services/dashboard_stats_service.dart';
import '../common/app_logo.dart';
import '../common/loading_indicator.dart';
import 'dashboard_profile_error_localization.dart';
import 'main_shell.dart';
import 'widgets/active_class_switcher.dart';
import 'widgets/highlight_features_grid.dart';
import 'widgets/learning_progress_card.dart';
import 'widgets/upcoming_deadline_card.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> with AutomaticKeepAliveClientMixin {
  late final MeetingRepository _meetingRepository;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _meetingRepository = MeetingRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ClassProvider>().loadClasses();
    });
  }

  Future<void> _showCreateClassDialog() async {
    final l10n = AppLocalizations.of(context);
    final nameController = TextEditingController();
    final descController = TextEditingController();
    final codeController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.dashboardCreateClassTitle),
        content: SizedBox(
          width: 440,
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: l10n.dashboardClassNameLabel,
                      hintText: l10n.dashboardClassNameHint,
                    ),
                    validator: (v) {
                      if (v == null || v.trim().length < 3) {
                        return l10n.dashboardClassNameMinLength;
                      }
                      if (v.trim().length > 100) {
                        return l10n.dashboardClassNameMaxLength;
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: descController,
                    decoration: InputDecoration(
                      labelText: l10n.dashboardClassDescLabel,
                      hintText: l10n.dashboardClassDescHint,
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: codeController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: l10n.dashboardClassCodeLabel,
                      hintText: l10n.dashboardClassCodeHint,
                    ),
                    validator: (v) {
                      if (v != null && v.trim().isNotEmpty) {
                        final clean = v.trim().toUpperCase();
                        if (clean.length < 6 || clean.length > 12) {
                          return l10n.dashboardClassCodeLength;
                        }
                        if (!RegExp(r'^[A-Z0-9]+$').hasMatch(clean)) {
                          return l10n.dashboardClassCodeAlphanumeric;
                        }
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.btnCancel),
          ),
          ElevatedButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              try {
                final classProvider = context.read<ClassProvider>();
                await classProvider.createClass(
                  name: nameController.text.trim(),
                  description: descController.text.trim(),
                  customCode: codeController.text.trim().isEmpty ? null : codeController.text.trim(),
                );
                if (ctx.mounted) Navigator.pop(ctx, true);
              } catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text(l10n.meetingActionFailed(e.toString())), backgroundColor: AppTheme.error),
                  );
                }
              }
            },
            child: Text(l10n.dashboardCreateClassBtn),
          ),
        ],
      ),
    ).whenComplete(() {
      nameController.dispose();
      descController.dispose();
      codeController.dispose();
    });

    if (created == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.dashboardClassCreatedSuccess),
          backgroundColor: AppTheme.success,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context);
    final authProvider = context.watch<AuthProvider>();

    // 1. Jika profil sedang dimuat, tampilkan loading indikator
    if (authProvider.profileStatus == ProfileStatus.loading) {
      return Scaffold(
        body: LoadingIndicator(message: l10n.dashboardLoadingProfile),
      );
    }

    // 2. Jika profil gagal dimuat, tampilkan pesan error eksplisit tanpa merender role palsu
    if (authProvider.profileStatus == ProfileStatus.error) {
      return Scaffold(
        appBar: AppBar(title: const Text(AppConstants.appName)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.person_off_outlined,
                  size: 56,
                  color: AppTheme.error.withAlpha(180),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.dashboardProfileErrorTitle,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  DashboardProfileErrorLocalization.message(authProvider, l10n),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 20),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    OutlinedButton(
                      onPressed: () async {
                        try {
                          await context.read<ClassProvider>().clear();
                        } catch (_) {}
                        MainShell.activeClassId = null;
                        await authProvider.signOut();
                      },
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(110, 44),
                      ),
                      child: Text(l10n.btnLogout),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => authProvider.retryLoadSession(),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(130, 44),
                      ),
                      icon: const Icon(Icons.refresh_rounded),
                      label: Text(l10n.labelRetry),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    final classProvider = context.watch<ClassProvider>();
    final isStaff = RoleGuard.isStaff(authProvider.appUser);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              child: const AppLogo(size: 26, isCompact: true),
            ),
            const SizedBox(width: 10),
            const Flexible(
              child: Text(
                AppConstants.appName,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          if (isStaff)
            IconButton(
              icon: const Icon(Icons.add_business_rounded),
              tooltip: l10n.dashboardCreateClassTitle,
              onPressed: _showCreateClassDialog,
            ),
          IconButton(
            icon: const Icon(Icons.key_rounded),
            tooltip: l10n.meetingJoinClassBtn,
            onPressed: () => context.push(AppConstants.joinClassRoute),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: classProvider.isLoading && classProvider.allClasses.isEmpty
          ? LoadingIndicator(message: l10n.dashboardLoadingClasses)
          : (classProvider.errorMessage != null && classProvider.allClasses.isEmpty)
              ? _buildClassErrorView(context, classProvider)
              : RefreshIndicator(
                  onRefresh: () async {
                    DashboardStatsService.clearCache();
                    await classProvider.loadClasses();
                  },
                  child: ListView(
                    // ignore: deprecated_member_use
                    cacheExtent: 3000,
                    padding: const EdgeInsets.all(16),
                    children: [
                      // 1. Sapaan Awal (Greeting Header Minimalis & Personal)
                      _buildGreetingHeader(context, authProvider),
                      if (authProvider.isRoleOutOfSync) ...[
                        const SizedBox(height: 8),
                        _buildSyncWarningBanner(context, authProvider),
                        const SizedBox(height: 12),
                      ],

                      // 2. Kelas Aktif & Ringkasan Pembelajaran
                      const ActiveClassSwitcher(),
                      const LearningProgressCard(),
                      const UpcomingDeadlineCard(),

                      // 3. Grid Enam Fitur Sorotan
                      const HighlightFeaturesGrid(),
                      const SizedBox(height: 24),

                      // 4. Section: Kelas yang Dikelola (Dosen / Pengajar)
                      if (isStaff) ...[
                        Text(
                          l10n.dashboardManagedClassesSection,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        if (classProvider.ownedClasses.isEmpty)
                          _buildEmptyOwnedCard(context)
                        else
                          ...classProvider.ownedClasses.map((c) => _buildClassCard(context, c, isOwner: true)),
                        const SizedBox(height: 24),
                      ],

                      // Section: Kelas yang Diikuti (Mahasiswa / Anggota)
                      // Tampil jika terdapat kelas yang diikuti ATAU pengguna belum memiliki/mengelola kelas sama sekali (empty state utama)
                      if (classProvider.joinedClasses.isNotEmpty || classProvider.ownedClasses.isEmpty) ...[
                        Row(
                          children: [
                            Text(
                              l10n.dashboardJoinedClassesSection,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const Spacer(),
                            if (classProvider.joinedClasses.isNotEmpty)
                              TextButton.icon(
                                onPressed: () => context.push(AppConstants.joinClassRoute),
                                icon: const Icon(Icons.add_link_rounded, size: 16),
                                label: Text(l10n.dashboardJoinCodeBtn, style: const TextStyle(fontSize: 12)),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (classProvider.joinedClasses.isEmpty)
                          _buildEmptyJoinedCard(context)
                        else
                          ...classProvider.joinedClasses.map((c) => _buildClassCard(context, c, isOwner: false)),
                        const SizedBox(height: 24),
                      ],

                      // 5. Bantuan & Panduan (Buku Panduan LMS)
                      _buildManualBookCard(context),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
    );
  }

  Widget _buildClassErrorView(BuildContext context, ClassProvider classProvider) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_rounded,
              size: 56,
              color: AppTheme.error.withAlpha(180),
            ),
            const SizedBox(height: 16),
            Text(
              'Gagal Memuat Kelas',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              classProvider.errorMessage ?? 'Terjadi kesalahan saat memuat daftar kelas.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => classProvider.loadClasses(),
              icon: const Icon(Icons.refresh_rounded),
              label: Text(l10n.labelRetry),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGreetingHeader(BuildContext context, AuthProvider authProvider) {
    final l10n = AppLocalizations.of(context);
    final isEn = Localizations.localeOf(context).languageCode == 'en';
    final isStaff = RoleGuard.isStaff(authProvider.appUser);
    final rawName = authProvider.appUser?.name.trim() ??
        authProvider.firebaseUser?.displayName?.trim() ??
        '';
    final firstName = rawName.isNotEmpty ? rawName.split(' ').first : '';
    final greetingTitle = firstName.isNotEmpty ? 'Halo, $firstName 👋' : 'Halo 👋';
    final subtitleMotivasi = isEn
        ? (isStaff
            ? 'Manage your classes and monitor learning progress today.'
            : 'What would you like to learn today?')
        : (isStaff
            ? 'Kelola kelas dan pantau progres pembelajaran hari ini.'
            : 'Mau belajar apa hari ini?');

    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 4, 2, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            greetingTitle,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                  color: context.textPrimaryColor,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.dashboardWelcomeTitle,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: context.textPrimaryColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitleMotivasi,
            style: TextStyle(
              fontSize: 12,
              color: context.textSecondaryColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildManualBookCard(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final authProvider = context.watch<AuthProvider>();
    final isAdmin = RoleGuard.canAccessAdmin(authProvider.appUser);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.help_outline_rounded, color: AppTheme.secondary, size: 18),
            const SizedBox(width: 8),
            Text(
              'Bantuan & Panduan',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Card(
          elevation: 0.5,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: context.borderColor),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => context.push('/manual-books?classId=SYSTEM'),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppTheme.secondary.withAlpha(25),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.menu_book_rounded,
                      color: AppTheme.secondary,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (isAdmin) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            margin: const EdgeInsets.only(bottom: 4),
                            decoration: BoxDecoration(
                              color: AppTheme.primary.withAlpha(20),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              l10n.dashboardManualBookAdminBadge,
                              style: const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primary,
                              ),
                            ),
                          ),
                        ],
                        Text(
                          l10n.dashboardManualBookTitle,
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          l10n.dashboardManualBookDesc,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: context.textSecondaryColor,
                            height: 1.25,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: context.textSecondaryColor,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSyncWarningBanner(BuildContext context, AuthProvider authProvider) {
    final l10n = AppLocalizations.of(context);
    final appUser = authProvider.appUser!;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.warning.withAlpha(20),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.warning.withAlpha(80)),
      ),
      child: Row(
        children: [
          const Icon(Icons.sync_problem_rounded, color: AppTheme.warning, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.dashboardRoleOutOfSyncTitle,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.warning),
                ),
                Text(
                  l10n.dashboardRoleOutOfSyncBody(
                    appUser.claimsRole?.value ?? "USER",
                    appUser.role.value,
                  ),
                  style: TextStyle(fontSize: 11, color: context.textSecondaryColor),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: () => authProvider.refreshSession(),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.warning,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: const Size(60, 32),
            ),
            child: Text(l10n.dashboardRefreshRoleBtn, style: const TextStyle(fontSize: 11)),
          ),
        ],
      ),
    );
  }

  Widget _buildClassCard(BuildContext context, Classroom classroom, {required bool isOwner}) {
    final l10n = AppLocalizations.of(context);
    final isPending = classroom.isMembershipPending;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isPending
                        ? AppTheme.warning.withAlpha(25)
                        : AppTheme.primary.withAlpha(20),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    isOwner
                        ? Icons.workspace_premium_rounded
                        : (isPending ? Icons.pending_actions_rounded : Icons.school_outlined),
                    color: isPending ? AppTheme.warning : AppTheme.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        classroom.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (classroom.description.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          classroom.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
                        ),
                      ],
                    ],
                  ),
                ),
                if (isPending)
                  _buildPendingBadge(context)
                else
                  _buildStatusBadge(classroom.status),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (classroom.code.isNotEmpty) ...[
                        InkWell(
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: classroom.code));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(l10n.dashboardCodeCopied(classroom.code)), duration: const Duration(seconds: 1)),
                            );
                          },
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: context.backgroundColor,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: context.borderColor),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.key_rounded, size: 12, color: context.primaryColor),
                                const SizedBox(width: 3),
                                Flexible(
                                  child: Text(
                                    classroom.code,
                                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 3),
                                Icon(Icons.copy_rounded, size: 12, color: context.textSecondaryColor),
                              ],
                            ),
                          ),
                        ),
                      ],
                      if (!isPending)
                        FutureBuilder<int>(
                          future: _meetingRepository.getMeetingCount(classroom.id, isStaff: isOwner),
                          builder: (context, snapshot) {
                            final count = snapshot.data;
                            if (count == null) return const SizedBox.shrink();
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppTheme.primary.withAlpha(15),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                l10n.dashboardMeetingCount(count),
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primary,
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () {
                    if (isPending) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Permintaan bergabung masih menunggu persetujuan pengajar kelas.'),
                          backgroundColor: AppTheme.warning,
                        ),
                      );
                      return;
                    }
                    final classProvider = context.read<ClassProvider>();
                    classProvider.selectClass(classroom.id);
                    context.push('/classes/${classroom.id}');
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isPending ? AppTheme.warning : null,
                    foregroundColor: isPending ? Colors.white : null,
                    minimumSize: const Size(80, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                  child: Text(
                    isPending
                        ? 'Menunggu'
                        : (isOwner ? l10n.dashboardManageClassBtn : l10n.dashboardOpenClassBtn),
                    style: const TextStyle(fontSize: 11.5),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPendingBadge(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppTheme.warning.withAlpha(25),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.warning.withAlpha(80)),
      ),
      child: const Text(
        'Menunggu Persetujuan',
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.warning),
      ),
    );
  }

  Widget _buildEmptyOwnedCard(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(Icons.add_business_outlined, size: 40, color: context.textSecondaryColor.withAlpha(128)),
            const SizedBox(height: 8),
            Text(l10n.dashboardEmptyOwnedTitle, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(
              l10n.dashboardEmptyOwnedBody,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _showCreateClassDialog,
              icon: const Icon(Icons.add_rounded, size: 16),
              label: Text(l10n.dashboardCreateFirstClassBtn),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyJoinedCard(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(Icons.group_add_outlined, size: 40, color: context.textSecondaryColor.withAlpha(128)),
            const SizedBox(height: 8),
            Text(l10n.dashboardEmptyJoinedTitle, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(
              l10n.dashboardEmptyJoinedBody,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => context.push(AppConstants.joinClassRoute),
              icon: const Icon(Icons.key_rounded, size: 16),
              label: Text(l10n.meetingJoinClassBtn),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    final isArchived = status.toLowerCase() == 'archived';
    final isPublished = status.toLowerCase() == 'published' || status.toLowerCase() == 'active';
    final color = isPublished
        ? AppTheme.success
        : (isArchived ? context.textSecondaryColor : AppTheme.warning);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(25),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withAlpha(50)),
      ),
      child: Text(
        status,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }
}
