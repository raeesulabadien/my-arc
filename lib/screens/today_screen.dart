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
import 'habits_screen.dart';

enum _TaskScope { today, upcoming, habits, all }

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

  String _projectDescription(String projectId, String projectName) {
    return switch (projectId.toLowerCase()) {
      'personal' => 'Personal goals, daily routines, reading & self-care',
      'study' => 'Classes, labs, lecture notes, assignments & exam prep',
      'work' => 'Deliverables, projects, meetings & deep work blocks',
      'home' => 'Household tasks, groceries, maintenance & errands',
      'social' => 'Family, friends, check-ins & community events',
      'deen' => 'Quran, Salah, Islamic study & spiritual reflection',
      _ => 'Dedicated workspace for $projectName tasks, events & notes',
    };
  }

  IconData _projectIcon(String projectId) {
    return switch (projectId.toLowerCase()) {
      'personal' => Icons.person_outline_rounded,
      'study' => Icons.school_outlined,
      'work' => Icons.work_outline_rounded,
      'home' => Icons.home_outlined,
      'social' => Icons.people_outline_rounded,
      'deen' => Icons.mosque_outlined,
      _ => Icons.folder_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();

    // Consume cross-screen quick action (e.g. Global Search -> Habit hit)
    if (state.pendingQuickAction == 'open_habits_scope') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        state.consumePendingQuickAction();
        setState(() => _taskScope = _TaskScope.habits);
      });
    }

    final today = DateTime.now();
    final highlights = state.todayHighlights;
    final events = state.todayEvents;
    final displayedTasks = switch (_taskScope) {
      _TaskScope.today => state.todayTasks,
      _TaskScope.upcoming => state.upcomingTasks,
      _TaskScope.habits => const [],
      _TaskScope.all => state.allFilteredTasks.where((t) => !t.isCompleted).toList(),
    };
    final completedTodayList = state.completedTodayFiltered;
    final totalCompletedCount = state.completedToday.length;
    final focusMins = state.todayFocusMinutes;
    final prayedCount = state.prayedCountFor(today);
    final todayStr = DateFormat('EEEE, MMM d').format(today);
    final activeFilter = state.selectedProjectFilter;
    final habits = state.activeHabits;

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
                message: state.isSyncing
                    ? 'Syncing with Google Drive...'
                    : 'Sync with Google Drive',
                child: IconButton.outlined(
                  onPressed: state.isSyncing
                      ? null
                      : () async {
                          final res = await state.syncWithGoogleDrive();
                          if (context.mounted) {
                            ArcToast.show(context, res.message,
                                icon: Icons.cloud_done_rounded);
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
                      : const Icon(Icons.cloud_done_rounded,
                          size: 19, color: ArcColors.emerald),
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
                icon: const Icon(Icons.nights_stay_rounded,
                    size: 19, color: ArcColors.violet),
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
        const SizedBox(height: 16),

        // 3. Unified Scope Switcher (Today | Upcoming | Habits | All — fits every phone thumb-reach without scrolling!)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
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
                label: 'Habits',
                icon: Icons.auto_graph_rounded,
                selected: _taskScope == _TaskScope.habits,
                onTap: () => setState(() => _taskScope = _TaskScope.habits),
              ),
              const SizedBox(width: 6),
              _ScopePill(
                label: 'All Tasks',
                selected: _taskScope == _TaskScope.all,
                onTap: () => setState(() => _taskScope = _TaskScope.all),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 4. Full Unified Habits & Deen View when Habits scope is active
        if (_taskScope == _TaskScope.habits)
          const HabitsEmbeddedSection()
        else ...[
          // Project Filter Strip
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

          // Dedicated Project Workspace Banner when a specific Project (e.g. Personal, Study) is selected!
          if (activeFilter != null) ...[
            const SizedBox(height: 16),
            _ProjectWorkspaceBanner(
              projectId: activeFilter,
              projectName: state.projectLabel(activeFilter),
              color: state.projectColor(activeFilter),
              icon: _projectIcon(activeFilter),
              description:
                  _projectDescription(activeFilter, state.projectLabel(activeFilter)),
              allProjectTasks: state.allFilteredTasks,
              notesCount: state.activeNotes.length,
              onClear: () => state.setProjectFilter(null),
            ),
          ],

          const SizedBox(height: 22),

          // 5. Daily Highlights
          if (_taskScope == _TaskScope.today) ...[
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

            // 6. Schedule (shown immediately below Highlights when there are events today!)
            if (events.isNotEmpty) ...[
              const SizedBox(height: 22),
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

            // Compact Daily Habits Rhythm Strip right inside Today!
            if (habits.isNotEmpty && activeFilter == null) ...[
              const SizedBox(height: 22),
              ArcSectionHeader(
                title: 'DAILY HABITS',
                icon: Icons.auto_graph_rounded,
                iconColor: ArcColors.emerald,
                count: habits
                    .where((h) => state.habitTotalForDay(h.id, today) >= h.dailyGoal)
                    .length,
                trailing: TextButton(
                  onPressed: () => setState(() => _taskScope = _TaskScope.habits),
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                  child: const Text('All Habits'),
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: habits.map((habit) {
                    final color = Color(habit.colorValue);
                    final todayVal = state.habitTotalForDay(habit.id, today);
                    final ratio = (todayVal / habit.dailyGoal).clamp(0.0, 1.0);
                    final hit = todayVal >= habit.dailyGoal;
                    final step = habit.type == HabitType.quranPara
                        ? 0.25
                        : (habit.type == HabitType.bookPages ? 5.0 : 15.0);
                    final stepLabel = habit.type == HabitType.quranPara
                        ? '+¼ Para'
                        : '+${step.round()} ${habit.unit}';
                    return Container(
                      width: 215,
                      margin: const EdgeInsets.only(right: 10),
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: hit
                              ? color.withValues(alpha: 0.55)
                              : theme.colorScheme.outline,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  habit.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (hit)
                                Icon(Icons.check_circle_rounded,
                                    size: 15, color: color),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              value: ratio,
                              minHeight: 4,
                              backgroundColor: color.withValues(alpha: 0.12),
                              valueColor: AlwaysStoppedAnimation(color),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${_fmtHabitVal(todayVal)} / ${_fmtHabitVal(habit.dailyGoal)} ${habit.unit}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: () => state.logHabitProgress(habit.id, step),
                                borderRadius: BorderRadius.circular(7),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3.5),
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(7),
                                  ),
                                  child: Text(
                                    stepLabel,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: color,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
            const SizedBox(height: 22),
          ],

          // 7. Active Tasks
          ArcSectionHeader(
            title: switch (_taskScope) {
              _TaskScope.upcoming => 'UPCOMING TASKS',
              _TaskScope.all => 'ALL ACTIVE TASKS',
              _ => 'TASKS',
            },
            icon: Icons.check_circle_outline_rounded,
            iconColor: ArcColors.sky,
            count: displayedTasks.length,
            trailing: TextButton(
              onPressed: () => showQuickAddSheet(context),
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              child: const Text('+ Task'),
            ),
          ),
          AnimatedSwitcher(
            duration: state.animDuration(const Duration(milliseconds: 200)),
            child: displayedTasks.isEmpty
                ? SizedBox(
                    key: ValueKey('empty-$_taskScope-$activeFilter'),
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

          // 8. Completed Today — sleek collapsible drawer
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
                    const Icon(Icons.check_circle_rounded,
                        size: 17, color: ArcColors.emerald),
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
      ],
    );
  }

  String _fmtHabitVal(double v) => v == v.roundToDouble()
      ? v.round().toString()
      : v.toStringAsFixed(2).replaceAll(RegExp(r'0$'), '');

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
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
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

class _ProjectWorkspaceBanner extends StatelessWidget {
  final String projectId;
  final String projectName;
  final Color color;
  final IconData icon;
  final String description;
  final List<dynamic> allProjectTasks;
  final int notesCount;
  final VoidCallback onClear;

  const _ProjectWorkspaceBanner({
    required this.projectId,
    required this.projectName,
    required this.color,
    required this.icon,
    required this.description,
    required this.allProjectTasks,
    required this.notesCount,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = allProjectTasks.length;
    final done = allProjectTasks.where((t) => t.isCompleted == true).length;
    final open = total - done;
    final progress = total == 0 ? 0.0 : (done / total).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Color.alphaBlend(color.withValues(alpha: 0.08), theme.colorScheme.surface),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.42)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 19, color: color),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$projectName Workspace',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onClear,
                tooltip: 'Back to All Projects',
                icon: const Icon(Icons.close_rounded, size: 18),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              backgroundColor: color.withValues(alpha: 0.14),
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '$open open • $done completed • $notesCount linked notes',
                style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (notesCount > 0)
                    TextButton.icon(
                      onPressed: () => context.read<AppState>().setTab(1),
                      icon: Icon(Icons.sticky_note_2_outlined, size: 15, color: color),
                      label: Text('Notes', style: TextStyle(color: color, fontSize: 12.5)),
                      style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                    ),
                  FilledButton.tonalIcon(
                    onPressed: () => showQuickAddSheet(context),
                    icon: Icon(Icons.add_rounded, size: 15, color: color),
                    label: Text(
                      'Add to $projectName',
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: color.withValues(alpha: 0.15),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ScopePill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  const _ScopePill({
    required this.label,
    this.icon,
    this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7.5),
        decoration: BoxDecoration(
          color: selected
              ? ArcColors.brandSky.withValues(alpha: 0.15)
              : theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: selected
                ? ArcColors.brandSky.withValues(alpha: 0.65)
                : theme.colorScheme.outline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 14,
                color: selected ? ArcColors.brandSky : theme.textTheme.bodySmall?.color,
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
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
                  color: selected ? ArcColors.brandSky : theme.textTheme.bodySmall?.color,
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
