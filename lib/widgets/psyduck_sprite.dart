import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Custom-drawn Psyduck character sprite with dynamic tilt, wing flap, and
/// dizzy red 'X' eyes on collision.
class PsyduckSprite extends StatelessWidget {
  const PsyduckSprite({
    super.key,
    this.velocity = 0.0,
    this.isGameOver = false,
    this.size = 56.0,
    this.tiltEnabled = true,
  });

  /// Vertical velocity in normalized units or pixels/sec.
  /// Negative values tilt Psyduck and its wing upward (flapping);
  /// positive values tilt downward (falling).
  final double velocity;

  /// When true, replaces Psyduck's wide eyes with red dizzy 'X' marks.
  final bool isGameOver;

  /// Bounding square size for the sprite.
  final double size;

  /// Whether to apply body pitch rotation based on [velocity].
  final bool tiltEnabled;

  double _computeTiltAngle() {
    if (!tiltEnabled) {
      return 0.0;
    }
    if (isGameOver) {
      return 0.45;
    }
    // Map velocity (approx -500..+650 px/s) to [-0.42, +0.62] radians.
    final normalized = (velocity / 520.0).clamp(-1.0, 1.2);
    if (normalized < 0) {
      return normalized * 0.42;
    }
    return normalized * 0.52;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Transform.rotate(
        angle: _computeTiltAngle(),
        child: CustomPaint(
          painter: _PsyduckPainter(
            velocity: velocity,
            isGameOver: isGameOver,
          ),
        ),
      ),
    );
  }
}

class _PsyduckPainter extends CustomPainter {
  _PsyduckPainter({
    required this.velocity,
    required this.isGameOver,
  });

  final double velocity;
  final bool isGameOver;

  static const Color _psyduckYellow = Color(0xFFFACC15);
  static const Color _psyduckHighlight = Color(0xFFFEF08A);
  static const Color _psyduckShadow = Color(0xFFEAB308);
  static const Color _beakCream = Color(0xFFFDE68A);
  static const Color _beakShadow = Color(0xFFFCD34D);
  static const Color _footOrange = Color(0xFFFB923C);
  static const Color _outlineColor = Color(0xFF0F172A);
  static const Color _dizzyRed = Color(0xFFEF4444);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final strokeWidth = math.max(1.6, w * 0.04);

    final outlinePaint = Paint()
      ..color = _outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 1. Little webbed feet tucked underneath
    _drawFeet(canvas, w, h, outlinePaint);

    // 2. Three black curved hairs on top of the head (behind head contour)
    _drawHeadHairs(canvas, w, h, strokeWidth);

    // 3. Plump yellow body & round head silhouette
    _drawBodyAndHead(canvas, w, h, outlinePaint);

    // 4. Wide eyes (or red dizzy X marks when game over)
    _drawEyes(canvas, w, h, strokeWidth);

    // 5. Cream duck beak with nostrils
    _drawBeak(canvas, w, h, outlinePaint, strokeWidth);

