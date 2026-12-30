import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import 'app_icons.dart';

/// Draws [icon] as a solid shape with depth: a darker edge below a lit face.
void _paintSolid(
  Canvas canvas,
  IconData icon, {
  required Offset center,
  required double size,
  required List<Color> colors,
  double turn = 0,
  double depth = 0.07,
}) {
  final edge = Color.lerp(colors.last, AppColors.deep, 0.45)!;
  TextPainter glyph(Paint paint) => TextPainter(
    textDirection: TextDirection.ltr,
    text: TextSpan(
      text: String.fromCharCode(icon.codePoint),
      style: TextStyle(
        fontFamily: icon.fontFamily,
        package: icon.fontPackage,
        fontSize: size,
        height: 1,
        foreground: paint,
      ),
    ),
  )..layout();

  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.rotate(turn);
  final side = glyph(Paint()..color = edge);
  final origin = Offset(-side.width / 2, -side.height / 2);
  final steps = math.max(2, (size * depth).round());
  for (var i = steps; i > 0; i--) {
    side.paint(canvas, origin + Offset(i * 0.45, i.toDouble()));
  }
  final face = glyph(
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ).createShader(origin & side.size),
  );
  face.paint(canvas, origin);
  side.dispose();
  face.dispose();
  canvas.restore();
}

/// Service illustration: a job card surrounded by tools, parts and a quality
/// shield. It is drawn in code, so it stays sharp at any size.
class ServiceScene extends StatelessWidget {
  const ServiceScene({super.key, this.workbench = false});

  /// Shows a laptop on the stand in place of the job card.
  final bool workbench;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(painter: _ScenePainter(workbench)),
      ),
    );
  }
}

class _ScenePainter extends CustomPainter {
  const _ScenePainter(this.workbench);

  final bool workbench;

  static const _mint = [Color(0xFFFFF1F4), Color(0xFFF0A9BA)];
  static const _teal = [Color(0xFFEE8FA6), Color(0xFFB23C59)];
  static const _gold = [Color(0xFFFFD98A), Color(0xFFE09A2B)];
  static const _coral = [Color(0xFFFFC2A6), Color(0xFFE0704A)];

  @override
  void paint(Canvas canvas, Size size) {
    // The scene is laid out on a 200 x 200 board and scaled to fit.
    final scale = size.shortestSide / 200;
    canvas.translate(
      (size.width - 200 * scale) / 2,
      (size.height - 200 * scale) / 2,
    );
    canvas.scale(scale);

    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = const Color(0x33F7D6DC);
    canvas.drawCircle(
      const Offset(104, 98),
      92,
      Paint()..color = const Color(0x17F7D6DC),
    );
    canvas.drawCircle(const Offset(104, 98), 70, ring);
    canvas.drawCircle(const Offset(104, 98), 92, ring);

    // Stand
    canvas.drawOval(
      const Rect.fromLTWH(26, 160, 156, 30),
      Paint()..color = const Color(0x5A24040D),
    );
    canvas.drawOval(
      const Rect.fromLTWH(30, 152, 148, 28),
      Paint()..color = const Color(0xFF7C2239),
    );
    canvas.drawOval(
      const Rect.fromLTWH(30, 148, 148, 28),
      Paint()..color = const Color(0xFFA83A55),
    );

    _paintSolid(
      canvas,
      NexIcons.settingsRounded,
      center: const Offset(150, 62),
      size: 74,
      colors: _teal,
      turn: 0.2,
    );
    workbench ? _laptop(canvas) : _jobCard(canvas);
    _paintSolid(
      canvas,
      NexIcons.build,
      center: const Offset(44, 116),
      size: 70,
      colors: _gold,
      turn: -0.35,
    );
    _paintSolid(
      canvas,
      NexIcons.inventory2Rounded,
      center: const Offset(150, 140),
      size: 58,
      colors: _coral,
      turn: 0.06,
    );
    _paintSolid(
      canvas,
      NexIcons.verifiedUserRounded,
      center: const Offset(54, 48),
      size: 46,
      colors: _mint,
      turn: -0.16,
    );

    final spark = Paint()..color = const Color(0xFFFFD98A);
    _spark(canvas, const Offset(98, 14), 6, spark);
    _spark(canvas, const Offset(186, 104), 5, spark);
    canvas.drawCircle(
      const Offset(18, 84),
      3,
      Paint()..color = const Color(0xFFF7D6DC),
    );
  }

