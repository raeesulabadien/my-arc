import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/habit_models.dart';
import '../models/project_tag.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/arc_toast.dart';
import '../widgets/daily_arc_header.dart';
import '../widgets/evening_shutdown_sheet.dart';
import '../widgets/event_card.dart';
import '../widgets/page_container.dart';
import '../widgets/quick_add_sheet.dart';
import '../widgets/task_tile.dart';

enum _TaskScope { today, upcoming, all }

class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  _TaskScope _taskScope = _TaskScope.today;
  bool _showCompleted = false;

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    final today = DateTime.now();
    final highlights = state.todayHighlights;
    final events = state.todayEvents;
    final displayedTasks = switch (_taskScope) {
      _TaskScope.today => state.todayTasks,
      _TaskScope.upcoming => state.upcomingTasks,
      _TaskScope.all => state.allFilteredTasks.where((t) => !t.isCompleted).toList(),
    };
    final completedTodayList = state.completedTodayFiltered;
    final totalCompletedCount = state.completedToday.length;
    final focusMins = state.todayFocusMinutes;
    final prayedCount = state.prayedCountFor(today);
    final todayStr = DateFormat('EEEE, MMM d').format(today);
    final activeFilter = state.selectedProjectFilter;

    // Build prayer status map for the integrated hero card strip
    final prayerMap = <String, PrayerStatus>{
      for (final name in state.prayerTimes.keys) name: state.prayerStatusFor(today, name),
    };

    return ArcPageScroll(
      children: [
        // 1. Clean, Uncluttered Header
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(todayStr.toUpperCase(), style: theme.textTheme.labelMedium),
                  const SizedBox(height: 4),
                  Text(
                    '${_greeting()}, ${state.userName}',
                    style: theme.textTheme.headlineMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (state.googleConnected)
              Tooltip(
                message: state.isSyncing ? 'Syncing with Google Drive...' : 'Sync with Google Drive',
                child: IconButton.outlined(
                  onPressed: state.isSyncing
                      ? null
                      : () async {
                          final res = await state.syncWithGoogleDrive();
                          if (context.mounted) {
                            ArcToast.show(context, res.message, icon: Icons.cloud_done_rounded);
                          }
                        },
                  style: IconButton.styleFrom(
                    side: BorderSide(color: theme.colorScheme.outline),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: state.isSyncing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.cloud_done_rounded, size: 19, color: ArcColors.emerald),
                ),
              ),
            const SizedBox(width: 6),
            Tooltip(
              message: 'Evening Shutdown',
              child: IconButton.outlined(
                onPressed: () => showEveningShutdownSheet(context),
                style: IconButton.styleFrom(
                  side: BorderSide(color: theme.colorScheme.outline),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.nights_stay_rounded, size: 19, color: ArcColors.violet),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),

        // 2. Unified Arc Hero Card (Daily Ring + Metrics + 1-Tap Namaz)
        DailyArcGauge(
          progress: state.todayArcProgress,
          tasksDone: totalCompletedCount,
          prayersDone: prayedCount,
          focusMinutes: focusMins,
          prayerStatuses: prayerMap,
          onTogglePrayer: (name) => state.togglePrayerQuick(today, name),
          onLongPressPrayer: (name) => _showPrayerStatusSheet(context, state, today, name),
        ),
        const SizedBox(height: 18),

        // 3. Slim Project Filter Pills
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _ProjectFilterChip(
                label: 'All',
                color: theme.colorScheme.onSurface,
                selected: activeFilter == null,
                onTap: () => state.setProjectFilter(null),
              ),
              ...state.projects.map(
                (proj) => _ProjectFilterChip(
                  label: proj.name,
                  color: proj.color,
                  selected: activeFilter == proj.id,
                  onTap: () => state.setProjectFilter(proj.id),
                ),
              ),
              InkWell(
                onTap: () => _quickAddProjectDialog(context),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: theme.colorScheme.outline),
                  ),
                  child: Icon(
                    Icons.add_rounded,
                    size: 16,
                    color: theme.textTheme.bodySmall?.color,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // 4. Daily Highlights (calm 1-line hint when empty, rich card when pinned)
        ArcSectionHeader(
          title: 'DAILY HIGHLIGHTS',
          icon: Icons.star_rounded,
          iconColor: ArcColors.amber,
          count: highlights.length,
        ),
        AnimatedSwitcher(
          duration: state.animDuration(const Duration(milliseconds: 220)),
          child: highlights.isEmpty
              ? Container(
                  key: const ValueKey('no-highlights'),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: theme.colorScheme.outline.withValues(alpha: 0.65),
                    ),
                  ),
                  child: Text(
                    'Star 1–3 key tasks to lock in today’s main focus.',
                    style: theme.textTheme.bodySmall,
                  ),
                )
              : ArcSectionCard(
                  key: const ValueKey('has-highlights'),
                  child: Column(
                    children: highlights.asMap().entries.map((e) {
                      return Column(
                        children: [
                          if (e.key > 0) const Divider(height: 1),
                          TaskTile(task: e.value, emphasizeHighlight: true),
                        ],
                      );
                    }).toList(),
                  ),
                ),
        ),

        // 5. Schedule (shown only when there are events today)
        if (events.isNotEmpty) ...[
          const SizedBox(height: 24),
          ArcSectionHeader(
            title: 'SCHEDULE',
            icon: Icons.event_rounded,
            iconColor: ArcColors.sky,
            count: events.length,
            trailing: TextButton(
              onPressed: () => showQuickAddSheet(context, startAsEvent: true),
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              child: const Text('+ Event'),
            ),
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

        const SizedBox(height: 24),

        // 6. Active Tasks (recurring & completed tasks vanish immediately to stay calm)
        ArcSectionHeader(
          title: 'TASKS',
          icon: Icons.check_circle_outline_rounded,
          iconColor: ArcColors.sky,
          count: displayedTasks.length,
          trailing: TextButton(
            onPressed: () => showQuickAddSheet(context),
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            child: const Text('+ Task'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            children: [
              _ScopePill(
                label: 'Today',
                selected: _taskScope == _TaskScope.today,
                onTap: () => setState(() => _taskScope = _TaskScope.today),
              ),
              const SizedBox(width: 6),
              _ScopePill(
                label: 'Upcoming',
                count: state.upcomingTasks.length,
                selected: _taskScope == _TaskScope.upcoming,
                onTap: () => setState(() => _taskScope = _TaskScope.upcoming),
              ),
              const SizedBox(width: 6),
              _ScopePill(
                label: 'All',
                selected: _taskScope == _TaskScope.all,
                onTap: () => setState(() => _taskScope = _TaskScope.all),
              ),
            ],
          ),
        ),
        AnimatedSwitcher(
          duration: state.animDuration(const Duration(milliseconds: 200)),
          child: displayedTasks.isEmpty
              ? SizedBox(
                  key: ValueKey('empty-$_taskScope'),
                  width: double.infinity,
                  child: ArcSectionCard(
                    padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 18),
                    child: Column(
                      children: [
                        Icon(
                          _taskScope == _TaskScope.upcoming
                              ? Icons.event_available_rounded
                              : Icons.auto_awesome_rounded,
                          size: 26,
                          color: ArcColors.emerald.withValues(alpha: 0.8),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _taskScope == _TaskScope.upcoming
                              ? 'Nothing upcoming yet.'
                              : 'All clear for now.',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tap + or press Ctrl+K whenever something comes up.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                )
              : ArcSectionCard(
                  key: ValueKey('list-$_taskScope-${displayedTasks.length}'),
                  child: Column(
                    children: displayedTasks.asMap().entries.map((e) {
                      return Column(
                        children: [
                          if (e.key > 0) const Divider(height: 1),
                          TaskTile(task: e.value),
                        ],
                      );
                    }).toList(),
                  ),
                ),
        ),

        // 7. Completed Today — HIDDEN by default behind a sleek collapsible drawer
        if (completedTodayList.isNotEmpty) ...[
          const SizedBox(height: 20),
          InkWell(
            onTap: () => setState(() => _showCompleted = !_showCompleted),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.035),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: theme.colorScheme.outline.withValues(alpha: 0.6),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, size: 17, color: ArcColors.emerald),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'Completed today (${completedTodayList.length})',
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
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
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
                    duration: state.animDuration(const Duration(milliseconds: 180)),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 20,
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
                    padding: const EdgeInsets.only(top: 10),
                    child: ArcSectionCard(
                      child: Column(
                        children: completedTodayList.asMap().entries.map((e) {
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
              Text('$prayerName status', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 12),
              for (final st in const [
                PrayerStatus.onTime,
                PrayerStatus.jamaah,
                PrayerStatus.qaza,
                PrayerStatus.missed,
                PrayerStatus.none,
              ])
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
                            : (st == PrayerStatus.missed ? ArcColors.coral : null)),
                  ),
                  title: Text(st == PrayerStatus.none ? 'Clear / Not logged' : st.shortLabel),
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

  Future<void> _quickAddProjectDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    var selectedColor = ProjectTag.paletteChoices.first;
    final bool? ok;
    try {
      ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setLocal) => AlertDialog(
            title: const Text('New Project / Area'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(hintText: 'e.g. Fitness, University'),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: ProjectTag.paletteChoices.map((c) {
                    final sel = c == selectedColor;
                    return GestureDetector(
                      onTap: () => setLocal(() => selectedColor = c),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: Color(c),
                          shape: BoxShape.circle,
                          border: sel ? Border.all(color: Colors.white, width: 2.5) : null,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
            ],
          ),
        ),
      );
      if (ok == true && nameCtrl.text.trim().isNotEmpty && context.mounted) {
        await context.read<AppState>().addProject(nameCtrl.text, selectedColor);
      }
    } finally {
      nameCtrl.dispose();
    }
  }
}

class _ScopePill extends StatelessWidget {
  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  const _ScopePill({
    required this.label,
    this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? theme.colorScheme.onSurface.withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected
                    ? theme.colorScheme.onSurface
                    : theme.textTheme.bodySmall?.color,
              ),
            ),
            if (count != null && count! > 0) ...[
              const SizedBox(width: 5),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? ArcColors.sky : theme.textTheme.bodySmall?.color,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProjectFilterChip extends StatelessWidget {
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _ProjectFilterChip({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 7),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7.5),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.15) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? color.withValues(alpha: 0.55) : theme.colorScheme.outline,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (label != 'All') ...[
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? color : theme.textTheme.bodySmall?.color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
