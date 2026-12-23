import 'package:flutter/material.dart';

/// Full-width scrollable page container that keeps the scrollbar cleanly pinned
/// to the right edge of the window while centering content nicely on wide screens.
class ArcPageScroll extends StatelessWidget {
  final List<Widget> children;
  final double maxWidth;

  const ArcPageScroll({
    super.key,
    required this.children,
    this.maxWidth = 820.0,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontalPad = constraints.maxWidth > maxWidth + 48
            ? (constraints.maxWidth - maxWidth) / 2
            : 20.0;
        return ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: EdgeInsets.fromLTRB(horizontalPad, 24, horizontalPad, 96),
          children: children,
        );
      },
    );
  }
}

/// Unified Things 3 / Linear grouped card container using Material so ink splashes
/// and ListTile/SwitchListTile ripples render cleanly without clipping warnings.
class ArcSectionCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const ArcSectionCard({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: theme.colorScheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: padding == EdgeInsets.zero
          ? child
          : Padding(padding: padding, child: child),
    );
  }
}

/// Clean section header with subtle trailing hairline rule for unmistakable visual separation.
class ArcSectionHeader extends StatelessWidget {
  final String title;
  final IconData? icon;
  final Color? iconColor;
  final int? count;
  final Widget? trailing;

  const ArcSectionHeader({
    super.key,
    required this.title,
    this.icon,
    this.iconColor,
    this.count,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: iconColor ?? theme.textTheme.labelMedium?.color),
            const SizedBox(width: 6),
          ],
          Text(title, style: theme.textTheme.labelMedium),
          if (count != null) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: theme.textTheme.bodySmall?.color,
                ),
              ),
            ),
          ],
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 1,
              color: theme.colorScheme.outline.withValues(alpha: 0.7),
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ],
        ],
      ),
    );
  }
}
