import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/focus_session.dart';
import '../models/habit_models.dart';
import '../models/project_tag.dart';
import '../services/time_format.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/page_container.dart';

/// Phase 2 Flagship Habits Screen:
/// - Custom Namaz Tracker (On Time / Jama'ah / Qaza / Missed)
/// - Quran Recitation Tracker (Rubah, Nifs, Khulasah, Mukammal, 1.25+ Para + Khatm progress)
/// - Book Reading Tracker (pages + active book progress bar)
/// - Exercise & Custom Habits + Compassionate 30-Day Consistency Grid
class HabitsScreen extends StatelessWidget {
  const HabitsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width >= 760;
    return ArcPageScroll(
      children: [
        // On phone AppBar already displays 'Habits & Deen' — avoid redundant headings!
        HabitsEmbeddedSection(showTitleHeader: isDesktop),
      ],
    );
  }
}

/// Embeddable Habits & Deen tracker used seamlessly inside the unified Tasks & Habits hub.
class HabitsEmbeddedSection extends StatelessWidget {
  final bool showTitleHeader;

  const HabitsEmbeddedSection({super.key, this.showTitleHeader = true});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    final today = DateTime.now();
    final prayers = state.prayerTimes;
    final prayedCount = state.prayedCountFor(today);
    final habits = state.activeHabits;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header (avoids duplicating 'Habits & Deen' when embedded under TodayScreen's header)
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: showTitleHeader
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('DAILY RHYTHM', style: theme.textTheme.labelMedium),
                        const SizedBox(height: 4),
                        Text('Habits & Deen', style: theme.textTheme.headlineMedium),
                      ],
                    )
                  : Text('DAILY RHYTHM', style: theme.textTheme.labelMedium),
            ),
            OutlinedButton.icon(
              onPressed: () => showAddHabitDialog(context),
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text('New Habit'),
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.onSurface,
                side: BorderSide(color: theme.colorScheme.outline),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),

        // 1. Namaz Tracker Card
        Row(
          children: [
            const Icon(Icons.mosque_outlined, size: 16, color: ArcColors.emerald),
            const SizedBox(width: 6),
            Text('Namaz', style: theme.textTheme.titleMedium),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '$prayedCount / ${prayers.length} today',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ArcSectionCard(
          child: Column(
            children: prayers.entries.toList().asMap().entries.map((indexed) {
              final i = indexed.key;
              final name = indexed.value.key;
              final time = indexed.value.value;
              final status = state.prayerStatusFor(today, name);
              final statusColor = _prayerColor(status, theme);

              return Column(
                children: [
                  if (i > 0) const Divider(height: 1),
                  InkWell(
                    onTap: () => state.cyclePrayerStatus(today, name),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                      child: Row(
                        children: [
                          Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: status == PrayerStatus.none
                                  ? theme.colorScheme.outline
                                  : statusColor,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(name, style: theme.textTheme.titleMedium),
                          ),
                          Text(ArcTimeFormat.fromHHmm(time), style: theme.textTheme.bodySmall),
                          const SizedBox(width: 14),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: status == PrayerStatus.none
                                  ? theme.colorScheme.onSurface.withValues(alpha: 0.05)
                                  : statusColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              status.shortLabel,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: status == PrayerStatus.none
                                    ? theme.textTheme.bodySmall?.color
                                    : statusColor,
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
        const SizedBox(height: 24),

        // 2. Habits (Quran Para Portions, Book Reading, Exercise, Custom)
        Text('HABITS', style: theme.textTheme.labelMedium),
        const SizedBox(height: 10),
        ...habits.map(
          (habit) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _HabitCard(habit: habit),
          ),
        ),
      ],
    );
  }

  Color _prayerColor(PrayerStatus status, ThemeData theme) {
    return switch (status) {
      PrayerStatus.jamaah => ArcColors.emerald,
      PrayerStatus.onTime => ArcColors.teal,
      PrayerStatus.qaza => ArcColors.amber,
      PrayerStatus.missed => ArcColors.coral,
      PrayerStatus.none => theme.colorScheme.outline,
    };
  }
}

Future<void> showAddHabitDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final unitCtrl = TextEditingController(text: 'min');
    final goalCtrl = TextEditingController(text: '20');
    var selectedColor = ProjectTag.paletteChoices.first;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('New Habit'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(hintText: 'Habit name (e.g. Morning Walk)'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: goalCtrl,
                      keyboardType: TextInputType.number,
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
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add Habit')),
          ],
        ),
      ),
    );

    if (ok == true && nameCtrl.text.trim().isNotEmpty && context.mounted) {
      await context.read<AppState>().addCustomHabit(
            name: nameCtrl.text.trim(),
            unit: unitCtrl.text.trim(),
            dailyGoal: double.tryParse(goalCtrl.text.trim()) ?? 1,
            colorValue: selectedColor,
          );
    }
}

class _HabitCard extends StatelessWidget {
  final HabitItem habit;

  const _HabitCard({required this.habit});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    final today = DateTime.now();
    final color = Color(habit.colorValue);
    final todayVal = state.habitTotalForDay(habit.id, today);
    final totalVal = state.habitAllTimeTotal(habit.id);
    final activeDays30 = state.habitActiveDaysLast30(habit.id);

    final progress = switch (habit.type) {
      HabitType.quranPara => ((totalVal % 30) / 30).clamp(0.0, 1.0),
      HabitType.bookPages => habit.totalBookPages > 0
          ? (totalVal / habit.totalBookPages).clamp(0.0, 1.0)
          : (todayVal / habit.dailyGoal).clamp(0.0, 1.0),
      _ => (todayVal / habit.dailyGoal).clamp(0.0, 1.0),
    };

    return ArcSectionCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(habit.name, style: theme.textTheme.titleMedium),
                    if (habit.subtitle.isNotEmpty)
                      Text(habit.subtitle, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              // Feel-Good 5-Minute Start directly on any Habit!
              Tooltip(
                message: 'Just 5 minutes on ${habit.name}',
                child: InkWell(
                  onTap: () => state.startFocusTimer(
                    customTitle: habit.name,
                    mode: FocusMode.fiveMin,
                  ),
                  borderRadius: BorderRadius.circular(7),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
                    decoration: BoxDecoration(
                      color: ArcColors.amber.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.play_arrow_rounded, size: 13, color: ArcColors.amber),
                        SizedBox(width: 1),
                        Text(
                          '5m',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: ArcColors.amber,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Compassionate consistency badge (no streak guilt!)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$activeDays30/30 days',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: color),
                ),
              ),
              if (habit.type == HabitType.bookPages)
                IconButton(
                  onPressed: () => _editBookDialog(context, habit),
                  icon: const Icon(Icons.edit_outlined, size: 17),
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Edit current book',
                ),
            ],
          ),
          const SizedBox(height: 12),

          // Progress summary + crisp bar
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'Today: ${_fmtNum(todayVal)} ${habit.unit}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  habit.type == HabitType.quranPara
                      ? '${_fmtNum(totalVal)} / 30 Paras'
                      : (habit.type == HabitType.bookPages && habit.totalBookPages > 0
                          ? '${totalVal.round()} / ${habit.totalBookPages} pages'
                          : 'Goal: ${_fmtNum(habit.dailyGoal)} ${habit.unit}'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              backgroundColor: color.withValues(alpha: 0.12),
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
          const SizedBox(height: 12),

          // Quick-log action chips tailored to each habit type
          if (habit.type == HabitType.quranPara)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: QuranPortionPreset.presets.map((preset) {
                return _QuickLogChip(
                  label: '+ ${preset.label}',
                  color: color,
                  onTap: () => state.logHabitProgress(
                    habit.id,
                    preset.paras,
                    label: preset.label,
                  ),
                );
              }).toList(),
            )
          else if (habit.type == HabitType.bookPages)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _QuickLogChip(
                  label: '+5 pages',
                  color: color,
                  onTap: () => state.logHabitProgress(habit.id, 5),
                ),
                _QuickLogChip(
                  label: '+10 pages',
                  color: color,
                  onTap: () => state.logHabitProgress(habit.id, 10),
                ),
                _QuickLogChip(
                  label: '+20 pages',
                  color: color,
                  onTap: () => state.logHabitProgress(habit.id, 20),
                ),
                _QuickLogChip(
                  label: 'Custom...',
                  color: color,
                  onTap: () => _customLogDialog(context, habit),
                ),
              ],
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _QuickLogChip(
                  label: '+15 ${habit.unit}',
                  color: color,
                  onTap: () => state.logHabitProgress(habit.id, 15),
                ),
                _QuickLogChip(
                  label: '+30 ${habit.unit}',
                  color: color,
                  onTap: () => state.logHabitProgress(habit.id, 30),
                ),
                _QuickLogChip(
                  label: 'Custom...',
                  color: color,
                  onTap: () => _customLogDialog(context, habit),
                ),
              ],
            ),

          const SizedBox(height: 12),
          // Compassionate 14-day mini consistency dots
          Row(
            children: List.generate(14, (index) {
              final d = today.subtract(Duration(days: 13 - index));
              final val = state.habitTotalForDay(habit.id, d);
              return Expanded(
                child: Container(
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    color: val > 0
                        ? color
                        : theme.colorScheme.onSurface.withValues(alpha: 0.08),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  String _fmtNum(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(2).replaceAll(RegExp(r'0$'), '');

  Future<void> _customLogDialog(BuildContext context, HabitItem habit) async {
    final ctrl = TextEditingController();
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Log ${habit.name}'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(hintText: 'Amount (${habit.unit})'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Log')),
          ],
        ),
      );
      final val = double.tryParse(ctrl.text.trim());
      if (ok == true && val != null && val > 0 && context.mounted) {
        await context.read<AppState>().logHabitProgress(habit.id, val);
      }
    } finally {
      ctrl.dispose();
    }
  }

  Future<void> _editBookDialog(BuildContext context, HabitItem habit) async {
    final titleCtrl = TextEditingController(text: habit.subtitle);
    final pagesCtrl = TextEditingController(text: habit.totalBookPages.toString());
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Current Book'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                autofocus: true,
                decoration: const InputDecoration(hintText: 'Book title'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: pagesCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(hintText: 'Total pages'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      );
      if (ok == true && context.mounted) {
        await context.read<AppState>().updateHabit(
              habit.copyWith(
                subtitle: titleCtrl.text.trim(),
                totalBookPages: int.tryParse(pagesCtrl.text.trim()) ?? habit.totalBookPages,
              ),
            );
      }
    } finally {
      titleCtrl.dispose();
      pagesCtrl.dispose();
    }
  }
}

class _QuickLogChip extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickLogChip({
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: theme.colorScheme.onSurface.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: theme.colorScheme.outline),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}
