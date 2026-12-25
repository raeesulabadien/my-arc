import 'package:flutter/material.dart';

/// Displays the official geometric folded-ribbon My Arc emblem on a crisp
/// circular badge with subtle elevation, harmonizing with the Cyan-Cobalt theme.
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
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: showBorder
            ? Border.all(
                color: brightness == Brightness.dark
                    ? const Color(0xFF54C5F8).withValues(alpha: 0.35)
                    : const Color(0xFF0284C7).withValues(alpha: 0.18),
                width: (size * 0.032).clamp(0.8, 1.5),
              )
            : null,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0284C7).withValues(alpha: brightness == Brightness.dark ? 0.28 : 0.16),
            blurRadius: size * 0.25,
            offset: Offset(0, size * 0.06),
          ),
        ],
      ),
      child: ClipOval(
        child: Image.asset(
          'assets/images/my_arc_icon.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, __, ___) => const Icon(
            Icons.change_history_rounded,
            color: Color(0xFF29B6F6),
          ),
        ),
      ),
    );
  }
}
