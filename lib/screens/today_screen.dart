import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/habit_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/arc_toast.dart';
import '../widgets/evening_shutdown_sheet.dart';
import '../widgets/event_card.dart';
import '../widgets/page_container.dart';
import '../widgets/quick_add_sheet.dart';
import '../widgets/task_tile.dart';

/// Focused "What needs my attention?" Today screen:
/// - Clean date header + honest sync status
/// - Overdue tasks (with 1-tap Reschedule to Today) + Today's scheduled tasks
/// - Compact Today's Schedule (when events exist)
/// - Smaller collapsible Habits & Deen summary with 1-tap Namaz toggles & shortcut to Habits/Deen
class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  bool _habitsExpanded = false;
  bool _showCompleted = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    final isDesktop = MediaQuery.of(context).size.width >= 760;
    final today = DateTime.now();
    final todayStr = DateFormat('EEEE, MMM d').format(today);

    final overdue = state.overdueTasks;
    final dueToday = state.todayDueTasks;
    final events = state.todayEvents;
    final completedToday = state.completedToday;
    final inboxCount = state.inboxTasks.length;

    final prayedCount = state.prayedCountFor(today);
    final habits = state.activeHabits;
    final habitsHit = habits
        .where((h) => state.habitTotalForDay(h.id, today) >= h.dailyGoal)
        .length;
    final prayerMap = <String, PrayerStatus>{
      for (final name in state.prayerTimes.keys)
        name: state.prayerStatusFor(today, name),
    };

    return ArcPageScroll(
      children: [
        // 1. Calm Date Header + Honest Sync Indicator
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Today', style: theme.textTheme.headlineMedium),
                  const SizedBox(height: 3),
                  Text(
                    todayStr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            if (state.googleConnected)
              Tooltip(
                message: state.hasSyncIssue
                    ? (state.lastSyncError ?? 'Sync needs attention')
                    : (state.isSyncing
                        ? 'Syncing with Google Drive...'
                        : (state.lastSyncedAt != null
                            ? 'Synced ${DateFormat('h:mm a').format(state.lastSyncedAt!.toLocal())}'
                            : 'Sync with Google Drive')),
                child: IconButton(
                  onPressed: state.isSyncing
                      ? null
                      : () async {
                          final res = await state.syncWithGoogleDrive();
                          if (context.mounted) {
                            ArcToast.show(
                              context,
                              res.message,
                              icon: state.hasSyncIssue
                                  ? Icons.cloud_off_rounded
                                  : Icons.cloud_done_rounded,
                            );
                          }
                        },
                  icon: state.isSyncing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          state.hasSyncIssue
                              ? Icons.cloud_off_rounded
                              : Icons.cloud_done_outlined,
                          size: 20,
                          color: state.hasSyncIssue
                              ? ArcColors.amber
                              : ArcColors.emerald,
                        ),
                ),
              ),
            if (isDesktop)
              Tooltip(
                message: 'Evening Shutdown',
                child: IconButton(
                  onPressed: () => showEveningShutdownSheet(context),
                  icon: Icon(
                    Icons.nights_stay_outlined,
                    size: 20,
                    color: theme.textTheme.bodySmall?.color,
                  ),
                ),
              ),
          ],
        ),

        // Honest sync issue alert banner (only when action is genuinely required)
        if (state.hasSyncIssue && state.lastSyncError != null) ...[
          const SizedBox(height: 12),
          InkWell(
            onTap: () => state.setDestination(AppDestination.settings),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: ArcColors.amber.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: ArcColors.amber.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.sync_problem_rounded,
                      size: 16, color: ArcColors.amber),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      state.lastSyncError!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Review',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: ArcColors.amber,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),

        // 2. Overdue Section (only when overdue tasks exist)
        if (overdue.isNotEmpty) ...[
          ArcSectionHeader(
            title: 'OVERDUE',
            icon: Icons.warning_amber_rounded,
            iconColor: ArcColors.coral,
            count: overdue.length,
            trailing: TextButton(
              onPressed: () async {
                final count = await state.rescheduleOverdueToToday();
                if (context.mounted && count > 0) {
                  ArcToast.show(
                    context,
                    'Rescheduled $count task${count == 1 ? '' : 's'} to Today',
                    icon: Icons.today_rounded,
                    accent: ArcColors.brandSky,
                  );
                }
              },
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              child: const Text('Reschedule'),
            ),
          ),
          ArcSectionCard(
            child: Column(
              children: overdue.asMap().entries.map((e) {
                return Column(
                  children: [
                    if (e.key > 0) const Divider(height: 1),
                    TaskTile(task: e.value, showDateBadge: true),
                  ],
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 20),
        ],

        // 3. Today's Tasks (Primary focus of the screen)
        ArcSectionHeader(
          title: 'TODAY',
          icon: Icons.check_circle_outline_rounded,
          iconColor: theme.colorScheme.primary,
          count: dueToday.length,
        ),
        if (dueToday.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 14),
            child: Column(
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  size: 30,
                  color: ArcColors.emerald.withValues(alpha: 0.8),
                ),
                const SizedBox(height: 10),
                Text(
                  overdue.isEmpty
                      ? 'You’re clear for today'
                      : 'No other tasks scheduled today',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  inboxCount > 0
                      ? 'You have $inboxCount item${inboxCount == 1 ? '' : 's'} waiting in Inbox.'
                      : 'Add a task anytime with + or Ctrl+K.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () =>
                          showQuickAddSheet(context, defaultDate: today),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text('Add for Today'),
                    ),
                    if (inboxCount > 0)
                      TextButton(
                        onPressed: () =>
                            state.openTasksScope(TasksHubScope.inbox),
                        child: Text('Review Inbox ($inboxCount)'),
                      ),
                  ],
                ),
              ],
            ),
          )
        else
          ArcSectionCard(
            child: Column(
              children: dueToday.asMap().entries.map((e) {
                final t = e.value;
                return Column(
                  children: [
                    if (e.key > 0) const Divider(height: 1),
                    TaskTile(task: t, emphasizeHighlight: t.isHighlight),
                  ],
                );
              }).toList(),
            ),
          ),

        // 4. Compact Schedule (when events exist today)
        if (events.isNotEmpty) ...[
          const SizedBox(height: 18),
          ArcSectionHeader(
            title: 'SCHEDULE',
            icon: Icons.event_rounded,
            iconColor: theme.colorScheme.primary,
            count: events.length,
          ),
          ArcSectionCard(
            child: Column(
              children: events.asMap().entries.map((e) {
                return Column(
                  children: [
                    if (e.key > 0) const Divider(height: 1),
                    EventCard(event: e.value),
                  ],
                );
              }).toList(),
            ),
          ),
        ],

        // 5. Smaller Optional / Collapsible Habits & Deen Summary + Direct Shortcut
        const SizedBox(height: 18),
        ArcSectionCard(
          child: Column(
            children: [
              InkWell(
                onTap: () => setState(() => _habitsExpanded = !_habitsExpanded),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    14,
                    11,
                    isDesktop ? 14 : 74,
                    11,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Icon(Icons.auto_graph_rounded,
                          size: 18, color: theme.colorScheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 6,
                              runSpacing: 2,
                              children: [
                                Text(
                                  'Habits & Deen',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (!isDesktop) ...[
                                  InkWell(
                                    onTap: () => state
                                        .setDestination(AppDestination.habits),
                                    borderRadius: BorderRadius.circular(6),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      child: Text(
                                        'Open',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: theme.colorScheme.primary,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    _habitsExpanded
                                        ? Icons.keyboard_arrow_up_rounded
                                        : Icons.keyboard_arrow_down_rounded,
                                    size: 18,
                                    color: theme.textTheme.bodySmall?.color,
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$prayedCount/5 Namaz · $habitsHit/${habits.length} habits · ${state.todayFocusMinutes}m focus',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      if (isDesktop) ...[
                        TextButton(
                          onPressed: () =>
                              state.setDestination(AppDestination.habits),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          child: const Text('Open'),
                        ),
                        Icon(
                          _habitsExpanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          size: 20,
                          color: theme.textTheme.bodySmall?.color,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              AnimatedSize(
                duration: state.animDuration(const Duration(milliseconds: 200)),
                curve: Curves.easeOutCubic,
                child: _habitsExpanded
                    ? Column(
                        children: [
                          const Divider(height: 1),
                          Padding(
                            padding: const EdgeInsets.all(10),
                            child: _CompactNamazStrip(
                              prayerStatuses: prayerMap,
                              onToggle: (name) =>
                                  state.togglePrayerQuick(today, name),
                              onLongPress: (name) => _showPrayerStatusSheet(
                                  context, state, today, name),
                            ),
                          ),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),

        // 6. Completed Today — collapsed drawer
        if (completedToday.isNotEmpty) ...[
          const SizedBox(height: 14),
          InkWell(
            onTap: () => setState(() => _showCompleted = !_showCompleted),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_rounded,
                      size: 16, color: ArcColors.emerald),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'Completed today (${completedToday.length})',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (_showCompleted)
                    GestureDetector(
                      onTap: () async {
                        final count = await state.clearCompletedTasks();
                        if (context.mounted && count > 0) {
                          setState(() => _showCompleted = false);
                          ArcToast.show(
                            context,
                            'Cleared $count completed',
                            icon: Icons.cleaning_services_rounded,
                            accent: ArcColors.emerald,
                          );
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        child: Text(
                          'Clear',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: ArcColors.coral,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  AnimatedRotation(
                    turns: _showCompleted ? 0.5 : 0.0,
                    duration:
                        state.animDuration(const Duration(milliseconds: 180)),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 19,
                      color: theme.textTheme.bodySmall?.color,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: state.animDuration(const Duration(milliseconds: 220)),
            curve: Curves.easeOutCubic,
            child: _showCompleted
                ? Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: ArcSectionCard(
                      child: Column(
                        children: completedToday.asMap().entries.map((e) {
                          return Column(
                            children: [
                              if (e.key > 0) const Divider(height: 1),
                              TaskTile(task: e.value),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ],
    );
  }

  Future<void> _showPrayerStatusSheet(
    BuildContext context,
    AppState state,
    DateTime day,
    String prayerName,
  ) async {
    final current = state.prayerStatusFor(day, prayerName);
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$prayerName status',
                  style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 12),
              for (final st in const [
                PrayerStatus.onTime,
                PrayerStatus.jamaah,
                PrayerStatus.qaza,
                PrayerStatus.missed,
                PrayerStatus.none,
              ])
                ListTile(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  leading: Icon(
                    st.isCompleted
                        ? Icons.check_circle_rounded
                        : (st == PrayerStatus.missed
                            ? Icons.cancel_rounded
                            : Icons.radio_button_unchecked_rounded),
                    color: st == PrayerStatus.qaza
                        ? ArcColors.amber
                        : (st.isCompleted
                            ? ArcColors.emerald
                            : (st == PrayerStatus.missed
                                ? ArcColors.coral
                                : null)),
                  ),
                  title: Text(st == PrayerStatus.none
                      ? 'Clear / Not logged'
                      : st.shortLabel),
                  trailing: current == st
                      ? const Icon(Icons.check_rounded, color: ArcColors.sky)
                      : null,
                  onTap: () {
                    Navigator.pop(ctx);
                    state.setPrayerStatus(day, prayerName, st);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactNamazStrip extends StatelessWidget {
  final Map<String, PrayerStatus> prayerStatuses;
  final void Function(String name) onToggle;
  final void Function(String name) onLongPress;

  const _CompactNamazStrip({
    required this.prayerStatuses,
    required this.onToggle,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: prayerStatuses.entries.map((entry) {
        final done = entry.value.isCompleted;
        final isQaza = entry.value == PrayerStatus.qaza;
        final color = isQaza ? ArcColors.amber : ArcColors.emerald;
        return Expanded(
          child: InkWell(
            onTap: () => onToggle(entry.key),
            onLongPress: () => onLongPress(entry.key),
            borderRadius: BorderRadius.circular(9),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
              decoration: BoxDecoration(
                color: done
                    ? color.withValues(alpha: 0.14)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    done
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 13,
                    color: done
                        ? color
                        : theme.textTheme.bodySmall?.color
                            ?.withValues(alpha: 0.55),
                  ),
                  const SizedBox(width: 3),
                  Flexible(
                    child: Text(
                      entry.key,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: done ? FontWeight.w700 : FontWeight.w500,
                        color: done ? color : theme.textTheme.bodySmall?.color,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
