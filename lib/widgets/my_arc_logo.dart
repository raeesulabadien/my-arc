import 'package:flutter/material.dart';

/// Crisp, resolution-independent vector rendition of the My Arc logo.
/// Automatically adapts between Dark Mode (matte obsidian) and Light Mode (pearl white).
class MyArcLogo extends StatelessWidget {
  final double size;
  final bool showBorder;
  final Brightness? brightnessOverride;

  const MyArcLogo({
    super.key,
    this.size = 36,
    this.showBorder = true,
    this.brightnessOverride,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = brightnessOverride ?? Theme.of(context).brightness;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _MyArcLogoPainter(
          showBorder: showBorder,
          isLight: brightness == Brightness.light,
        ),
      ),
    );
  }
}

class _MyArcLogoPainter extends CustomPainter {
  final bool showBorder;
  final bool isLight;

  _MyArcLogoPainter({required this.showBorder, required this.isLight});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(size.width * 0.24));

    // Adaptive matte background: pearl white in Light Mode, matte obsidian in Dark Mode
    final bgPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isLight
            ? const [Color(0xFFFFFFFF), Color(0xFFF1F1F4)]
            : const [Color(0xFF0E0E10), Color(0xFF1C1C20)],
      ).createShader(rect);
    canvas.drawRRect(rrect, bgPaint);

    if (showBorder) {
      final borderPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (size.width * 0.032).clamp(0.9, 2.0)
        ..color = isLight
            ? Colors.black.withValues(alpha: 0.09)
            : Colors.white.withValues(alpha: 0.13);
      canvas.drawRRect(rrect.deflate(size.width * 0.025), borderPaint);
    }

    final w = size.width;
    final h = size.height;
    final arcPath = Path()
      ..moveTo(w * 0.20, h * 0.74)
      ..quadraticBezierTo(w * 0.62, h * 0.72, w * 0.76, h * 0.30)
      ..quadraticBezierTo(w * 0.69, h * 0.80, w * 0.20, h * 0.74)
      ..close();

    final arcColors = isLight
        ? const [Color(0xFF059669), Color(0xFF0284C7), Color(0xFFD97706)]
        : const [Color(0xFF10B981), Color(0xFF38BDF8), Color(0xFFF59E0B)];

    if (!isLight) {
      final glowPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: arcColors,
        ).createShader(rect)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.055);
      canvas.drawPath(arcPath, glowPaint);
    }

    final arcPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: arcColors,
      ).createShader(rect);
    canvas.drawPath(arcPath, arcPaint);

    // Peak progress dot
    final dotCenter = Offset(w * 0.76, h * 0.21);
    if (!isLight) {
      final dotGlow = Paint()
        ..color = const Color(0xFFFDE047).withValues(alpha: 0.55)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.05);
      canvas.drawCircle(dotCenter, w * 0.055, dotGlow);
    }

    final dotPaint = Paint()
      ..color = isLight ? const Color(0xFFD97706) : const Color(0xFFFEF08A);
    canvas.drawCircle(dotCenter, w * 0.044, dotPaint);
  }

  @override
  bool shouldRepaint(covariant _MyArcLogoPainter oldDelegate) =>
      oldDelegate.showBorder != showBorder || oldDelegate.isLight != isLight;
}