  void _laptop(Canvas canvas) {
    canvas.save();
    canvas.translate(102, 104);
    canvas.scale(1.18);
    _paintLaptop(canvas);
    canvas.restore();
  }

  void _jobCard(Canvas canvas) {
    canvas.save();
    canvas.translate(100, 96);
    canvas.rotate(0.07);
    RRect box(double x, double y, double w, double h, double r) =>
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));
    canvas.drawRRect(
      box(-35, -50, 76, 112, 12),
      Paint()..color = const Color(0xFF5A1528),
    );
    canvas.drawRRect(
      box(-38, -54, 76, 112, 12),
      Paint()..color = const Color(0xFFCC5671),
    );
    canvas.drawRRect(
      box(-32, -46, 64, 98, 7),
      Paint()..color = const Color(0xFFFFFBFC),
    );
    canvas.drawRRect(
      box(-15, -61, 30, 15, 6),
      Paint()..color = const Color(0xFFFFCB66),
    );
    canvas.drawCircle(
      const Offset(0, -54),
      2.6,
      Paint()..color = const Color(0xFF8C5808),
    );
    final tick = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.white;
    for (var i = 0; i < 4; i++) {
      final y = -32.0 + i * 20;
      final done = i < 3;
      canvas.drawRRect(
        box(-26, y, 13, 13, 4.5),
        Paint()
          ..color = done ? const Color(0xFFB23C59) : const Color(0xFFF0D5DB),
      );
      if (done) {
        canvas.drawPath(
          Path()
            ..moveTo(-23, y + 6.6)
            ..lineTo(-20.4, y + 9.2)
            ..lineTo(-16, y + 4),
          tick,
        );
      }
      canvas.drawRRect(
        box(-8, y + 1, i.isEven ? 33 : 26, 4.4, 2.2),
        Paint()..color = const Color(0xFFD9A3B0),
      );
      canvas.drawRRect(
        box(-8, y + 8, i.isEven ? 20 : 29, 3.4, 1.7),
        Paint()..color = const Color(0xFFF0D5DB),
      );
    }
    canvas.restore();
  }

  void _spark(Canvas canvas, Offset c, double r, Paint paint) {
    canvas.drawPath(
      Path()
        ..moveTo(c.dx, c.dy - r)
        ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
        ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r),
      paint,
    );
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.workbench != workbench;
}

RRect _box(double x, double y, double w, double h, double r) =>
    RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));

Paint _shade(Rect rect, List<Color> colors) => Paint()
  ..shader = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: colors,
  ).createShader(rect);

const _screen = [Color(0xFFF08CA3), Color(0xFF8E2B44)];
const _shell = Color(0xFF3A0A17);
const _glare = Color(0x33FFFFFF);

/// Small tick badge shown on device screens.
void _screenTick(Canvas canvas, Offset c, double r) {
  canvas.drawCircle(c, r, Paint()..color = Colors.white);
  canvas.drawPath(
    Path()
      ..moveTo(c.dx - r * 0.42, c.dy + r * 0.04)
      ..lineTo(c.dx - r * 0.1, c.dy + r * 0.36)
      ..lineTo(c.dx + r * 0.46, c.dy - r * 0.32),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.28
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFFB23C59),
  );
}

/// Laptop centred on the origin, about 84 wide.
void _paintLaptop(Canvas canvas) {
  canvas.drawRRect(_box(-32, -30, 64, 46, 5), Paint()..color = _shell);
  const view = Rect.fromLTWH(-28.5, -26.5, 57, 38);
  canvas.drawRRect(_box(-28.5, -26.5, 57, 38, 2.5), _shade(view, _screen));
  canvas.drawPath(
    Path()
      ..moveTo(-28.5, -26.5)
      ..lineTo(-4, -26.5)
      ..lineTo(-22, 11.5)
      ..lineTo(-28.5, 11.5)
      ..close(),
    Paint()..color = _glare,
  );
  _screenTick(canvas, const Offset(0, -7.5), 9);
  canvas.drawRRect(
    _box(-42, 16, 84, 7, 3.5),
    Paint()..color = const Color(0xFFF3C4CE),
  );
  canvas.drawRRect(
    _box(-42, 19.5, 84, 3.5, 1.75),
    Paint()..color = const Color(0xFFD48A9B),
  );
  canvas.drawRRect(
    _box(-9, 16, 18, 2.4, 1.2),
    Paint()..color = const Color(0xFFD48A9B),
  );
}

