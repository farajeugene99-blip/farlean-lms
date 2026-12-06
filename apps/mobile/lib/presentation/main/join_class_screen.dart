import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/app_user.dart';
import '../../services/class_provider.dart';
import '../../services/join_class_service.dart';
import '../../services/auth_provider.dart';
import '../widgets/app_liquid_glass.dart';
import '../widgets/desktop_subpage_header.dart';
import '../widgets/responsive_container.dart';

class JoinClassScreen extends StatefulWidget {
  final JoinClassService? joinClassService;

  const JoinClassScreen({super.key, this.joinClassService});

  @override
  State<JoinClassScreen> createState() => _JoinClassScreenState();
}

class _JoinClassScreenState extends State<JoinClassScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  late final JoinClassService _joinClassService;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _joinClassService = widget.joinClassService ?? JoinClassService();
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _isLoading) return;

    setState(() => _isLoading = true);

    try {
      final result = await _joinClassService.joinClass(_codeController.text);

      if (!mounted) return;
      setState(() => _isLoading = false);

      await _showResultDialog(result);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.error),
      );
    }
  }

  Future<void> _showResultDialog(JoinClassResult result) async {
    final l10n = AppLocalizations.of(context);
    final isActive = result.isActive;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(
              isActive ? Icons.check_circle_rounded : Icons.pending_rounded,
              color: isActive ? AppTheme.success : AppTheme.warning,
            ),
            const SizedBox(width: 8),
            Text(
              isActive
                  ? l10n.joinClassSuccessTitle
                  : l10n.joinClassPendingTitle,
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              result.className,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(result.message),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: (isActive ? AppTheme.success : AppTheme.warning)
                    .withAlpha(25),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                l10n.joinClassStatusPrefix(result.status.value.toUpperCase()),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isActive ? AppTheme.success : AppTheme.warning,
                ),
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              if (result.classId.isNotEmpty) {
                final classProvider = context.read<ClassProvider>();
                try {
                  await classProvider.loadClasses();
                  if (isActive) {
                    await classProvider.selectClass(result.classId);
                    if (mounted) {
                      context.go(
                        '${AppConstants.materiRoute}?classId=${result.classId}',
                      );
                    }
                  } else {
                    if (mounted) {
                      context.go(AppConstants.dashboardRoute);
                    }
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(l10n.joinClassSyncFailed(e.toString())),
                        backgroundColor: AppTheme.error,
                      ),
                    );
                    context.go(AppConstants.dashboardRoute);
                  }
                }
              } else {
                Navigator.pop(context);
              }
            },
            child: Text(
              isActive ? l10n.joinClassOpenBtn : l10n.joinClassBackHomeBtn,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDesktop = ResponsiveContainer.isDesktop(context);
    final authProvider = context.watch<AuthProvider>();
    final accountType = authProvider.appUser?.accountType;

    return Scaffold(
      appBar: isDesktop ? null : AppBar(title: Text(l10n.joinClassAppBarTitle)),
      backgroundColor: isDesktop ? context.backgroundColor : null,
      body: isDesktop
          ? AppAtmosphericSkyBackdrop(
              child: ResponsiveContainer.content(
                child: Column(
                  children: [
                    DesktopSubpageHeader(title: l10n.joinClassAppBarTitle),
                    const SizedBox(height: 28),
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: _buildJoinForm(
                          context,
                          l10n,
                          isDesktop: true,
                          accountStatus:
                              !authProvider.isAuthenticated ||
                                  accountType == null ||
                                  accountType == AccountType.umum
                              ? 'Akun umum'
                              : (accountType == AccountType.dosen
                                    ? 'Akun Dosen'
                                    : 'Akun Mahasiswa'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: _buildJoinForm(context, l10n, isDesktop: false),
              ),
            ),
    );
  }

  Widget _buildJoinForm(
    BuildContext context,
    AppLocalizations l10n, {
    required bool isDesktop,
    String? accountStatus,
  }) {
    final form = Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isDesktop) ...[
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: context.primaryAccent.withAlpha(20),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.key_rounded, color: context.primaryAccent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.joinClassHeading,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              l10n.joinClassDescription,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: context.textSecondaryColor),
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: context.tintedSurfaceColor,
                border: Border.all(color: context.borderColor),
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.verified_user_outlined,
                    size: 17,
                    color: context.primaryAccent,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    accountStatus ?? '',
                    style: TextStyle(
                      color: context.primaryAccent,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: isDesktop ? 20 : 24),
          ] else ...[
            Text(
              l10n.joinClassHeading,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.joinClassDescription,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
          ],
          TextFormField(
            controller: _codeController,
            textCapitalization: TextCapitalization.characters,
            enabled: !_isLoading,
            decoration: InputDecoration(
              labelText: l10n.joinClassCodeLabel,
              prefixIcon: const Icon(Icons.pin_outlined, size: 20),
            ),
            validator: JoinClassService.validateCodeFormat,
          ),
          const SizedBox(height: 20),
          if (isDesktop)
            Align(
              alignment: Alignment.centerRight,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 152),
                child: _buildSubmitButton(l10n, isDesktop: true),
              ),
            )
          else
            _buildSubmitButton(l10n),
        ],
      ),
    );

    if (!isDesktop) return form;
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: context.solidContentColor,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(
          color: context.strongBorderColor.withValues(alpha: 0.42),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: context.isDarkMode
                ? Colors.black.withValues(alpha: 0.28)
                : AppTheme.textPrimary.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: form,
    );
  }

  Widget _buildSubmitButton(AppLocalizations l10n, {bool isDesktop = false}) {
    return ElevatedButton(
      onPressed: _isLoading ? null : _submit,
      style: isDesktop
          ? ElevatedButton.styleFrom(
              backgroundColor: context.primaryAccent,
              foregroundColor: context.isDarkMode ? Colors.black : Colors.white,
            )
          : null,
      child: _isLoading
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : Text(l10n.joinClassSubmitBtn),
    );
  }
}
