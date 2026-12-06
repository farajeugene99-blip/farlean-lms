import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../common/hutao_avatar.dart';
import 'landing_tokens.dart';

/// Split Hero Section bergaya **Liquid Glass + Antigravity Spatial Float**:
/// - Kolom kiri: kapsul badge *Platform Pembelajaran Terpadu*, headline Condensed tajam,
///   CTA utama sebagai objek kaca paling terang di layar, serta kapsul indikator kepercayaan.
/// - Kolom kanan: lensa cair organik (`HeroLiquidLensBackdrop`) di belakang mockup
///   interaktif *Product-in-Action* berlapis dengan jarak antar layer `12–16px`,
///   efek *weightless spatial float*, pergeseran mikro berbasis scroll (`ValueListenableBuilder<double>`),
///   dan micro-tilt responsif terhadap kursor (`MouseRegion`), dibatasi maksimal `±14px`.
class LandingHeroSection extends StatefulWidget {
  final bool isAuthenticated;
  final VoidCallback onPrimaryTap;
  final VoidCallback onSecondaryTap;
  final ValueListenable<double>? scrollOffsetListenable;

  const LandingHeroSection({
    super.key,
    required this.isAuthenticated,
    required this.onPrimaryTap,
    required this.onSecondaryTap,
    this.scrollOffsetListenable,
  });

  @override
  State<LandingHeroSection> createState() => _LandingHeroSectionState();
}

class _LandingHeroSectionState extends State<LandingHeroSection> {
  final ValueNotifier<Offset> _pointerNorm = ValueNotifier<Offset>(Offset.zero);

  @override
  void dispose() {
    _pointerNorm.dispose();
    super.dispose();
  }