void _paintPhone(Canvas canvas) {
  canvas.drawRRect(_box(-18, -34, 36, 68, 8), Paint()..color = _shell);
  const view = Rect.fromLTWH(-15, -31, 30, 62);
  canvas.drawRRect(_box(-15, -31, 30, 62, 5.5), _shade(view, _screen));
  canvas.save();
  canvas.clipRRect(_box(-15, -31, 30, 62, 5.5));
  canvas.drawPath(
    Path()
      ..moveTo(-15, -31)
      ..lineTo(5, -31)
      ..lineTo(-15, 12)
      ..close(),
    Paint()..color = _glare,
  );
  canvas.restore();
  canvas.drawRRect(_box(-5, -28, 10, 3, 1.5), Paint()..color = _shell);
  _screenTick(canvas, const Offset(0, 1), 8.5);
  canvas.drawRRect(
    _box(-6, 25.5, 12, 1.8, 0.9),
    Paint()..color = const Color(0xB3FFFFFF),
  );
}

void _paintDisplay(Canvas canvas) {
  canvas.drawRRect(
    _box(-13, 27, 26, 4, 2),
    Paint()..color = const Color(0xFFD48A9B),
  );
  canvas.drawRect(
    const Rect.fromLTWH(-4, 19, 8, 9),
    Paint()..color = const Color(0xFFF3C4CE),
  );
  canvas.drawRRect(_box(-39, -29, 78, 50, 5), Paint()..color = _shell);
  const view = Rect.fromLTWH(-36, -26, 72, 44);
  canvas.drawRRect(_box(-36, -26, 72, 44, 2.5), _shade(view, _screen));
  canvas.drawPath(
    Path()
      ..moveTo(-36, -26)
      ..lineTo(-6, -26)
      ..lineTo(-26, 18)
      ..lineTo(-36, 18)
      ..close(),
    Paint()..color = _glare,
  );
  _screenTick(canvas, const Offset(0, -4), 9.5);
}

/// Kinds of device the app draws.
enum DeviceArt { phone, laptop, display }

/// Drawing of a serviced device, sized to fill its box.
class DeviceGraphic extends StatelessWidget {
  const DeviceGraphic(this.kind, {super.key});

  final DeviceArt kind;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _DevicePainter(kind),
      child: const SizedBox.expand(),
    ),
  );
}

class _DevicePainter extends CustomPainter {
  const _DevicePainter(this.kind);

  final DeviceArt kind;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.shortestSide / 100);
    switch (kind) {
      case DeviceArt.phone:
        canvas.rotate(0.14);
        _paintPhone(canvas);
      case DeviceArt.laptop:
        _paintLaptop(canvas);
      case DeviceArt.display:
        _paintDisplay(canvas);
    }
  }

  @override
  bool shouldRepaint(_DevicePainter old) => old.kind != kind;
}

/// Wine-coloured backdrop with soft light, used behind the sign-in screens.
class NexBackdrop extends StatelessWidget {
  const NexBackdrop({super.key});

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [Color(0xFFB23C59), Color(0xFF6D1D32), Color(0xFF2E0813)],
        stops: [0, 0.42, 1],
      ),
    ),
    child: SizedBox.expand(),
  );
}

/// Quiet line pattern behind dark page headers.
class NexHeaderArt extends StatelessWidget {
  const NexHeaderArt({super.key});

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [AppColors.deep, Color(0xFFB23C59)],
        ),
      ),
      child: ClipRect(
        child: CustomPaint(painter: _HeaderPainter(), child: SizedBox.expand()),
      ),
    );
  }
}

class _HeaderPainter extends CustomPainter {
  const _HeaderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width - 36, size.height * 0.1);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (var i = 0; i < 5; i++) {
      canvas.drawCircle(
        center,
        44.0 + i * 30,
        line..color = AppColors.accent.withValues(alpha: 0.16 - i * 0.026),
      );
    }
  }

  @override
  bool shouldRepaint(_HeaderPainter old) => false;
}
