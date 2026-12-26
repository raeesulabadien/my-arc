import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/focus_session.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/page_container.dart';

/// Distraction-free Focus screen:
/// - 5m Start (with 1-tap Extend to 25m -> +20m left!)
/// - 25m Pomodoro, 50m Deep Work, and Custom minutes!
class FocusScreen extends StatelessWidget {
  const FocusScreen({super.key});

  String _formatDuration(Duration d) {
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) return '${d.inHours}:$mins:$secs';
    return '$mins:$secs';
  }

  Future<void> _pickCustomMinutes(BuildContext context, AppState state) async {
    final ctrl = TextEditingController(text: state.customFocusMinutes.toString());
    try {
      final picked = await showDialog<int>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Custom Timer (minutes)'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: ctrl,
                autofocus: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(hintText: 'Minutes (e.g. 15, 35, 45)'),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [10, 15, 20, 35, 45, 60].map((m) {
                  return ActionChip(
                    label: Text('${m}m'),
                    onPressed: () => Navigator.pop(ctx, m),
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, int.tryParse(ctrl.text.trim())),
              child: const Text('Set'),
            ),
          ],
        ),
      );
      if (picked != null && picked > 0) {
        state.selectFocusMode(FocusMode.custom, customMinutes: picked);
      }
    } finally {
      ctrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    final isDesktop = MediaQuery.of(context).size.width >= 760;
    final recent = state.recentlyCompletedSession;
    final todaySessions = state.focusSessionsForDay(DateTime.now());

    return ArcPageScroll(
      children: [
        if (isDesktop) ...[
          Text('TIMER', style: theme.textTheme.labelMedium),
          const SizedBox(height: 4),
          Text('Focus', style: theme.textTheme.headlineMedium),
          const SizedBox(height: 18),
        ],

        // Completion Banner: 5m -> Extend to 25m (+20m remaining) + optional Energy tag
        if (recent != null) ...[
          ArcSectionCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.auto_awesome_rounded,
                        color: ArcColors.emerald, size: 17),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        recent.mode == FocusMode.fiveMin
                            ? '5 minutes done on "${recent.title}"!'
                            : 'Logged "${recent.title}"',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      onPressed: state.dismissRecentFocusBanner,
                      icon: const Icon(Icons.close_rounded, size: 17),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                if (recent.mode == FocusMode.fiveMin) ...[
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: state.extendFiveMinToPomodoro,
                    icon: const Icon(Icons.fast_forward_rounded, size: 17),
                    label: const Text('Extend to 25m (+20m left)'),
                    style: FilledButton.styleFrom(
                      backgroundColor: ArcColors.amber,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _EnergyChoiceButton(
                      label: '⚡ Energized',
                      color: ArcColors.emerald,
                      onTap: () => state.tagRecentFocusEnergy(EnergyTag.energized),
                    ),
                    _EnergyChoiceButton(
                      label: '😌 Neutral',
                      color: ArcColors.sky,
                      onTap: () => state.tagRecentFocusEnergy(EnergyTag.neutral),
                    ),
                    _EnergyChoiceButton(
                      label: '🔋 Drained',
                      color: ArcColors.coral,
                      onTap: () => state.tagRecentFocusEnergy(EnergyTag.drained),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],

        // Mode presets (selects preset ONLY — never auto-starts!)
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _ModeChip(
              label: '5m Start',
              selected: state.activeFocusMode == FocusMode.fiveMin,
              onTap: () => state.selectFocusMode(FocusMode.fiveMin),
            ),
            _ModeChip(
              label: '25m Pomodoro',
              selected: state.activeFocusMode == FocusMode.pomodoro,
              onTap: () => state.selectFocusMode(FocusMode.pomodoro),
            ),
            _ModeChip(
              label: '50m Deep Work',
              selected: state.activeFocusMode == FocusMode.deepWork,
              onTap: () => state.selectFocusMode(FocusMode.deepWork),
            ),
            _ModeChip(
              label: state.activeFocusMode == FocusMode.custom
                  ? '${state.customFocusMinutes}m Custom'
                  : 'Custom',
              selected: state.activeFocusMode == FocusMode.custom,
              onTap: () => _pickCustomMinutes(context, state),
            ),
          ],
        ),
        const SizedBox(height: 28),

        // Center Timer Ring (listens ONLY to isolated focusTick — zero wasted rebuilds elsewhere!)
        Center(
          child: ValueListenableBuilder<int>(
            valueListenable: state.focusTick,
            builder: (context, tick, child) {
              final tickRemaining = state.focusRemaining;
              final tickProgress = state.hasActiveFocus ? state.focusProgress : 0.0;
              return Container(
                width: 244,
                height: 244,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: theme.colorScheme.outline),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: tickProgress,
                      strokeWidth: 7,
                      backgroundColor: theme.colorScheme.onSurface.withValues(alpha: 0.06),
                      valueColor: const AlwaysStoppedAnimation(ArcColors.amber),
                      strokeCap: StrokeCap.round,
                    ),
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Text(
                            state.activeFocusTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _formatDuration(tickRemaining),
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontSize: 44,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          state.isFocusRunning
                              ? 'In flow'
                              : state.isFocusPaused
                                  ? 'Paused'
                                  : 'Ready',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: state.isFocusRunning
                                ? ArcColors.amber
                                : theme.textTheme.bodySmall?.color,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 24),

        // Controls
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (!state.hasActiveFocus)
              FilledButton.icon(
                onPressed: () => state.startFocusTimer(switchToFocusTab: false),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Start'),
                style: FilledButton.styleFrom(
                  backgroundColor: theme.colorScheme.onSurface,
                  foregroundColor: theme.colorScheme.surface,
                  padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              )
            else ...[
              OutlinedButton(
                onPressed: state.cancelFocusTimer,
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.colorScheme.onSurface,
                  side: BorderSide(color: theme.colorScheme.outline),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Reset'),
              ),
              const SizedBox(width: 10),
              FilledButton.icon(
                onPressed: state.pauseOrResumeFocus,
                icon: Icon(
                  state.isFocusRunning ? Icons.pause_rounded : Icons.play_arrow_rounded,
                ),
                label: Text(state.isFocusRunning ? 'Pause' : 'Resume'),
                style: FilledButton.styleFrom(
                  backgroundColor: ArcColors.amber,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                onPressed: state.completeFocusEarly,
                style: OutlinedButton.styleFrom(
                  foregroundColor: ArcColors.emerald,
                  side: BorderSide(color: ArcColors.emerald.withValues(alpha: 0.45)),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Finish'),
              ),
            ],
          ],
        ),

        const SizedBox(height: 32),
        Text('TODAY\'S SESSIONS (${todaySessions.length})',
            style: theme.textTheme.labelMedium),
        const SizedBox(height: 10),
        if (todaySessions.isEmpty)
          ArcSectionCard(
            padding: const EdgeInsets.all(16),
            child: Text('No sessions logged yet today.', style: theme.textTheme.bodySmall),
          )
        else
          ArcSectionCard(
            child: Column(
              children: todaySessions.asMap().entries.map((entry) {
                final i = entry.key;
                final s = entry.value;
                final mins = (s.durationSeconds / 60).round().clamp(1, 999);
                final timeStr = DateFormat('h:mm a').format(s.startedAt.toLocal());
                return Column(
                  children: [
                    if (i > 0) const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Row(
                        children: [
                          const Icon(Icons.bolt_rounded, color: ArcColors.amber, size: 17),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(s.title, style: theme.textTheme.bodyMedium),
                                Text('$timeStr • $mins min', style: theme.textTheme.bodySmall),
                              ],
                            ),
                          ),
                          if (s.energyTag != null)
                            Text(
                              switch (s.energyTag!) {
                                EnergyTag.energized => '⚡ Energized',
                                EnergyTag.neutral => '😌 Neutral',
                                EnergyTag.drained => '🔋 Drained',
                              },
                              style: theme.textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
      ],
    );
  }
}

class _ModeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ModeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? ArcColors.amber.withValues(alpha: 0.14) : theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? ArcColors.amber.withValues(alpha: 0.7) : theme.colorScheme.outline,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? ArcColors.amber : theme.colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _EnergyChoiceButton extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _EnergyChoiceButton({
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: color.withValues(alpha: 0.45)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: Text(label),
    );
  }
}
