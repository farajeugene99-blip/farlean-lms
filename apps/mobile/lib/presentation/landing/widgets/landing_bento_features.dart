import 'package:flutter/material.dart';
import '../../common/hutao_avatar.dart';
import 'landing_tokens.dart';

/// Section 4 Pilar Utama Farlean LMS yang ditransformasikan dari grid Bento datar
/// menjadi **Modul Liquid Glass Berlapis** dengan proporsi spasial asimetris
/// dan dok pratinjau permukaan solid/tinted kontras tinggi (`#082F49`).
class LandingBentoFeaturesSection extends StatelessWidget {
  const LandingBentoFeaturesSection({super.key});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 1024;
    final isTwoCol = width >= 768;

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
            badge: '4 Pilar Utama',
            badgeIcon: Icons.layers_rounded,
            title: 'Semua Kebutuhan Kelas Modern dalam Satu Sistem',
            subtitle:
                'Dibangun khusus untuk alur pembelajaran terstruktur: mulai dari distribusi materi, presensi akurat, asesmen cepat, hingga pendampingan AI.',
          ),
          const SizedBox(height: LandingTokens.spaceXxl),
          if (isTwoCol) ...[
            // Baris 1: Proporsi asimetris (11 : 9) agar terasa sebagai panel kaca adaptif, bukan kotak seragam
            const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 11, child: _ClassManagementModule()),
                SizedBox(width: LandingTokens.spaceLg),
                Expanded(flex: 9, child: _QrAttendanceModule()),
              ],
            ),
            const SizedBox(height: LandingTokens.spaceLg),
            // Baris 2: Proporsi terbalik (9 : 11) memberi ritme optik seimbang
            const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 9, child: _AikenAssessmentModule()),
                SizedBox(width: LandingTokens.spaceLg),
                Expanded(flex: 11, child: _AiTutorModule()),
              ],
            ),
          ] else ...[
            const _ClassManagementModule(),
            const SizedBox(height: LandingTokens.spaceLg),
            const _QrAttendanceModule(),
            const SizedBox(height: LandingTokens.spaceLg),
            const _AikenAssessmentModule(),
            const SizedBox(height: LandingTokens.spaceLg),
            const _AiTutorModule(),
          ],
        ],
      ),
    );
  }
}

class _LiquidFeatureModuleShell extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String pillarTag;
  final String title;
  final String description;
  final Widget microPreview;
  final bool highlightGlow;

  const _LiquidFeatureModuleShell({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.pillarTag,
    required this.title,
    required this.description,
    required this.microPreview,
    this.highlightGlow = false,
  });

  @override
  Widget build(BuildContext context) {
    return LandingEntrance(
      child: LiquidGlassSurface(
        interactive: true,
        enableGlow: highlightGlow,
        borderRadius: LandingTokens.radiusGlass,
        padding: const EdgeInsets.all(LandingTokens.spaceXl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius:
                        BorderRadius.circular(LandingTokens.radiusMd),
                    border: Border.all(
                      color: iconColor.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Icon(icon, size: 22, color: iconColor),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: LandingTokens.spaceMd,
                    vertical: LandingTokens.spaceXs,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.78),
                    borderRadius:
                        BorderRadius.circular(LandingTokens.radiusPill),
                    border: Border.all(
                      color: LandingTokens.border.withValues(alpha: 0.20),
                    ),
                  ),
                  child: Text(
                    pillarTag,
                    style: LandingTokens.style(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: LandingTokens.primaryStrong,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: LandingTokens.spaceLg),
            Text(
              title,
              style: LandingTokens.style(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: LandingTokens.text,
              ),
            ),
            const SizedBox(height: LandingTokens.spaceSm),
            Text(
              description,
              style: LandingTokens.style(
                fontSize: 14.5,
                fontWeight: FontWeight.w400,
                color: LandingTokens.textSecondary,
                height: 1.5,
              ),
            ),
            const SizedBox(height: LandingTokens.spaceXl),
            // Permukaan pratinjau solid/tinted di dalam kaca untuk kontras WCAG AA
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(LandingTokens.spaceLg),
              decoration: BoxDecoration(
                color: LandingTokens.solidTint,
                borderRadius: BorderRadius.circular(LandingTokens.radiusLg),
                border: Border.all(
                  color: LandingTokens.border.withValues(alpha: 0.22),
                ),
              ),
              child: microPreview,
            ),
          ],
        ),
      ),
    );
  }
}

class _ClassManagementModule extends StatelessWidget {
  const _ClassManagementModule();

  @override
  Widget build(BuildContext context) {
    return const _LiquidFeatureModuleShell(
      icon: Icons.folder_copy_rounded,
      iconColor: LandingTokens.primaryStrong,
      iconBg: LandingTokens.primarySoft,
      pillarTag: 'Modul & Kelas',
      title: 'Manajemen Kelas & Materi',
      description:
          'Susun pertemuan mingguan, materi bacaan terstruktur, dan video pembelajaran dalam satu alur kelas yang rapi.',
      microPreview: Column(
        children: [
          _MiniListRow(
            title: 'Pertemuan 01 • Pengantar Basis Data',
            badge: 'Selesai',
            badgeColor: LandingTokens.successStrong,
            badgeBg: LandingTokens.successSoft,
          ),
          SizedBox(height: LandingTokens.spaceSm),
          _MiniListRow(
            title: 'Pertemuan 02 • Normalisasi & ERD',
            badge: 'Aktif',
            badgeColor: LandingTokens.primaryStrong,
            badgeBg: LandingTokens.primarySoft,
          ),
        ],
      ),
    );
  }
}