  void _handlePointerHover(Offset localPosition, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    if (MediaQuery.of(context).disableAnimations) return;
    final nx = ((localPosition.dx / size.width) * 2.0 - 1.0).clamp(
      -1.0,
      1.0,
    );
    final ny = ((localPosition.dy / size.height) * 2.0 - 1.0).clamp(
      -1.0,
      1.0,
    );
    _pointerNorm.value = Offset(nx, ny);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final width = size.width;
    final isDesktop = width >= 1024;
    final disableAnimations = MediaQuery.of(context).disableAnimations;

    return MouseRegion(
      onHover: isDesktop && !disableAnimations
          ? (event) => _handlePointerHover(event.localPosition, size)
          : null,
      onExit: isDesktop ? (_) => _pointerNorm.value = Offset.zero : null,
      child: LandingContainer(
        padding: EdgeInsets.symmetric(
          horizontal: isDesktop
              ? LandingTokens.spaceXxl
              : (width >= 600 ? LandingTokens.spaceXl : LandingTokens.spaceLg),
          vertical: isDesktop
              ? LandingTokens.spaceSection + LandingTokens.spaceLg
              : LandingTokens.spaceXxl,
        ),
        child: isDesktop
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    flex: 11,
                    child: LandingEntrance(
                      child: _HeroCopyColumn(
                        isAuthenticated: widget.isAuthenticated,
                        onPrimaryTap: widget.onPrimaryTap,
                        onSecondaryTap: widget.onSecondaryTap,
                      ),
                    ),
                  ),
                  const SizedBox(width: LandingTokens.spaceSection),
                  Expanded(
                    flex: 10,
                    child: LandingEntrance(
                      delay: const Duration(milliseconds: 90),
                      child: _SpatialFloatingHeroStage(
                        disableAnimations: disableAnimations,
                        pointerListenable: _pointerNorm,
                        scrollOffsetListenable: widget.scrollOffsetListenable,
                      ),
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LandingEntrance(
                    child: _HeroCopyColumn(
                      isAuthenticated: widget.isAuthenticated,
                      onPrimaryTap: widget.onPrimaryTap,
                      onSecondaryTap: widget.onSecondaryTap,
                    ),
                  ),
                  const SizedBox(height: LandingTokens.spaceXxl),
                  const LandingEntrance(
                    delay: Duration(milliseconds: 90),
                    child: HeroLiquidLensBackdrop(
                      child: _ProductInActionMockup(),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Panggung spasial Lapisan 2 (Desktop): menggabungkan `ValueListenableBuilder<double>` dari
/// offset scroll + interpolasi mulus offset kursor `MouseRegion` untuk menghasilkan
/// *antigravity spatial float* & micro-tilt di dalam `RepaintBoundary` (maksimal `±14px`,
/// 0% beban GPU saat idle).
class _SpatialFloatingHeroStage extends StatelessWidget {
  final bool disableAnimations;
  final ValueListenable<Offset> pointerListenable;
  final ValueListenable<double>? scrollOffsetListenable;

  const _SpatialFloatingHeroStage({
    required this.disableAnimations,
    required this.pointerListenable,
    required this.scrollOffsetListenable,
  });

  @override
  Widget build(BuildContext context) {
    if (disableAnimations) {
      return const HeroLiquidLensBackdrop(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: _FloatingLiveWorkspacePill(),
            ),
            SizedBox(height: LandingTokens.spaceMd),
            _ProductInActionMockup(),
          ],
        ),
      );
    }

    final effectiveScroll =
        scrollOffsetListenable ?? const _ConstantDoubleListenable(0.0);

    return RepaintBoundary(
      child: ValueListenableBuilder<Offset>(
        valueListenable: pointerListenable,
        builder: (context, targetPointer, _) {
          return TweenAnimationBuilder<Offset>(
            tween: Tween<Offset>(end: targetPointer),
            duration: LandingTokens.motionSlow,
            curve: Curves.easeOutCubic,
            builder: (context, pointer, staticMockup) {
              return ValueListenableBuilder<double>(
                valueListenable: effectiveScroll,
                builder: (context, scrollOffset, _) {
                  // Gelombang spasial halus berbasis scroll (weightless float tanpa infinite loop)
                  final scrollWave = math.sin(scrollOffset / 140.0);
                  final scrollCos = math.cos(scrollOffset / 180.0);

                  // Pergeseran mikro lapisan lensa latar (maks ±14px)
                  final lensDx =
                      (-pointer.dx * 7.5 + scrollCos * 2.5).clamp(-14.0, 14.0);
                  final lensDy =
                      (-scrollOffset * 0.055 - pointer.dy * 6.5).clamp(
                        -14.0,
                        14.0,
                      );

                  // Pergeseran mikro & micro-tilt kartu utama Product-in-Action (maks ±14px)
                  final cardDx =
                      (pointer.dx * 8.5 + scrollWave * 2.0).clamp(-14.0, 14.0);
                  final cardDy =
                      (-scrollOffset * 0.035 +
                              pointer.dy * 7.0 +
                              scrollWave * 3.0)
                          .clamp(-14.0, 14.0);

                  final tiltMatrix = Matrix4.identity()
                    ..setEntry(3, 2, 0.001)
                    ..rotateX((-pointer.dy * 0.032).clamp(-0.04, 0.04))
                    ..rotateY((pointer.dx * 0.036).clamp(-0.04, 0.04));

                  // Pergeseran diferensial kapsul status mengambang (maks ±14px)
                  final capsuleDx =
                      (pointer.dx * 11.5 - scrollWave * 2.0).clamp(-14.0, 14.0);
                  final capsuleDy =
                      (-scrollOffset * 0.05 +
                              pointer.dy * 9.0 -
                              scrollWave * 3.5)
                          .clamp(-14.0, 14.0);

                  return HeroLiquidLensBackdrop(
                    spatialOffset: Offset(lensDx, lensDy),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Kapsul status spasial mengambang di atas mockup (jarak 12px)
                        Align(
                          alignment: Alignment.centerRight,
                          child: RepaintBoundary(
                            child: Transform.translate(
                              offset: Offset(capsuleDx, capsuleDy),
                              child: const _FloatingLiveWorkspacePill(),
                            ),
                          ),
                        ),
                        const SizedBox(height: LandingTokens.spaceMd),
                        RepaintBoundary(
                          child: Transform.translate(
                            offset: Offset(cardDx, cardDy),
                            child: Transform(
                              alignment: Alignment.center,
                              transform: tiltMatrix,
                              child: staticMockup,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
            child: const _ProductInActionMockup(),
          );
        },
      ),
    );
  }
}

class _ConstantDoubleListenable extends ValueListenable<double> {
  final double _value;
  const _ConstantDoubleListenable(this._value);

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}

  @override
  double get value => _value;
}

class _FloatingLiveWorkspacePill extends StatelessWidget {
  const _FloatingLiveWorkspacePill();

  @override
  Widget build(BuildContext context) {
    return LiquidGlassSurface(
      borderRadius: LandingTokens.radiusPill,
      highContrast: true,
      enableGlow: true,
      padding: const EdgeInsets.symmetric(
        horizontal: LandingTokens.spaceLg,
        vertical: LandingTokens.spaceSm,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: LandingTokens.success,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: LandingTokens.spaceSm),
          Text(
            'Sinkronisasi Kelas Real-Time • Sesi Aktif',
            style: LandingTokens.style(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: LandingTokens.text,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroCopyColumn extends StatelessWidget {
  final bool isAuthenticated;
  final VoidCallback onPrimaryTap;
  final VoidCallback onSecondaryTap;

  const _HeroCopyColumn({
    required this.isAuthenticated,
    required this.onPrimaryTap,
    required this.onSecondaryTap,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isMobile = width < 640;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Kapsul badge Platform Pembelajaran Terpadu
        LiquidGlassSurface(
          borderRadius: LandingTokens.radiusPill,
          highContrast: true,
          padding: const EdgeInsets.symmetric(
            horizontal: LandingTokens.spaceLg,
            vertical: LandingTokens.spaceSm,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                size: 15,
                color: LandingTokens.primaryStrong,
              ),
              const SizedBox(width: LandingTokens.spaceSm),
              Text(
                'Platform Pembelajaran Terpadu',
                style: LandingTokens.style(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: LandingTokens.primaryStrong,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: LandingTokens.spaceXl),
        Text(
          'Kelola Kelas, Presensi QR, dan Evaluasi AI dalam Satu Workspace',
          style: LandingTokens.style(
            fontSize: isMobile ? 34 : 48,
            fontWeight: FontWeight.w700,
            color: LandingTokens.text,
            height: 1.12,
          ),
        ),
        const SizedBox(height: LandingTokens.spaceLg),
        Text(
          'Rancang pertemuan, verifikasi kehadiran secara real-time, impor bank soal format Aiken, dan dampingi mahasiswa dengan AI Tutor berbasis materi kelas.',
          style: LandingTokens.style(
            fontSize: isMobile ? 16 : 18,
            fontWeight: FontWeight.w400,
            color: LandingTokens.textSecondary,
            height: 1.52,
          ),
        ),
        const SizedBox(height: LandingTokens.spaceXxl),
        Wrap(
          spacing: LandingTokens.spaceMd,
          runSpacing: LandingTokens.spaceMd,
          children: [
            LiquidGlassPrimaryButton(
              onPressed: onPrimaryTap,
              icon: isAuthenticated
                  ? Icons.dashboard_rounded
                  : Icons.rocket_launch_rounded,
              label: isAuthenticated ? 'Buka Dashboard' : 'Mulai Gratis',
              fontSize: 15.5,
              padding: const EdgeInsets.symmetric(
                horizontal: LandingTokens.spaceXl,
                vertical: LandingTokens.spaceLg,
              ),
            ),
            LiquidGlassSecondaryButton(
              onPressed: onSecondaryTap,
              icon: Icons.play_circle_outline_rounded,
              label: 'Lihat Cara Kerja',
              fontSize: 15.5,
              padding: const EdgeInsets.symmetric(
                horizontal: LandingTokens.spaceXl,
                vertical: LandingTokens.spaceLg,
              ),
            ),
          ],
        ),
        const SizedBox(height: LandingTokens.spaceXl),
        const Wrap(
          spacing: LandingTokens.spaceMd,
          runSpacing: LandingTokens.spaceSm,
          children: [
            _TrustPillIndicator(label: 'Import Soal Aiken Instan'),
            _TrustPillIndicator(label: 'Presensi QR & Kode Sesi'),
            _TrustPillIndicator(label: 'AI Tutor Kontekstual'),
          ],
        ),
      ],
    );
  }
}

class _TrustPillIndicator extends StatelessWidget {
  final String label;

  const _TrustPillIndicator({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: LandingTokens.spaceMd,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(LandingTokens.radiusPill),
        border: Border.all(
          color: LandingTokens.border.withValues(alpha: 0.22),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: const BoxDecoration(
              color: LandingTokens.successSoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              size: 12,
              color: LandingTokens.successStrong,
            ),
          ),
          const SizedBox(width: LandingTokens.spaceSm),
          Text(
            label,
            style: LandingTokens.style(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: LandingTokens.text,
            ),
          ),
        ],
      ),
    );
  }
}

/// Mockup native interaktif berlapis yang menampilkan antarmuka nyata Farlean LMS:
/// ringkasan kelas aktif, status badge Presensi QR, skor Pretest/Posttest,
/// serta pratinjau chat AI Tutor (`HutaoAvatar`) dengan jarak antar layer `12–16px`.
class _ProductInActionMockup extends StatefulWidget {
  const _ProductInActionMockup();

  @override
  State<_ProductInActionMockup> createState() => _ProductInActionMockupState();
}

class _ProductInActionMockupState extends State<_ProductInActionMockup> {
  int _selectedPreviewTab = 0; // 0: Ringkasan & Skor, 1: AI Tutor Kelas

  @override
  Widget build(BuildContext context) {
    return LiquidGlassSurface(
      borderRadius: LandingTokens.radiusGlassHero,
      padding: const EdgeInsets.all(LandingTokens.spaceLg),
      interactive: true,
      enableGlow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Window Chrome + Kapsul URL
          Row(
            children: [
              _WindowDot(color: LandingTokens.danger.withValues(alpha: 0.78)),
              const SizedBox(width: 6),
              _WindowDot(color: LandingTokens.warning.withValues(alpha: 0.82)),
              const SizedBox(width: 6),
              _WindowDot(color: LandingTokens.success.withValues(alpha: 0.82)),
              const SizedBox(width: LandingTokens.spaceMd),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: LandingTokens.spaceMd,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: LandingTokens.solidTint,
                    borderRadius:
                        BorderRadius.circular(LandingTokens.radiusPill),
                    border: Border.all(
                      color: LandingTokens.border.withValues(alpha: 0.22),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.lock_outline_rounded,
                        size: 12,
                        color: LandingTokens.primaryStrong,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'app.farlean.id/classes/algo-101',
                          overflow: TextOverflow.ellipsis,
                          style: LandingTokens.monoStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: LandingTokens.primaryStrong,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: LandingTokens.spaceMd),

          // Kartu Ringkasan Kelas Utama (Permukaan solid-tinted kontras tinggi)
          Container(
            padding: const EdgeInsets.all(LandingTokens.spaceLg),
            decoration: BoxDecoration(
              color: LandingTokens.solidTint,
              borderRadius: BorderRadius.circular(LandingTokens.radiusLg),
              border: Border.all(
                color: LandingTokens.border.withValues(alpha: 0.22),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: LandingTokens.primarySoft,
                        borderRadius:
                            BorderRadius.circular(LandingTokens.radiusMd),
                      ),
                      child: const Icon(
                        Icons.class_rounded,
                        size: 20,
                        color: LandingTokens.primaryStrong,
                      ),
                    ),
                    const SizedBox(width: LandingTokens.spaceMd),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Algoritma & Struktur Data',
                            style: LandingTokens.style(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: LandingTokens.text,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Pertemuan 04 • Tree & Graph Traversal',
                            style: LandingTokens.style(
                              fontSize: 13,
                              fontWeight: FontWeight.w400,
                              color: LandingTokens.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: LandingTokens.successSoft,
                        borderRadius:
                            BorderRadius.circular(LandingTokens.radiusPill),
                        border: Border.all(
                          color: LandingTokens.success.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.qr_code_2_rounded,
                            size: 13,
                            color: LandingTokens.successStrong,
                          ),
                          const SizedBox(width: LandingTokens.spaceXs),
                          Text(
                            'QR Aktif',
                            style: LandingTokens.style(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: LandingTokens.successStrong,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: LandingTokens.spaceMd),

                // Kapsul Switcher Pratinjau di dalam Mockup
                Container(
                  padding: const EdgeInsets.all(LandingTokens.spaceXs),
                  decoration: BoxDecoration(
                    color: LandingTokens.surface,
                    borderRadius:
                        BorderRadius.circular(LandingTokens.radiusPill),
                    border: Border.all(
                      color: LandingTokens.border.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _MockupTabButton(
                          label: 'Ringkasan & Skor',
                          selected: _selectedPreviewTab == 0,
                          onTap: () => setState(() => _selectedPreviewTab = 0),
                        ),
                      ),
                      Expanded(
                        child: _MockupTabButton(
                          label: 'AI Tutor Kelas',
                          selected: _selectedPreviewTab == 1,
                          onTap: () => setState(() => _selectedPreviewTab = 1),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Jarak antar layer 12px sesuai aturan Liquid Glass
          const SizedBox(height: LandingTokens.spaceMd),

          // Panel Bawah Dinamis
          if (_selectedPreviewTab == 0) ...[
            const Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    label: 'Presensi QR',
                    value: '38 / 40',
                    badge: '95% Hadir',
                    badgeColor: LandingTokens.successStrong,
                    badgeBg: LandingTokens.successSoft,
                    icon: Icons.verified_user_rounded,
                  ),
                ),
                SizedBox(width: LandingTokens.spaceMd),
                Expanded(
                  child: _MetricTile(
                    label: 'Pretest -> Posttest',
                    value: '64 -> 89',
                    badge: '+25 Poin',
                    badgeColor: LandingTokens.primaryStrong,
                    badgeBg: LandingTokens.primarySoft,
                    icon: Icons.trending_up_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(height: LandingTokens.spaceMd),
            const _AiChatPreviewCard(),
          ] else ...[
            const _AiChatPreviewCard(expanded: true),
          ],
        ],
      ),
    );
  }
}

class _WindowDot extends StatelessWidget {
  final Color color;

  const _WindowDot({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _MockupTabButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _MockupTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(LandingTokens.radiusPill),
      child: AnimatedContainer(
        duration: MediaQuery.of(context).disableAnimations
            ? Duration.zero
            : LandingTokens.motionFast,
        padding: const EdgeInsets.symmetric(vertical: LandingTokens.spaceSm),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  colors: [LandingTokens.primary, LandingTokens.primaryStrong],
                )
              : null,
          color: selected ? null : Colors.transparent,
          borderRadius: BorderRadius.circular(LandingTokens.radiusPill),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: LandingTokens.primary.withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: LandingTokens.style(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? Colors.white : LandingTokens.primaryStrong,
          ),
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final String badge;
  final Color badgeColor;
  final Color badgeBg;
  final IconData icon;

  const _MetricTile({
    required this.label,
    required this.value,
    required this.badge,
    required this.badgeColor,
    required this.badgeBg,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(LandingTokens.spaceLg),
      decoration: BoxDecoration(
        color: LandingTokens.solidTint,
        borderRadius: BorderRadius.circular(LandingTokens.radiusLg),
        border: Border.all(
          color: LandingTokens.border.withValues(alpha: 0.20),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: LandingTokens.primaryStrong),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: LandingTokens.style(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: LandingTokens.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: LandingTokens.spaceSm),
          Text(
            value,
            style: LandingTokens.style(
              fontSize: 21,
              fontWeight: FontWeight.w700,
              color: LandingTokens.text,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: LandingTokens.spaceSm,
              vertical: 3,
            ),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(LandingTokens.radiusPill),
            ),
            child: Text(
              badge,
              style: LandingTokens.style(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: badgeColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AiChatPreviewCard extends StatelessWidget {
  final bool expanded;

  const _AiChatPreviewCard({this.expanded = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(LandingTokens.spaceLg),
      decoration: BoxDecoration(
        color: LandingTokens.solidTint,
        borderRadius: BorderRadius.circular(LandingTokens.radiusLg),
        border: Border.all(
          color: LandingTokens.border.withValues(alpha: 0.22),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const HutaoAvatar(size: 26),
              const SizedBox(width: LandingTokens.spaceSm),
              Expanded(
                child: Text(
                  'AI Tutor • Konteks Pertemuan 04',
                  overflow: TextOverflow.ellipsis,
                  style: LandingTokens.style(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: LandingTokens.text,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: LandingTokens.spaceMd),
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: LandingTokens.spaceMd,
                vertical: LandingTokens.spaceSm,
              ),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [LandingTokens.primary, LandingTokens.primaryStrong],
                ),
                borderRadius: BorderRadius.circular(LandingTokens.radiusMd),
              ),
              child: Text(
                'Kapan sebaiknya pakai BFS dibanding DFS?',
                style: LandingTokens.style(
                  fontSize: 12.5,
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
          const SizedBox(height: LandingTokens.spaceSm),
          Container(
            padding: const EdgeInsets.all(LandingTokens.spaceMd),
            decoration: BoxDecoration(
              color: LandingTokens.surface,
              borderRadius: BorderRadius.circular(LandingTokens.radiusMd),
              border: Border.all(
                color: LandingTokens.border.withValues(alpha: 0.18),
              ),
            ),
            child: Text(
              expanded
                  ? 'Berdasarkan materi Tree & Graph Pertemuan 04: gunakan BFS saat mencari jalur terpendek pada graph tak berbobot karena mengeksplorasi level demi level. Gunakan DFS untuk eksplorasi mendalam seperti deteksi siklus atau topological sort.'
                  : 'Gunakan BFS untuk jalur terpendek pada graph tak berbobot, dan DFS untuk penelusuran mendalam seperti deteksi siklus.',
              style: LandingTokens.style(
                fontSize: 12.5,
                fontWeight: FontWeight.w400,
                color: LandingTokens.text,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
