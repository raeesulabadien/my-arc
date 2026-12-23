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
      _TaskScope.all => state.allFilteredTasks,
    };
    final completedCount = state.completedToday.length;
    final focusMins = state.todayFocusMinutes;
    final prayedCount = state.prayedCountFor(today);
    final todayStr = DateFormat('EEEE, MMM d').format(today);
    final activeFilter = state.selectedProjectFilter;

    return ArcPageScroll(
      children: [
        // Header
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(todayStr.toUpperCase(), style: theme.textTheme.labelMedium),
                  const SizedBox(height: 4),
                  Text('${_greeting()}, ${state.userName}',
                      style: theme.textTheme.headlineMedium),
                ],
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => showEveningShutdownSheet(context),
              icon: const Icon(Icons.nights_stay_rounded, size: 15, color: ArcColors.violet),
              label: const Text('Shutdown', style: TextStyle(fontSize: 13)),
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.onSurface,
                side: BorderSide(color: theme.colorScheme.outline),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Signature Daily Arc Progress Gauge (Total Day stats only)
        DailyArcGauge(
          progress: state.todayArcProgress,
          tasksDone: completedCount,
          prayersDone: prayedCount,
          focusMinutes: focusMins,
        ),
        const SizedBox(height: 18),

        // Customizable Project Filter Strip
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
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: theme.colorScheme.outline),
                  ),
                  child: Icon(Icons.add_rounded,
                      size: 15, color: theme.textTheme.bodySmall?.color),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Section 1: Namaz 1-Tap Strip
        ArcSectionHeader(
          title: 'NAMAZ',
          icon: Icons.mosque_outlined,
          iconColor: ArcColors.emerald,
          count: prayedCount,
        ),
        ArcSectionCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: state.prayerTimes.entries.map((entry) {
              final status = state.prayerStatusFor(today, entry.key);
              final done = status.isCompleted;
              return Expanded(
                child: InkWell(
                  onTap: () => state.cyclePrayerStatus(today, entry.key),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        Text(
                          entry.key,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: done
                                ? ArcColors.emerald
                                : theme.textTheme.bodySmall?.color,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: done
                                ? ArcColors.emerald.withValues(alpha: 0.18)
                                : theme.colorScheme.onSurface.withValues(alpha: 0.05),
                          ),
                          child: Icon(
                            done ? Icons.check_rounded : Icons.circle_outlined,
                            size: 13,
                            color: done
                                ? ArcColors.emerald
                                : theme.textTheme.bodySmall?.color?.withValues(alpha: 0.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 26),

        // Section 2: Daily Highlights
        ArcSectionHeader(
          title: 'DAILY HIGHLIGHTS',
          icon: Icons.star_rounded,
          iconColor: ArcColors.amber,
          count: highlights.length,
        ),
        if (highlights.isEmpty)
          ArcSectionCard(
            padding: const EdgeInsets.all(14),
            child: Text(
              'Star a task to pin 1–3 main quests for today.',
              style: theme.textTheme.bodySmall,
            ),
          )
        else
          ArcSectionCard(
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

        // Section 3: Schedule (Calendar Events)
        if (events.isNotEmpty) ...[
          const SizedBox(height: 26),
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

        const SizedBox(height: 26),

        // Section 4: Tasks (with Today | Upcoming | All scope pills + Clear Done)
        ArcSectionHeader(
          title: 'TASKS',
          icon: Icons.check_circle_outline_rounded,
          iconColor: ArcColors.sky,
          count: displayedTasks.length,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (completedCount > 0)
                TextButton(
                  onPressed: () async {
                    final count = await state.clearCompletedTasks();
                    if (context.mounted && count > 0) {
                      ArcToast.show(
                        context,
                        'Cleared $count completed',
                        icon: Icons.cleaning_services_rounded,
                        accent: ArcColors.emerald,
                      );
                    }
                  },
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                  child: Text(
                    'Clear done ($completedCount)',
                    style: TextStyle(color: theme.textTheme.bodySmall?.color),
                  ),
                ),
              TextButton(
                onPressed: () => showQuickAddSheet(context),
                style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                child: const Text('+ Task'),
              ),
            ],
          ),
        ),
        // Task scope switcher: Today | Upcoming | All
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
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
        if (displayedTasks.isEmpty)
          ArcSectionCard(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
            child: Column(
              children: [
                Text(
                  _taskScope == _TaskScope.upcoming
                      ? 'Nothing upcoming yet.'
                      : 'Clear and calm.',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Tap + or press Ctrl+K to add a task or event.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          )
        else
          ArcSectionCard(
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
      ],
    );
  }

  Future<void> _quickAddProjectDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    var selectedColor = ProjectTag.paletteChoices.first;
    final ok = await showDialog<bool>(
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
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: ProjectTag.paletteChoices.map((c) {
                  final sel = c == selectedColor;
                  return GestureDetector(
                    onTap: () => setLocal(() => selectedColor = c),
                    child: Container(
                      width: 24,
                      height: 24,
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
  }
}

class _ScopePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ScopePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? theme.colorScheme.onSurface.withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? theme.colorScheme.onSurface
                : theme.textTheme.bodySmall?.color,
          ),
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
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 130),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.14) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? color.withValues(alpha: 0.55) : theme.colorScheme.outline,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? color : theme.textTheme.bodySmall?.color,
            ),
          ),
        ),
      ),
    );
  }
}
