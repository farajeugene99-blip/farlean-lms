import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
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
import '../widgets/app_liquid_glass.dart';
import '../widgets/responsive_container.dart';
import '../widgets/web_smooth_scroll.dart';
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

class _DashboardScreenState extends State<DashboardScreen>
    with AutomaticKeepAliveClientMixin {
  late final MeetingRepository _meetingRepository;
  final WebSmoothScrollController _webScrollController =
      WebSmoothScrollController();
  bool _entered = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _webScrollController.dispose();
    super.dispose();
  }

  bool _hasActiveAuth(AuthProvider authProvider) {
    if (!authProvider.isAuthenticated || authProvider.isSigningOut) {
      return false;
    }
    if (Firebase.apps.isNotEmpty && FirebaseAuth.instance.currentUser == null) {
      return false;
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    _meetingRepository = MeetingRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _entered = true);
      final authProvider = context.read<AuthProvider>();
      if (!_hasActiveAuth(authProvider)) return;
      context.read<ClassProvider>().loadClasses();
    });
  }

  Future<void> _showCreateClassDialog() async {
    final l10n = AppLocalizations.of(context);
    final nameController = TextEditingController();
    final descController = TextEditingController();
    final codeController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final created =
        await showDialog<bool>(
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
                      customCode: codeController.text.trim().isEmpty
                          ? null
                          : codeController.text.trim(),
                    );
                    if (ctx.mounted) Navigator.pop(ctx, true);
                  } catch (e) {
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(
                          content: Text(l10n.meetingActionFailed(e.toString())),
                          backgroundColor: AppTheme.error,
                        ),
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

    if (!_hasActiveAuth(authProvider)) {
      return const SizedBox.shrink();
    }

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
    final isDesktop = ResponsiveContainer.isDesktop(context);
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final entryDuration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 450);

    return Scaffold(
      backgroundColor: isDesktop ? Colors.transparent : null,
      appBar: isDesktop
          ? null
          : AppBar(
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
          : (classProvider.errorMessage != null &&
                classProvider.allClasses.isEmpty)
          ? _buildClassErrorView(context, classProvider)
          : RefreshIndicator(
              onRefresh: () async {
                DashboardStatsService.clearCache();
                await classProvider.loadClasses();
              },
              child: ResponsiveContainer.content(
                child: AnimatedOpacity(
                  opacity: !isDesktop || _entered || disableAnimations
                      ? 1.0
                      : 0.0,
                  duration: entryDuration,
                  curve: Curves.easeOutCubic,
                  child: AnimatedSlide(
                    offset: !isDesktop || _entered || disableAnimations
                        ? Offset.zero
                        : const Offset(0, 0.025),
                    duration: entryDuration,
                    curve: Curves.easeOutCubic,
                    child: WebSmoothScroll(
                      controller: _webScrollController,
                      child: ListView(
                        controller: kIsWeb && isDesktop
                            ? _webScrollController
                            : null,
                        // ignore: deprecated_member_use
                        cacheExtent: 3000,
                        padding: isDesktop
                            ? const EdgeInsets.symmetric(
                                horizontal: 28,
                                vertical: 24,
                              )
                            : const EdgeInsets.all(16),
                        children: [
                          // 1. Sapaan Awal (Top Workspace Header di Desktop, Header Minimalis di Mobile)
                          if (isDesktop) ...[
                            _buildDesktopHeroBanner(
                              context,
                              authProvider,
                              classProvider,
                              isStaff: isStaff,
                            ),
                            const SizedBox(height: 20),
                          ] else
                            _buildGreetingHeader(context, authProvider),
                          if (authProvider.isRoleOutOfSync) ...[
                            const SizedBox(height: 8),
                            _buildSyncWarningBanner(context, authProvider),
                            const SizedBox(height: 12),
                          ],

                          if (isDesktop)
                            _buildDesktopWorkspaceBody(
                              context,
                              classProvider,
                              isStaff: isStaff,
                            )
                          else ...[
                            // 2. Kelas Aktif & Ringkasan Pembelajaran (Mobile)
                            _buildTopOverviewSection(
                              context,
                              classProvider,
                              isDesktop: false,
                            ),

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
                                _buildClassGridOrList(
                                  context,
                                  classProvider.ownedClasses,
                                  isOwner: true,
                                  isDesktop: false,
                                ),
                              const SizedBox(height: 24),
                            ],

                            // Section: Kelas yang Diikuti (Mahasiswa / Anggota)
                            if (classProvider.joinedClasses.isNotEmpty ||
                                classProvider.ownedClasses.isEmpty) ...[
                              Row(
                                children: [
                                  Text(
                                    l10n.dashboardJoinedClassesSection,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                  const Spacer(),
                                  if (classProvider.joinedClasses.isNotEmpty)
                                    TextButton.icon(
                                      onPressed: () => context.push(
                                        AppConstants.joinClassRoute,
                                      ),
                                      icon: const Icon(
                                        Icons.add_link_rounded,
                                        size: 16,
                                      ),
                                      label: Text(
                                        l10n.dashboardJoinCodeBtn,
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              if (classProvider.joinedClasses.isEmpty)
                                _buildEmptyJoinedCard(context)
                              else
                                _buildClassGridOrList(
                                  context,
                                  classProvider.joinedClasses,
                                  isOwner: false,
                                  isDesktop: false,
                                ),
                              const SizedBox(height: 24),
                            ],

                            // 5. Bantuan & Panduan (Buku Panduan LMS)
                            _buildManualBookCard(context),
                            const SizedBox(height: 16),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildDesktopWorkspaceBody(
    BuildContext context,
    ClassProvider classProvider, {
    required bool isStaff,
  }) {
    final l10n = AppLocalizations.of(context);
    final activeClasses = classProvider.availableActiveClasses;
    final hasSelectedOrSingle =
        classProvider.selectedClassId != null || activeClasses.length == 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // KPI Strip 4 Kolom di atas konten utama saat kelas aktif tersedia
        if (activeClasses.isNotEmpty && hasSelectedOrSingle) ...[
          const LearningProgressCard(margin: EdgeInsets.zero),
          const SizedBox(height: 20),
        ],

        // Asymmetric 2-Column Content Layout (8 : 4)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 8,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const HighlightFeaturesGrid(),
                  const SizedBox(height: 24),
                  if (isStaff) ...[
                    Text(
                      l10n.dashboardManagedClassesSection,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 10),
                    if (classProvider.ownedClasses.isEmpty)
                      _buildEmptyOwnedCard(context)
                    else
                      _buildClassGridOrList(
                        context,
                        classProvider.ownedClasses,
                        isOwner: true,
                        isDesktop: true,
                      ),
                    const SizedBox(height: 20),
                  ],
                  if (classProvider.joinedClasses.isNotEmpty ||
                      classProvider.ownedClasses.isEmpty) ...[
                    Row(
                      children: [
                        Text(
                          l10n.dashboardJoinedClassesSection,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const Spacer(),
                        if (classProvider.joinedClasses.isNotEmpty)
                          TextButton.icon(
                            onPressed: () =>
                                context.push(AppConstants.joinClassRoute),
                            icon: const Icon(Icons.add_link_rounded, size: 16),
                            label: Text(
                              l10n.dashboardJoinCodeBtn,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (classProvider.joinedClasses.isEmpty)
                      _buildEmptyJoinedCard(context)
                    else
                      _buildClassGridOrList(
                        context,
                        classProvider.joinedClasses,
                        isOwner: false,
                        isDesktop: true,
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              flex: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const ActiveClassSwitcher(
                    margin: EdgeInsets.only(bottom: 16),
                  ),
                  if (activeClasses.isNotEmpty && hasSelectedOrSingle)
                    const UpcomingDeadlineCard(
                      margin: EdgeInsets.only(bottom: 16),
                    ),
                  _buildManualBookCard(context),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildTopOverviewSection(
    BuildContext context,
    ClassProvider classProvider, {
    required bool isDesktop,
  }) {
    final activeClasses = classProvider.availableActiveClasses;
    final hasSelectedOrSingle =
        classProvider.selectedClassId != null || activeClasses.length == 1;

    if (!isDesktop || activeClasses.isEmpty || !hasSelectedOrSingle) {
      return const Column(
        children: [
          ActiveClassSwitcher(),
          LearningProgressCard(),
          UpcomingDeadlineCard(),
        ],
      );
    }

    return const Padding(
      padding: EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Column(
              children: [
                ActiveClassSwitcher(margin: EdgeInsets.only(bottom: 12)),
                UpcomingDeadlineCard(margin: EdgeInsets.zero),
              ],
            ),
          ),
          SizedBox(width: 16),
          Expanded(
            flex: 7,
            child: LearningProgressCard(margin: EdgeInsets.zero),
          ),
        ],
      ),
    );
  }

  Widget _buildClassGridOrList(
    BuildContext context,
    List<Classroom> classes, {
    required bool isOwner,
    required bool isDesktop,
  }) {
    if (!isDesktop || classes.length <= 1) {
      return Column(
        children: classes
            .map(
              (c) => RepaintBoundary(
                child: _buildClassCard(
                  context,
                  c,
                  isOwner: isOwner,
                  isDesktop: isDesktop,
                ),
              ),
            )
            .toList(),
      );
    }

    final rows = <Widget>[];
    for (var i = 0; i < classes.length; i += 2) {
      final left = classes[i];
      final right = (i + 1 < classes.length) ? classes[i + 1] : null;
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: RepaintBoundary(
                child: _buildClassCard(
                  context,
                  left,
                  isOwner: isOwner,
                  isDesktop: true,
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: right != null
                  ? RepaintBoundary(
                      child: _buildClassCard(
                        context,
                        right,
                        isOwner: isOwner,
                        isDesktop: true,
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      );
    }
    return Column(children: rows);
  }

  Widget _buildClassErrorView(
    BuildContext context,
    ClassProvider classProvider,
  ) {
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
              l10n.dashboardClassLoadFailed,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              classProvider.errorMessage ?? l10n.dashboardClassLoadErrorDesc,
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

  Widget _buildDesktopHeroBanner(
    BuildContext context,
    AuthProvider authProvider,
    ClassProvider classProvider, {
    required bool isStaff,
  }) {
    final l10n = AppLocalizations.of(context);
    final rawName =
        authProvider.appUser?.name.trim() ??
        authProvider.firebaseUser?.displayName?.trim() ??
        '';
    final firstName = rawName.isNotEmpty ? rawName.split(' ').first : '';
    final greetingTitle = firstName.isNotEmpty
        ? l10n.dashboardGreetingWithName(firstName)
        : l10n.dashboardGreetingDefault;
    final subtitleMotivasi = isStaff
        ? l10n.dashboardSubtitleStaff
        : l10n.dashboardSubtitleStudent;

    final activeClasses = classProvider.availableActiveClasses;
    Classroom? activeClass;
    if (activeClasses.isNotEmpty) {
      if (classProvider.selectedClassId != null) {
        try {
          activeClass = activeClasses.firstWhere(
            (c) => c.id == classProvider.selectedClassId,
          );
        } catch (_) {
          activeClass = activeClasses.first;
        }
      } else {
        activeClass = activeClasses.first;
      }
    }

    final roleBadgeColor = isStaff
        ? context.secondaryAccent
        : context.primaryAccent;
    final roleLabel = isStaff
        ? l10n.dashboardTeacherRoleBadge
        : l10n.activeClassRoleStudent;
    final isDark = context.isDarkMode;

    return AppLiquidGlassPanel(
      borderRadius: AppTheme.radiusGlass,
      enableGlow: true,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: roleBadgeColor.withAlpha(isDark ? 38 : 22),
                        borderRadius:
                            BorderRadius.circular(AppTheme.radiusPill),
                        border: Border.all(
                          color: roleBadgeColor.withAlpha(isDark ? 95 : 70),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isStaff
                                ? Icons.workspace_premium_rounded
                                : Icons.auto_awesome_rounded,
                            size: 13,
                            color: roleBadgeColor,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            roleLabel,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: roleBadgeColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (activeClass != null)
                      InkWell(
                        onTap: activeClasses.length > 1
                            ? () => ActiveClassSwitcher.showPicker(context)
                            : null,
                        borderRadius:
                            BorderRadius.circular(AppTheme.radiusPill),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppTheme.surfaceDark
                                : Colors.white.withValues(alpha: 0.88),
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusPill),
                            border: Border.all(color: context.borderColor),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.school_rounded,
                                size: 13,
                                color: context.primaryAccent,
                              ),
                              const SizedBox(width: 5),
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 260,
                                ),
                                child: Text(
                                  activeClass.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: context.textPrimaryColor,
                                  ),
                                ),
                              ),
                              if (activeClasses.length > 1) ...[
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.unfold_more_rounded,
                                  size: 14,
                                  color: context.primaryAccent,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  greetingTitle,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0,
                    color: context.textPrimaryColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${l10n.dashboardWelcomeTitle} — $subtitleMotivasi',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w400,
                    height: 1.4,
                    color: context.textSecondaryColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 24),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.end,
            children: [
              if (isStaff)
                AppLiquidGlassButton(
                  onPressed: _showCreateClassDialog,
                  icon: Icons.add_business_rounded,
                  label: l10n.dashboardCreateClassBtn,
                  isPrimary: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 13,
                  ),
                ),
              AppLiquidGlassButton(
                onPressed: () => context.push(AppConstants.joinClassRoute),
                icon: Icons.key_rounded,
                label: l10n.meetingJoinClassBtn,
                isPrimary: false,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 13,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGreetingHeader(BuildContext context, AuthProvider authProvider) {
    final l10n = AppLocalizations.of(context);
    final isStaff = RoleGuard.isStaff(authProvider.appUser);
    final rawName =
        authProvider.appUser?.name.trim() ??
        authProvider.firebaseUser?.displayName?.trim() ??
        '';
    final firstName = rawName.isNotEmpty ? rawName.split(' ').first : '';
    final greetingTitle = firstName.isNotEmpty
        ? l10n.dashboardGreetingWithName(firstName)
        : l10n.dashboardGreetingDefault;
    final subtitleMotivasi = isStaff
        ? l10n.dashboardSubtitleStaff
        : l10n.dashboardSubtitleStudent;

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
            style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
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
            Icon(
              Icons.help_outline_rounded,
              color: context.secondaryAccent,
              size: 18,
            ),
            const SizedBox(width: 8),
            Text(
              l10n.dashboardHelpAndGuide,
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Card(
          elevation: 0,
          color: context.solidContentColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusLg),
            side: BorderSide(color: context.borderColor, width: 1),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppTheme.radiusLg),
            onTap: () => context.push('/manual-books?classId=SYSTEM'),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: context.secondaryAccent.withAlpha(
                        context.isDarkMode ? 34 : 22,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.menu_book_rounded,
                      color: context.secondaryAccent,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (isAdmin) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2.5,
                            ),
                            margin: const EdgeInsets.only(bottom: 5),
                            decoration: BoxDecoration(
                              color: context.primaryAccent.withAlpha(
                                context.isDarkMode ? 34 : 20,
                              ),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              l10n.dashboardManualBookAdminBadge,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: context.primaryAccent,
                              ),
                            ),
                          ),
                        ],
                        Text(
                          l10n.dashboardManualBookTitle,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.dashboardManualBookDesc,
                          style: TextStyle(
                            fontSize: 12,
                            color: context.textSecondaryColor,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: context.textSecondaryColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSyncWarningBanner(
    BuildContext context,
    AuthProvider authProvider,
  ) {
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
          const Icon(
            Icons.sync_problem_rounded,
            color: AppTheme.warning,
            size: 24,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.dashboardRoleOutOfSyncTitle,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: AppTheme.warning,
                  ),
                ),
                Text(
                  l10n.dashboardRoleOutOfSyncBody(
                    appUser.claimsRole?.value ?? "USER",
                    appUser.role.value,
                  ),
                  style: TextStyle(
                    fontSize: 11,
                    color: context.textSecondaryColor,
                  ),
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
            child: Text(
              l10n.dashboardRefreshRoleBtn,
              style: const TextStyle(fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClassCard(
    BuildContext context,
    Classroom classroom, {
    required bool isOwner,
    bool isDesktop = false,
  }) {
    final l10n = AppLocalizations.of(context);
    final isPending = classroom.isMembershipPending;

    final cardContent = Padding(
      padding: EdgeInsets.all(isDesktop ? 18 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isPending
                      ? context.warningAccent.withAlpha(
                          context.isDarkMode ? 34 : 25,
                        )
                      : context.primaryAccent.withAlpha(
                          context.isDarkMode ? 32 : 20,
                        ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  isOwner
                      ? Icons.workspace_premium_rounded
                      : (isPending
                            ? Icons.pending_actions_rounded
                            : Icons.school_outlined),
                  color: isPending
                      ? context.warningAccent
                      : context.primaryAccent,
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
                        style: TextStyle(
                          fontSize: 12,
                          color: context.textSecondaryColor,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (isPending)
                _buildPendingBadge(context)
              else
                _buildStatusBadge(context, classroom.status),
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
                          Clipboard.setData(
                            ClipboardData(text: classroom.code),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                l10n.dashboardCodeCopied(classroom.code),
                              ),
                              duration: const Duration(seconds: 1),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: context.backgroundColor,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: context.borderColor),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.key_rounded,
                                size: 12,
                                color: context.primaryAccent,
                              ),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  classroom.code,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 3),
                              Icon(
                                Icons.copy_rounded,
                                size: 12,
                                color: context.textSecondaryColor,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    if (!isPending)
                      FutureBuilder<int>(
                        future: _meetingRepository.getMeetingCount(
                          classroom.id,
                          isStaff: isOwner,
                        ),
                        builder: (context, snapshot) {
                          final count = snapshot.data;
                          if (count == null) return const SizedBox.shrink();
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: context.primaryAccent.withAlpha(
                                context.isDarkMode ? 32 : 15,
                              ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              l10n.dashboardMeetingCount(count),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: context.primaryAccent,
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
                      SnackBar(
                        content: Text(
                          l10n.dashboardClassPendingApprovalWarning,
                        ),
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 0,
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: Text(
                  isPending
                      ? l10n.dashboardClassPendingBtn
                      : (isOwner
                            ? l10n.dashboardManageClassBtn
                            : l10n.dashboardOpenClassBtn),
                  style: const TextStyle(fontSize: 11.5),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (isDesktop) {
      return _DesktopHoverCard(
        accentColor: isPending ? context.warningAccent : context.primaryAccent,
        margin: const EdgeInsets.only(bottom: 14),
        child: cardContent,
      );
    }

    return Card(margin: const EdgeInsets.only(bottom: 12), child: cardContent);
  }

  Widget _buildPendingBadge(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppTheme.warning.withAlpha(25),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.warning.withAlpha(80)),
      ),
      child: Text(
        l10n.dashboardClassPendingStatus,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: AppTheme.warning,
        ),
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
            Icon(
              Icons.add_business_outlined,
              size: 40,
              color: context.textSecondaryColor.withAlpha(128),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.dashboardEmptyOwnedTitle,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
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
            Icon(
              Icons.group_add_outlined,
              size: 40,
              color: context.textSecondaryColor.withAlpha(128),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.dashboardEmptyJoinedTitle,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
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

  Widget _buildStatusBadge(BuildContext context, String status) {
    final isArchived = status.toLowerCase() == 'archived';
    final isPublished =
        status.toLowerCase() == 'published' || status.toLowerCase() == 'active';
    final color = isPublished
        ? context.successAccent
        : (isArchived ? context.textSecondaryColor : context.warningAccent);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(context.isDarkMode ? 34 : 22),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: color.withAlpha(context.isDarkMode ? 80 : 50),
        ),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _DesktopHoverCard extends StatefulWidget {
  final Widget child;
  final Color accentColor;
  final EdgeInsetsGeometry margin;

  const _DesktopHoverCard({
    required this.child,
    required this.accentColor,
    this.margin = EdgeInsets.zero,
  });

  @override
  State<_DesktopHoverCard> createState() => _DesktopHoverCardState();
}

class _DesktopHoverCardState extends State<_DesktopHoverCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.of(context).disableAnimations;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        margin: widget.margin,
        duration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(
          0,
          _isHovered && !disableAnimations ? -3 : 0,
          0,
        ),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _isHovered
                ? widget.accentColor.withAlpha(130)
                : context.borderColor,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F172A).withAlpha(
                context.isDarkMode
                    ? (_isHovered ? 60 : 35)
                    : (_isHovered ? 18 : 10),
              ),
              blurRadius: _isHovered ? 20 : 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: widget.child,
      ),
    );
  }
}
