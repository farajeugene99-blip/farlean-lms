import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/config/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../services/auth_provider.dart';
import '../common/app_logo.dart';
import '../common/google_logo.dart';
import '../widgets/responsive_container.dart';
import 'auth_error_localization.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  String? _inlineErrorMessage;
  bool _isUnregisteredOrInvalid = false;

  @override
  void initState() {
    super.initState();
    _emailController.addListener(_clearInlineError);
    _passwordController.addListener(_clearInlineError);
  }

  void _clearInlineError() {
    if (_inlineErrorMessage != null) {
      setState(() {
        _inlineErrorMessage = null;
        _isUnregisteredOrInvalid = false;
      });
    }
  }

  @override
  void dispose() {
    _emailController.removeListener(_clearInlineError);
    _passwordController.removeListener(_clearInlineError);
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    ScaffoldMessenger.of(context).clearSnackBars();
    setState(() {
      _inlineErrorMessage = null;
      _isUnregisteredOrInvalid = false;
    });

    if (!_formKey.currentState!.validate()) return;

    final authProvider = context.read<AuthProvider>();
    final success = await authProvider.signIn(
      email: _emailController.text,
      password: _passwordController.text,
    );

    if (!mounted) return;

    if (!success && authProvider.errorMessage != null) {
      final l10n = AppLocalizations.of(context);
      final isUnreg = authProvider.authErrorCode == 'user-not-found' ||
          authProvider.authErrorCode == 'invalid-credential';

      String msg;
      if (authProvider.authErrorCode == 'invalid-credential') {
        msg = 'Email belum terdaftar atau kata sandi salah.';
      } else if (authProvider.authErrorCode == 'user-not-found') {
        msg = l10n.authErrUserNotFound;
      } else {
        msg = AuthErrorLocalization.fromCode(
          l10n,
          authProvider.authErrorCode,
          fallbackMessage: authProvider.errorMessage,
        );
      }

      setState(() {
        _inlineErrorMessage = msg;
        _isUnregisteredOrInvalid = isUnreg;
      });
    }
  }

  Future<void> _submitGoogle() async {
    ScaffoldMessenger.of(context).clearSnackBars();
    setState(() {
      _inlineErrorMessage = null;
      _isUnregisteredOrInvalid = false;
    });

    final authProvider = context.read<AuthProvider>();
    final success = await authProvider.signInWithGoogle();

    if (!mounted) return;

    if (!success && authProvider.errorMessage != null) {
      final l10n = AppLocalizations.of(context);
      final msg = AuthErrorLocalization.fromCode(
        l10n,
        authProvider.authErrorCode,
        fallbackMessage: authProvider.errorMessage,
      );
      setState(() {
        _inlineErrorMessage = msg;
        _isUnregisteredOrInvalid = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final authProvider = context.watch<AuthProvider>();
    final isLoading = authProvider.isLoading;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: ResponsiveContainer(
              maxWidth: 440,
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: kIsWeb ? 32 : 20,
                  vertical: kIsWeb ? 36 : 24,
                ),
                decoration: BoxDecoration(
                  color: context.surfaceColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: context.borderColor),
                  boxShadow: [
                    BoxShadow(
                      color: context.isDarkMode
                          ? Colors.black38
                          : const Color(0x0D0F172A),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Form(
                  key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: AppLogo(size: 56)),
                  const SizedBox(height: 16),
                  Text(
                    l10n.authLoginTitle,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.authLoginSubtitle,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 32),
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    enabled: !isLoading,
                    decoration: InputDecoration(
                      labelText: l10n.authFieldEmail,
                      prefixIcon: const Icon(Icons.email_outlined, size: 20),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return l10n.validEmailRequired;
                      if (!v.contains('@')) return l10n.validEmailFormat;
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    enabled: !isLoading,
                    decoration: InputDecoration(
                      labelText: l10n.authFieldPassword,
                      prefixIcon: const Icon(Icons.lock_outline, size: 20),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 20,
                        ),
                        onPressed: () =>
                            setState(() => _obscurePassword = !_obscurePassword),
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) return l10n.validPasswordRequired;
                      if (v.length < 6) return l10n.validPasswordMin(6);
                      return null;
                    },
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: isLoading
                          ? null
                          : () => context.push(AppConstants.forgotPasswordRoute),
                      child: Text(l10n.authForgotPasswordLink),
                    ),
                  ),
                  if (_inlineErrorMessage != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppTheme.error.withAlpha(20),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.error.withAlpha(80)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Icon(Icons.error_outline_rounded, color: AppTheme.error, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _inlineErrorMessage!,
                                  style: const TextStyle(
                                    color: AppTheme.error,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                if (_isUnregisteredOrInvalid) ...[
                                  const SizedBox(height: 4),
                                  InkWell(
                                    onTap: () => context.push(AppConstants.registerRoute),
                                    child: const Text(
                                      'Daftar di sini',
                                      style: TextStyle(
                                        color: AppTheme.primary,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                        decoration: TextDecoration.underline,
                                      ),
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
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: isLoading ? null : _submit,
                    child: isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(l10n.authBtnLogin),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Expanded(child: Divider()),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          l10n.authOrDivider,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.textSecondaryColor),
                        ),
                      ),
                      const Expanded(child: Divider()),
                    ],
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: isLoading ? null : _submitGoogle,
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: context.borderColor),
                      backgroundColor: context.surfaceColor,
                    ),
                    child: isLoading
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: context.primaryColor,
                            ),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const GoogleLogo(size: 20),
                              const SizedBox(width: 12),
                              Text(
                                l10n.authBtnGoogleSignIn,
                                style: TextStyle(
                                  color: context.textPrimaryColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(l10n.authNoAccount),
                      TextButton(
                        onPressed: isLoading
                            ? null
                            : () => context.push(AppConstants.registerRoute),
                        child: Text(l10n.authBtnRegisterLink),
                      ),
                    ],
                  ),
                  if (kIsWeb) ...[
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton.icon(
                        onPressed: isLoading
                            ? null
                            : () => context.go(AppConstants.landingRoute),
                        icon: const Icon(Icons.arrow_back_rounded, size: 16),
                        label: const Text('Kembali ke Beranda'),
                        style: TextButton.styleFrom(
                          foregroundColor: context.textSecondaryColor,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            ),
            ),
          ),
        ),
      ),
    );
  }
}
