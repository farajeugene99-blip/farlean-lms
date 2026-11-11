<div align="center">

# BUKU PANDUAN PENGGUNA (*MANUAL BOOK*)
# FARLEAN LMS (*LEARNING MANAGEMENT SYSTEM*)

**Panduan Resmi Operasional Aplikasi Pembelajaran Terpadu Berbasis Mobile & Cloud**

---

| Atribut Dokumen | Keterangan |
| :--- | :--- |
| **Nama Aplikasi** | Farlean LMS (`AppConstants.appName`) |
| **Versi Aplikasi** | `1.0.0` (Build `1.0.0+1`, Dart SDK `^3.13.3`) |
| **Versi Dokumen** | Tahun 2026 — Versi Dokumen 2.0 |
| **Penulis / Pengembang** | Faraj Eugene Leander (NIM: 25050974183) |
| **Institusi** | Program Studi Pendidikan Teknologi Informasi, Universitas Negeri Surabaya (UNESA) |

</div>

---

## Halaman Hak Cipta & Informasi Rilis

Hak Cipta © 2026 **Faraj Eugene Leander** — Program Studi Pendidikan Teknologi Informasi, Universitas Negeri Surabaya (UNESA). Seluruh hak dilindungi undang-undang.

Dokumen ini disusun sebagai panduan resmi penggunaan, pengelolaan kelas, serta referensi teknis operasional **Farlean LMS**. Dilarang memperbanyak atau mendistribusikan sebagian maupun seluruh isi dokumen ini untuk kepentingan komersial tanpa izin tertulis dari penulis dan pihak pengelola sistem.

Seluruh nama menu, rute navigasi, batas kuota layanan, validasi formulir, dan mekanisme keamanan yang tercantum dalam **Versi Dokumen 2.0** ini telah diselaraskan dengan kode sumber aplikasi **Farlean LMS v1.0.0** (`1.0.0+1`).

---

## Kata Pengantar

Puji syukur ke hadirat Tuhan Yang Maha Esa atas terselesaikannya penyusunan **Buku Panduan Pengguna (*Manual Book*) Farlean LMS Versi 2.0**. Farlean LMS dikembangkan untuk menghadirkan ekosistem pembelajaran digital yang terstruktur, aman, dan interaktif bagi **Mahasiswa / Peserta Didik (`USER`)**, **Dosen / Pengajar (`GURU`)**, serta **Administrator Sistem (`ADMIN`)**.

Berbeda dari versi panduan sebelumnya, edisi **Versi 2.0** ini menghadirkan pembaruan menyeluruh meliputi dokumentasi tahap pengembangan sistem, diagram alur (*Use Case*, *Flowchart*, dan Arsitektur Sistem), panduan fitur terbaru seperti asisten belajar cerdas **Hutao-AI**, pemutar video interaktif dengan *Sticky Video Player* dan catatan waktu (*Timestamp Notes*), ekspor materi ke PDF, impor soal massal (*Bulk Question Import*) format Aiken/JSON, pengelompokan acak (*Fisher-Yates*), sistem presensi QR Code 3-jalur (kamera langsung, foto galeri, kode sesi manual), hingga panduan teknis pemecahan masalah (*Troubleshooting*).

Semoga buku panduan ini membantu seluruh sivitas akademika mengoptimalkan proses belajar-mengajar di Farlean LMS secara aman, tertib, dan efektif.

Surabaya, Tahun 2026  
**Faraj Eugene Leander (NIM: 25050974183)**  
*Program Studi Pendidikan Teknologi Informasi — Universitas Negeri Surabaya (UNESA)*

---

## Daftar Isi

