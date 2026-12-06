import 'package:flutter/material.dart';

/// Pembatas lebar responsif agar konten tetap terpusat dan nyaman dibaca
/// pada viewport desktop (>1024px) tanpa mengubah tampilan perangkat mobile.
class ResponsiveContainer extends StatelessWidget {
  static const double desktopBreakpoint = 1024;
  static const double authMaxWidth = 460;
  static const double contentMaxWidth = 1160;
  static const double readerMaxWidth = 820;

  static bool isDesktop(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= desktopBreakpoint;

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;

  const ResponsiveContainer({
    super.key,
    required this.child,
    this.maxWidth = contentMaxWidth,
    this.padding,
  });

  /// Varian khusus halaman autentikasi (Login, Register, dll.).
  const ResponsiveContainer.auth({
    super.key,
    required this.child,
    this.padding,
  }) : maxWidth = authMaxWidth;

  /// Varian khusus halaman konten utama (Dashboard, Materi, AI Tutor, dll.).
  const ResponsiveContainer.content({
    super.key,
    required this.child,
    this.padding,
  }) : maxWidth = contentMaxWidth;

  @override
  Widget build(BuildContext context) {
    Widget content = child;
    if (padding != null) {
      content = Padding(padding: padding!, child: content);
    }

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: content,
      ),
    );
  }
}
