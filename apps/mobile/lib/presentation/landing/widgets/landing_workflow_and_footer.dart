import 'package:flutter/material.dart';
import '../../../core/config/app_constants.dart';
import '../../common/app_logo.dart';
import 'landing_tokens.dart';

/// Strip "Cara Kerja" (3 Langkah Terstruktur) dalam wujud tahapan
/// **Liquid Glass** terhubung.
class LandingWorkflowSection extends StatelessWidget {
  const LandingWorkflowSection({super.key});

  static const List<({String number, String title, String desc, IconData icon})>
      _steps = [
    (
      number: '01',
      title: 'Buat Kelas & Bagikan Kode',
      desc:
          'Pengajar membuat kelas baru dan membagikan kode undangan agar mahasiswa bergabung dalam hitungan detik.',
      icon: Icons.group_add_rounded,
    ),
    (
      number: '02',
      title: 'Jalankan Materi, QR & Kuis',
      desc:
          'Publikasikan modul, buka sesi Presensi QR real-time, serta jalankan Pretest/Posttest dari bank soal Aiken.',
      icon: Icons.play_lesson_rounded,
    ),
    (
      number: '03',
      title: 'Pantau Progres & Hasil Belajar',
      desc:
          'Evaluasi skor mahasiswa, tingkat kehadiran, dan bantu pemahaman lebih dalam lewat AI Tutor kontekstual.',
      icon: Icons.insights_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 1024;
    final isRow = width >= 900;

    return LandingContainer(
      padding: EdgeInsets.symmetric(
        horizontal: isDesktop
            ? LandingTokens.spaceXxl
            : (width >= 600 ? LandingTokens.spaceXl : LandingTokens.spaceLg),
        vertical: isDesktop
            ? LandingTokens.spaceSection + LandingTokens.spaceLg
            : LandingTokens.spaceSection,
      ),
      child: Column(
        children: [
          const LandingSectionHeader(
            badge: 'Cara Kerja',
            badgeIcon: Icons.route_rounded,
            title: 'Mulai Kelas Terstruktur dalam 3 Langkah',
            subtitle:
                'Tanpa konfigurasi rumit. Dari membuat kelas hingga memantau hasil belajar mahasiswa, semuanya mengalir rapi.',
          ),
          const SizedBox(height: LandingTokens.spaceXxl),
          if (isRow)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (int i = 0; i < _steps.length; i++) ...[
                  Expanded(
                    child: _StepGlassModule(
                      number: _steps[i].number,
                      title: _steps[i].title,
                      description: _steps[i].desc,
                      icon: _steps[i].icon,
                    ),
                  ),
                  if (i < _steps.length - 1)
                    Padding(
                      padding: const EdgeInsets.only(
                        top: LandingTokens.spaceSection,
                        left: LandingTokens.spaceSm,
                        right: LandingTokens.spaceSm,
                      ),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.78),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: LandingTokens.border.withValues(alpha: 0.28),
                          ),
                        ),
                        child: const Icon(
                          Icons.arrow_forward_rounded,
                          size: 16,
                          color: LandingTokens.primaryStrong,
                        ),
                      ),
                    ),
                ],
              ],
            )
          else
            Column(
              children: [
                for (int i = 0; i < _steps.length; i++) ...[
                  _StepGlassModule(
                    number: _steps[i].number,
                    title: _steps[i].title,
                    description: _steps[i].desc,
                    icon: _steps[i].icon,
                  ),
                  if (i < _steps.length - 1)
                    const SizedBox(height: LandingTokens.spaceLg),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _StepGlassModule extends StatelessWidget {
  final String number;
  final String title;
  final String description;
  final IconData icon;

  const _StepGlassModule({
    required this.number,
    required this.title,
    required this.description,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return LandingEntrance(
      child: LiquidGlassSurface(
        interactive: true,
        borderRadius: LandingTokens.radiusGlass,
        padding: const EdgeInsets.all(LandingTokens.spaceXl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: LandingTokens.spaceMd,
                    vertical: LandingTokens.spaceXs,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        LandingTokens.primary,
                        LandingTokens.primaryStrong,
                      ],
                    ),
                    borderRadius:
                        BorderRadius.circular(LandingTokens.radiusPill),
                  ),
                  child: Text(
                    number,
                    style: LandingTokens.style(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                const Spacer(),
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: LandingTokens.solidTint,
                    borderRadius:
                        BorderRadius.circular(LandingTokens.radiusMd),
                    border: Border.all(
                      color: LandingTokens.border.withValues(alpha: 0.20),
                    ),
                  ),
                  child: Icon(
                    icon,
                    size: 20,
                    color: LandingTokens.primaryStrong,
                  ),
                ),
              ],
            ),
            const SizedBox(height: LandingTokens.spaceLg),
            Text(
              title,
              style: LandingTokens.style(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: LandingTokens.text,
              ),
            ),
            const SizedBox(height: LandingTokens.spaceSm),
            Text(
              description,
              style: LandingTokens.style(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: LandingTokens.textSecondary,
                height: 1.52,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom Liquid Glass CTA Lens Banner kontras tinggi + Floating Footer Dock.
class LandingBottomCtaAndFooter extends StatelessWidget {
  final bool isAuthenticated;
  final VoidCallback onRegisterTap;
  final VoidCallback onLoginTap;
  final VoidCallback onDashboardTap;
  final VoidCallback onFeaturesTap;
  final VoidCallback onRolesTap;
  final VoidCallback onWorkflowTap;

  const LandingBottomCtaAndFooter({
    super.key,
    required this.isAuthenticated,
    required this.onRegisterTap,
    required this.onLoginTap,
    required this.onDashboardTap,
    required this.onFeaturesTap,
    required this.onRolesTap,
    required this.onWorkflowTap,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 1024;
    final isWide = width >= 768;

    return LandingContainer(
      padding: EdgeInsets.fromLTRB(
        isDesktop
            ? LandingTokens.spaceXxl
            : (width >= 600 ? LandingTokens.spaceXl : LandingTokens.spaceLg),
        LandingTokens.spaceXl,
        isDesktop
            ? LandingTokens.spaceXxl
            : (width >= 600 ? LandingTokens.spaceXl : LandingTokens.spaceLg),
        LandingTokens.spaceXxl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Deep Sky Liquid Glass Focal CTA Banner
          LandingEntrance(
            child: Container(
              padding: EdgeInsets.all(
                isWide
                    ? LandingTokens.spaceXxl + LandingTokens.spaceSm
                    : LandingTokens.spaceXl,
              ),
              decoration: BoxDecoration(
                borderRadius:
                    BorderRadius.circular(LandingTokens.radiusGlassHero),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  stops: [0.0, 0.52, 1.0],
                  colors: [
                    LandingTokens.primaryStrong,
                    Color(0xFF0C4A6E),
                    LandingTokens.text,
                  ],
                ),
                border: Border.all(
                  color: LandingTokens.primary.withValues(alpha: 0.65),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: LandingTokens.primary.withValues(alpha: 0.28),
                    blurRadius: 30,
                    spreadRadius: -4,
                    offset: const Offset(0, 14),
                  ),
                  BoxShadow(
                    color: LandingTokens.text.withValues(alpha: 0.18),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: isWide
                  ? Row(
                      children: [
                        const Expanded(child: _CtaBannerCopy()),
                        const SizedBox(width: LandingTokens.spaceXxl),
                        _CtaBannerActions(
                          isAuthenticated: isAuthenticated,
                          onRegisterTap: onRegisterTap,
                          onLoginTap: onLoginTap,
                          onDashboardTap: onDashboardTap,
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _CtaBannerCopy(),
                        const SizedBox(height: LandingTokens.spaceXl),
                        _CtaBannerActions(
                          isAuthenticated: isAuthenticated,
                          onRegisterTap: onRegisterTap,
                          onLoginTap: onLoginTap,
                          onDashboardTap: onDashboardTap,
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: LandingTokens.spaceXxl),

          // Floating Liquid Glass Footer Dock
          LiquidGlassSurface(
            borderRadius: LandingTokens.radiusGlass,
            highContrast: true,
            padding: const EdgeInsets.symmetric(
              horizontal: LandingTokens.spaceXl,
              vertical: LandingTokens.spaceXl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                isWide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const _FooterBrand(),
                          const Spacer(),
                          _FooterLinks(
                            isAuthenticated: isAuthenticated,
                            onFeaturesTap: onFeaturesTap,
                            onRolesTap: onRolesTap,
                            onWorkflowTap: onWorkflowTap,
                            onLoginTap: onLoginTap,
                            onRegisterTap: onRegisterTap,
                            onDashboardTap: onDashboardTap,
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _FooterBrand(),
                          const SizedBox(height: LandingTokens.spaceLg),
                          _FooterLinks(
                            isAuthenticated: isAuthenticated,
                            onFeaturesTap: onFeaturesTap,
                            onRolesTap: onRolesTap,
                            onWorkflowTap: onWorkflowTap,
                            onLoginTap: onLoginTap,
                            onRegisterTap: onRegisterTap,
                            onDashboardTap: onDashboardTap,
                          ),
                        ],
                      ),
                const SizedBox(height: LandingTokens.spaceLg),
                Divider(
                  color: LandingTokens.border.withValues(alpha: 0.18),
                  height: 1,
                ),
                const SizedBox(height: LandingTokens.spaceLg),
                Text(
                  '© 2026 Farlean LMS. Platform Manajemen Pembelajaran Terpadu.',
                  style: LandingTokens.style(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: LandingTokens.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CtaBannerCopy extends StatelessWidget {
  const _CtaBannerCopy();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Siap Memodernisasi Pengalaman Kelas Anda?',
          style: LandingTokens.style(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            height: 1.2,
          ),
        ),
        const SizedBox(height: LandingTokens.spaceSm),
        Text(
          'Buat akun gratis sekarang dan mulai kelola materi, presensi QR, asesmen Aiken, serta AI Tutor dalam satu workspace.',
          style: LandingTokens.style(
            fontSize: 15,
            fontWeight: FontWeight.w400,
            color: LandingTokens.surface,
            height: 1.5,
          ),
        ),
      ],
    );
  }
}

class _CtaBannerActions extends StatelessWidget {
  final bool isAuthenticated;
  final VoidCallback onRegisterTap;
  final VoidCallback onLoginTap;
  final VoidCallback onDashboardTap;

  const _CtaBannerActions({
    required this.isAuthenticated,
    required this.onRegisterTap,
    required this.onLoginTap,
    required this.onDashboardTap,
  });

  @override
  Widget build(BuildContext context) {
    if (isAuthenticated) {
      return _BrightGlassCtaCapsule(
        label: 'Buka Dashboard',
        icon: Icons.dashboard_rounded,
        onPressed: onDashboardTap,
      );
    }

    return Wrap(
      spacing: LandingTokens.spaceMd,
      runSpacing: LandingTokens.spaceMd,
      children: [
        _BrightGlassCtaCapsule(
          label: 'Mulai Gratis',
          onPressed: onRegisterTap,
        ),
        OutlinedButton(
          onPressed: onLoginTap,
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            backgroundColor: Colors.white.withValues(alpha: 0.10),
            minimumSize: const Size(0, 46),
            side: BorderSide(color: LandingTokens.primarySoft.withValues(alpha: 0.72)),
            padding: const EdgeInsets.symmetric(
              horizontal: LandingTokens.spaceXl,
              vertical: 14,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(LandingTokens.radiusPill),
            ),
            textStyle: LandingTokens.style(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          child: const Text('Masuk'),
        ),
      ],
    );
  }
}

class _BrightGlassCtaCapsule extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback onPressed;

  const _BrightGlassCtaCapsule({
    required this.label,
    required this.onPressed,
    this.icon,
  });

  @override
  State<_BrightGlassCtaCapsule> createState() => _BrightGlassCtaCapsuleState();
}

class _BrightGlassCtaCapsuleState extends State<_BrightGlassCtaCapsule> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.of(context).disableAnimations;

    return FocusableActionDetector(
      mouseCursor: SystemMouseCursors.click,
      onShowFocusHighlight: (v) => setState(() => _focused = v),
      onShowHoverHighlight: (v) => setState(() => _hovered = v),
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onPressed();
            return null;
          },
        ),
      },
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: disableAnimations
              ? Duration.zero
              : LandingTokens.motionFast,
          transform: Matrix4.translationValues(
            0,
            (!disableAnimations && _hovered) ? -2.0 : 0.0,
            0,
          ),
          constraints: const BoxConstraints(minHeight: 46),
          padding: const EdgeInsets.symmetric(
            horizontal: LandingTokens.spaceXl,
            vertical: 14,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(LandingTokens.radiusPill),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: _hovered
                  ? const [Colors.white, LandingTokens.surface]
                  : const [LandingTokens.skyLightest, LandingTokens.primarySoft],
            ),
            border: Border.all(
              color: _focused ? LandingTokens.primary : Colors.white,
              width: _focused ? 2.2 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: LandingTokens.primary.withValues(
                  alpha: _hovered ? 0.42 : 0.25,
                ),
                blurRadius: 18,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.icon != null) ...[
                Icon(widget.icon, size: 18, color: LandingTokens.text),
                const SizedBox(width: LandingTokens.spaceSm),
              ],
              Text(
                widget.label,
                style: LandingTokens.style(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: LandingTokens.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FooterBrand extends StatelessWidget {
  const _FooterBrand();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AppLogo(size: 30, isCompact: true),
        const SizedBox(width: LandingTokens.spaceMd),
        Text(
          AppConstants.appName,
          style: LandingTokens.style(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: LandingTokens.text,
          ),
        ),
      ],
    );
  }
}

class _FooterLinks extends StatelessWidget {
  final bool isAuthenticated;
  final VoidCallback onFeaturesTap;
  final VoidCallback onRolesTap;
  final VoidCallback onWorkflowTap;
  final VoidCallback onLoginTap;
  final VoidCallback onRegisterTap;
  final VoidCallback onDashboardTap;

  const _FooterLinks({
    required this.isAuthenticated,
    required this.onFeaturesTap,
    required this.onRolesTap,
    required this.onWorkflowTap,
    required this.onLoginTap,
    required this.onRegisterTap,
    required this.onDashboardTap,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: LandingTokens.spaceSm,
      runSpacing: LandingTokens.spaceXs,
      children: [
        _FooterLinkButton(label: 'Fitur', onTap: onFeaturesTap),
        _FooterLinkButton(
          label: 'Pengajar & Mahasiswa',
          onTap: onRolesTap,
        ),
        _FooterLinkButton(label: 'Alur Kerja', onTap: onWorkflowTap),
        if (isAuthenticated)
          _FooterLinkButton(label: 'Dashboard', onTap: onDashboardTap)
        else ...[
          _FooterLinkButton(label: 'Masuk', onTap: onLoginTap),
          _FooterLinkButton(label: 'Daftar', onTap: onRegisterTap),
        ],
      ],
    );
  }
}

class _FooterLinkButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _FooterLinkButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: LandingTokens.textSecondary,
        padding: const EdgeInsets.symmetric(
          horizontal: LandingTokens.spaceMd,
          vertical: LandingTokens.spaceSm,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LandingTokens.radiusPill),
        ),
        textStyle: LandingTokens.style(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: LandingTokens.textSecondary,
        ),
      ),
      child: Text(label),
    );
  }
}