    // 6. Animated wing tilted upward when flapping (velocity < 0) or downward when falling
    _drawWing(canvas, w, h, outlinePaint);
  }

  void _drawFeet(Canvas canvas, double w, double h, Paint outlinePaint) {
    final footPaint = Paint()..color = _footOrange;

    final backFoot = Path()
      ..moveTo(w * 0.30, h * 0.84)
      ..quadraticBezierTo(w * 0.24, h * 0.94, w * 0.36, h * 0.95)
      ..quadraticBezierTo(w * 0.42, h * 0.92, w * 0.38, h * 0.84)
      ..close();
    canvas.drawPath(backFoot, footPaint);
    canvas.drawPath(backFoot, outlinePaint);

    final frontFoot = Path()
      ..moveTo(w * 0.48, h * 0.86)
      ..quadraticBezierTo(w * 0.48, h * 0.96, w * 0.62, h * 0.95)
      ..quadraticBezierTo(w * 0.65, h * 0.90, w * 0.56, h * 0.85)
      ..close();
    canvas.drawPath(frontFoot, footPaint);
    canvas.drawPath(frontFoot, outlinePaint);
  }

  void _drawHeadHairs(Canvas canvas, double w, double h, double strokeWidth) {
    final hairPaint = Paint()
      ..color = Colors.black
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2.0, strokeWidth * 1.15)
      ..strokeCap = StrokeCap.round;

    // Left hair tuft
    final hair1 = Path()
      ..moveTo(w * 0.40, h * 0.17)
      ..quadraticBezierTo(w * 0.31, h * 0.05, w * 0.24, h * 0.08);
    canvas.drawPath(hair1, hairPaint);

    // Middle hair tuft
    final hair2 = Path()
      ..moveTo(w * 0.46, h * 0.15)
      ..quadraticBezierTo(w * 0.43, h * 0.02, w * 0.36, h * 0.03);
    canvas.drawPath(hair2, hairPaint);

    // Right hair tuft
    final hair3 = Path()
      ..moveTo(w * 0.52, h * 0.16)
      ..quadraticBezierTo(w * 0.54, h * 0.04, w * 0.49, h * 0.04);
    canvas.drawPath(hair3, hairPaint);
  }

  void _drawBodyAndHead(Canvas canvas, double w, double h, Paint outlinePaint) {
    final bodyPaint = Paint()..color = _psyduckYellow;
    final shadowPaint = Paint()..color = _psyduckShadow;
    final highlightPaint = Paint()..color = _psyduckHighlight;

    // Tail tip on the left
    final tailPath = Path()
      ..moveTo(w * 0.14, h * 0.64)
      ..quadraticBezierTo(w * 0.04, h * 0.56, w * 0.08, h * 0.49)
      ..quadraticBezierTo(w * 0.16, h * 0.51, w * 0.21, h * 0.56)
      ..close();
    canvas.drawPath(tailPath, bodyPaint);
    canvas.drawPath(tailPath, outlinePaint);

    // Plump lower torso
    final torsoRect = Rect.fromCenter(
      center: Offset(w * 0.43, h * 0.64),
      width: w * 0.60,
      height: h * 0.48,
    );
    canvas.drawOval(torsoRect, bodyPaint);

    // Subtle lower belly shading
    canvas.save();
    canvas.clipPath(Path()..addOval(torsoRect));
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.36, h * 0.78),
        width: w * 0.58,
        height: h * 0.32,
      ),
      shadowPaint,
    );
    canvas.restore();
    canvas.drawOval(torsoRect, outlinePaint);

    // Chubby round head overlapping upper torso
    final headRect = Rect.fromCenter(
      center: Offset(w * 0.48, h * 0.36),
      width: w * 0.48,
      height: h * 0.42,
    );
    canvas.drawOval(headRect, bodyPaint);

    // Soft forehead highlight
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.42, h * 0.26),
        width: w * 0.18,
        height: h * 0.10,
      ),
      highlightPaint,
    );
    canvas.drawOval(headRect, outlinePaint);

    // Smooth blend over the neck seam
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.46, h * 0.52),
        width: w * 0.34,
        height: h * 0.16,
      ),
      bodyPaint,
    );
  }

  void _drawEyes(Canvas canvas, double w, double h, double strokeWidth) {
    final leftEyeCenter = Offset(w * 0.47, h * 0.31);
    final rightEyeCenter = Offset(w * 0.65, h * 0.31);
    final eyeRadiusX = w * 0.085;
    final eyeRadiusY = h * 0.095;

    if (isGameOver) {
      final xPaint = Paint()
        ..color = _dizzyRed
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(2.2, strokeWidth * 1.25)
        ..strokeCap = StrokeCap.round;

      void drawX(Offset center, double r) {
        canvas.drawLine(
          Offset(center.dx - r, center.dy - r),
          Offset(center.dx + r, center.dy + r),
          xPaint,
        );
        canvas.drawLine(
          Offset(center.dx + r, center.dy - r),
          Offset(center.dx - r, center.dy + r),
          xPaint,
        );
      }

      // Draw white dizzy eye backing first so red X pops cleanly
      final bgPaint = Paint()..color = Colors.white;
      final borderPaint = Paint()
        ..color = _outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth * 0.75;

      for (final center in [leftEyeCenter, rightEyeCenter]) {
        final rect = Rect.fromCenter(
          center: center,
          width: eyeRadiusX * 2,
          height: eyeRadiusY * 2,
        );
        canvas.drawOval(rect, bgPaint);
        canvas.drawOval(rect, borderPaint);
        drawX(center, w * 0.055);
      }
      return;
    }

    final scleraPaint = Paint()..color = Colors.white;
    final pupilPaint = Paint()..color = _outlineColor;
    final eyeBorder = Paint()
      ..color = _outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, strokeWidth * 0.7);

    for (final entry in [
      (leftEyeCenter, Offset(w * 0.018, -h * 0.005)),
      (rightEyeCenter, Offset(w * 0.020, h * 0.005)),
    ]) {
      final center = entry.$1;
      final pupilOffset = entry.$2;
      final rect = Rect.fromCenter(
        center: center,
        width: eyeRadiusX * 2,
        height: eyeRadiusY * 2,
      );
      canvas.drawOval(rect, scleraPaint);
      canvas.drawOval(rect, eyeBorder);
      // Signature tiny dazed Psyduck pupils
      canvas.drawCircle(center + pupilOffset, w * 0.025, pupilPaint);
    }
  }

  void _drawBeak(
    Canvas canvas,
    double w,
    double h,
    Paint outlinePaint,
    double strokeWidth,
  ) {
    final beakPaint = Paint()..color = _beakCream;
    final beakLowerPaint = Paint()..color = _beakShadow;

    final beakPath = Path()
      ..moveTo(w * 0.56, h * 0.39)
      ..quadraticBezierTo(w * 0.80, h * 0.34, w * 0.93, h * 0.43)
      ..quadraticBezierTo(w * 0.98, h * 0.50, w * 0.87, h * 0.54)
      ..quadraticBezierTo(w * 0.66, h * 0.56, w * 0.53, h * 0.49)
      ..quadraticBezierTo(w * 0.51, h * 0.44, w * 0.56, h * 0.39)
      ..close();

    canvas.drawPath(beakPath, beakPaint);

    // Lower bill shading
    canvas.save();
    canvas.clipPath(beakPath);
    canvas.drawRect(
      Rect.fromLTRB(w * 0.50, h * 0.47, w * 1.0, h * 0.58),
      beakLowerPaint,
    );
    canvas.restore();

    canvas.drawPath(beakPath, outlinePaint);

    // Subtle bill smile/separation line
    final billLine = Path()
      ..moveTo(w * 0.57, h * 0.48)
      ..quadraticBezierTo(w * 0.74, h * 0.50, w * 0.90, h * 0.47);
    canvas.drawPath(
      billLine,
      Paint()
        ..color = _outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.1, strokeWidth * 0.65)
        ..strokeCap = StrokeCap.round,
    );

    // Two small nostrils on top of the beak
    final nostrilPaint = Paint()..color = _outlineColor;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.73, h * 0.42),
        width: w * 0.032,
        height: h * 0.022,
      ),
      nostrilPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.81, h * 0.43),
        width: w * 0.030,
        height: h * 0.022,
      ),
      nostrilPaint,
    );
  }

  void _drawWing(Canvas canvas, double w, double h, Paint outlinePaint) {
    final wingPaint = Paint()..color = _psyduckHighlight;
    final pivot = Offset(w * 0.36, h * 0.58);

    // Upward tilt when flapping (velocity < 0), downward when falling (velocity >= 0)
    final double wingAngle;
    if (isGameOver) {
      wingAngle = 0.50;
    } else if (velocity < 0) {
      final flapStrength = (-velocity / 400.0).clamp(0.35, 1.0);
      wingAngle = -0.68 * flapStrength;
    } else {
      final fallStrength = (velocity / 450.0).clamp(0.15, 1.0);
      wingAngle = 0.48 * fallStrength;
    }

    canvas.save();
    canvas.translate(pivot.dx, pivot.dy);
    canvas.rotate(wingAngle);

    final wingPath = Path()
      ..moveTo(0, -h * 0.05)
      ..quadraticBezierTo(-w * 0.16, -h * 0.02, -w * 0.19, h * 0.08)
      ..quadraticBezierTo(-w * 0.11, h * 0.15, w * 0.05, h * 0.07)
      ..quadraticBezierTo(w * 0.08, 0, 0, -h * 0.05)
      ..close();

    canvas.drawPath(wingPath, wingPaint);
    canvas.drawPath(wingPath, outlinePaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PsyduckPainter oldDelegate) {
    return oldDelegate.velocity != velocity ||
        oldDelegate.isGameOver != isGameOver;
  }
}
