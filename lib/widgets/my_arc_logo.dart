import 'package:flutter/material.dart';

/// Displays the official My Arc emblem cleanly cropped to its rounded squircle
/// (eliminating any outer margin) with crisp rendering at every size.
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
    final radius = BorderRadius.circular(size * 0.24);
    final brightness = brightnessOverride ?? Theme.of(context).brightness;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF0E1525),
        borderRadius: radius,
        border: showBorder
            ? Border.all(
                color: brightness == Brightness.dark
                    ? Colors.white.withValues(alpha: 0.14)
                    : Colors.black.withValues(alpha: 0.10),
                width: (size * 0.03).clamp(0.8, 1.6),
              )
            : null,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0E1525).withValues(alpha: 0.25),
            blurRadius: size * 0.18,
            offset: Offset(0, size * 0.06),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Image.asset(
          'assets/images/my_arc_icon.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, __, ___) => _FallbackArcPainterWidget(size: size),
        ),
      ),
    );
  }
}

class _FallbackArcPainterWidget extends StatelessWidget {
  final double size;
  const _FallbackArcPainterWidget({required this.size});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _FallbackArcPainter(),
    );
  }
}

class _FallbackArcPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final w = size.width;
    final h = size.height;
    final arcPath = Path()
      ..moveTo(w * 0.20, h * 0.74)
      ..quadraticBezierTo(w * 0.62, h * 0.72, w * 0.76, h * 0.30)
      ..quadraticBezierTo(w * 0.69, h * 0.80, w * 0.20, h * 0.74)
      ..close();
    final arcPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [Color(0xFF10B981), Color(0xFF38BDF8), Color(0xFFF59E0B)],
      ).createShader(rect);
    canvas.drawPath(arcPath, arcPaint);
    canvas.drawCircle(
      Offset(w * 0.76, h * 0.21),
      w * 0.044,
      Paint()..color = const Color(0xFFFEF08A),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
