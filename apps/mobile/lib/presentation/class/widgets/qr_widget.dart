import 'package:flutter/material.dart';
import 'package:qr/qr.dart';

class QrWidget extends StatelessWidget {
  final String data;
  final double size;
  final Color color;
  final Color backgroundColor;
  final EdgeInsetsGeometry padding;

  const QrWidget({
    super.key,
    required this.data,
    this.size = 200,
    this.color = const Color(0xFF0F172A),
    this.backgroundColor = Colors.white,
    this.padding = const EdgeInsets.all(12),
  });

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) {
      return SizedBox(
        width: size,
        height: size,
        child: const Center(child: Text('Data QR Kosong')),
      );
    }

    final qrCode = QrCode.fromData(
      data: data,
      errorCorrectLevel: QrErrorCorrectLevel.M,
    );

    return Container(
      width: size,
      height: size,
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black.withAlpha(20)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(15),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: CustomPaint(
        painter: _QrPainter(qrCode, color: color),
      ),
    );
  }
}

class _QrPainter extends CustomPainter {
  final QrCode qrCode;
  final Color color;

  _QrPainter(this.qrCode, {required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final qrImage = QrImage(qrCode);
    final count = qrImage.moduleCount;
    if (count == 0) return;

    final moduleSize = size.width / count;

    for (int x = 0; x < count; x++) {
      for (int y = 0; y < count; y++) {
        if (qrImage.isDark(y, x)) {
          final rect = Rect.fromLTWH(
            x * moduleSize,
            y * moduleSize,
            moduleSize + 0.2, // Small overlap to avoid antialiasing gaps
            moduleSize + 0.2,
          );
          canvas.drawRect(rect, paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.qrCode != qrCode;
  }
}
