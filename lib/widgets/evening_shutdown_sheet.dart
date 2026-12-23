import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';

/// Feel-Good 2-Minute Evening Shutdown sheet:
/// Celebrates today's wins and gently rolls unfinished tasks to tomorrow with zero guilt.
Future<void> showEveningShutdownSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const _EveningShutdownContent(),
  );
}

class _EveningShutdownContent extends StatelessWidget {
  const _EveningShutdownContent();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    final completed = state.completedToday;
    final unfinished = state.unfinishedTodayOrEarlier;

    return Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: ArcColors.violet.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.nights_stay_rounded,
                    color: ArcColors.violet, size: 20),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Evening Shutdown', style: theme.textTheme.titleLarge),
                  Text('Close today cleanly — no guilt carried forward.',
                      style: theme.textTheme.bodySmall),
                ],
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Today's wins card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: ArcColors.emerald.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: ArcColors.emerald.withValues(alpha: 0.28)),
            ),
            child: Row(
              children: [
                const Icon(Icons.auto_awesome_rounded, color: ArcColors.emerald, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    completed.isEmpty && state.todayFocusMinutes == 0
                        ? 'Every day is a fresh arc. Rest well and start light tomorrow.'
                        : 'You completed ${completed.length} task${completed.length == 1 ? '' : 's'} and logged ${state.todayFocusMinutes} min of focus today. Alhamdulillah!',
                    style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (unfinished.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'All clear for today — nothing left to roll over.',
                style: theme.textTheme.bodyMedium,
              ),
            )
          else ...[
            Text(
              'Unfinished (${unfinished.length}) — move gently to tomorrow?',
              style: theme.textTheme.labelMedium,
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 160),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: unfinished.length,
                separatorBuilder: (_, __) => const SizedBox(height: 6),
                itemBuilder: (_, i) => Row(
                  children: [
                    Icon(Icons.subdirectory_arrow_right_rounded,
                        size: 16, color: theme.textTheme.bodySmall?.color),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        unfinished[i].title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Close'),
                ),
              ),
              if (unfinished.isNotEmpty) ...[
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: () async {
                      final moved = await context
                          .read<AppState>()
                          .rolloverUnfinishedToTomorrow();
                      if (context.mounted) {
                        Navigator.of(context).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Moved $moved task${moved == 1 ? '' : 's'} gently to tomorrow.'),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.wb_twilight_rounded, size: 18),
                    label: const Text('Roll Over to Tomorrow'),
                    style: FilledButton.styleFrom(
                      backgroundColor: ArcColors.violet,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
