import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Signature visual for "My Arc": a living luminous arc that fills as you complete
/// today's tasks, prayers, and focus minutes — giving tactile, feel-good momentum.
class DailyArcGauge extends StatelessWidget {
  final double progress; // 0.0 .. 1.0
  final int tasksDone;
  final int prayersDone;
  final int focusMinutes;

  const DailyArcGauge({
    super.key,
    required this.progress,
    required this.tasksDone,
    required this.prayersDone,
    required this.focusMinutes,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pct = (progress * 100).round().clamp(0, 100);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 68,
            height: 68,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0)),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutCubic,
              builder: (ctx, val, child) => CustomPaint(
                painter: _ArcRingPainter(
                  progress: val,
                  trackColor: theme.colorScheme.onSurface.withValues(alpha: 0.08),
                ),
                child: Center(
                  child: Text(
                    '$pct%',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _ArcMetric(
                  value: '$tasksDone',
                  label: 'Done',
                  color: ArcColors.sky,
                ),
                _ArcMetric(
                  value: '$prayersDone/5',
                  label: 'Namaz',
                  color: ArcColors.emerald,
                ),
                _ArcMetric(
                  value: '${focusMinutes}m',
                  label: 'Focus',
                  color: ArcColors.amber,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ArcMetric extends StatelessWidget {
  final String value;
  final String label;
  final Color color;

  const _ArcMetric({
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: color,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class _ArcRingPainter extends CustomPainter {
  final double progress;
  final Color trackColor;

  _ArcRingPainter({required this.progress, required this.trackColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - 8) / 2;
    const startAngle = math.pi * 0.78;
    const sweepTotal = math.pi * 1.44;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepTotal,
      false,
      trackPaint,
    );

    if (progress > 0.01) {
      final rect = Rect.fromCircle(center: center, radius: radius);
      final arcPaint = Paint()
        ..shader = const SweepGradient(
          startAngle: startAngle,
          endAngle: startAngle + sweepTotal,
          colors: [ArcColors.emerald, ArcColors.sky, ArcColors.amber],
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        rect,
        startAngle,
        sweepTotal * progress,
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ArcRingPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.trackColor != trackColor;
}
