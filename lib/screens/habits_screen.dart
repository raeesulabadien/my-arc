import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/focus_session.dart';
import '../models/habit_models.dart';
import '../services/time_format.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/arc_toast.dart';
import '../widgets/page_container.dart';

/// Clean, minimal, single-accent Habits & Deen screen matching Today & Tasks.
class HabitsScreen extends StatelessWidget {
  const HabitsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width >= 760;
    return ArcPageScroll(
      children: [
        HabitsEmbeddedSection(showTitleHeader: isDesktop),
      ],
    );
  }
}

class HabitsEmbeddedSection extends StatelessWidget {
  final bool showTitleHeader;

  const HabitsEmbeddedSection({super.key, this.showTitleHeader = true});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final state = context.watch<AppState>();
    final today = DateTime.now();
    final prayers = state.prayerTimes;
    final prayedCount = state.prayedCountFor(today);
    final habits = state.activeHabits;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Clean header
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: showTitleHeader
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Habits & Deen', style: theme.textTheme.headlineMedium),
                        const SizedBox(height: 3),
                        Text(
                          '$prayedCount/${prayers.length} Namaz · ${habits.length} habits tracked',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    )
                  : Text(
                      '$prayedCount/${prayers.length} Namaz · ${habits.length} habits',
                      style: theme.textTheme.bodySmall,
                    ),
            ),
            OutlinedButton.icon(
              onPressed: () => showAddHabitDialog(context),
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text('New Habit'),
            ),
          ],
        ),
        const SizedBox(height: 18),

        // 1. Namaz Tracker (clean flat grouped list)
        ArcSectionHeader(
          title: 'NAMAZ',
          icon: Icons.mosque_outlined,
          iconColor: primary,
          count: prayedCount,
        ),
        ArcSectionCard(
          child: Column(
            children: prayers.entries.toList().asMap().entries.map((indexed) {
              final i = indexed.key;
              final name = indexed.value.key;
              final time = indexed.value.value;
              final status = state.prayerStatusFor(today, name);
              final isDone = status == PrayerStatus.onTime ||
                  status == PrayerStatus.jamaah ||
                  status == PrayerStatus.qaza;
              final isMissed = status == PrayerStatus.missed;
              final chipColor = isMissed
                  ? ArcColors.coral
                  : (isDone ? primary : theme.colorScheme.outline);

              return Column(
                children: [
                  if (i > 0) const Divider(height: 1),
                  InkWell(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      state.cyclePrayerStatus(today, name);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
                      child: Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: status == PrayerStatus.none
                                  ? theme.colorScheme.outline
                                  : chipColor,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(name, style: theme.textTheme.titleMedium),
                          ),
                          Text(
                            ArcTimeFormat.fromHHmm(time),
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(width: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: status == PrayerStatus.none
                                  ? theme.colorScheme.onSurface
                                      .withValues(alpha: 0.05)
                                  : chipColor.withValues(alpha: 0.13),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              status.shortLabel,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: status == PrayerStatus.none
                                    ? theme.textTheme.bodySmall?.color
                                    : chipColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 22),

        // 2. Habits (clean flat grouped rows matching TaskTile clarity)
        ArcSectionHeader(
          title: 'HABITS',
          icon: Icons.auto_graph_rounded,
          iconColor: primary,
          count: habits.length,
        ),
        if (habits.isEmpty)
          ArcSectionCard(
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 18),
            child: Center(
              child: Column(
                children: [
                  Icon(Icons.auto_graph_rounded,
                      size: 28, color: primary.withValues(alpha: 0.8)),
                  const SizedBox(height: 8),
                  Text('No habits yet', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    'Track daily routines like reading, Quran, exercise, or hydration.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          )
        else
          ArcSectionCard(
            child: Column(
              children: habits.asMap().entries.map((entry) {
                return Column(
                  children: [
                    if (entry.key > 0) const Divider(height: 1),
                    _MinimalHabitRow(habit: entry.value),
                  ],
                );
              }).toList(),
            ),
          ),
      ],
    );
  }
}

class _MinimalHabitRow extends StatelessWidget {
  final HabitItem habit;

  const _MinimalHabitRow({required this.habit});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final state = context.watch<AppState>();
    final today = DateTime.now();
    final todayNorm = DateTime(today.year, today.month, today.day);
    final doneToday = state.habitTotalForDay(habit.id, todayNorm) > 0;
    final streak = state.habitCurrentStreak(habit.id);
    final weekDays = state.habitActiveDaysLast7(habit.id);

    final statusSummary = doneToday
        ? (streak > 1 ? 'Done today · $streak-day streak' : 'Done today · $weekDays/7 this week')
        : (streak > 0 ? '$streak-day streak · $weekDays/7 this week' : '$weekDays/7 this week');

    return InkWell(
      onTap: () async {
        HapticFeedback.mediumImpact();
        final nowDone = await state.toggleHabitToday(habit.id);
        if (context.mounted && nowDone) {
          ArcToast.show(
            context,
            'Completed ${habit.name} for today',
            icon: Icons.check_circle_rounded,
            accent: primary,
          );
        }
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 10, 8, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // 44x44 accessible circular toggle (matches TaskTile)
            Semantics(
              button: true,
              checked: doneToday,
              label: 'Log ${habit.name}',
              child: InkResponse(
                onTap: () async {
                  HapticFeedback.mediumImpact();
                  final nowDone = await state.toggleHabitToday(habit.id);
                  if (context.mounted && nowDone) {
                    ArcToast.show(
                      context,
                      'Completed ${habit.name} for today',
                      icon: Icons.check_circle_rounded,
                      accent: primary,
                    );
                  }
                },
                radius: 22,
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: doneToday ? primary : Colors.transparent,
                        border: Border.all(
                          color: primary,
                          width: 1.8,
                        ),
                      ),
                      child: AnimatedScale(
                        scale: doneToday ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 140),
                        child: Icon(
                          Icons.check_rounded,
                          size: 15,
                          color: theme.colorScheme.onPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    habit.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: doneToday
                          ? theme.textTheme.bodySmall?.color
                          : theme.textTheme.titleMedium?.color,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    statusSummary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: doneToday ? primary : null,
                      fontWeight: doneToday ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // Clean 7-day consistency dots (no pointless progress bar)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(7, (i) {
                final day = todayNorm.subtract(Duration(days: 6 - i));
                final hit = state.habitTotalForDay(habit.id, day) > 0;
                return Container(
                  width: 7,
                  height: 7,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: hit
                        ? primary
                        : theme.colorScheme.outline.withValues(alpha: 0.45),
                  ),
                );
              }),
            ),
            PopupMenuButton<String>(
              tooltip: 'Habit Actions',
              icon: Icon(
                Icons.more_horiz_rounded,
                size: 18,
                color: theme.textTheme.bodySmall?.color,
              ),
              onSelected: (v) async {
                if (v == 'focus') {
                  state.startFocusTimer(mode: FocusMode.fiveMin);
                } else if (v == 'delete') {
                  await state.deleteHabit(habit.id);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'focus',
                  child: Row(
                    children: [
                      Icon(Icons.timer_outlined, size: 18),
                      SizedBox(width: 10),
                      Text('Start 5m Focus'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline_rounded,
                          size: 18, color: ArcColors.coral),
                      SizedBox(width: 10),
                      Text('Delete Habit'),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showAddHabitDialog(BuildContext context) async {
  final nameCtrl = TextEditingController();
  final unitCtrl = TextEditingController(text: 'times');
  final goalCtrl = TextEditingController(text: '1');

  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('New Habit'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: nameCtrl,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Habit name (e.g., Reading, Walk)'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: goalCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(hintText: 'Daily goal'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: unitCtrl,
                  decoration: const InputDecoration(hintText: 'Unit (min, pages)'),
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Add'),
        ),
      ],
    ),
  );
  final name = nameCtrl.text.trim();
  final unit = unitCtrl.text.trim().isEmpty ? 'times' : unitCtrl.text.trim();
  final goal = double.tryParse(goalCtrl.text.trim()) ?? 1;
  nameCtrl.dispose();
  unitCtrl.dispose();
  goalCtrl.dispose();

  if (ok == true && name.isNotEmpty && context.mounted) {
    final state = context.read<AppState>();
    await state.addCustomHabit(
      name: name,
      unit: unit,
      dailyGoal: goal <= 0 ? 1 : goal,
      colorValue: state.accentPreset.lightColor.toARGB32(),
    );
  }
}