class _QrAttendanceModule extends StatelessWidget {
  const _QrAttendanceModule();

  @override
  Widget build(BuildContext context) {
    return _LiquidFeatureModuleShell(
      icon: Icons.qr_code_2_rounded,
      iconColor: LandingTokens.successStrong,
      iconBg: LandingTokens.successSoft,
      pillarTag: 'Real-Time QR',
      title: 'Presensi QR Terverifikasi',
      description:
          'Validasi kehadiran mahasiswa secara real-time dengan QR sesi berbatas waktu agar presensi lebih tertib dan akurat.',
      microPreview: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: LandingTokens.surface,
              borderRadius: BorderRadius.circular(LandingTokens.radiusMd),
              border: Border.all(
                color: LandingTokens.border.withValues(alpha: 0.24),
              ),
            ),
            child: const Icon(
              Icons.qr_code_rounded,
              size: 26,
              color: LandingTokens.text,
            ),
          ),
          const SizedBox(width: LandingTokens.spaceMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sesi QR Pertemuan 04',
                  style: LandingTokens.style(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: LandingTokens.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '38/40 mahasiswa tercatat hadir',
                  style: LandingTokens.style(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w400,
                    color: LandingTokens.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: LandingTokens.spaceSm,
              vertical: LandingTokens.spaceXs,
            ),
            decoration: BoxDecoration(
              color: LandingTokens.successSoft,
              borderRadius: BorderRadius.circular(LandingTokens.radiusPill),
            ),
            child: Text(
              'Terverifikasi',
              style: LandingTokens.style(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: LandingTokens.successStrong,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AikenAssessmentModule extends StatelessWidget {
  const _AikenAssessmentModule();

  @override
  Widget build(BuildContext context) {
    return _LiquidFeatureModuleShell(
      icon: Icons.fact_check_rounded,
      iconColor: LandingTokens.warningStrong,
      iconBg: LandingTokens.warningSoft,
      pillarTag: 'Pretest & Posttest',
      title: 'Asesmen & Import Aiken',
      description:
          'Impor soal pilihan ganda berformat Aiken secara massal dan ukur peningkatan pemahaman lewat Pretest serta Posttest.',
      microPreview: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: LandingTokens.spaceMd,
              vertical: LandingTokens.spaceSm,
            ),
            decoration: BoxDecoration(
              color: LandingTokens.surface,
              borderRadius: BorderRadius.circular(LandingTokens.radiusMd),
            ),
            child: Text(
              'A. Queue (FIFO)   B. Stack (LIFO)   ANSWER: A',
              overflow: TextOverflow.ellipsis,
              style: LandingTokens.monoStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: LandingTokens.text,
              ),
            ),
          ),
          const SizedBox(height: LandingTokens.spaceSm),
          Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                size: 15,
                color: LandingTokens.success,
              ),
              const SizedBox(width: LandingTokens.spaceSm),
              Expanded(
                child: Text(
                  '20 soal valid siap diterbitkan ke Posttest',
                  style: LandingTokens.style(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: LandingTokens.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AiTutorModule extends StatelessWidget {
  const _AiTutorModule();

  @override
  Widget build(BuildContext context) {
    return _LiquidFeatureModuleShell(
      icon: Icons.psychology_rounded,
      iconColor: LandingTokens.primaryStrong,
      iconBg: LandingTokens.primarySoft,
      pillarTag: 'AI Kontekstual',
      highlightGlow: true,
      title: 'AI Tutor Berbasis Materi',
      description:
          'Asisten belajar cerdas yang menjawab pertanyaan mahasiswa dengan merujuk langsung pada konteks materi kelas.',
      microPreview: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const HutaoAvatar(size: 26),
              const SizedBox(width: LandingTokens.spaceSm),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: LandingTokens.spaceSm,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: LandingTokens.primarySoft,
                  borderRadius: BorderRadius.circular(LandingTokens.radiusPill),
                ),
                child: Text(
                  'Konteks Materi Aktif',
                  style: LandingTokens.style(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: LandingTokens.primaryStrong,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: LandingTokens.spaceSm),
          Text(
            '"Jelaskan perbedaan primary key dan foreign key pada modul 02."',
            style: LandingTokens.style(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              fontStyle: FontStyle.italic,
              color: LandingTokens.text,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniListRow extends StatelessWidget {
  final String title;
  final String badge;
  final Color badgeColor;
  final Color badgeBg;

  const _MiniListRow({
    required this.title,
    required this.badge,
    required this.badgeColor,
    required this.badgeBg,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(
          Icons.article_outlined,
          size: 16,
          color: LandingTokens.primaryStrong,
        ),
        const SizedBox(width: LandingTokens.spaceSm),
        Expanded(
          child: Text(
            title,
            overflow: TextOverflow.ellipsis,
            style: LandingTokens.style(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: LandingTokens.text,
            ),
          ),
        ),
        const SizedBox(width: LandingTokens.spaceSm),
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
    );
  }
}
