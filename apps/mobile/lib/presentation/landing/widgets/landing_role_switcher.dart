import 'package:flutter/material.dart';
import 'landing_tokens.dart';

/// Interactive Role Switcher ("Untuk Pengajar" vs "Untuk Mahasiswa")
/// dengan kapsul refraktif **Liquid Glass** dan panel alur kerja adaptif.
class LandingRoleSwitcherSection extends StatefulWidget {
  final VoidCallback onPrimaryTap;

  const LandingRoleSwitcherSection({
    super.key,
    required this.onPrimaryTap,
  });

  @override
  State<LandingRoleSwitcherSection> createState() =>
      _LandingRoleSwitcherSectionState();
}

class _LandingRoleSwitcherSectionState
    extends State<LandingRoleSwitcherSection> {
  int _selectedRole = 0; // 0: Pengajar, 1: Mahasiswa

  static const List<_RoleFeatureItem> _instructorFeatures = [
    _RoleFeatureItem(
      icon: Icons.add_box_rounded,
      title: 'Buat Kelas & Kode Undangan',
      description:
          'Siapkan ruang kelas baru dalam hitungan detik dan bagikan kode bergabung unik ke mahasiswa.',
    ),
    _RoleFeatureItem(
      icon: Icons.qr_code_scanner_rounded,
      title: 'Sesi Presensi QR & Kode Sesi Manual',
      description:
          'Buka sesi presensi dengan kode QR dinamis berbatas waktu maupun kode sesi manual dan pantau kehadiran langsung.',
    ),
    _RoleFeatureItem(
      icon: Icons.upload_file_rounded,
      title: 'Bulk Import Soal Format Aiken',
      description:
          'Tempel atau unggah ratusan soal pilihan ganda berformat Aiken langsung ke Pretest maupun Posttest.',
    ),
    _RoleFeatureItem(
      icon: Icons.analytics_rounded,
      title: 'Rekap Nilai & Progres Otomatis',
      description:
          'Lihat perbandingan skor Pretest vs Posttest, keaktifan diskusi, dan laporan pertemuan tanpa input manual.',
    ),
  ];

  static const List<_RoleFeatureItem> _studentFeatures = [
    _RoleFeatureItem(
      icon: Icons.login_rounded,
      title: 'Gabung Kelas Cepat dengan Kode',
      description:
          'Masukkan kode undangan dari dosen dan langsung akses seluruh materi, video, serta jadwal pertemuan.',
    ),
    _RoleFeatureItem(
      icon: Icons.qr_code_2_rounded,
      title: 'Scan Presensi QR / Input Kode Sesi',
      description:
          'Catat kehadiran di kelas secara instan lewat pemindaian QR atau input kode sesi dan lihat riwayat presensi Anda.',
    ),
    _RoleFeatureItem(
      icon: Icons.quiz_rounded,
      title: 'Kerjakan Pretest & Posttest Interaktif',
      description:
          'Uji pemahaman sebelum dan sesudah materi dengan umpan balik skor otomatis yang transparan.',
    ),
    _RoleFeatureItem(
      icon: Icons.psychology_rounded,
      title: 'Diskusi Materi Bersama AI Tutor',
      description:
          'Tanyakan konsep yang belum dipahami langsung dari konteks materi kelas kapan saja Anda belajar.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 1024;
    final isInstructor = _selectedRole == 0;
    final features = isInstructor ? _instructorFeatures : _studentFeatures;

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
            badge: 'Dirancang Sesuai Peran',
            badgeIcon: Icons.tune_rounded,
            title:
                'Satu Platform, Pengalaman Optimal untuk Pengajar & Mahasiswa',
            subtitle:
                'Pilih peran untuk melihat bagaimana Farlean LMS menyederhanakan alur mengajar dan belajar harian Anda.',
          ),
          const SizedBox(height: LandingTokens.spaceXl),

          // Kapsul Refraktif Role Switcher
          LiquidGlassSurface(
            borderRadius: LandingTokens.radiusPill,
            highContrast: true,
            enableGlow: true,
            padding: const EdgeInsets.all(LandingTokens.spaceXs),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _RoleCapsuleTab(
                  icon: Icons.school_rounded,
                  label: 'Untuk Pengajar',
                  selected: isInstructor,
                  onTap: () => setState(() => _selectedRole = 0),
                ),
                const SizedBox(width: LandingTokens.spaceXs),
                _RoleCapsuleTab(
                  icon: Icons.person_rounded,
                  label: 'Untuk Mahasiswa',
                  selected: !isInstructor,
                  onTap: () => setState(() => _selectedRole = 1),
                ),
              ],
            ),
          ),
          const SizedBox(height: LandingTokens.spaceXxl),

          // Split: Modul Kaca Peran + Panel Alur Kerja Terpilih
          AnimatedSwitcher(
            duration: MediaQuery.of(context).disableAnimations
                ? Duration.zero
                : LandingTokens.motionNormal,
            child: isDesktop
                ? Row(
                    key: ValueKey(_selectedRole),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 6,
                        child: _RoleFeatureList(features: features),
                      ),
                      const SizedBox(width: LandingTokens.spaceXl),
                      Expanded(
                        flex: 5,
                        child: _RoleWorkflowPreviewCard(
                          isInstructor: isInstructor,
                          onPrimaryTap: widget.onPrimaryTap,
                        ),
                      ),
                    ],
                  )
                : Column(
                    key: ValueKey(_selectedRole),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _RoleFeatureList(features: features),
                      const SizedBox(height: LandingTokens.spaceXl),
                      _RoleWorkflowPreviewCard(
                        isInstructor: isInstructor,
                        onPrimaryTap: widget.onPrimaryTap,
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _RoleCapsuleTab extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _RoleCapsuleTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_RoleCapsuleTab> createState() => _RoleCapsuleTabState();
}

class _RoleCapsuleTabState extends State<_RoleCapsuleTab> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final isNarrow = MediaQuery.sizeOf(context).width < 460;
    final disableAnimations = MediaQuery.of(context).disableAnimations;

    return FocusableActionDetector(
      mouseCursor: SystemMouseCursors.click,
      onShowFocusHighlight: (v) => setState(() => _focused = v),
      onShowHoverHighlight: (v) => setState(() => _hovered = v),
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onTap();
            return null;
          },
        ),
      },
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: disableAnimations
              ? Duration.zero
              : LandingTokens.motionFast,
          constraints: const BoxConstraints(minHeight: 42),
          padding: EdgeInsets.symmetric(
            horizontal:
                isNarrow ? LandingTokens.spaceMd : LandingTokens.spaceXl,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(LandingTokens.radiusPill),
            gradient: widget.selected
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      LandingTokens.primary,
                      LandingTokens.primaryStrong,
                    ],
                  )
                : null,
            color: widget.selected
                ? null
                : (_hovered
                    ? LandingTokens.primarySoft.withValues(alpha: 0.55)
                    : Colors.transparent),
            border: Border.all(
              color: _focused
                  ? LandingTokens.text
                  : (widget.selected
                      ? Colors.white.withValues(alpha: 0.5)
                      : Colors.transparent),
              width: _focused ? 2.0 : 1.0,
            ),
            boxShadow: widget.selected
                ? [
                    BoxShadow(
                      color: LandingTokens.primary.withValues(alpha: 0.28),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                widget.icon,
                size: 16,
                color:
                    widget.selected ? Colors.white : LandingTokens.primaryStrong,
              ),
              const SizedBox(width: LandingTokens.spaceSm),
              Text(
                widget.label,
                style: LandingTokens.style(
                  fontSize: isNarrow ? 13 : 14.5,
                  fontWeight:
                      widget.selected ? FontWeight.w700 : FontWeight.w500,
                  color: widget.selected ? Colors.white : LandingTokens.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleFeatureItem {
  final IconData icon;
  final String title;
  final String description;

  const _RoleFeatureItem({
    required this.icon,
    required this.title,
    required this.description,
  });
}

class _RoleFeatureList extends StatelessWidget {
  final List<_RoleFeatureItem> features;

  const _RoleFeatureList({required this.features});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (int i = 0; i < features.length; i++) ...[
          LiquidGlassSurface(
            interactive: true,
            borderRadius: LandingTokens.radiusGlass,
            padding: const EdgeInsets.all(LandingTokens.spaceXl),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: LandingTokens.solidTint,
                    borderRadius:
                        BorderRadius.circular(LandingTokens.radiusMd),
                    border: Border.all(
                      color: LandingTokens.border.withValues(alpha: 0.22),
                    ),
                  ),
                  child: Icon(
                    features[i].icon,
                    size: 20,
                    color: LandingTokens.primaryStrong,
                  ),
                ),
                const SizedBox(width: LandingTokens.spaceLg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        features[i].title,
                        style: LandingTokens.style(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: LandingTokens.text,
                        ),
                      ),
                      const SizedBox(height: LandingTokens.spaceXs),
                      Text(
                        features[i].description,
                        style: LandingTokens.style(
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                          color: LandingTokens.textSecondary,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (i < features.length - 1)
            const SizedBox(height: LandingTokens.spaceMd),
        ],
      ],
    );
  }
}

class _RoleWorkflowPreviewCard extends StatelessWidget {
  final bool isInstructor;
  final VoidCallback onPrimaryTap;

  const _RoleWorkflowPreviewCard({
    required this.isInstructor,
    required this.onPrimaryTap,
  });

  @override
  Widget build(BuildContext context) {
    final steps = isInstructor
        ? const [
            ('01', 'Buat Kelas & Kode', 'Kode #FRL-204 siap dibagikan'),
            ('02', 'Impor Soal Aiken', '25 soal pretest terunggah otomatis'),
            ('03', 'Buka Presensi QR', 'Validasi kehadiran real-time'),
            ('04', 'Pantau Rekap Nilai', 'Ekspor & evaluasi capaian kelas'),
          ]
        : const [
            (
              '01',
              'Gabung via Kode',
              'Masuk ke kelas Algoritma & Struktur Data',
            ),
            ('02', 'Scan Presensi QR', 'Kehadiran Pertemuan 04 tercatat'),
            ('03', 'Kerjakan Kuis', 'Skor Pretest & Posttest langsung keluar'),
            (
              '04',
              'Tanya AI Tutor',
              'Pahami materi sulit dengan penjelasan terarah',
            ),
          ];

    return LiquidGlassSurface(
      borderRadius: LandingTokens.radiusGlassHero,
      isActive: true,
      enableGlow: true,
      highContrast: true,
      padding: const EdgeInsets.all(LandingTokens.spaceXl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: LandingTokens.spaceMd,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: isInstructor
                      ? LandingTokens.primarySoft
                      : LandingTokens.successSoft,
                  borderRadius: BorderRadius.circular(LandingTokens.radiusPill),
                  border: Border.all(
                    color: isInstructor
                        ? LandingTokens.primary.withValues(alpha: 0.35)
                        : LandingTokens.success.withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  isInstructor
                      ? 'Alur Kerja Pengajar'
                      : 'Alur Belajar Mahasiswa',
                  style: LandingTokens.style(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: isInstructor
                        ? LandingTokens.primaryStrong
                        : LandingTokens.successStrong,
                  ),
                ),
              ),
              const Spacer(),
              const Icon(
                Icons.bolt_rounded,
                size: 19,
                color: LandingTokens.warning,
              ),
            ],
          ),
          const SizedBox(height: LandingTokens.spaceLg),
          Text(
            isInstructor
                ? 'Kelola perkuliahan dari persiapan hingga evaluasi tanpa berpindah aplikasi.'
                : 'Ikuti alur belajar terstruktur dengan akses materi, presensi, dan AI dalam satu tempat.',
            style: LandingTokens.style(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: LandingTokens.text,
              height: 1.38,
            ),
          ),
          const SizedBox(height: LandingTokens.spaceLg),

          // Area daftar langkah di atas permukaan solid-tinted agar kontras maksimal
          Container(
            padding: const EdgeInsets.all(LandingTokens.spaceLg),
            decoration: BoxDecoration(
              color: LandingTokens.solidTint,
              borderRadius: BorderRadius.circular(LandingTokens.radiusLg),
              border: Border.all(
                color: LandingTokens.border.withValues(alpha: 0.20),
              ),
            ),
            child: Column(
              children: [
                for (int i = 0; i < steps.length; i++) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: LandingTokens.primarySoft,
                          borderRadius:
                              BorderRadius.circular(LandingTokens.radiusMd),
                          border: Border.all(
                            color:
                                LandingTokens.border.withValues(alpha: 0.22),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          steps[i].$1,
                          style: LandingTokens.style(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: LandingTokens.primaryStrong,
                          ),
                        ),
                      ),
                      const SizedBox(width: LandingTokens.spaceMd),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              steps[i].$2,
                              style: LandingTokens.style(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: LandingTokens.text,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              steps[i].$3,
                              style: LandingTokens.style(
                                fontSize: 13,
                                fontWeight: FontWeight.w400,
                                color: LandingTokens.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.check_circle_rounded,
                        size: 18,
                        color: LandingTokens.success,
                      ),
                    ],
                  ),
                  if (i < steps.length - 1)
                    const SizedBox(height: LandingTokens.spaceMd),
                ],
              ],
            ),
          ),
          const SizedBox(height: LandingTokens.spaceXl),
          LiquidGlassPrimaryButton(
            onPressed: onPrimaryTap,
            expand: true,
            label: isInstructor
                ? 'Coba Workspace Pengajar'
                : 'Mulai Belajar Sekarang',
          ),
        ],
      ),
    );
  }
}
