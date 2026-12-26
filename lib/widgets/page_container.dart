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
        final isCompact = constraints.maxWidth < 760;
        final horizontalPad = constraints.maxWidth > maxWidth + 48
            ? (constraints.maxWidth - maxWidth) / 2
            : 18.0;
        return ListView(
          physics: isCompact
              ? const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics())
              : const ClampingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            horizontalPad,
            isCompact ? 14 : 20,
            horizontalPad,
            isCompact ? 136 : 88,
          ),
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
        borderRadius: BorderRadius.circular(16),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    if (icon != null) ...[
                      Icon(
                        icon,
                        size: 16,
                        color: iconColor ?? theme.textTheme.labelMedium?.color,
                      ),
                      const SizedBox(width: 7),
                    ],
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium,
                      ),
                    ),
                    if (count != null) ...[
                      const SizedBox(width: 7),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color:
                              theme.colorScheme.onSurface.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Text(
                          '$count',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: theme.textTheme.bodySmall?.color,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ],
            ],
          ),
          const SizedBox(height: 6),
          Container(
            height: 1,
            color: theme.colorScheme.outline.withValues(alpha: 0.45),
          ),
        ],
      ),
    );
  }
}
