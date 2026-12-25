import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/habit_models.dart';
import '../theme/app_theme.dart';

/// Signature unified centerpiece for "My Arc":
/// Combines the luminous Daily Arc gauge, key momentum metrics, and a crisp
/// 1-tap Namaz strip (tap anywhere on the pill to toggle immediately; long-press for Jama'ah/Qaza/Missed).
class DailyArcGauge extends StatelessWidget {
  final double progress; // 0.0 .. 1.0
  final int tasksDone;
  final int prayersDone;
  final int focusMinutes;
  final Map<String, PrayerStatus>? prayerStatuses;
  final void Function(String prayerName)? onTogglePrayer;
  final void Function(String prayerName)? onLongPressPrayer;

  const DailyArcGauge({
    super.key,
    required this.progress,
    required this.tasksDone,
    required this.prayersDone,
    required this.focusMinutes,
    this.prayerStatuses,
    this.onTogglePrayer,
    this.onLongPressPrayer,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final pct = (progress * 100).round().clamp(0, 100);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.colorScheme.outline),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.04),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Row(
              children: [
                SizedBox(
                  width: 76,
                  height: 76,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0)),
                    duration: const Duration(milliseconds: 520),
                    curve: Curves.easeOutCubic,
                    builder: (ctx, val, child) => CustomPaint(
                      painter: _ArcRingPainter(
                        progress: val,
                        trackColor: theme.colorScheme.onSurface.withValues(alpha: 0.08),
                        showGlow: isDark,
                      ),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$pct%',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                            Text(
                              'ARC',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                                color: theme.textTheme.bodySmall?.color,
                              ),
                            ),
                          ],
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
          ),
          if (prayerStatuses != null && prayerStatuses!.isNotEmpty) ...[
            Divider(
              height: 1,
              color: theme.colorScheme.outline.withValues(alpha: 0.65),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Row(
                children: prayerStatuses!.entries.map((entry) {
                  final status = entry.value;
                  final done = status.isCompleted;
                  final missed = status == PrayerStatus.missed;
                  final pillColor = done
                      ? (status == PrayerStatus.qaza ? ArcColors.amber : ArcColors.emerald)
                      : (missed ? ArcColors.coral : theme.textTheme.bodySmall?.color);

                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Material(
                        color: done
                            ? (pillColor ?? ArcColors.emerald)
                                .withValues(alpha: isDark ? 0.16 : 0.12)
                            : (missed
                                ? ArcColors.coral.withValues(alpha: isDark ? 0.14 : 0.10)
                                : theme.colorScheme.onSurface.withValues(alpha: 0.03)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: done || missed
                                ? (pillColor ?? ArcColors.emerald).withValues(alpha: 0.42)
                                : theme.colorScheme.outline.withValues(alpha: 0.5),
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: onTogglePrayer != null ? () => onTogglePrayer!(entry.key) : null,
                          onLongPress: onLongPressPrayer != null
                              ? () => onLongPressPrayer!(entry.key)
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  entry.key,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: done || missed ? FontWeight.w700 : FontWeight.w600,
                                    color: done || missed
                                        ? pillColor
                                        : theme.textTheme.bodySmall?.color,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: done
                                        ? pillColor
                                        : (missed
                                            ? ArcColors.coral.withValues(alpha: 0.2)
                                            : theme.colorScheme.onSurface.withValues(alpha: 0.07)),
                                  ),
                                  child: Icon(
                                    done
                                        ? Icons.check_rounded
                                        : (missed ? Icons.close_rounded : Icons.circle_outlined),
                                    size: 14,
                                    color: done
                                        ? Colors.white
                                        : (missed
                                            ? ArcColors.coral
                                            : theme.textTheme.bodySmall?.color
                                                ?.withValues(alpha: 0.45)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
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
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: color,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 3),
        Text(label, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class _ArcRingPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final bool showGlow;

  _ArcRingPainter({
    required this.progress,
    required this.trackColor,
    required this.showGlow,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - 10) / 2;
    const startAngle = math.pi * 0.78;
    const sweepTotal = math.pi * 1.44;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.5
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, startAngle, sweepTotal, false, trackPaint);

    if (progress > 0.01) {
      final sweep = sweepTotal * progress;
      final gradient = const SweepGradient(
        startAngle: startAngle,
        endAngle: startAngle + sweepTotal,
        colors: ArcColors.arcGradient,
      );

      if (showGlow) {
        final glowPaint = Paint()
          ..shader = gradient.createShader(rect)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8.5
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
        canvas.drawArc(rect, startAngle, sweep, false, glowPaint);
      }

      final arcPaint = Paint()
        ..shader = gradient.createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.5
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, startAngle, sweep, false, arcPaint);

      final tipAngle = startAngle + sweep;
      final tip = Offset(
        center.dx + radius * math.cos(tipAngle),
        center.dy + radius * math.sin(tipAngle),
      );
      canvas.drawCircle(tip, 3.2, Paint()..color = const Color(0xFFFEF08A));
    }
  }

  @override
  bool shouldRepaint(covariant _ArcRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.showGlow != showGlow;
}
