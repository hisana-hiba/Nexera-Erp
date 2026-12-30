import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Nexera logo, traced from the brand file so it stays sharp at any size.
class NexLogo extends StatelessWidget {
  const NexLogo({
    super.key,
    this.size = 22,
    this.showWord = true,
    this.color = AppColors.brand,
  });

  final double size;
  final bool showWord;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final box = showWord ? _LogoPainter.full : _LogoPainter.mark;
    final height = showWord ? size * 1.15 : size;
    return Semantics(
      label: 'Nexera',
      image: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: CustomPaint(
          size: Size(height * box.width / box.height, height),
          painter: _LogoPainter(color: color, showWord: showWord),
        ),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter({required this.color, required this.showWord});

  final Color color;
  final bool showWord;

  // Coordinates are those of the original 256 x 62 artwork.
  static const mark = Rect.fromLTRB(13.6, 3.8, 59.4, 52.2);
  static const full = Rect.fromLTRB(13.6, 3.8, 242.2, 52.2);

  @override
  void paint(Canvas canvas, Size size) {
    final box = showWord ? full : mark;
    canvas.scale(size.width / box.width, size.height / box.height);
    canvas.translate(-box.left, -box.top);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.7
      ..color = color;
    const corner = Radius.circular(3);

    // Front triangle, then the panel folding out behind it.
    canvas.drawPath(
      Path()
        ..moveTo(15.8, 30)
        ..lineTo(15.8, 16.9)
        ..arcToPoint(const Offset(20.2, 14.3), radius: corner)
        ..lineTo(45.8, 29.6)
        ..arcToPoint(const Offset(45.8, 34.5), radius: corner)
        ..lineTo(20.2, 49.3)
        ..arcToPoint(const Offset(15.8, 46.8), radius: corner)
        ..close(),
      pen,
    );
    canvas.drawPath(
      Path()
        ..moveTo(30.2, 20.1)
        ..lineTo(52.9, 6.5)
        ..arcToPoint(const Offset(57.2, 9), radius: corner)
        ..lineTo(57.2, 39)
        ..arcToPoint(const Offset(52.8, 41.2), radius: corner)
        ..lineTo(43.6, 35.8),
      pen,
    );
    if (!showWord) return;

    pen.strokeWidth = 3.5;
    // n
    canvas.drawPath(
      Path()
        ..moveTo(76.8, 44.6)
        ..lineTo(76.8, 24.4)
        ..arcToPoint(
          const Offset(100.7, 24.4),
          radius: const Radius.circular(11.95),
        )
        ..lineTo(100.7, 44.6),
      pen,
    );
    _e(canvas, pen, 119.7);
    // x
    canvas.save();
    canvas.clipRect(const Rect.fromLTRB(130, 19.3, 162, 44.6));
    canvas.drawLine(const Offset(135.2, 17.6), const Offset(159.2, 46.4), pen);
    canvas.drawLine(const Offset(159.2, 17.6), const Offset(135.2, 46.4), pen);
    canvas.restore();
    _e(canvas, pen, 174.5);
    // r
    canvas.drawPath(
      Path()
        ..moveTo(193.6, 44.6)
        ..lineTo(193.6, 29.2)
        ..arcToPoint(
          const Offset(211, 29.2),
          radius: const Radius.circular(8.7),
        )
        ..lineTo(211, 30),
      pen,
    );
    // a
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(228.3, 31.8),
        width: 23.4,
        height: 22.8,
      ),
      pen,
    );
    canvas.drawLine(const Offset(240, 31), const Offset(240, 44.6), pen);
  }

  void _e(Canvas canvas, Paint pen, double x) {
    canvas.drawArc(
      Rect.fromCenter(center: Offset(x, 31.8), width: 23.2, height: 22.8),
      0.1,
      -5.88,
      false,
      pen,
    );
    canvas.drawLine(
      Offset(x - 11, 31.5),
      Offset(x + 13.3, 31.5),
      pen..strokeWidth = 3,
    );
    pen.strokeWidth = 3.5;
  }

  @override
  bool shouldRepaint(_LogoPainter old) =>
      old.color != color || old.showWord != showWord;
}