- [Halaman Hak Cipta & Informasi Rilis](#halaman-hak-cipta--informasi-rilis)
- [Kata Pengantar](#kata-pengantar)
- [Daftar Tabel](#daftar-tabel)
- [Daftar Gambar](#daftar-gambar)
- [BAB I — PENDAHULUAN](#bab-i--pendahuluan)
  - [1.1 Tentang Farlean LMS](#11-tentang-farlean-lms)
  - [1.2 Tujuan Penyusunan Buku Panduan](#12-tujuan-penyusunan-buku-panduan)
  - [1.3 Sasaran Pengguna](#13-sasaran-pengguna)
  - [1.4 Spesifikasi Teknis & Lingkungan Aplikasi](#14-spesifikasi-teknis--lingkungan-aplikasi)
  - [1.5 Konvensi Penulisan & Ikon Panduan](#15-konvensi-penulisan--ikon-panduan)
- [BAB II — PENGEMBANGAN SISTEM, PERAN, DAN HAK AKSES](#bab-ii--pengembangan-sistem-peran-dan-hak-akses)
  - [2.1 Tahap Pengembangan & Perancangan Sistem Farlean LMS](#21-tahap-pengembangan--perancangan-sistem-farlean-lms)
  - [2.2 Peran Sistem (`Role`) dan Sinkronisasi *Custom Claims*](#22-peran-sistem-role-dan-sinkronisasi-custom-claims)
  - [2.3 Tipe Akun (`Account Type`) & Pemetaan Domain Institusi](#23-tipe-akun-account-type--pemetaan-domain-institusi)
  - [2.4 Matriks Hak Akses Fitur Berdasarkan Peran dan Tipe Akun](#24-matriks-hak-akses-fitur-berdasarkan-peran-dan-tipe-akun)
- [BAB III — ARSITEKTUR, DIAGRAM ALUR, DAN NAVIGASI APLIKASI](#bab-iii--arsitektur-diagram-alur-dan-navigasi-aplikasi)
  - [3.1 Diagram *Use Case* Sistem Farlean LMS](#31-diagram-use-case-sistem-farlean-lms)
  - [3.2 Diagram Alir Pengguna Mahasiswa (*Student Flowchart*)](#32-diagram-alir-pengguna-mahasiswa-student-flowchart)
  - [3.3 Diagram Alir Pengguna Dosen (*Lecturer Flowchart*)](#33-diagram-alir-pengguna-dosen-lecturer-flowchart)
  - [3.4 Diagram Arsitektur Sistem Farlean LMS](#34-diagram-arsitektur-sistem-farlean-lms)
  - [3.5 Peta Rute Navigasi Aplikasi (*GoRouter*)](#35-peta-rute-navigasi-aplikasi-gorouter)
- [BAB IV — PANDUAN AUTENTIKASI DAN MANAJEMEN PROFIL](#bab-iv--panduan-autentikasi-dan-manajemen-profil)
  - [4.1 Masuk ke Aplikasi (*Login*)](#41-masuk-ke-aplikasi-login)
  - [4.2 Pendaftaran Akun Baru (*Register*)](#42-pendaftaran-akun-baru-register)
  - [4.3 Verifikasi Alamat Email (*Verify Email*)](#43-verifikasi-alamat-email-verify-email)
  - [4.4 Masuk Cepat Menggunakan Google (*Google Sign-In*)](#44-masuk-cepat-menggunakan-google-google-sign-in)
  - [4.5 Penyelesaian Profil (*Onboarding Profil*)](#45-penyelesaian-profil-onboarding-profil)
  - [4.6 Pemulihan Kata Sandi (*Forgot Password*)](#46-pemulihan-kata-sandi-forgot-password)
  - [4.7 Manajemen Profil, Tema, Cache, dan Sinkronisasi Peran](#47-manajemen-profil-tema-cache-dan-sinkronisasi-peran)
- [BAB V — PANDUAN PENGGUNA: MAHASISWA / PESERTA DIDIK](#bab-v--panduan-pengguna-mahasiswa--peserta-didik)
  - [5.1 Beranda (*Dashboard*), Pengalih Kelas Aktif, & Buku Panduan LMS](#51-beranda-dashboard-pengalih-kelas-aktif--buku-panduan-lms)
  - [5.2 Bergabung ke Kelas (*Join Class*) & Status Keanggotaan](#52-bergabung-ke-kelas-join-class--status-keanggotaan)
  - [5.3 Menjelajahi Kelas & Daftar Pertemuan (*Meeting List* & *Class Detail*)](#53-menjelajahi-kelas--daftar-pertemuan-meeting-list--class-detail)
  - [5.4 Membaca Materi Perkuliahan & Ekspor Dokumen PDF](#54-membaca-materi-perkuliahan--ekspor-dokumen-pdf)
  - [5.5 Menonton Video Pembelajaran (*Sticky Video Player*, *Zoom*, & *Timestamp Notes*)](#55-menonton-video-pembelajaran-sticky-video-player-zoom--timestamp-notes)
  - [5.6 Mengerjakan *Pretest* dan *Posttest* Terjadwal](#56-mengerjakan-pretest-dan-posttest-terjadwal)
  - [5.7 Mengumpulkan Tugas Pembelajaran (*File Upload*)](#57-mengumpulkan-tugas-pembelajaran-file-upload)
  - [5.8 Mengisi Presensi Kehadiran Kelas (*QR Code* & Kode Sesi Manual)](#58-mengisi-presensi-kehadiran-kelas-qr-code--kode-sesi-manual)
  - [5.9 Forum Diskusi Kelas Interaktif](#59-forum-diskusi-kelas-interaktif)
  - [5.10 Asisten Belajar Cerdas Hutao-AI](#510-asisten-belajar-cerdas-hutao-ai)
  - [5.11 Memantau Rekap Nilai Pribadi](#511-memantau-rekap-nilai-pribadi)
- [BAB VI — PANDUAN PENGGUNA: DOSEN / PENGAJAR & ADMINISTRATOR](#bab-vi--panduan-pengguna-dosen--pengajar--administrator)
  - [6.1 Manajemen Kelas & Sinkronisasi Jadwal Pertemuan](#61-manajemen-kelas--sinkronisasi-jadwal-pertemuan)
  - [6.2 Pengelolaan Pertemuan, Editor Materi, & Video Pembelajaran (AI Draft)](#62-pengelolaan-pertemuan-editor-materi--video-pembelajaran-ai-draft)
  - [6.3 Pengelolaan Kuis (*Pretest/Posttest*) & Impor Soal Massal (*Bulk Import*)](#63-pengelolaan-kuis-pretestposttest--impor-soal-massal-bulk-import)
  - [6.4 Manajemen Tugas, Penilaian, Anggota, & Kelompok (*Fisher-Yates*)](#64-manajemen-tugas-penilaian-anggota--kelompok-fisher-yates)
  - [6.5 Manajemen Sesi QR Absensi & Rekapitulasi Kehadiran Massal](#65-manajemen-sesi-qr-absensi--rekapitulasi-kehadiran-massal)
  - [6.6 Rekapitulasi Nilai Kelas (*Rekap Nilai* Berpaginasi)](#66-rekapitulasi-nilai-kelas-rekap-nilai-berpaginasi)
  - [6.7 Kuota Layanan AI Khusus Dosen & Administrator](#67-kuota-layanan-ai-khusus-dosen--administrator)
  - [6.8 Panduan Administrator Sistem (`ADMIN`) & Audit Aturan Firestore](#68-panduan-administrator-sistem-admin--audit-aturan-firestore)
- [BAB VII — PENANGANAN MASALAH (*TROUBLESHOOTING*)](#bab-vii--penanganan-masalah-troubleshooting)
  - [7.1 Pemecahan Masalah Autentikasi, Profil, dan Sinkronisasi Peran](#71-pemecahan-masalah-autentikasi-profil-dan-sinkronisasi-peran)
  - [7.2 Pemecahan Masalah Kelas, Tugas, Ujian, dan Rekap Nilai](#72-pemecahan-masalah-kelas-tugas-ujian-dan-rekap-nilai)
  - [7.3 Pemecahan Masalah Presensi QR, Video, Diskusi, dan Hutao-AI](#73-pemecahan-masalah-presensi-qr-video-diskusi-dan-hutao-ai)
  - [7.4 Pemecahan Masalah Teknis, Infrastruktur, dan Sinkronisasi Firestore](#74-pemecahan-masalah-teknis-infrastruktur-dan-sinkronisasi-firestore)
- [BAB VIII — PENUTUP, RINGKASAN BATAS SISTEM, DAN GLOSARIUM](#bab-viii--penutup-ringkasan-batas-sistem-dan-glosarium)
  - [8.1 Ringkasan Batas Sistem & Kuota Operasional](#81-ringkasan-batas-sistem--kuota-operasional)
  - [8.2 Glosarium Istilah Teknis & Akademik](#82-glosarium-istilah-teknis--akademik)
  - [8.3 Penutup](#83-penutup)

---

## Daftar Tabel

- **Tabel 1.1**: Spesifikasi Teknis dan Lingkungan Aplikasi Farlean LMS
- **Tabel 1.2**: Konvensi Ikon dan Penanda Panduan
- **Tabel 2.1**: Tahapan Pengembangan dan Perancangan Sistem Farlean LMS
- **Tabel 2.2**: Deskripsi Peran Sistem (*Role*) Farlean LMS
- **Tabel 2.3**: Pemetaan Domain Institusi (`INSTITUTION_DOMAINS`) dan Tipe Akun
- **Tabel 2.4**: Matriks Hak Akses Fitur Berdasarkan Peran dan Tipe Akun
- **Tabel 3.1**: Daftar Rute Navigasi Utama dan Rute Mandiri (*GoRouter*)
- **Tabel 4.1**: Perbandingan Aturan Kata Sandi dan Verifikasi Autentikasi
- **Tabel 4.2**: Daftar Fitur Pengaturan pada Menu Profil
- **Tabel 5.1**: Struktur Tab dan Subtab pada Halaman Detail Kelas
- **Tabel 5.2**: Perbedaan Lampiran Petunjuk Soal Dosen dan Berkas Hasil Mahasiswa
- **Tabel 5.3**: Status Pengumpulan Tugas dan Penilaian
- **Tabel 5.4**: Perbandingan Metode Pengisian Presensi Kehadiran Mahasiswa
- **Tabel 5.5**: Batas Kuota dan Parameter Teknis Forum Diskusi & Hutao-AI (Mahasiswa)
- **Tabel 6.1**: Spesifikasi Validasi Soal dan Aturan Impor Massal (*Bulk Import*)
- **Tabel 6.2**: Siklus Status Publikasi Pertemuan dan Kuis
- **Tabel 6.3**: Perbandingan Metode Pembentukan Kelompok Belajar
- **Tabel 6.4**: Kuota Layanan AI dan Endpoint Administratif Staf & Administrator
- **Tabel 7.1**: Matriks Pemecahan Masalah Autentikasi, Profil, dan Sinkronisasi Peran
- **Tabel 7.2**: Matriks Pemecahan Masalah Kelas, Tugas, Ujian, dan Rekap Nilai
- **Tabel 7.3**: Matriks Pemecahan Masalah Presensi QR, Video, Diskusi, dan Hutao-AI
- **Tabel 7.4**: Matriks Pemecahan Masalah Teknis, Infrastruktur, dan Sinkronisasi Aturan Firestore
- **Tabel 8.1**: Ringkasan Batas Sistem, Kuota Layanan, dan Durasi Operasional Farlean LMS

---

## Daftar Gambar

- **Gambar 3.1**: Diagram *Use Case* Sistem Farlean LMS (*Mermaid & ASCII*)
- **Gambar 3.2**: Diagram Alir Pengguna Mahasiswa (*Student Flowchart*) (*Mermaid & ASCII*)
- **Gambar 3.3**: Diagram Alir Pengguna Dosen (*Lecturer Flowchart*) (*Mermaid & ASCII*)
- **Gambar 3.4**: Diagram Arsitektur Sistem Farlean LMS (*Mermaid & ASCII*)
- **Gambar 3.5**: Peta Navigasi Rute Aplikasi (`GoRouter` & 5 Tab Utama)
- **Gambar 4.1**: Antarmuka Layar Masuk (*Login*), Daftar (*Register*), dan Pemulihan Kata Sandi
- **Gambar 4.2**: Antarmuka Layar Verifikasi Email dan Penyelesaian Profil (*Onboarding*)
- **Gambar 4.3**: Halaman Profil, Manajemen Cache, dan Sinkronisasi Peran (*Role Sync*)
- **Gambar 5.1**: Beranda (*Dashboard*), Pengalih Kelas Aktif, dan Kartu Buku Panduan LMS
- **Gambar 5.2**: Layar Gabung Kelas (*Join Class*) dan Lencana Status Keanggotaan
- **Gambar 5.3**: Halaman Materi/Pertemuan dengan Filter 6 Modul dan Detail Kelas
- **Gambar 5.4**: Pembaca Materi (*Material Reader*), Ekspor PDF, dan Pemutar Video (*Sticky Video Player*)
- **Gambar 5.5**: Pelaksanaan *Pretest/Posttest* dan Pengumpulan Berkas Tugas Pembelajaran
- **Gambar 5.6**: Modal Presensi Mahasiswa (Kamera Langsung, Galeri QR, dan Kode Sesi Manual)
- **Gambar 5.7**: Forum Diskusi Kelas dan Asisten Belajar Cerdas Hutao-AI
- **Gambar 6.1**: Manajemen Kelas, Pembuatan Pertemuan, Editor Materi, dan Draf AI Video
- **Gambar 6.2**: Impor Soal Massal (*Bulk Question Import*) Format Aiken/JSON dan Publikasi Kuis
- **Gambar 6.3**: Pembentukan Kelompok Belajar (Manual vs Acak *Fisher-Yates*) dan Rekap Nilai Berpaginasi
- **Gambar 6.4**: Dialog Sesi QR Absensi Dosen (15 Menit) dan Panel Rekapitulasi Kehadiran Massal

---

# BAB I — PENDAHULUAN

## 1.1 Tentang Farlean LMS

**Farlean LMS (*Learning Management System*)** adalah platform manajemen pembelajaran terpadu berbasis perangkat bergerak (*mobile*) yang dirancang untuk memfasilitasi proses perkuliahan modern di lingkungan perguruan tinggi. Aplikasi ini memadukan pengelolaan kelas terstruktur per pertemuan, distribusi modul belajar multimedia, evaluasi berbasis kuis dan tugas unggah berkas, presensi QR Code yang terverifikasi di sisi server, forum diskusi interaktif, serta pendamping belajar berbasis kecerdasan buatan (**Hutao-AI**).

Seluruh transaksi data sensitif—seperti penilaian *pretest/posttest*, validasi kode bergabung kelas, penandatanganan unggah berkas ke penyimpanan awan (*Cloud Storage*), pencatatan presensi QR Code, serta pemrosesan permintaan AI—dieksekusi secara aman melalui API *backend serverless* sehingga integritas nilai dan privasi peserta didik tetap terjaga.

## 1.2 Tujuan Penyusunan Buku Panduan

Buku panduan ini disusun untuk:
1. Memberikan pedoman operasional langkah demi langkah bagi mahasiswa, dosen/pengajar, dan administrator dalam mengoperasikan seluruh fitur Farlean LMS secara tepat dan aman.
2. Menjelaskan batasan sistem (*system limits*), kuota penggunaan layanan AI, aturan validasi masukan (*input validation*), serta kebijakan keamanan berbasis peran (*role*) dan tipe akun (*account type*).
3. Menjadi dokumen acuan terpadu antara antarmuka pengguna aplikasi *mobile* dan perilaku layanan *backend* sehingga meminimalkan kesalahan pengguna maupun kendala operasional di kelas.

## 1.3 Sasaran Pengguna

Panduan ini ditujukan kepada tiga kelompok pengguna utama:
1. **Mahasiswa / Peserta Didik (`USER` dengan Tipe Akun `MAHASISWA` atau `UMUM`)**: Mempelajari alur masuk, bergabung ke kelas, membaca materi, menonton video, mengerjakan tes, mengumpulkan tugas, melakukan presensi QR, berdiskusi, serta memanfaatkan Hutao-AI.
2. **Dosen / Pengajar (`GURU` dengan Tipe Akun `DOSEN`)**: Mempelajari pengelolaan kelas, penjadwalan pertemuan, penyusunan materi dan video, impor soal kuis, pembagian kelompok belajar, penilaian tugas, rekap nilai, serta penyelenggaraan sesi absensi QR.
3. **Administrator Sistem (`ADMIN`)**: Mempelajari pengelolaan buku panduan sistem global (`SYSTEM`), pengoperasian tugas terjadwal (*Cron*), penghapusan kelas permanen terkendali, serta pemantauan konsistensi aturan keamanan Firestore (*Firestore Security Rules*).

## 1.4 Spesifikasi Teknis & Lingkungan Aplikasi

Rincian spesifikasi teknis dan ekosistem teknologi yang menopang **Farlean LMS** dirangkum pada **Tabel 1.1**.

**Tabel 1.1**: Spesifikasi Teknis dan Lingkungan Aplikasi Farlean LMS

| Komponen | Spesifikasi / Teknologi | Keterangan Teknis |
| :--- | :--- | :--- |
| **Aplikasi Klien (*Mobile*)** | Flutter & Dart SDK `^3.13.3` | Versi aplikasi `1.0.0` (`1.0.0+1` pada `apps/mobile/pubspec.yaml`), mendukung lokalisasi Bahasa Indonesia (`app_id.arb`) dan Bahasa Inggris. |
| **Navigasi & Manajemen State** | `GoRouter` (`^18.0.2`) & `Provider` (`^6.1.5+1`) | Mendukung pengalihan otomatis status autentikasi, verifikasi email, penyelesaian profil, serta `ShellRoute` 5 menu utama. |
| **Autentikasi & Basis Data** | Firebase Auth & Cloud Firestore | Autentikasi Email/Kata Sandi serta *Google Sign-In* (`6.2.1`); kontrol akses berlapis melalui *Custom Claims* dan *Firestore Security Rules*. |
| **Layanan Backend (*Serverless*)** | Vercel Serverless Functions (Region `sin1`) | Menangani penilaian ujian (`grade.ts`), AI (`ai.ts`), absensi QR (`attendance.ts`), unggahan (`upload-sign.ts`), diskusi, soal, kelas, dan cron publikasi (`publish-meetings.ts`). |
| **Penyimpanan Berkas Awan** | Cloudinary (`/auto/upload`) | Unggah berkas materi, lampiran tugas, dan buku panduan menggunakan tanda tangan aman dari `/api/upload-sign`. |
| **Mesin Kecerdasan Buatan** | Google Gemini API (`@google/genai`) | Model utama `gemini-3.6-flash` dengan rantai cadangan (*fallback*) hingga `gemini-flash-lite-latest`. |
| **Utilitas Multimedia & Dokumen** | `flutter_quill`, `pdf`, `printing`, `mobile_scanner`, `youtube_player_flutter` | Mendukung editor teks kaya, ekspor materi ke PDF, pemutaran video YouTube, dan pemindaian QR Code kamera/galeri. |

## 1.5 Konvensi Penulisan & Ikon Panduan

Untuk memudahkan pembacaan, istilah antarmuka berbahasa Indonesia disandingkan dengan padanan istilah teknis/fitur berbahasa Inggris di dalam tanda kurung—misalnya **Beranda (*Dashboard*)**, **Masuk (*Login*)**, atau **Unggah Berkas (*File Upload*)**. Penanda visual yang digunakan di dalam buku panduan ini dijelaskan pada **Tabel 1.2**.

**Tabel 1.2**: Konvensi Ikon dan Penanda Panduan

| Penanda | Arti & Kegunaan |
| :--- | :--- |
| **Teks Tebal** | Menunjukkan nama tombol, tab, judul layar, atau label kolom masukan pada aplikasi (*contoh*: tombol **Masuk**, tab **Rekap Nilai**). |
| `Kode / Rute` | Menunjukkan rute aplikasi (*route*), nama peran sistem, nama koleksi, atau format masukan teknis (*contoh*: `/dashboard`, `MAHASISWA`, `Published`). |
| > 💡 **Catatan / Tips** | Informasi tambahan untuk membantu kelancaran penggunaan fitur. |
| > ⚠️ **Peringatan Penting** | Aturan validasi ketat, batasan akses, atau potensi kegagalan aksi yang perlu dihindari. |
| > 📸 **[Gambar X.Y: ...]** | Penanda posisi tangkapan layar (*screenshot*) atau diagram ilustrasi yang berkorespondensi dengan **Daftar Gambar**. |

---

# BAB II — PENGEMBANGAN SISTEM, PERAN, DAN HAK AKSES

## 2.1 Tahap Pengembangan & Perancangan Sistem Farlean LMS

Pengembangan **Farlean LMS** dirancang menggunakan pendekatan rekayasa perangkat lunak terstruktur agar keamanan akses data akademik (*multi-tenant classroom isolation*) berjalan selaras dengan kelancaran antarmuka pengguna. Setiap fase pengembangan menerapkan pemisahan tanggung jawab (*separation of concerns*) antara klien Flutter, basis data Cloud Firestore, serta lapisan otorisasi dan komputasi *server-side* di Vercel. Tahapan pengembangan dan perancangan sistem dirangkum pada **Tabel 2.1**.

**Tabel 2.1**: Tahapan Pengembangan dan Perancangan Sistem Farlean LMS

| Tahap | Aktivitas Utama | Luaran & Mekanisme Terpasang |
| :--- | :--- | :--- |
| **1. Analisis Kebutuhan & Pemetaan Aktor** | Mengidentifikasi kebutuhan pembelajaran mahasiswa, pengajar, dan pengelola kampus (UNESA & eksternal). | Pemisahan dimensi **Peran (`Role`)** dan **Tipe Akun (`Account Type`)** serta penetapan aturan domain `INSTITUTION_DOMAINS`. |
| **2. Perancangan Arsitektur & Basis Data** | Merancang koleksi Firestore terisolasi per kelas, pertemuan, modul, percobaan ujian, tugas, presensi, diskusi, dan buku panduan. | Skema dokumen deterministik (*contoh*: `{meetingId}_{studentId}` untuk absensi, `{uid}_{discussion_id}` untuk status baca) dan aturan keamanan `firestore.rules`. |
| **3. Perancangan Keamanan & API *Server-Side*** | Memindahkan operasi kritis dari klien ke endpoint *backend* Vercel (`sin1`) dengan verifikasi token Firebase (`verifyAuth`). | Endpoint `/api/grade`, `/api/ai`, `/api/join-class`, `/api/upload-sign`, `/api/attendance`, `/api/question`, `/api/discussion`, `/api/classes`, `/api/publish-test`, dan `/api/publish-meetings`. |
| **4. Implementasi Antarmuka *Mobile* (Flutter)** | Membangun sistem navigasi `GoRouter`, dukungan multi-bahasa (`app_id.arb`), tema terang/gelap, editor Quill, pemutar video, serta pemindai QR. | Aplikasi klien `Farlean LMS v1.0.0` dengan *role guard* (`RoleGuard`), sinkronisasi peran (*Role Sync*), dan manajemen cache RAM/disk. |
| **5. Pengujian, Audit Kesenjangan, & Pemeliharaan** | Melakukan audit kesesuaian aturan keamanan lokal terhadap *cloud*, uji batas laju (*rate limiting*), validasi kuota AI, serta penyusunan *Manual Book v2.0*. | Verifikasi fungsi cron harian (`15 1 * * *`), validasi *grace period* ujian `60` detik, serta deteksi sinkronisasi `firestore.rules` vs `firestore.rules.cloud-active`. |

## 2.2 Peran Sistem (`Role`) dan Sinkronisasi *Custom Claims*

Farlean LMS memisahkan kewenangan sistem ke dalam tiga **Peran (`Role`)** utama. Pada sisi klien (`RoleGuard` di `apps/mobile/lib/core/auth/role_guard.dart`), sistem menggunakan **`effectiveRole`** dengan **Firebase Auth Custom Claims** sebagai sumber kebenaran utama (*Source of Truth*) untuk mencegah manipulasi peran dari sisi perangkat. Penjelasan setiap peran tercantum pada **Tabel 2.2**.

**Tabel 2.2**: Deskripsi Peran Sistem (*Role*) Farlean LMS

| Peran (`Role`) | Penanda Klien (`RoleGuard`) | Kewenangan Utama |
| :--- | :--- | :--- |
| **`USER`** | `effectiveRole == UserRole.user` | Mengikuti kelas, membaca materi & mengekspor PDF, menonton video, mengerjakan *pretest/posttest*, mengunggah tugas, mengisi absensi QR/kode sesi, berpartisipasi di forum diskusi, serta menggunakan **Hutao-AI** mode `tutor`. |
| **`GURU`** | `canManageClass()` & `isStaff()` bernilai `true` | Seluruh kemampuan dasar kelas ditambah membuat/mengarsipkan kelas, menjadwalkan pertemuan, menyusun materi/video (termasuk AI pembuat draf deskripsi video), membuat/mengimpor soal kuis, menilai tugas, mengelola kelompok belajar, membuka sesi QR absensi, dan melihat **Rekap Nilai** (khusus kelas yang dimilikinya). |
| **`ADMIN`** | `canAccessAdmin()`, `canManageClass()`, & `isStaff()` bernilai `true` | Kewenangan penuh tingkat sistem: mengelola buku panduan global (`classId=SYSTEM`), mengakses seluruh kelas dan **Rekap Nilai**, memicu publikasi pertemuan terjadwal secara manual, melakukan penghapusan permanen kelas (`/api/class-purge` bila flag server aktif), serta kuota tertinggi layanan AI. |

> 💡 **Catatan Sinkronisasi Peran (*Role Sync*)**: Apabila peran akun Anda baru ditingkatkan (misalnya dari `USER` menjadi `GURU`) oleh administrator, namun aplikasi masih membaca peran lama di token lokal, status ketidakcocokan (`isRoleOutOfSync`) akan terdeteksi di menu **Profil**. Tekan tombol penyegaran sesi pada bagian **Sinkronisasi Peran** agar *Custom Claims* terbaru segera aktif.

## 2.3 Tipe Akun (`Account Type`) & Pemetaan Domain Institusi

Selain `Role`, setiap pengguna memiliki **Tipe Akun (`Account Type`)** yang ditentukan otomatis oleh *backend* (`backend/lib/domains.ts` dan `backend/lib/bootstrapUser.ts`) berdasarkan alamat email saat proses *bootstrap* akun maupun saat bergabung ke kelas (`/api/join-class`). Penentuan domain menerapkan aturan ***Longest-Match* dan *Label Boundary* ketat** (`domain === targetDomain || domain.endsWith('.' + targetDomain)`) sehingga domain tiruan seperti `evilfarlean.edu` tidak akan dikenali sebagai domain institusi. Pemetaan resmi tertera pada **Tabel 2.3**.

**Tabel 2.3**: Pemetaan Domain Institusi (`INSTITUTION_DOMAINS`) dan Tipe Akun

| Pola Domain Email (Urutan Prioritas) | Tipe Akun Otomatis | Perilaku Saat Bergabung Kelas & Fitur Otomatis |
| :--- | :--- | :--- |
| `dosen.farlean.edu` | **`DOSEN`** | Memperoleh akses bergabung kelas langsung berstatus **`active`** (`canJoinClassInstantly = true`). |
| `farlean.edu` | **`MAHASISWA`** | Memperoleh akses bergabung kelas langsung berstatus **`active`** (`canJoinClassInstantly = true`). |
| `mhs.unesa.ac.id` | **`MAHASISWA`** | Memperoleh akses bergabung kelas langsung berstatus **`active`**. Jika email terverifikasi dan bagian lokal cocok dengan format NIM 8–15 digit (`^\d{8,15}@mhs\.unesa\.ac\.id$`), sistem **mengisi NIM secara otomatis** ke subdokumen privat `users/{uid}/private/identity` (tanpa menimpa `nim_nip` manual yang sudah ada). |
| `unesa.ac.id` | **`DOSEN`** | Memperoleh akses bergabung kelas langsung berstatus **`active`** (`canJoinClassInstantly = true`). |
| Domain publik lainnya (Gmail, Yahoo, dll.) | **`UMUM`** | Saat memasukkan kode kelas, keanggotaan berstatus **Menunggu Persetujuan (`pending`)** hingga disetujui oleh dosen pemilik kelas atau `ADMIN`. |

> ⚠️ **Pengecualian Akun Administrator**: Pada proses `bootstrapUser.ts`, akun dengan peran **`ADMIN`** dikecualikan dari penetapan otomatis Tipe Akun `MAHASISWA` berbasis domain guna menjaga kejelasan identitas administratif sistem.

## 2.4 Matriks Hak Akses Fitur Berdasarkan Peran dan Tipe Akun

Ringkasan kewenangan akses di seluruh modul utama **Farlean LMS** disajikan pada **Tabel 2.4**. Perhatikan pula adanya perbedaan hak akses antara **`GURU` Pemilik Kelas (*Owner*)** dan **`GURU` Non-Pemilik (*Non-Owner*)** pada fitur sensitif seperti **Rekap Nilai**.

**Tabel 2.4**: Matriks Hak Akses Fitur Berdasarkan Peran dan Tipe Akun

| Fitur / Modul | `USER` (`MAHASISWA` / `DOSEN`) | `USER` (`UMUM`) | `GURU` (Pemilik Kelas) | `GURU` (Bukan Pemilik) | `ADMIN` |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Masuk, Profil, & Reset Kelas Aktif** | Ya | Ya | Ya | Ya | Ya |
| **Gabung Kelas dengan Kode** | Langsung **`active`** | Status **`pending`** | Langsung **`active`** | Langsung **`active`** | Langsung **`active`** |
| **Buat & Arsipkan Kelas** | Tidak | Tidak | Ya | Ya (kelas sendiri) | Ya |
| **Kelola Pertemuan, Materi, Video, Tugas, & Kuis** | Baca / Kerjakan | Setelah disetujui (`active`) | Penuh | Terbatas | Penuh |
| **Akses Tab `Rekap Nilai`** | Nilai pribadi | Nilai pribadi (jika `active`) | Penuh (paginasi `50`/hal) | **Diblokir** (*Akses Rekap Nilai Terbatas*) | Penuh |
| **Buka Sesi QR & Ubah Status Absensi Manual** | Isi Absen (QR/Kode) | Isi Absen (jika `active`) | Ya | Terbatas pada kelas ajar | Ya |
| **Kelompok Belajar (Manual & Acak *Fisher-Yates*)** | Lihat kelompok | Lihat (jika `active`) | Buat, Ubah, Tetapkan Ketua | Tidak | Ya |
| **Forum Diskusi (Buat Utas & Balas)** | Ya (jika `active`) | Ya (jika `active`) | Ya | Ya | Ya |
| **Hutao-AI (`tutor`)** | Ya (`10`/15m, `30`/24j)* | Ya (`10`/15m, `30`/24j)* | Ya (`20`/15m, `100`/24j)* | Ya (`20`/15m, `100`/24j)* | Ya (`30`/15m, `200`/24j)* |
| **Hutao-AI (`video-description` AI Draft)** | Tidak | Tidak | Ya (`5`/15m, `25`/24j) | Ya (`5`/15m, `25`/24j) | Ya (`30`/15m, `200`/24j) |
| **Kelola Buku Panduan Sistem (`SYSTEM`) & Purge Kelas** | Baca saja | Baca saja | Baca saja | Baca saja | **Penuh** |

*\*Keterangan: Akses Hutao-AI ditolak secara otomatis oleh server apabila pengguna sedang berstatus aktif mengerjakan ujian (`isActivelyTakingExam = true`).*

---

# BAB III — ARSITEKTUR, DIAGRAM ALUR, DAN NAVIGASI APLIKASI

Bab ini menyajikan pemodelan visual sistem **Farlean LMS** dalam dua format sekaligus untuk setiap diagram utama: format **Mermaid** (render interaktif pada penampil Markdown modern) dan format **ASCII** (universal dan selalu terbaca pada editor teks maupun cetakan).

## 3.1 Diagram *Use Case* Sistem Farlean LMS

Interaksi antara aktor **Mahasiswa (`USER`)**, **Dosen (`GURU`)**, dan **Administrator (`ADMIN`)** beserta ketergantungan ke layanan eksternal digambarkan pada **Gambar 3.1**.

> 📸 **[Gambar 3.1: Diagram Use Case Sistem Farlean LMS (Mermaid & ASCII)]**

```mermaid
flowchart LR
    MHS(["Mahasiswa / USER"])
    DSN(["Dosen / GURU"])
    ADM(["Administrator / ADMIN"])

    subgraph FLMS["Sistem Farlean LMS"]
        UC1["Autentikasi, Verifikasi Email & Profil"]
        UC2["Gabung Kelas via Kode (6-12 Karakter)"]
        UC3["Akses Materi, Ekspor PDF & Video Interaktif"]
        UC4["Kerjakan Pretest / Posttest (Grading Server)"]
        UC5["Unggah Berkas Tugas (Cloudinary)"]
        UC6["Isi Presensi (Kamera QR / Galeri / Kode Manual)"]
        UC7["Forum Diskusi (Utas & Balasan)"]
        UC8["Konsultasi Hutao-AI (Tutor)"]
        UC9["Buat & Arsip Kelas, Pertemuan & Kelompok"]
        UC10["Impor Soal (Aiken/JSON), Nilai Tugas & Rekap Nilai"]
        UC11["Buka Sesi QR 15 Menit & Rekap Absensi"]
        UC12["Draf Deskripsi Video AI"]
        UC13["Kelola Buku Panduan Global (SYSTEM) & Purge Kelas"]
    end

    MHS --> UC1
    MHS --> UC2
    MHS --> UC3
    MHS --> UC4
    MHS --> UC5
    MHS --> UC6
    MHS --> UC7
    MHS --> UC8

    DSN --> UC1
    DSN --> UC3
    DSN --> UC7
    DSN --> UC8
    DSN --> UC9
    DSN --> UC10
    DSN --> UC11
    DSN --> UC12

    ADM --> UC1
    ADM --> UC9
    ADM --> UC10
    ADM --> UC11
    ADM --> UC12
    ADM --> UC13
```

```text
+-----------------------------------------------------------------------------------+
|                        DIAGRAM USE CASE SISTEM FARLEAN LMS                        |
+-----------------------------------------------------------------------------------+
  [Mahasiswa / USER]                    [Sistem Farlean LMS]              [Dosen / GURU]
         |                                       |                              |
         +---> (Autentikasi & Lengkapi Profil) <-+------------------------------+
         +---> (Gabung Kelas Kode 6-12)          |                              |
         +---> (Baca Materi, PDF & Video Sticky) +<-----------------------------+
         +---> (Kerjakan Pretest / Posttest)     |                              |
         +---> (Unggah Tugas PDF/DOC/DOCX/ZIP)   |   (Buat/Arsip Kelas & Jadwal)<-+
         +---> (Isi Presensi QR / Galeri / Kode) |   (Impor Soal Aiken/JSON)  <-+
         +---> (Diskusi Utas & Balasan 1-Level)  +<->(Buka Sesi QR 15 Menit)  <-+
         +---> (Hutao-AI Tutor Terbatas Kuota)   +<->(Nilai Tugas & Rekap 50/h) <-+
                                                 |   (AI Draf Deskripsi Video)<-+
                                                 |                              |
                                                 +--(Buku Panduan Global,       |
                                                     Cron & Purge Kelas) <------+--[ADMIN]
+-----------------------------------------------------------------------------------+
```

## 3.2 Diagram Alir Pengguna Mahasiswa (*Student Flowchart*)

Alur kerja utama seorang **Mahasiswa** mulai dari membuka aplikasi hingga menyelesaikan aktivitas pembelajaran dalam satu pertemuan ditunjukkan pada **Gambar 3.2**.

> 📸 **[Gambar 3.2: Diagram Alir Pengguna Mahasiswa (Student Flowchart) (Mermaid & ASCII)]**

```mermaid
flowchart TD
    S(["Mulai / Buka Aplikasi"]) --> A{"Sudah Masuk?"}
    A -- "Tidak" --> L["Masuk / Daftar / Google Sign-In"]
    L --> V{"Email Terverifikasi?"}
    A -- "Ya" --> V
    V -- "Belum" --> VS["Layar Verifikasi Email (Cooldown 60 dtk)"]
    VS --> V
    V -- "Ya" --> P{"Profil Lengkap?"}
    P -- "Belum" --> CP["Lengkapi Profil (NIM/NIP & S&K)"]
    CP --> D["Beranda (/dashboard)"]
    P -- "Ya" --> D

    D --> C{"Sudah Punya Kelas?"}
    C -- "Belum" --> JC["Gabung Kelas (/join-class)"]
    JC --> ST{"Tipe Akun?"}
    ST -- "MAHASISWA / DOSEN" --> ACT["Status Active -> Buka Kelas"]
    ST -- "UMUM" --> PND["Status Pending (Tunggu ACC Dosen)"]
    C -- "Ya" --> ACT

    ACT --> MT["Pilih Pertemuan (Filter 6 Modul)"]
    MT --> PRE["Kerjakan Pretest (Jika Ada)"]
    PRE --> MAT["Baca Materi / Ekspor PDF & Tonton Video"]
    MAT --> ABS["Isi Absensi (Kamera QR / Galeri / Kode 6 Digit)"]
    ABS --> TGS["Unggah Tugas (<=10 MB) & Diskusi / Hutao-AI"]
    TGS --> POST["Kerjakan Posttest & Cek Rekap Nilai"]
    POST --> E(["Selesai"])
```

```text
  [Mulai] --> <Sudah Masuk?> --(Tidak)--> [Login / Register / Google]
                    |                              |
                   (Ya)                            v
                    +----------------------> <Email Terverifikasi?> --(Belum)--> [Verify Email (60s)]
                                                   |                                     |
                                                  (Ya) <---------------------------------+
                                                   v
                                            <Profil Lengkap?> --(Belum)--> [Lengkapi Profil (NIM/NIP)]
                                                   |                                     |
                                                  (Ya) <---------------------------------+
                                                   v
                                              [Beranda (/dashboard)]
                                                   |
                        +--------------------------+--------------------------+
                        | (Belum Punya Kelas)                                 | (Sudah Ada Kelas)
                        v                                                     v
               [Gabung Kelas (6-12 Char)]                             [Pilih Kelas Aktif]
                        |                                                     |
         +--------------+--------------+                                      |
         | (MAHASISWA/DOSEN)           | (UMUM)                               |
         v                             v                                      |
  [Status: Active]             [Status: Pending]                              |
         |                      (Tunggu Persetujuan)                          |
         +-----------------------------+--------------------------------------+
                                       v
                     [Buka Pertemuan (Filter 6 Modul)]
                                       |
                                       v
        [Pretest] --> [Materi/PDF & Video Sticky] --> [Presensi QR/Galeri/Manual]
                                       |
                                       v
        [Unggah Tugas (<=10MB) / Diskusi / Hutao-AI*] --> [Posttest] --> [Cek Rekap Nilai]
        (*Hutao-AI dikunci otomatis selama ujian berlangsung)
```

## 3.3 Diagram Alir Pengguna Dosen (*Lecturer Flowchart*)

Alur kerja **Dosen / Pengajar (`GURU`)** dalam menyiapkan perkuliahan, mempublikasikan modul, membuka sesi presensi, hingga mengevaluasi capaian mahasiswa ditampilkan pada **Gambar 3.3**.

> 📸 **[Gambar 3.3: Diagram Alir Pengguna Dosen (Lecturer Flowchart) (Mermaid & ASCII)]**

```mermaid
flowchart TD
    S(["Mulai (Akun GURU)"]) --> D["Beranda (/dashboard)"]
    D --> KC["Buat Kelas Baru (Kode 8 Karakter) / Pilih Kelas"]
    KC --> ACC{"Ada Anggota Pending?"}
    ACC -- "Ya" --> AP["Setujui / Tolak di Tab Anggota"]
    ACC -- "Tidak" --> BP["Buat Pertemuan (Draft / Scheduled / Published)"]
    AP --> BP

    BP --> KNT["Isi Konten: Editor Materi Quill & Video (OEmbed + AI Draft)"]
    KNT --> KUI["Buat Pretest/Posttest & Impor Soal (Aiken / JSON <=200)"]
    KUI --> PUB["Publikasi Pertemuan & Kuis (/api/publish-test)"]
    PUB --> TGS["Buat Tugas (Individu / Kelompok via Fisher-Yates)"]

    TGS --> QR["Buka Sesi QR Absensi (15 Menit, Kode 6 Karakter)"]
    QR --> MON["Pantau & Koreksi Status Absensi Massal"]
    MON --> NIL["Nilai Tugas & Tinjau Rekap Nilai (Paginasi 50/Halaman)"]
    NIL --> ARS{"Semester Selesai?"}
    ARS -- "Ya" --> ARC["Arsipkan Kelas"]
    ARS -- "Tidak" --> BP
    ARC --> E(["Selesai"])
```

```text
  [Mulai (Akun GURU)]
         |
         v
  [Beranda] --> [Buat Kelas (Kode 8 Karakter) / Pilih Kelas]
         |
         v
  <Ada Anggota Pending?> --(Ya)--> [Tab Anggota Kelas: Setujui/Tolak]
         | (Tidak)                        |
         +<-------------------------------+
         v
  [Buat Pertemuan (Draft / Scheduled / Published) & Sinkron Jadwal]
         |
         v
  [Susun Materi (Quill/Doc)] --> [Tambah Video (YouTube oEmbed + AI Draft)]
         |
         v
  [Kelola Pretest/Posttest (Manual 5 Opsi / Impor Massal Aiken & JSON maks 200)]
         |
         v
  [Buat Tugas & Bentuk Kelompok (Manual / Acak Fisher-Yates + Ketua)]
         |
         v
  [Perkuliahan: Buka Sesi QR 15 Menit] --> [Rekap & Simpan Massal Status Absensi]
         |
         v
  [Nilai Pengumpulan Tugas] --> [Pantau Rekap Nilai (50 Mahasiswa/Hal)] --> [Arsipkan Kelas]
```

## 3.4 Diagram Arsitektur Sistem Farlean LMS

Integrasi antarkomponen klien *mobile*, layanan Firebase, *serverless backend* Vercel, Google Gemini AI, dan Cloudinary dijelaskan pada **Gambar 3.4**.

> 📸 **[Gambar 3.4: Diagram Arsitektur Sistem Farlean LMS (Mermaid & ASCII)]**

```mermaid
flowchart TB
    subgraph CLIENT["Klien Mobile (Flutter v1.0.0+1)"]
        UI["UI Layer: GoRouter + Provider + AppLocalizations"]
        CAM["Perangkat: MobileScanner, FilePicker, ImagePicker, Printing"]
    end

    subgraph FIREBASE["Layanan Google Firebase"]
        FAUTH["Firebase Authentication (Email/Password, Google Sign-In, Custom Claims)"]
        FDB["Cloud Firestore (653-line Rules + Cache Lokal)"]
    end

    subgraph VERCEL["Backend Serverless API - Vercel (Region: sin1)"]
        API_AUTH["/api/bootstrap & /api/join-class"]
        API_LEARN["/api/grade, /api/publish-test, /api/question"]
        API_OPS["/api/classes (create/members/purge/attendance), /api/discussion"]
        API_MEDIA["/api/upload-sign & /api/ai"]
        CRON["Vercel Cron (15 1 * * * -> /api/publish-meetings)"]
    end

    subgraph EXTERNAL["Layanan Eksternal Terintegrasi"]
        GEMINI["Google Gemini AI (gemini-3.6-flash -> fallback)"]
        CLOUD["Cloudinary (/auto/upload Signed Storage)"]
        YT["YouTube Player & oEmbed Metadata"]
    end

    UI <--> FAUTH
    UI <--> FDB
    UI -- "HTTPS + Bearer ID Token" --> VERCEL
    CAM --> UI
    VERCEL -- "Firebase Admin SDK" --> FDB
    VERCEL -- "Firebase Admin SDK" --> FAUTH
    API_MEDIA --> GEMINI
    UI -- "Signed Signature" --> CLOUD
    API_MEDIA -- "Generate Signature" --> CLOUD
    UI --> YT
```

```text
+-----------------------------------------------------------------------------------+
|                      ARSITEKTUR SISTEM FARLEAN LMS (PRODUCTION)                   |
+-----------------------------------------------------------------------------------+

  +---------------------------------------+
  |   KLIEN MOBILE (Flutter 1.0.0+1)      |
  |  GoRouter | Provider | Quill | QR     |
  +--+----------------+----------------+--+
     |                |                |
     | (1) Auth/      | (2) HTTPS      | (3) Direct Upload (Signed) / Stream
     |  Realtime Read |  Bearer Token  |
     v                v                v
  +--------------+  +----------------------------------+  +------------------------+
  |   FIREBASE   |  |  VERCEL SERVERLESS API (sin1)    |  |   LAYANAN EKSTERNAL    |
  |              |  |                                  |  |                        |
  | - Auth &     |<-| - /api/bootstrap & /join-class   |  | - Cloudinary           |
  |   Claims     |  | - /api/grade & /publish-test     |->|   (/auto/upload)       |
  |              |  | - /api/question (save/delete)    |  |                        |
  | - Cloud      |<-| - /api/classes & /attendance     |  | - Google Gemini AI     |
  |   Firestore  |  | - /api/discussion (thread/reply) |->|   (gemini-3.6-flash)   |
  |   (Rules)    |  | - /api/upload-sign & /api/ai     |  |                        |
  +--------------+  | - Cron: /api/publish-meetings    |  | - YouTube & oEmbed     |
                    |   (15 1 * * * - maks 200/run)    |  +------------------------+
                    +----------------------------------+
```

## 3.5 Peta Rute Navigasi Aplikasi (*GoRouter*)

Pengaturan perpindahan layar di **Farlean LMS** dikelola secara terpusat oleh `AppRouter` (`apps/mobile/lib/routing/app_router.dart`). Sistem menerapkan penjaga pengalihan otomatis (*redirect guard*) tiga tingkat sebelum mengizinkan akses ke menu utama:
1. **Belum Terautentikasi (`!isAuthenticated`)** $\rightarrow$ diarahkan ke `/login` (kecuali sedang di `/login`, `/register`, atau `/forgot-password`).
2. **Email Belum Terverifikasi (`!isEmailVerified`)** $\rightarrow$ diarahkan paksa ke `/verify-email`.
3. **Profil Belum Lengkap (`!isProfileComplete`)** $\rightarrow$ diarahkan paksa ke `/complete-profile` (*Onboarding Google* / pengguna baru).
4. **Sudah Lengkap** $\rightarrow$ dicegah mengakses ulang layar autentikasi/onboarding dan langsung diarahkan ke `/dashboard`.

> 📸 **[Gambar 3.5: Peta Navigasi Rute Aplikasi (GoRouter & 5 Tab Utama)]**

Daftar lengkap seluruh rute pada `AppRouter` tercantum pada **Tabel 3.1**.

**Tabel 3.1**: Daftar Rute Navigasi Utama dan Rute Mandiri (*GoRouter*)

| Kategori | Path Rute (`GoRouter`) | Layar Tujuan | Keterangan & Parameter |
| :--- | :--- | :--- | :--- |
| **Autentikasi** | `/login` | `LoginScreen` | Rute awal aplikasi (`initialLocation`). |
| **Autentikasi** | `/register` | `RegisterScreen` | Pendaftaran akun email & sandi baru. |
| **Autentikasi** | `/verify-email` | `VerifyEmailScreen` | Penjaga verifikasi email & cooldown kirim ulang `60` detik. |
| **Autentikasi** | `/forgot-password` | `ForgotPasswordScreen` | Permintaan tautan pemulihan kata sandi. |
| **Autentikasi** | `/complete-profile` | `CompleteProfileScreen` | Pengisian nama, NIM/NIP, dan persetujuan S&K. |
| **5 Tab `ShellRoute`** | `/dashboard` | `DashboardScreen` | Tab 1 — **Beranda** (ringkasan kelas, progres, tenggat, buku panduan). |
| **5 Tab `ShellRoute`** | `/materi` | `MeetingListScreen` | Tab 2 — **Materi** (daftar pertemuan & filter 6 modul; opsional `?classId=`). |
| **5 Tab `ShellRoute`** | `/ai` | `AiTutorScreen` | Tab 3 — **Hutao-AI** (opsional `classId`, `meetingId`, `materiId`, `materiTitle`, `initialPrompt`). |
| **5 Tab `ShellRoute`** | `/diskusi` | `DiscussionListScreen` | Tab 4 — **Diskusi** (forum utas kelas aktif; opsional `?classId=`). |
| **5 Tab `ShellRoute`** | `/profile` | `ProfileScreen` | Tab 5 — **Profil** (akun, tema, bahasa, cache, reset kelas, sync role). |
| **Rute Mandiri** | `/join-class` | `JoinClassScreen` | Layar input kode bergabung kelas (6–12 karakter). |
| **Rute Mandiri** | `/classes/:classId` | `ClassDetailScreen` | Halaman 4 tab kelas (*Pertemuan/Tugas, Rekap Nilai, Absensi, Anggota/Kelompok*). |
| **Rute Mandiri** | `/meetings/:meetingId` | `MeetingDetailScreen` | Rincian modul pertemuan & tombol presensi. |
| **Rute Mandiri** | `/materials/:materiId` | `MaterialReaderScreen` | Pembaca materi Quill/dokumen & ekspor PDF (`?classId=&meetingId=`). |
| **Rute Mandiri** | `/materials/:materiId/edit` | `MaterialEditorScreen` | Editor materi khusus staf (`?classId=&meetingId=&type=`). |
| **Rute Mandiri** | `/videos/:videoId` | `VideoPlayerScreen` | Pemutar video terintegrasi, *Sticky Player*, *Zoom*, & *Timestamp Notes*. |
| **Rute Mandiri** | `/manual-books` | `ManualBookListScreen` | Daftar buku panduan PDF (`?classId=SYSTEM` untuk panduan global). |
| **Rute Mandiri** | `/assignments/:assignmentId` | `AssignmentDetailScreen` | Detail tugas & dialog unggah berkas (`?classId=`). |
| **Rute Mandiri** | `/pretests/:pretestId` | `PretestScreen` | Pengerjaan & manajemen soal *Pretest* (`?classId=&meetingId=`). |
| **Rute Mandiri** | `/posttests/:posttestId` | `PosttestScreen` | Pengerjaan & manajemen soal *Posttest* (`?classId=&meetingId=`). |
| **Rute Mandiri** | `/diskusi/:discussionId` | `ThreadDetailScreen` | Rincian utas & balasan diskusi (`?classId=`). |

---

# BAB IV — PANDUAN AUTENTIKASI DAN MANAJEMEN PROFIL

## 4.1 Masuk ke Aplikasi (*Login*)

Jika Anda sudah memiliki akun yang terdaftar dan terverifikasi:
1. Buka aplikasi **Farlean LMS**; layar **Masuk** (`/login`) akan tampil secara otomatis sebagai gerbang awal.
2. Pada kolom **`Email Kampus / Umum`**, masukkan alamat email institusi (contoh: `25050974183@mhs.unesa.ac.id`) atau email pribadi yang telah didaftarkan.
3. Pada kolom **`Kata Sandi`**, masukkan kata sandi akun Anda. Tekan ikon mata di sisi kanan kolom untuk melihat atau menyembunyikan teks kata sandi.
4. Tekan tombol **`Masuk`**.
5. Apabila kredensial benar, email terverifikasi, dan profil sudah lengkap, aplikasi akan langsung mengarahkan Anda ke tab **Beranda** (`/dashboard`).
6. **Penanganan Kesalahan Masuk**:
   - Jika email tidak ditemukan atau kata sandi keliru, pesan kesalahan ramah akan muncul langsung di bawah formulir: *"Email belum terdaftar atau kata sandi salah"*.
   - Jika Anda belum memiliki akun, tekan tautan **`Daftar di sini`** pada pesan kesalahan atau tombol **`Daftar Sekarang`** di bagian bawah layar.

> 📸 **[Gambar 4.1: Antarmuka Layar Masuk (Login), Daftar (Register), dan Pemulihan Kata Sandi]**

## 4.2 Pendaftaran Akun Baru (*Register*)

Bagi pengguna baru yang mendaftar menggunakan kombinasi email dan kata sandi:
1. Dari layar Masuk, tekan tombol **`Daftar Sekarang`** untuk membuka layar dengan judul bilah atas (*AppBar*) **`Buat Akun Baru`** dan judul utama **`Daftar Farlean LMS`** (`/register`).
2. Lengkapi seluruh kolom formulir pendaftaran:
   - **`Nama Lengkap`**: Nama asli Anda sesuai data akademik.
   - **`Email Kampus / Umum` / Alamat Email**: Gunakan domain email kampus resmi (`@mhs.unesa.ac.id`, `@unesa.ac.id`, `@farlean.edu`, atau `@dosen.farlean.edu`) agar memperoleh tipe akun akademik otomatis, atau email publik aktif untuk akun `UMUM`.
   - **`Kata Sandi`**: Minimal **`6` karakter** (mengikuti standar minimum Firebase Auth saat registrasi).
   - **`Konfirmasi Kata Sandi`**: Ketik ulang kata sandi yang sama persis.
3. Tekan tombol **`Daftar`**.
4. Sistem akan membuat akun, memanggil `/api/bootstrap`, mengirimkan tautan verifikasi ke email Anda, dan mengarahkan layar ke `/verify-email`.

## 4.3 Verifikasi Alamat Email (*Verify Email*)

Demi mencegah penyalahgunaan akun palsu, seluruh fitur kelas dan panggilan API *backend* mewajibkan status email terverifikasi (`requireEmailVerified: true`):
1. Buka kotak masuk (*Inbox*) atau folder *Spam* pada email yang baru saja didaftarkan.
2. Buka email verifikasi dari **Farlean LMS / Firebase**, lalu klik tautan verifikasi hingga peramban (*browser*) menampilkan konfirmasi verifikasi berhasil.
3. Kembali ke aplikasi **Farlean LMS** pada layar **Verifikasi Email** (`/verify-email`), lalu tekan tombol **`Saya Sudah Verifikasi`**.
4. Aplikasi akan menyegarkan token autentikasi Anda dan melanjutkan proses ke pengisian profil atau langsung ke Beranda.
5. **Tombol Pendukung pada Layar Verifikasi**:
   - **`Kirim Ulang Email`**: Jika email belum diterima, tekan tombol ini. Sistem menerapkan hitung mundur pengaman (*cooldown*) selama **`60` detik** sebelum Anda dapat menekan ulang tombol kirim.
   - **`Keluar / Ganti Akun`**: Gunakan tombol ini apabila Anda salah mengetik alamat email atau ingin masuk menggunakan akun Google/email lain.

> 📸 **[Gambar 4.2: Antarmuka Layar Verifikasi Email dan Penyelesaian Profil (Onboarding)]**

## 4.4 Masuk Cepat Menggunakan Google (*Google Sign-In*)

1. Pada layar **Masuk** (`/login`) atau **Buat Akun Baru** (`/register`), tekan tombol **`Masuk dengan Google`**.
2. Pilih akun Google yang tertaut pada perangkat Anda.
3. Karena akun Google sudah terverifikasi oleh penyedia layanan, langkah verifikasi email manual dilewati secara otomatis.
4. Apabila Anda baru pertama kali masuk menggunakan akun Google tersebut, sistem mengarahkan Anda ke layar **Lengkapi Profil** (`/complete-profile`).

## 4.5 Penyelesaian Profil (*Onboarding Profil*)

Layar `/complete-profile` muncul secara otomatis bagi pengguna baru yang status profilnya belum ditandai lengkap (`!isProfileComplete`):
1. Periksa atau perbaiki nama pada kolom **`Nama Lengkap`**.
2. Isi kolom **`NIM`** (untuk mahasiswa) atau **`NIP`** (untuk dosen).
   > 💡 **Pengisian Otomatis NIM UNESA**: Bagi pendaftar dengan email `@mhs.unesa.ac.id` yang terverifikasi dan memiliki format angka NIM sepanjang 8–15 digit di depan tanda `@` (pola `^\d{8,15}@mhs\.unesa\.ac\.id$`, misalnya `25050974183@mhs.unesa.ac.id`), sistem *backend* (`bootstrapUser.ts`) mengenali dan mengisi NIM secara otomatis ke penyimpanan privat pengguna (`users/{uid}/private/identity`).
3. Beri tanda centang pada kotak persetujuan **Syarat dan Ketentuan Layanan**.
4. Tekan tombol **`Simpan & Lanjutkan`** untuk masuk ke **Beranda**.

## 4.6 Pemulihan Kata Sandi (*Forgot Password*)

Apabila Anda lupa kata sandi akun email Anda:
1. Pada layar **Masuk**, tekan tautan **`Lupa Kata Sandi?`** untuk membuka layar **`Atur Ulang Kata Sandi`** (`/forgot-password`).
2. Masukkan alamat email akun Anda yang telah terdaftar.
3. Tekan tombol **`Kirim Tautan Pemulihan`**.
4. Buka kotak masuk email Anda, klik tautan atur ulang kata sandi, buat kata sandi baru, lalu kembali masuk ke aplikasi menggunakan kata sandi terbaru.

Perbandingan ringkas aturan kata sandi di layar registrasi dibandingkan pembaruan kata sandi di halaman profil dirangkum pada **Tabel 4.1**.

**Tabel 4.1**: Perbandingan Aturan Kata Sandi dan Verifikasi Autentikasi

| Konteks Aksi | Rute Layar | Batas Minimum Kata Sandi | Ketentuan Khusus |
| :--- | :--- | :--- | :--- |
| **Pendaftaran Akun Baru** | `/register` | **`6` karakter** | Tombol kirim bertuliskan **`Daftar`**; wajib verifikasi email setelah mendaftar. |
| **Ganti Kata Sandi (Profil)** | `/profile` | **`8` karakter** | Memerlukan validasi kata sandi saat ini (*re-authentication*) demi keamanan akun aktif. |
| **Verifikasi Email** | `/verify-email` | — | Cooldown tombol **`Kirim Ulang Email`** adalah **`60` detik**; tombol keluar adalah **`Keluar / Ganti Akun`**. |
| **Pemulihan Kata Sandi** | `/forgot-password` | — | Heading **`Atur Ulang Kata Sandi`**; tombol **`Kirim Tautan Pemulihan`**. |

## 4.7 Manajemen Profil, Tema, Cache, dan Sinkronisasi Peran

Menu **Profil** (`/profile`, tab kelima pada bilah navigasi bawah) bukan sekadar halaman biodata, melainkan pusat pengaturan akun, preferensi tampilan, serta pemeliharaan aplikasi. Seluruh menu dan utilitas yang tersedia di **Profil** dijelaskan pada **Tabel 4.2**.

> 📸 **[Gambar 4.3: Halaman Profil, Manajemen Cache, dan Sinkronisasi Peran (Role Sync)]**

**Tabel 4.2**: Daftar Fitur Pengaturan pada Menu Profil

| Bagian Pengaturan | Fungsi & Penjelasan Operasional |
| :--- | :--- |
| **Informasi Akun & Sunting Profil** | Menampilkan foto, nama lengkap, email, NIM/NIP, **Peran (`Role`)**, serta **Tipe Akun (`Account Type`)**. Pengguna dapat memperbarui informasi profil dasar melalui formulir sunting profil. |
| **Ganti Kata Sandi** | Mengubah kata sandi akun email dengan panjang minimal **`8` karakter** dan konfirmasi kata sandi baru. |
| **Tampilan & Bahasa** | Mengganti tema aplikasi antara **Mode Terang (*Light*)**, **Mode Gelap (*Dark*)**, atau mengikuti sistem, serta mengganti bahasa antarmuka (**Bahasa Indonesia** / **English**). |
| **Manajemen Cache (RAM & Disk)** | Melihat ukuran serta membersihkan cache memori sementara (RAM) dan penyimpanan berkas lokal (Disk) melalui `CacheManagementService` untuk menjaga performa perangkat. |
| **Reset Kelas Aktif** | Menghapus pilihan kelas aktif yang tersimpan di sesi aplikasi (`MainShell.activeClassId`) apabila Anda ingin menyegarkan ulang konteks kelas utama di Beranda, Materi, dan Diskusi. |
| **Sinkronisasi Peran (*Role Sync*)** | Menampilkan status sinkronisasi antara peran di *Custom Claims* token dan peran di basis data (`isRoleOutOfSync`). Menekan tombol muat ulang (*refresh*) akan menyegarkan token sesi secara langsung. |
| **Keluar (*Logout*)** | Mengakhiri sesi pengguna saat ini secara aman dan mengembalikan navigasi ke `/login`. |

---

# BAB V — PANDUAN PENGGUNA: MAHASISWA / PESERTA DIDIK

## 5.1 Beranda (*Dashboard*), Pengalih Kelas Aktif, & Buku Panduan LMS

Setelah berhasil masuk, layar **Beranda (*Dashboard*)** (`/dashboard`) menyajikan ringkasan aktivitas perkuliahan secara terpadu:
1. **Header Sapaan & Pengalih Kelas Aktif (*Active Class Switcher*)**: Menampilkan sapaan pengguna beserta pemilih cepat kelas aktif (*Active Class*) yang disinkronkan ke tab **Materi** dan **Diskusi**.
2. **Kartu Kemajuan Belajar (*Learning Progress Card*) & Tenggat Terdekat (*Upcoming Deadline Card*)**: Merangkum progres penyelesaian modul serta daftar tugas terdekat yang perlu segera dikerjakan.
3. **Kisi Fitur Unggulan (*Highlight Features Grid*) & Daftar Kelas**: Menampilkan kartu-kartu kelas yang Anda ikuti beserta lencana status keanggotaan (`Active` atau `Menunggu Persetujuan`). Jika koneksi terputus saat memuat daftar kelas, layar menampilkan tampilan kesalahan informatif dilengkapi tombol **`Coba Lagi`**.
4. **Bagian Bantuan & Panduan — Kartu `Buku Panduan LMS`**: Di bagian bawah halaman Beranda (pada kelompok **Bantuan & Panduan**), terdapat kartu **`Buku Panduan LMS`**. Ketuk kartu tersebut untuk membuka rute `/manual-books?classId=SYSTEM` guna membaca atau mengunduh dokumen panduan PDF resmi yang diterbitkan oleh Administrator sistem.

> 📸 **[Gambar 5.1: Beranda (Dashboard), Pengalih Kelas Aktif, dan Kartu Buku Panduan LMS]**

## 5.2 Bergabung ke Kelas (*Join Class*) & Status Keanggotaan

Untuk mengikuti kelas perkuliahan baru:
1. Pada tab **Beranda**, tekan tombol **`Gabung Kelas`** untuk membuka layar `/join-class`.
2. Masukkan **Kode Kelas** yang dibagikan oleh dosen pengajar. Kode kelas memiliki panjang **`6` hingga `12` karakter alfanumerik (`A–Z`, `0–9`)** (sistem secara otomatis menghapus spasi tepi dan mengubah huruf menjadi kapital).
3. Tekan tombol **`Gabung Kelas`**. Sistem memvalidasi kode melalui endpoint aman `/api/join-class`.
4. **Hasil Pendaftaran Berdasarkan Tipe Akun**:
   - **Akun `MAHASISWA` atau `DOSEN`**: Langsung memperoleh status keanggotaan **`Active`** (lencana hijau). Tekan **`Buka Kelas`** untuk langsung masuk ke ruang kelas.
   - **Akun `UMUM`**: Memperoleh status **`Menunggu Persetujuan` (`pending`)** (lencana oranye dengan tombol **`Menunggu`**). Kelas belum dapat dibuka hingga dosen pemilik kelas menyetujui permintaan bergabung Anda.

> ⚠️ **Batas Percobaan & Perlindungan Status Kelas**:
> - Sistem membatasi kesalahan memasukkan kode kelas maksimal **`5` kali percobaan gagal dalam jangka waktu `15` menit** (`MAX_FAILED_ATTEMPTS = 5`).
> - Anda tidak dapat bergabung kembali ke kelas yang berstatus **`Archived` (Diarsipkan)** maupun apabila keanggotaan Anda sebelumnya berstatus **`removed` (Dikeluarkan)** oleh pengajar.

> 📸 **[Gambar 5.2: Layar Gabung Kelas (Join Class) dan Lencana Status Keanggotaan]**

## 5.3 Menjelajahi Kelas & Daftar Pertemuan (*Meeting List* & *Class Detail*)

Farlean LMS menyediakan dua sudut pandang utama untuk menelusuri kegiatan kelas:
1. **Tab `Materi` (`/materi` — `MeetingListScreen`)**:
   - Menampilkan **Bilah Pemilih Kelas Aktif (*Active Class Selector Bar*)** di bagian atas agar Anda dapat berpindah antar-kelas secara cepat.
   - Dilengkapi **6 tombol filter modul (`ChoiceChip`)** yaitu **`Semua`**, **`Pretest`**, **`Materi`**, **`Video`**, **`Tugas`**, dan **`Posttest`** untuk menyaring pertemuan berdasarkan ketersediaan komponen modulnya.
2. **Halaman Detail Kelas (`/classes/:classId` — `ClassDetailScreen`)**:
   - Dibuka saat Anda menekan **`Buka Kelas`** dari kartu kelas di Beranda. Terdiri atas **4 tab utama** dan beberapa **subtab bersegmen (*segmented subtabs*)** sebagaimana dirinci pada **Tabel 5.1**.

**Tabel 5.1**: Struktur Tab dan Subtab pada Halaman Detail Kelas

| Tab Utama | Subtab (*Segmented*) | Fungsi Utama untuk Mahasiswa |
| :--- | :--- | :--- |
| **1. `Pertemuan`** | **`Pertemuan`** & **`Tugas`** | Subtab **Pertemuan** menampilkan daftar silabus mingguan (`Draft`/`Scheduled`/`Published`); subtab **Tugas** menghimpun seluruh tugas di kelas tersebut. |
| **2. `Rekap Nilai`** | — | Menampilkan rekap capaian nilai *Pretest*, *Posttest*, dan *Tugas* milik Anda dengan filter (**Semua**, **Pertemuan**, **Tugas**). |
| **3. `Absensi`** | — | Menampilkan persentase kehadiran pribadi Anda, riwayat status per pertemuan, dan tombol **`Isi Absen`** untuk presensi cepat. |
| **4. `Anggota Kelas`** | **`Anggota`** & **`Kelompok`** | Subtab **Anggota** menampilkan daftar dosen & teman sekelas aktif; subtab **Kelompok** menampilkan pembagian kelompok belajar serta ketua kelompok Anda. |

> 📸 **[Gambar 5.3: Halaman Materi/Pertemuan dengan Filter 6 Modul dan Detail Kelas]**

## 5.4 Membaca Materi Perkuliahan & Ekspor Dokumen PDF

1. Buka suatu pertemuan (`/meetings/:meetingId`), lalu pilih kartu modul pada bagian **Materi** untuk membuka layar **`MaterialReaderScreen`** (`/materials/:materiId`).
2. Materi dapat disajikan dalam format **Teks Kaya (*Rich-Text Quill*)** yang dilengkapi pemformatan judul, daftar, blok kode, dan gambar, maupun **Mode Dokumen / Lampiran** (berkas PDF/dokumen pendukung).
3. **Ekspor Materi ke PDF**: Tekan tombol cetak/ekspor PDF di bilah alat pembaca materi. Sistem mengonversi konten *Quill Delta* menjadi berkas PDF siap simpan atau cetak menggunakan `delta_pdf_converter.dart` dan paket `printing`.
4. **Tanya Hutao-AI dari Materi**: Tekan pintasan tanya AI pada halaman materi untuk langsung membuka tab **Hutao-AI** (`/ai`) dengan konteks judul dan isi materi tersebut sudah terpasang otomatis.

## 5.5 Menonton Video Pembelajaran (*Sticky Video Player*, *Zoom*, & *Timestamp Notes*)

1. Pada halaman rincian pertemuan, pilih modul **Video** untuk membuka **`VideoPlayerScreen`** (`/videos/:videoId`).
2. Aplikasi memutar video YouTube atau video pembelajaran secara langsung di dalam aplikasi bebas gangguan iklan eksternal.
3. **Fitur Interaktif Pemutar Video**:
   - **Sticky Video Player**: Pemutar video tetap menempel di bagian atas layar ketika Anda menggulir deskripsi atau catatan di bagian bawah sehingga Anda dapat membaca sambil tetap menonton.
   - **Zoom Video**: Mendukung pembesaran tampilan video (*pinch-to-zoom* / kontrol perbesar) untuk melihat detail teks atau kode pada rekaman layar pengajar.
   - **Catatan Berpenanda Waktu (*Timestamp Notes*)**: Anda dapat menuliskan catatan belajar yang otomatis tertaut pada detik/menit pemutaran tertentu. Menekan penanda waktu pada catatan akan langsung melompatkan pemutar ke posisi video tersebut.

> 📸 **[Gambar 5.4: Pembaca Materi (Material Reader), Ekspor PDF, dan Pemutar Video (Sticky Video Player)]**

## 5.6 Mengerjakan *Pretest* dan *Posttest* Terjadwal

Farlean LMS memfasilitasi evaluasi awal (**`Pretest`** di `/pretests/:pretestId`) dan evaluasi akhir pertemuan (**`Posttest`** di `/posttests/:posttestId`).
1. Pastikan status kuis telah **`Published`** dan jumlah percobaan Anda belum melebihi batas **`max_attempts`** yang ditentukan dosen.
2. Selama pengerjaan berlangsung, penghitung waktu (*timer*) berjalan secara otomatis dan posisi jawaban tersimpan dengan aman.
3. **Integritas & Penilaian Sisi Server (`/api/grade`)**:
   - Seluruh pencocokan kunci jawaban dieksekusi secara atomik di *backend* menggunakan koleksi terlindungi `answer_keys/{testId}/items` sehingga kunci jawaban tidak pernah dikirim ke perangkat siswa sebelum selesai.
   - Server memberikan toleransi keterlambatan jaringan (**`GRACE_PERIOD_MS = 60000` ms / `60` detik**) setelah batas waktu berakhir saat pengiriman otomatis (*auto-submit*).
   - Pengiriman super-cepat di bawah **`5000` ms (`5` detik)** tanpa jawaban valid ditolak sebagai perlindungan dari kesalahan ketuk/submit kosong.
   - Skor akhir langsung dicatat ke koleksi nilai (`pretest_scores` / `posttest_scores`) dan langsung tampak pada layar hasil beserta pembahasan (apabila diaktifkan).

> ⚠️ **Penguncian Hutao-AI Saat Ujian Berlangsung**: Selama status Anda tercatat sedang aktif mengerjakan kuis (`isActivelyTakingExam = true`), akses ke asisten **Hutao-AI** dikunci secara otomatis oleh server demi menjaga kejujuran akademik.

## 5.7 Mengumpulkan Tugas Pembelajaran (*File Upload*)

Pengumpulan tugas pada **`AssignmentDetailScreen`** (`/assignments/:assignmentId`) dilakukan melalui **Unggah Berkas Langsung (*Direct File Upload*)** ke Cloudinary melalui `/api/upload-sign`. Perbedaan dua jenis berkas pada halaman tugas dijelaskan pada **Tabel 5.2**.

**Tabel 5.2**: Perbedaan Lampiran Petunjuk Soal Dosen dan Berkas Hasil Mahasiswa

| Jenis Berkas | Sumber & Fungsi | Tombol & Aksi |
| :--- | :--- | :--- |
| **Lampiran Petunjuk Soal** | Dokumen soal, panduan, atau rubrik yang diunggah oleh dosen pengajar. | Tekan **`Buka Berkas Soal`** untuk membaca instruksi. *(Membaca lampiran ini BUKAN berarti mengumpulkan tugas.)* |
| **Berkas Hasil Pekerjaan** | Berkas jawaban Anda sendiri (**`PDF`**, **`DOC`**, **`DOCX`**, atau **`ZIP`**) yang dipilih dari penyimpanan perangkat. | Tekan **`Kumpulkan Tugas`**, lalu pilih berkas melalui **`Pilih Berkas dari Perangkat`**. |

### Langkah Mengumpulkan & Mengumpulkan Ulang Tugas
1. Baca deskripsi dan tenggat (**Deadline**) pada halaman Detail Tugas.
2. Tekan tombol **`Kumpulkan Tugas`** di bagian bawah layar untuk membuka dialog unggah.
3. Tekan **`Pilih Berkas dari Perangkat`**, lalu pilih berkas dengan format **`PDF`**, **`DOC`**, **`DOCX`**, atau **`ZIP`** berukuran maksimal **`10 MB`** (atau sesuai batas yang ditetapkan dosen).
4. Setelah terpilih, dialog menampilkan nama berkas asli, ukuran berkas, tombol **Ganti Berkas**, dan tombol **Hapus Berkas**. Tambahkan **Catatan untuk Dosen** bila diperlukan, lalu tekan **`Kumpulkan Tugas`**.
5. Aplikasi meminta tanda tangan unggah aman ke `/api/upload-sign` (batas laju **`10` permintaan per `15` menit**; peran `USER` hanya diizinkan meminta tanda tangan untuk `folderType === 'assignments'`), lalu mengunggah berkas ke Cloudinary `/auto/upload`.
6. **Mengumpulkan Ulang (*Resubmit*)**: Selama batas waktu belum ditutup (atau pengumpulan terlambat diizinkan), Anda dapat menekan **`Kumpulkan Ulang`** untuk mengganti berkas lama atau memperbarui catatan.
7. **Tugas Individu vs Tugas Kelompok**: Pada **Tugas Individu**, setiap mahasiswa mengunggah berkas masing-masing. Pada **Tugas Kelompok**, cukup **satu perwakilan anggota kelompok** yang mengunggah berkas; sistem menyinkronkan status pengumpulan dan nilai yang sama kepada seluruh anggota kelompok terdaftar.

Status tugas yang tampil pada halaman rincian tercantum pada **Tabel 5.3**.

**Tabel 5.3**: Status Pengumpulan Tugas dan Penilaian

| Lencana Status | Arti Status |
| :--- | :--- |
| **`TERKUMPUL`** | Berkas tugas berhasil diunggah dan tercatat sebelum batas waktu berakhir. |
| **`TERLAMBAT`** | Berkas dikirim setelah melewati tenggat waktu (hanya muncul apabila dosen mengizinkan pengumpulan terlambat). |
| **`DINILAI`** | Dosen telah memberikan evaluasi; nilai angka (**`0–100`**) dan umpan balik tertulis ditampilkan pada kartu hasil. |

> 📸 **[Gambar 5.5: Pelaksanaan Pretest/Posttest dan Pengumpulan Berkas Tugas Pembelajaran]**

## 5.8 Mengisi Presensi Kehadiran Kelas (*QR Code* & Kode Sesi Manual)

Sistem presensi terintegrasi (`ClassAttendanceTab` dan `QrScannerDialog`) menyediakan **tiga metode pengisian kehadiran** yang seluruhnya divalidasi secara ketat di sisi server (`/api/attendance`). Anda dapat membuka modal presensi melalui tombol **`Isi Absensi / Scan QR`** di halaman Detail Pertemuan atau tombol **`Isi Absen`** pada tab **Absensi** di halaman Detail Kelas. Perbandingan ketiga metode tersedia pada **Tabel 5.4**.

**Tabel 5.4**: Perbandingan Metode Pengisian Presensi Kehadiran Mahasiswa

| Metode Presensi | Cara Mengakses & Langkah Penggunaan | Kelebihan & Catatan Teknis |
| :--- | :--- | :--- |
| **1. Kamera Langsung (*Live Camera*)** | Tekan **`Buka Kamera / Scan QR`**, beri izin akses kamera (*Allow*), lalu arahkan kotak panduan ke QR Code yang ditampilkan dosen. | Mendukung tombol lampu kilat (**`Flash / Torch`**) untuk ruangan redup dan langsung mengirim presensi otomatis (**Auto-Submit**) setelah QR terbaca. |
| **2. Foto QR dari Galeri** | Tekan **`Pilih Foto QR dari Galeri`** di modal presensi atau dari bagian bawah layar pemindai kamera (atau layar fallback jika izin kamera ditolak). | Cocok untuk kelas daring/*hybrid* saat menerima tangkapan layar QR; kamera dihentikan aman sementara lalu diaktifkan kembali bila dibatalkan. |
| **3. Kode Sesi Manual** | Di bawah pemisah *"atau masukkan kode manual"*, ketikkan **`6` karakter Kode Sesi** (huruf kapital/angka, contoh: `K7M8P2`), lalu tekan **`Catat Kehadiran`**. | Solusi cadangan tercepat apabila kamera mengalami gangguan fokus atau pencahayaan. |

> 💡 **Validasi QR Cerdas (`QrCodePayload.parse`)**: Pemindai mengenali payload QR dalam format **JSON**, **URL**, maupun **kode alfanumerik `6–12` karakter**. Apabila Anda memindai QR milik kelas atau pertemuan lain, aplikasi langsung menolaknya sebelum mengirim permintaan dengan pesan *"Kode QR ini bukan untuk kelas ini"* atau *"Kode QR ini untuk pertemuan yang berbeda"*. Setiap sesi QR berlaku selama **`15` menit** sejak dibuka oleh dosen.

> 📸 **[Gambar 5.6: Modal Presensi Mahasiswa (Kamera Langsung, Galeri QR, dan Kode Sesi Manual)]**

## 5.9 Forum Diskusi Kelas Interaktif

Melalui tab **Diskusi** (`/diskusi`) dan halaman rincian utas (`/diskusi/:discussionId`), Anda dapat berinteraksi dengan dosen serta teman sekelas yang aktif:
1. **Membuat Utas Baru (`/api/discussion-thread`)**:
   - Tekan tombol tambah utas baru pada kelas aktif yang dipilih.
   - Judul utas wajib sepanjang **`3–200` karakter** dan isi pembahasan sepanjang **`3–5000` karakter**.
   - Menggunakan ID permintaan idempoten (`{uid}_{client_request_id}`) sehingga ketukan ganda saat jaringan lambat tidak membuat utas terduplikasi.
2. **Membalas Utas (`/api/discussion-reply`)**:
   - Panjang isi balasan wajib **`3–2000` karakter**.
   - Mendukung balasan berjenjang (**threaded reply**) maksimal **`1` tingkat** melalui referensi `parent_id`.
3. **Status Baca Pribadi (`discussion_reads`)**: Sistem menandai utas yang sudah Anda baca secara pribadi tanpa dapat diintip oleh pengguna lain.

## 5.10 Asisten Belajar Cerdas Hutao-AI

Tab **Hutao-AI** (`/ai`) menghadirkan asisten tutor cerdas berbasis Google Gemini (`gemini-3.6-flash` beserta rantai cadangan hingga `gemini-flash-lite-latest`):
1. Anda dapat mengajukan pertanyaan bebas terkait pembelajaran atau masuk langsung dari layar materi (`MaterialReaderScreen`) sehingga judul dan ringkasan materi otomatis dilampirkan sebagai konteks pembelajaran.
2. Panjang pertanyaan (*prompt*) dibatasi maksimal **`1.000` karakter**, sedangkan konteks materi yang diproses oleh server diekstrak hingga **`8.000` karakter**.
3. Batas laju (*rate limit*) dan kuota penggunaan untuk peran `USER` tercantum pada **Tabel 5.5**.

**Tabel 5.5**: Batas Kuota dan Parameter Teknis Forum Diskusi & Hutao-AI (Mahasiswa)

| Layanan | Parameter Validasi | Kuota / Batas Laju |
| :--- | :--- | :--- |
| **Forum Diskusi — Buat Utas** | Judul `3–200` karakter; Isi `3–5000` karakter | Maksimal **`10` utas / `15` menit**; jeda minimal **`10` detik** per kelas. |
| **Forum Diskusi — Balasan** | Isi `3–2000` karakter; kedalaman maksimal `1` tingkat (`parent_id`) | Maksimal **`30` balasan / `15` menit**; jeda minimal **`3` detik** per pengguna. |
| **Hutao-AI (Peran `USER`, Mode `tutor`)** | Prompt maks `1.000` karakter; konteks materi maks `8.000` karakter | Maksimal **`10` permintaan / `15` menit** dan **`30` permintaan / `24` jam** *(diblokir saat sedang ujian)*. |

> 📸 **[Gambar 5.7: Forum Diskusi Kelas dan Asisten Belajar Cerdas Hutao-AI]**

## 5.11 Memantau Rekap Nilai Pribadi

Untuk memantau perkembangan evaluasi akademik Anda di suatu kelas, buka halaman Detail Kelas (`/classes/:classId`) lalu pilih tab **`Rekap Nilai`**. Anda dapat melihat daftar nilai *Pretest*, *Posttest*, dan *Tugas* secara terurut serta menggunakan filter jenis penilaian (**Semua**, **Pertemuan**, atau **Tugas**).

---

# BAB VI — PANDUAN PENGGUNA: DOSEN / PENGAJAR & ADMINISTRATOR

Bab ini ditujukan bagi pengguna dengan peran **`GURU`** (Dosen/Pengajar) dan **`ADMIN`** (Administrator Sistem). Pastikan status `effectiveRole` Anda telah aktif; apabila baru diangkat menjadi staf, lakukan penyegaran di menu **Profil -> Sinkronisasi Peran (*Role Sync*)**.

## 6.1 Manajemen Kelas & Sinkronisasi Jadwal Pertemuan

1. **Membuat Kelas Baru (`/api/create-class`)**:
   - Pada bilah atas (*AppBar*) menu **Beranda**, tekan ikon **`+` (Buat Kelas)**.
   - Isi nama kelas, deskripsi mata kuliah, dan metadata kelas. Sistem menghasilkan kode bergabung kelas **`8` karakter alfanumerik huruf kapital** yang mudah dibaca (*contoh*: `FARLEAN1`) atau menggunakan kode valid sepanjang 6–12 karakter.
2. **Mengarsipkan Kelas**:
   - Kelas yang telah selesai masa perkuliahannya dapat diubah statusnya menjadi **`Archived`** melalui menu opsi kelas agar mahasiswa baru tidak dapat lagi mendaftar.
3. **Sinkronisasi Jadwal Pertemuan (*Schedule Sync*)**:
   - Pada tab **Materi** (`/materi`), pengguna staf memiliki tombol ikon sinkronisasi (**`sync_rounded`**) di bagian atas. Menekan tombol ini memanggil endpoint `/api/publish-meetings` untuk langsung mempromosikan seluruh pertemuan berstatus `Scheduled` yang waktu terbitnya (`publish_at`) sudah tiba menjadi **`Published`** tanpa harus menunggu jadwal cron harian.

## 6.2 Pengelolaan Pertemuan, Editor Materi, & Video Pembelajaran (AI Draft)

1. **Membuat & Mengatur Status Pertemuan**:
   - Di dalam tab **Pertemuan** pada halaman Detail Kelas, buat pertemuan baru beserta nomor urut, judul, deskripsi, dan status publikasi (**`Draft`**, **`Scheduled`** dengan tanggal/jam `publish_at`, atau langsung **`Published`**).
2. **Menyusun Materi (`/materials/:materiId/edit` — `MaterialEditorScreen`)**:
   - Mendukung dua mode penyusunan: **Editor Teks Kaya (`flutter_quill`)** untuk penulisan modul langsung di aplikasi, serta **Mode Dokumen / Lampiran** untuk mengunggah berkas PDF/referensi perkuliahan melalui Cloudinary signed upload (`/api/upload-sign`, batas `10` tanda tangan/`15` menit).
3. **Menambahkan Video Pembelajaran (`EditVideoDialog`)**:
   - Masukkan tautan YouTube pada dialog tambah/ubah video; sistem otomatis mengambil metadata judul dan pratinjau melalui **YouTube oEmbed**.
   - **Asisten Draf Deskripsi Video AI (`action: 'video-description'`)**: Dosen dan Admin dapat menekan tombol bantuan AI di dalam `EditVideoDialog` untuk menghasilkan ringkasan atau deskripsi pembelajaran video secara otomatis sebelum disimpan.

> 📸 **[Gambar 6.1: Manajemen Kelas, Pembuatan Pertemuan, Editor Materi, dan Draf AI Video]**

## 6.3 Pengelolaan Kuis (*Pretest/Posttest*) & Impor Soal Massal (*Bulk Import*)

Pengajar dapat menyusun soal *Pretest* (`/pretests/:pretestId`) dan *Posttest* (`/posttests/:posttestId`) baik satu per satu maupun secara massal (**Bulk Question Import** melalui `question_bulk_parser.dart` ke endpoint `/api/save-question`).

### A. Impor Soal Massal Format Aiken & JSON
- **Format Aiken**: Mendukung format teks standar kuis dengan baris pertanyaan diikuti opsi `A.`, `B.`, `C.`, `D.`, `E.` dan baris `ANSWER: X` (serta dukungan penanda poin/pembahasan sesuai parser aplikasi).
- **Format JSON**: Mendukung larik (*array*) objek soal berisi `text`, `options`, `correct_option` (atau `correctIndex`), `points`, dan `explanation`.

### B. Batas Validasi Soal, Penghapusan, & Aturan Publikasi
Seluruh parameter validasi soal dan aturan publikasi kuis tercantum pada **Tabel 6.1** dan **Tabel 6.2**.

**Tabel 6.1**: Spesifikasi Validasi Soal dan Aturan Impor Massal (*Bulk Import*)

| Parameter / Aturan | Batasan Aplikasi Mobile & Backend |
| :--- | :--- |
| **Kapasitas Batch Impor Massal** | Maksimal **`200` soal** dalam satu kali panggilan `/api/save-question`. |
| **Jumlah Pilihan Jawaban** | Backend mendukung **`2` hingga `10` pilihan** per soal (editor antarmuka *mobile* menampilkan hingga **`5` opsi: `A–E`**). |
| **Panjang Teks Pilihan** | Maksimal **`500` karakter** per opsi jawaban. |
| **Panjang Teks Pertanyaan & Pembahasan** | Teks soal maksimal **`2.000` karakter**; teks pembahasan (*explanation*) maksimal **`1.000` karakter**. |
| **Bobot Poin Soal** | Bilangan bulat antara **`1` hingga `100`** poin per soal. |
| **Penghapusan Soal (`/api/delete-question`)** | Jika kuis **sudah memiliki percobaan (`attempts`)**, penghapusan dilakukan sebagai ***soft-delete*** agar histori jawaban mahasiswa tidak rusak. Sistem **melarang menghapus soal aktif terakhir** pada kuis yang sedang aktif/dipublikasikan. |

**Tabel 6.2**: Siklus Status Publikasi Pertemuan dan Kuis

| Objek | Status yang Didukung | Aturan Transisi & Pembatasan Penting |
| :--- | :--- | :--- |
| **Pertemuan (`Meeting`)** | `Draft`, `Scheduled`, `Published` | Pertemuan `Scheduled` dipromosikan otomatis ke `Published` saat `publish_at <= now` oleh cron harian atau tombol `sync_rounded`. |
| **Kuis (`Pretest` / `Posttest`)** | `Draft`, `Published`, `Archived` | Diatur melalui `/api/publish-test`. Kuis berstatus **`Published` yang sudah memiliki minimal satu percobaan (`attempts`) TIDAK dapat dikembalikan ke status `Draft`** (hanya dapat dipertahankan atau diarsipkan). |

> 📸 **[Gambar 6.2: Impor Soal Massal (Bulk Question Import) Format Aiken/JSON dan Publikasi Kuis]**

## 6.4 Manajemen Tugas, Penilaian, Anggota, & Kelompok (*Fisher-Yates*)

1. **Membuat & Menilai Tugas**:
   - Pada tab **`Pertemuan` -> subtab `Tugas`** di halaman Detail Kelas, buat tugas baru dengan memilih tipe **Individu** atau **Kelompok**, batas waktu (*Deadline*), izin pengumpulan terlambat, serta lampiran berkas soal opsional (PDF/DOCX).
   - Untuk menilai, buka tugas, periksa berkas unggahan mahasiswa/perwakilan kelompok, berikan nilai **`0–100`** serta umpan balik, lalu simpan. Status otomatis berubah menjadi **`DINILAI`**.
2. **Persetujuan Anggota Kelas (`Tab Anggota Kelas -> Subtab Anggota`)**:
   - Bagi pendaftar berstatus **`pending`** (dari akun `UMUM`), pemilik kelas dapat menekan **Setujui (*Approve*)** agar statusnya berubah menjadi `active`, atau menolak/mengeluarkan anggota (`removed`).
3. **Pembentukan Kelompok Belajar (`Tab Anggota Kelas -> Subtab Kelompok` via `GroupFormDialog`)**:
   - Pemilik kelas dapat membentuk kelompok belajar menggunakan dua metode sebagaimana dirinci pada **Tabel 6.3**, lengkap dengan fitur **Penetapan Ketua Kelompok (*Leader Assignment*)**.

**Tabel 6.3**: Perbandingan Metode Pembentukan Kelompok Belajar

| Metode Pembentukan | Mekanisme & Opsi Konfigurasi |
| :--- | :--- |
| **Manual** | Dosen memberi nama kelompok, memilih anggota secara manual dari daftar peserta kelas aktif yang tersedia, dan menetapkan ketua kelompok. |
| **Acak (*Random — Algoritma Fisher-Yates*)** | Sistem mengacak daftar peserta menggunakan algoritma pengacakan adil **Fisher-Yates**, kemudian membagi otomatis berdasarkan pilihan dosen: **Jumlah Kelompok** (*misal*: 5 kelompok) **ATAU Ukuran per Kelompok** (*misal*: 4 orang/kelompok), sekaligus memudahkan penetapan ketua di tiap kelompok. |

> 📸 **[Gambar 6.3: Pembentukan Kelompok Belajar (Manual vs Acak Fisher-Yates) dan Rekap Nilai Berpaginasi]**

## 6.5 Manajemen Sesi QR Absensi & Rekapitulasi Kehadiran Massal

1. **Membuka Sesi QR Absensi (`QrAttendanceDialog`)**:
   - Akses dari **Detail Pertemuan -> menu titik tiga (`⋮`) -> `Buka Sesi QR Absensi`** atau dari **Tab `Absensi` -> pilih pertemuan -> tekan ikon QR**.
   - Dialog menampilkan gambar QR Code, **`KODE SESI MAHASISWA`** sepanjang **`6` karakter** (dengan tombol salin), serta penghitung waktu mundur berlaku **`15` menit**.
   - Gunakan tombol **`Akhiri Sesi`** untuk menutup sesi lebih cepat, atau **`Buat Sesi Baru`** apabila sesi sebelumnya sudah kedaluwarsa.
2. **Memantau KPI & Koreksi Status Massal (`ClassAttendanceTab`)**:
   - Bilah **KPI Ringkasan** menampilkan jumlah **`Hadir`**, **`Izin`**, **`Sakit`**, **`Tidak Hadir`**, dan **`Belum Diisi`**.
   - Setiap baris mahasiswa menampilkan lencana metode pencatatan: **`QR`** (terisi via pemindaian/kode sesi) atau **`Manual`** (diatur oleh dosen).
   - Untuk mengubah status kehadiran (misalnya mahasiswa berhalangan sakit/izin), ketuk tombol pilihan status pada baris mahasiswa terkait; **banner kuning** di bagian atas/bawah akan menghitung jumlah perubahan tertunda, lalu tekan **`Simpan`** pada banner untuk menyimpan seluruh perubahan ke Firestore secara serentak.

> 📸 **[Gambar 6.4: Dialog Sesi QR Absensi Dosen (15 Menit) dan Panel Rekapitulasi Kehadiran Massal]**

## 6.6 Rekapitulasi Nilai Kelas (*Rekap Nilai* Berpaginasi)

Pada halaman Detail Kelas (`/classes/:classId`), pilih tab **`Rekap Nilai`** untuk melihat matriks capaian seluruh peserta kelas:
- Data mahasiswa dimuat dengan **paginasi `50` mahasiswa per halaman** demi menjaga kecepatan render kelas besar.
- Tersedia filter tampilan untuk meninjau **Semua Komponen**, **Per Pertemuan**, atau **Khusus Tugas**.
- **Pembatasan Pemilik Kelas**: Demi menjaga kerahasiaan data nilai antar-pengajar, pengguna **`GURU` yang bukan merupakan pemilik kelas (*non-owner*)** diblokir dari tab ini dan akan menerima pemberitahuan **`Akses Rekap Nilai Terbatas`**. Hanya pemilik kelas dan **`ADMIN`** yang dapat mengakses rekap lengkap seluruh mahasiswa.

## 6.7 Kuota Layanan AI Khusus Dosen & Administrator

Kuota layanan kecerdasan buatan (`/api/ai`, konfigurasi `AI_QUOTA_CONFIG`) untuk staf lebih tinggi dibanding mahasiswa serta mencakup akses mode pembuat draf deskripsi video sebagaimana tertera pada **Tabel 6.4**.

**Tabel 6.4**: Kuota Layanan AI dan Endpoint Administratif Staf & Administrator

| Peran / Endpoint | Mode / Fungsi | Kuota & Ketentuan Operasional |
| :--- | :--- | :--- |
| **`GURU` — `/api/ai`** | Mode **`tutor`** | Maksimal **`20` permintaan / `15` menit** dan **`100` permintaan / `24` jam** (`maxDuration: 60` dtk). |
| **`GURU` — `/api/ai`** | Mode **`video-description`** | Maksimal **`5` permintaan / `15` menit** dan **`25` permintaan / `24` jam**. |
| **`ADMIN` — `/api/ai`** | Mode **`tutor`** | Maksimal **`30` permintaan / `15` menit** dan **`200` permintaan / `24` jam**. |
| **`ADMIN` — `/api/ai`** | Mode **`video-description`** | Maksimal **`30` permintaan / `15` menit** dan **`200` permintaan / `24` jam**. |
| **`ADMIN` — `/api/class-purge`** | Penghapusan permanen kelas | Khusus `ADMIN`; di lingkungan produksi (*production*) **wajib** mengaktifkan *environment variable* `ALLOW_CLASS_PURGE === 'true'`. |
| **Cron / Staf — `/api/publish-meetings`** | Promosi pertemuan `Scheduled` | Berjalan otomatis via Vercel Cron **`15 1 * * *`** (`01:15 UTC` / `08:15 WIB`); mempromosikan maks **`200`** pertemuan per eksekusi dan **melewati kelas `Archived`**. |

## 6.8 Panduan Administrator Sistem (`ADMIN`) & Audit Aturan Firestore

Selain memantau seluruh kelas dan kuota layanan pada **Tabel 6.4**, pengguna dengan peran **`ADMIN`** bertanggung jawab atas tiga tugas tata kelola tingkat sistem:
1. **Penerbitan Buku Panduan Global (`/manual-books?classId=SYSTEM`)**: Mengelola dan mengunggah berkas PDF panduan resmi tingkat institusi melalui Cloudinary signed upload (`folderType: 'manual_books'`) agar seluruh pengguna dapat mengaksesnya dari kartu **Buku Panduan LMS** di Beranda.
2. **Penghapusan Permanen Kelas Terkendali (`/api/class-purge`)**: Pembersihan permanen kelas beserta subkoleksinya hanya dapat dieksekusi oleh `ADMIN` dan terproteksi *safety lock* di produksi (`ALLOW_CLASS_PURGE === 'true'`) untuk mencegah penghapusan data akademik secara tidak sengaja.
3. **Audit & Sinkronisasi Aturan Keamanan Firestore (*Firestore Security Rules Drift*)**:
   - Pada repositori proyek, berkas aturan keamanan lokal `firestore.rules` terdiri atas **`653` baris** dan telah menyertakan **Section 14 (`attendance` dan `attendance_sessions`, baris `601–645`)** yang membatasi penulisan langsung klien hanya oleh pemilik kelas aktif (`isClassOwner`) serta melarang mahasiswa membaca token sesi QR secara langsung (`attendance_sessions` read khusus guru/admin).
   - Sementara itu, berkas pembanding snapshot aturan aktif awan `firestore.rules.cloud-active` terdiri atas **`608` baris** dan belum memuat **Section 14** tersebut. Apabila aturan lokal belum di-deploy ke proyek Firebase aktif, operasi tulis manual absensi atau pembacaan `attendance` langsung dari klien Flutter berisiko mengalami `PERMISSION_DENIED` karena terjatuh pada aturan global *deny-by-default*. Administrator wajib memastikan `firebase deploy --only firestore:rules` dijalankan setiap kali `firestore.rules` diperbarui agar aturan *cloud* sinkron dengan repositori.

---

# BAB VII — PENANGANAN MASALAH (*TROUBLESHOOTING*)

Bab ini merangkum daftar kendala yang paling sering dijumpai oleh pengguna maupun administrator beserta penyebab dan langkah penyelesaiannya.

## 7.1 Pemecahan Masalah Autentikasi, Profil, dan Sinkronisasi Peran

Panduan pemecahan masalah pada proses masuk, pendaftaran, verifikasi email, dan pembaruan profil tercantum pada **Tabel 7.1**.

**Tabel 7.1**: Matriks Pemecahan Masalah Autentikasi, Profil, dan Sinkronisasi Peran

| Permasalahan Umum | Kemungkinan Penyebab | Solusi |
| :--- | :--- | :--- |
| Muncul pesan *"Email belum terdaftar atau kata sandi salah"* saat masuk. | Salah mengetik email/kata sandi, atau akun baru hanya terdaftar lewat **Masuk dengan Google** tanpa kata sandi email. | Periksa ketikan menggunakan ikon mata pada kolom **Kata Sandi**, gunakan **Masuk dengan Google**, atau tekan **Daftar Sekarang** / **Lupa Kata Sandi?** (`Kirim Tautan Pemulihan`). |
| Tombol **Kirim Ulang Email** pada layar Verifikasi Email tidak dapat ditekan. | Jeda pengaman (*cooldown*) **`60` detik** masih berjalan, atau email sudah masuk ke folder *Spam*. | Tunggu hitungan mundur `60` detik selesai, periksa folder *Spam/Promosi*, klik tautan verifikasi, lalu tekan **`Saya Sudah Verifikasi`**. |
| Terdaftar dengan email `@mhs.unesa.ac.id` tetapi akun masih dianggap `UMUM` atau NIM tidak terisi otomatis. | Email belum diverifikasi, bagian depan email bukan angka NIM `8–15` digit, atau dokumen `users/{uid}/private/identity` sudah memiliki `nim_nip` manual. | Pastikan email telah diverifikasi dan tekan **`Keluar / Ganti Akun`** lalu masuk ulang, atau lengkapi kolom NIM pada layar **Lengkapi Profil** (`/complete-profile`). |
| Gagal mengganti kata sandi di menu **Profil** padahal saat registrasi berhasil dengan 6 karakter. | Menu ganti kata sandi di `/profile` mewajibkan minimal **`8` karakter** (sedangkan registrasi awal `/register` mengizinkan minimal `6` karakter). | Gunakan kata sandi baru minimal **`8` karakter** disertai kombinasi huruf dan angka, lalu ulangi proses simpan di `/profile`. |
| Peran akun sudah diubah Admin menjadi `GURU`, namun tombol buat kelas/kelola pertemuan belum muncul. | Token *Custom Claims* lokal pada perangkat masih menyimpan peran lama (`isRoleOutOfSync`). | Buka tab **Profil** $\rightarrow$ bagian **Sinkronisasi Peran (*Role Sync*)** $\rightarrow$ tekan ikon **Muat Ulang (*Refresh*)** atau keluar lalu masuk kembali. |

## 7.2 Pemecahan Masalah Kelas, Tugas, Ujian, dan Rekap Nilai

Panduan pemecahan masalah terkait kelas, tugas, kuis, dan rekap nilai tersedia pada **Tabel 7.2**.

**Tabel 7.2**: Matriks Pemecahan Masalah Kelas, Tugas, Ujian, dan Rekap Nilai

| Permasalahan Umum | Kemungkinan Penyebab | Solusi |
| :--- | :--- | :--- |
| Gagal bergabung ke kelas dengan pesan batas percobaan / ditolak. | Salah memasukkan kode `6–12` karakter sebanyak **`5` kali dalam `15` menit**, kelas berstatus **`Archived`**, atau akun pernah berstatus **`removed`**. | Tunggu jendela `15` menit berakhir, konfirmasikan ulang kode kelas 6–12 karakter kepada dosen, atau minta dosen memeriksa status kelas & keanggotaan Anda. |
| Kelas sudah muncul di Beranda dengan lencana oranye **`Menunggu`**, tetapi materi tidak dapat dibuka. | Pendaftaran menggunakan email publik (`UMUM`) sehingga keanggotaan masih berstatus **`pending`**. | Hubungi dosen pengampu agar menyetujui permintaan bergabung Anda melalui tab **Anggota Kelas** di kelas terkait. |
| Muncul pesan *"Ukuran berkas melebihi batas maksimal 10 MB"* atau tombol **Kumpulkan Tugas** nonaktif. | Ukuran file melebihi **`10 MB`**, format bukan `PDF/DOC/DOCX/ZIP`, atau berkas belum dipilih dari *File Picker*. | Kompres PDF/arsipkan file hingga `<= 10 MB`, pastikan ekstensi didukung, dan pilih berkas lewat **`Pilih Berkas dari Perangkat`** hingga nama & ukuran berkas muncul. |
| Pengiriman kuis (*Pretest/Posttest*) ditolak server saat diklik sangat cepat atau setelah waktu habis. | Pengiriman dilakukan dalam **`< 5` detik** (proteksi submit kosong) atau melewati masa toleransi jaringan **`60` detik** (`GRACE_PERIOD_MS`). | Pastikan seluruh soal telah dibaca & dijawab sebelum menekan kirim (lebih dari 5 detik), dan pantau penghitung waktu agar tidak melewati batas waktu + 60 detik toleransi. |
| Dosen rekan (*GURU* non-pemilik) melihat pesan **`Akses Rekap Nilai Terbatas`** pada tab **Rekap Nilai**. | Kebijakan keamanan sistem membatasi tampilan penuh tab **Rekap Nilai** hanya untuk **Pemilik Kelas** dan **`ADMIN`**. | Minta dosen pemilik kelas utama mengakses rekap nilai atau mengekspor informasi capaian yang dibutuhkan. |
| Kuis **`Published`** tidak bisa dikembalikan ke status **`Draft`** atau soal terakhir gagal dihapus. | Kuis sudah memiliki riwayat percobaan siswa (`attempts`) sehingga status terkunci demi integritas nilai, atau soal yang dihapus adalah soal aktif terakhir. | Pertahankan atau ubah status kuis ke **`Archived`**, atau tambahkan soal pengganti terlebih dahulu sebelum menghapus soal lama. |

## 7.3 Pemecahan Masalah Presensi QR, Video, Diskusi, dan Hutao-AI

Panduan pemecahan masalah untuk presensi QR, pemutar video, forum diskusi, dan layanan AI disajikan pada **Tabel 7.3**.

**Tabel 7.3**: Matriks Pemecahan Masalah Presensi QR, Video, Diskusi, dan Hutao-AI

| Permasalahan Umum | Kemungkinan Penyebab | Solusi |
| :--- | :--- | :--- |
| Muncul pesan *"Kode QR ini bukan untuk kelas ini"* atau *"Kode QR ini untuk pertemuan yang berbeda"*. | Memindai tangkapan layar QR dari kelas lain atau pertemuan yang bukan sedang dibuka. | Tutup pemindai, buka pertemuan & kelas yang sesuai jadwal hari ini, lalu pindai ulang QR Code yang ditampilkan pengajar. |
| Muncul pesan *"Tidak ditemukan kode QR pada gambar yang dipilih"* atau kamera ditolak perangkat. | Foto QR buram/terpotong terlalu rapat di tepi kotak QR, atau izin kamera perangkat belum diberikan. | Minta tangkapan layar QR yang utuh dan tajam, aktifkan izin kamera di Pengaturan ponsel, atau gunakan input **Kode Sesi Manual (`6` karakter)**. |
| Presensi melalui kode sesi atau QR ditolak karena sesi kedaluwarsa. | Sesi QR hanya berlaku **`15` menit** atau telah ditutup manual oleh dosen melalui **`Akhiri Sesi`**. | Minta dosen menekan **`Buat Sesi Baru`** atau mencatat kehadiran Anda secara manual pada tab **Absensi** (lalu klik **`Simpan`** pada banner kuning). |
| Tab **Hutao-AI** memblokir pengiriman pesan saat mahasiswa sedang membuka kuis. | Status pengguna terdeteksi sedang aktif mengerjakan ujian (`isActivelyTakingExam = true`). | Selesaikan dan kirimkan ujian (*Pretest/Posttest*) terlebih dahulu; akses **Hutao-AI** akan terbuka kembali secara otomatis setelah ujian berakhir. |
| Muncul peringatan kuota AI habis atau pesan gagal membuat utas/balasan di **Diskusi**. | Melebihi kuota peran (misal `USER` `10`/15m & `30`/24j), jeda antar-kirim belum lewat (`10s` utas / `3s` balasan), atau panjang karakter di luar rentang. | Tunggu jendela kuota/cooldown selesai, serta pastikan panjang judul utas `3–200`, isi utas `3–5000`, balasan `3–2000`, dan *prompt* AI `<= 1000` karakter. |

## 7.4 Pemecahan Masalah Teknis, Infrastruktur, dan Sinkronisasi Firestore

Panduan teknis tingkat lanjut bagi **Administrator (`ADMIN`)** dan pengembang sistem dirangkum pada **Tabel 7.4**.

**Tabel 7.4**: Matriks Pemecahan Masalah Teknis, Infrastruktur, dan Sinkronisasi Aturan Firestore

| Permasalahan Umum | Kemungkinan Penyebab | Solusi |
| :--- | :--- | :--- |
| Dosen atau mahasiswa mendapat `PERMISSION_DENIED` saat membaca `attendance` atau menyimpan manual status absensi di Firestore. | **Firestore Rules Drift (Section 14)**: Aturan *cloud* aktif masih setara `firestore.rules.cloud-active` (`608` baris) yang belum memuat **Section 14 (`attendance` & `attendance_sessions`, baris `601–645`)** dari `firestore.rules` (`653` baris). | Jalankan deployment aturan keamanan terbaru dari repositori (`firebase deploy --only firestore:rules`) dan perbarui berkas snapshot audit `firestore.rules.cloud-active`. |
| Unggahan tugas atau dokumen gagal sebelum mencapai Cloudinary (`/api/upload-sign` HTTP 429/403). | Permintaan tanda tangan melebihi **`MAX_SIGN_ATTEMPTS = 10` per `15` menit**, atau peran `USER` mencoba meminta tanda tangan selain `folderType === 'assignments'`. | Tunggu 15 menit bila terkena batas laju; pastikan klien hanya meminta `folderType: 'assignments'` untuk mahasiswa dan periksa kredensial environment Cloudinary di Vercel. |
| Pertemuan berstatus `Scheduled` belum berpindah ke `Published` meski jam terbit sudah lewat. | Jadwal otomatis Vercel Cron (`/api/publish-meetings`) berjalan harian pada `15 1 * * *` (`08:15 WIB`), kelas berstatus `Archived`, atau total antrean melebihi `200` dokumen per run. | Tekan ikon sinkronisasi jadwal (**`sync_rounded`**) pada tab **Materi** untuk memicu promosi manual segera, dan pastikan status kelas aktif (`Active`). |
| Layanan **Hutao-AI** mengembalikan galat `503` atau lambat saat trafik tinggi. | `GEMINI_API_KEY` belum dikonfigurasi pada Vercel, atau model utama `gemini-3.6-flash` mengalami pembatasan sehingga sistem menelusuri rantai fallback. | Periksa `GEMINI_API_KEY` di dashboard Vercel region `sin1`, lalu pantau log fallback model (`gemini-3.6-flash` $\rightarrow$ `gemini-3.5-flash` $\rightarrow$ `gemini-3.8-flash` $\rightarrow$ `gemini-3.5-flash-lite` $\rightarrow$ `gemini-flash-lite-latest`). |
| Kelas gagal dihapus permanen melalui `/api/class-purge` di lingkungan produksi. | *Safety guard* server menolak penghapusan karena environment variable `ALLOW_CLASS_PURGE` tidak bernilai `'true'`. | Verifikasi otorisasi `ADMIN`, aktifkan sementara `ALLOW_CLASS_PURGE=true` pada konfigurasi lingkungan Vercel saat pemeliharaan terencana, lalu matikan kembali setelah selesai. |

---

# BAB VIII — PENUTUP, RINGKASAN BATAS SISTEM, DAN GLOSARIUM

## 8.1 Ringkasan Batas Sistem & Kuota Operasional

Untuk memudahkan rujukan cepat selama operasional perkuliahan maupun pengujian sistem, seluruh batas teknis, kuota API, ukuran berkas, dan durasi timer **Farlean LMS** dirangkum pada **Tabel 8.1**.

**Tabel 8.1**: Ringkasan Batas Sistem, Kuota Layanan, dan Durasi Operasional Farlean LMS

| Kategori | Parameter Sistem | Nilai / Batasan Resmi |
| :--- | :--- | :--- |
| **Autentikasi & Profil** | Minimum kata sandi `/register` vs ganti sandi `/profile` | **`6` karakter** (`/register`) vs **`8` karakter** (`/profile`) |
| **Autentikasi & Profil** | Cooldown tombol **`Kirim Ulang Email`** | **`60` detik** |
| **Autentikasi & Profil** | Auto-fill NIM UNESA | Pola `^\d{8,15}@mhs\.unesa\.ac\.id$` (email terverifikasi, non-`ADMIN`) |
| **Kelas & Paginasi** | Kode bergabung kelas & batas percobaan gagal | **`6–12` karakter (`A–Z0–9`)**; maks **`5` gagal / `15` menit** |
| **Kelas & Paginasi** | Kode kelas buatan sistem & paginasi **Rekap Nilai** | **`8` karakter** acak; **`50` mahasiswa per halaman** |
| **Tugas & Unggah** | Format unggah tugas & batas ukuran file | **`PDF`, `DOC`, `DOCX`, `ZIP`**; maksimal **`10 MB`** |
| **Tugas & Unggah** | Batas tanda tangan unggah (`/api/upload-sign`) | Maksimal **`10` permintaan / `15` menit** |
| **Kuis & Soal** | Toleransi jaringan ujian & batas submit cepat | **`60` detik (`60.000 ms`)** *grace period*; blokir submit **`< 5.000 ms`** |
| **Kuis & Soal** | Validasi soal & kapasitas impor massal (Aiken/JSON) | Maks **`200` soal**/batch; **`2–10` opsi** (UI: `5` A–E) `<=500` kar; soal `<=2000` kar; bahas `<=1000` kar; poin `1–100` |
| **Presensi QR** | Masa berlaku sesi QR & panjang kode sesi manual | **`15` menit**; kode sesi **`6` karakter** alfanumerik |
| **Diskusi** | Utas baru (`/api/discussion-thread`) | Judul **`3–200`** kar; isi **`3–5000`** kar; maks **`10`/15m**, jeda **`10` dtk**/kelas |
| **Diskusi** | Balasan utas (`/api/discussion-reply`) | Isi **`3–2000`** kar; kedalaman **`1` tingkat**; maks **`30`/15m**, jeda **`3` dtk** |
| **Hutao-AI** | Panjang prompt, panjang konteks materi, & timeout fungsi | Prompt maks **`1.000`** kar; konteks maks **`8.000`** kar; `maxDuration` **`60` detik** |
| **Hutao-AI** | Kuota `USER` / `GURU` / `ADMIN` (`tutor` & `video-description`) | `USER`: `10`/15m, `30`/24j \| `GURU`: `20`/15m, `100`/24j (`video-description`: `5`/15m, `25`/24j) \| `ADMIN`: `30`/15m, `200`/24j |
| **Cron Publikasi** | Jadwal promosi pertemuan `Scheduled` (`/api/publish-meetings`) | Harian pukul **`01:15 UTC`** (`15 1 * * *`); maks **`200`** pertemuan per eksekusi |

## 8.2 Glosarium Istilah Teknis & Akademik

- ***Account Type* (Tipe Akun)**: Klasifikasi afiliasi pengguna berdasarkan domain email (`MAHASISWA`, `DOSEN`, atau `UMUM`) yang menentukan status persetujuan otomatis saat bergabung kelas.
- **Format Aiken**: Format teks standar penulisan soal pilihan ganda (`A.`, `B.`, ..., `ANSWER: X`) yang didukung fitur impor soal massal Farlean LMS.
- ***Custom Claims***: Atribut metadata peran terenkripsi di dalam token autentikasi Firebase Auth yang menjadi sumber kebenaran otorisasi (`effectiveRole`) bagi klien dan backend.
- **Algoritma *Fisher-Yates***: Algoritma pengacakan permutasi seragam (*unbiased shuffle*) yang digunakan pada fitur pembentukan kelompok acak untuk menjamin keadilan distribusi anggota.
- ***Grace Period***: Masa tenggang toleransi jaringan selama **`60` detik** pada backend penilaian (`/api/grade`) setelah waktu pengerjaan kuis berakhir agar *auto-submit* tidak gagal karena latensi internet.
- ***Longest-Match & Label Boundary***: Aturan pencocokan domain email paling spesifik dari kanan ke kiri per batas titik domain untuk mencegah pemalsuan domain institusi.
- **YouTube *oEmbed***: Protokol standar pengambilan metadata video (judul dan pratinjau) secara aman dari tautan YouTube saat dosen menambahkan video pembelajaran.
- ***Role Sync* (Sinkronisasi Peran)**: Mekanisme penyegaran token autentikasi di menu **Profil** untuk menyelaraskan perbedaan peran antara *Custom Claims* dan dokumen profil Firestore (`isRoleOutOfSync`).
- ***Soft-Delete***: Metode penonaktifan soal secara logis tanpa menghapus dokumen fisik dari basis data apabila soal tersebut sudah terikat pada riwayat percobaan ujian mahasiswa.
- ***Sticky Video Player***: Perilaku pemutar video yang tetap tersemat di bagian atas layar ketika pengguna menggulir area deskripsi atau catatan waktu di bawahnya.

## 8.3 Penutup

Dengan hadirnya **Buku Panduan Pengguna (*Manual Book*) Farlean LMS Versi 2.0**, diharapkan mahasiswa, dosen pengajar, dan administrator memiliki acuan kerja yang jelas, akurat, dan terstandar dalam memanfaatkan seluruh kemampuan platform pembelajaran Farlean LMS. Apabila ditemukan kendala teknis di luar cakupan **BAB VII**, silakan menghubungi Administrator sistem institusi atau tim pengembang Farlean Project.

---

*Hak Cipta © 2026 **Faraj Eugene Leander (NIM: 25050974183)** — Program Studi Pendidikan Teknologi Informasi, Universitas Negeri Surabaya (UNESA). Seluruh Hak Dilindungi Undang-Undang.*

