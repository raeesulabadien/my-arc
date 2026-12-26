import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/focus_session.dart';
import '../models/habit_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/my_arc_logo.dart';
import '../widgets/page_container.dart';
import '../widgets/quick_add_sheet.dart';
import 'notes_screen.dart';

/// Cross-platform interactive Widget Companion Hub (Windows, Linux & Mobile):
/// Renders live interactive cards for:
/// 1. Concise Daily View & Daily Progress
/// 2. Quick Capture (+Task, +Note, +Clip, +Event, +Journal & inline task entry)
/// 3. Tasks Checklist
/// 4. Habits & Namaz Tracker
/// 5. Live Focus Timer
/// 6. Today's Calendar & Pinned Catcher Note
class WidgetHubScreen extends StatefulWidget {
  const WidgetHubScreen({super.key});

  @override
  State<WidgetHubScreen> createState() => _WidgetHubScreenState();
}

class _WidgetHubScreenState extends State<WidgetHubScreen> {
  final _quickTaskCtrl = TextEditingController();

  @override
  void dispose() {
    _quickTaskCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitInlineTask(AppState state) async {
    final raw = _quickTaskCtrl.text.trim();
    if (raw.isEmpty) return;
    final parsed = state.parseTaskInput(raw);
    await state.addTaskFromParsed(parsed);
    _quickTaskCtrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    final today = DateTime.now();
    final pct = (state.todayArcProgress * 100).round().clamp(0, 100);
    final tasks = [...state.todayHighlights, ...state.todayTasks].take(5).toList();
    final habits = state.activeHabits;
    final events = state.todayEvents;
    final pinnedNote = state.activeNotes.where((n) => n.isPinned).firstOrNull ??
        state.activeNotes.firstOrNull;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Row(
          children: [
            const MyArcLogo(size: 28),
            const SizedBox(width: 10),
            const Flexible(
              child: Text(
                'My Arc • Widget Hub',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17.5),
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.tonalIcon(
              onPressed: state.toggleMiniWidgetMode,
              icon: const Icon(Icons.open_in_full_rounded, size: 16),
              label: const Text('Full App'),
              style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
            ),
          ),
        ],
      ),
      body: ArcPageScroll(
        maxWidth: 1040,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final twoCol = constraints.maxWidth >= 680;

              final cards = <Widget>[
                // 1. Concise Daily Progress + Namaz Widget
                _WidgetCard(
                  title: 'DAILY PROGRESS & NAMAZ',
                  icon: Icons.donut_large_rounded,
                  accent: ArcColors.brandSky,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          SizedBox(
                            width: 56,
                            height: 56,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                CircularProgressIndicator(
                                  value: state.todayArcProgress,
                                  strokeWidth: 6,
                                  backgroundColor:
                                      ArcColors.brandSky.withValues(alpha: 0.14),
                                  valueColor: const AlwaysStoppedAnimation(
                                      ArcColors.brandSky),
                                ),
                                Text(
                                  '$pct%',
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  DateFormat('EEEE, MMM d').format(today),
                                  style: theme.textTheme.titleMedium,
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${state.completedToday.length} tasks done • ${state.prayedCountFor(today)}/5 Namaz • ${state.todayFocusMinutes}m focus',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: state.prayerTimes.keys.map((name) {
                          final done = state.prayerStatusFor(today, name).isCompleted;
                          return InkWell(
                            onTap: () => state.togglePrayerQuick(today, name),
                            borderRadius: BorderRadius.circular(9),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: done
                                    ? ArcColors.emerald.withValues(alpha: 0.16)
                                    : theme.colorScheme.onSurface
                                        .withValues(alpha: 0.04),
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(
                                  color: done
                                      ? ArcColors.emerald.withValues(alpha: 0.6)
                                      : theme.colorScheme.outline,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    done
                                        ? Icons.check_circle_rounded
                                        : Icons.circle_outlined,
                                    size: 13,
                                    color: done
                                        ? ArcColors.emerald
                                        : theme.textTheme.bodySmall?.color,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    name,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: done
                                          ? ArcColors.emerald
                                          : theme.colorScheme.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),

                // 2. Quick Capture Widget
                _WidgetCard(
                  title: 'QUICK CAPTURE',
                  icon: Icons.bolt_rounded,
                  accent: ArcColors.amber,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 38,
                              child: TextField(
                                controller: _quickTaskCtrl,
                                onSubmitted: (_) => _submitInlineTask(state),
                                style: theme.textTheme.bodyMedium,
                                decoration: const InputDecoration(
                                  hintText: 'Quick add task (e.g. Review slides 5pm p1)...',
                                  contentPadding: EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 0),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            onPressed: () => _submitInlineTask(state),
                            style: IconButton.styleFrom(
                              backgroundColor: ArcColors.brandAzure,
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(Icons.add_rounded, size: 19),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _QuickActionBtn(
                            icon: Icons.add_task_rounded,
                            label: '+ Task',
                            color: ArcColors.brandSky,
                            onTap: () => showQuickAddSheet(context),
                          ),
                          _QuickActionBtn(
                            icon: Icons.sticky_note_2_outlined,
                            label: '+ Note / Clip',
                            color: ArcColors.amber,
                            onTap: () => showNoteEditorSheet(context),
                          ),
                          _QuickActionBtn(
                            icon: Icons.event_rounded,
                            label: '+ Event',
                            color: ArcColors.teal,
                            onTap: () =>
                                showQuickAddSheet(context, startAsEvent: true),
                          ),
                          _QuickActionBtn(
                            icon: Icons.lock_outline_rounded,
                            label: 'Journal',
                            color: ArcColors.violet,
                            onTap: () {
                              state.toggleMiniWidgetMode();
                              state.setDestination(AppDestination.journal);
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // 3. Tasks Checklist Widget
                _WidgetCard(
                  title: 'TODAY’S TASKS (${tasks.length})',
                  icon: Icons.check_circle_outline_rounded,
                  accent: ArcColors.emerald,
                  trailing: TextButton(
                    onPressed: () {
                      state.toggleMiniWidgetMode();
                      state.setDestination(AppDestination.today);
                    },
                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                    child: const Text('Open'),
                  ),
                  child: tasks.isEmpty
                      ? Text('All tasks complete for today!',
                          style: theme.textTheme.bodySmall)
                      : Column(
                          children: tasks.map((t) {
                            return InkWell(
                              onTap: () => state.toggleTaskCompletion(t.id),
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: Row(
                                  children: [
                                    Icon(
                                      t.isHighlight
                                          ? Icons.star_rounded
                                          : Icons.radio_button_unchecked_rounded,
                                      size: 17,
                                      color: t.isHighlight
                                          ? ArcColors.amber
                                          : state.projectColor(t.project),
                                    ),
                                    const SizedBox(width: 9),
                                    Expanded(
                                      child: Text(
                                        t.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodyMedium,
                                      ),
                                    ),
                                    if (t.formattedTime != null)
                                      Text(
                                        t.formattedTime!,
                                        style: theme.textTheme.bodySmall,
                                      ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                ),

                // 4. Focus Timer Widget
                _WidgetCard(
                  title: 'LIVE FOCUS TIMER',
                  icon: Icons.timer_rounded,
                  accent: ArcColors.coral,
                  child: ValueListenableBuilder<int>(
                    valueListenable: state.focusTick,
                    builder: (ctx, _, __) {
                      final rem = state.focusRemaining;
                      final mm = rem.inMinutes.toString().padLeft(2, '0');
                      final ss = (rem.inSeconds % 60).toString().padLeft(2, '0');
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                '$mm:$ss',
                                style: theme.textTheme.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  state.hasActiveFocus
                                      ? state.activeFocusTitle
                                      : 'Ready for a 5-min momentum start?',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (!state.hasActiveFocus) ...[
                                FilledButton.tonalIcon(
                                  onPressed: () => state.startFocusTimer(
                                    mode: FocusMode.fiveMin,
                                    switchToFocusTab: false,
                                  ),
                                  icon: const Icon(Icons.play_arrow_rounded, size: 17),
                                  label: const Text('5m Start'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => state.startFocusTimer(
                                    mode: FocusMode.pomodoro,
                                    switchToFocusTab: false,
                                  ),
                                  icon: const Icon(Icons.timer_outlined, size: 16),
                                  label: const Text('25m Pomodoro'),
                                ),
                              ] else ...[
                                FilledButton.tonalIcon(
                                  onPressed: state.pauseOrResumeFocus,
                                  icon: Icon(
                                    state.isFocusRunning
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    size: 17,
                                  ),
                                  label: Text(
                                      state.isFocusRunning ? 'Pause' : 'Resume'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: state.completeFocusEarly,
                                  icon: const Icon(Icons.check_rounded, size: 16),
                                  label: const Text('Finish'),
                                ),
                              ],
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ),

                // 5. Daily Habits Widget
                _WidgetCard(
                  title: 'HABITS TRACKER',
                  icon: Icons.auto_graph_rounded,
                  accent: ArcColors.teal,
                  child: Column(
                    children: habits.map((h) {
                      final color = Color(h.colorValue);
                      final val = state.habitTotalForDay(h.id, today);
                      final step = h.type == HabitType.quranPara
                          ? 0.25
                          : (h.type == HabitType.bookPages ? 5.0 : 15.0);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration:
                                  BoxDecoration(color: color, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                h.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium,
                              ),
                            ),
                            Text(
                              '${val == val.roundToDouble() ? val.round() : val.toStringAsFixed(2)}/${h.dailyGoal == h.dailyGoal.roundToDouble() ? h.dailyGoal.round() : h.dailyGoal} ${h.unit}',
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: () => state.logHabitProgress(h.id, step),
                              borderRadius: BorderRadius.circular(7),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(7),
                                ),
                                child: Text(
                                  '+',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: color,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),

                // 6. Calendar Agenda & Pinned Note Catcher Widget
                _WidgetCard(
                  title: 'SCHEDULE & PINNED NOTE',
                  icon: Icons.calendar_today_rounded,
                  accent: ArcColors.violet,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (events.isEmpty)
                        Text('No calendar events remaining today.',
                            style: theme.textTheme.bodySmall)
                      else
                        ...events.take(2).map(
                              (ev) => Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  children: [
                                    const Icon(Icons.event_rounded,
                                        size: 15, color: ArcColors.brandSky),
                                    const SizedBox(width: 7),
                                    Expanded(
                                      child: Text(
                                        ev.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodyMedium?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Text(ev.formattedTimeRange,
                                        style: theme.textTheme.bodySmall),
                                  ],
                                ),
                              ),
                            ),
                      if (pinnedNote != null) ...[
                        const Divider(height: 18),
                        InkWell(
                          onTap: () =>
                              showNoteEditorSheet(context, existing: pinnedNote),
                          borderRadius: BorderRadius.circular(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.push_pin_rounded,
                                      size: 13, color: ArcColors.amber),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      pinnedNote.title.isNotEmpty
                                          ? pinnedNote.title
                                          : 'Pinned Note',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              RichMarkdownBlockView(
                                markdown: pinnedNote.body,
                                accent: NoteItem_accentSafe(pinnedNote.colorKey),
                                maxLinesPreview: 4,
                                onToggleChecklist: (idx) => state
                                    .toggleNoteChecklistLine(pinnedNote.id, idx),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ];

              if (!twoCol) {
                return Column(
                  children: cards
                      .map((c) => Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: c,
                          ))
                      .toList(),
                );
              }

              final left = <Widget>[];
              final right = <Widget>[];
              for (var i = 0; i < cards.length; i++) {
                (i.isEven ? left : right).add(
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: cards[i],
                  ),
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Column(children: left)),
                  const SizedBox(width: 14),
                  Expanded(child: Column(children: right)),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

// ignore: non_constant_identifier_names
Color NoteItem_accentSafe(String key) {
  return switch (key) {
    'sky' => ArcColors.brandSky,
    'emerald' => ArcColors.emerald,
    'amber' => ArcColors.amber,
    'violet' => ArcColors.violet,
    'coral' => ArcColors.coral,
    'teal' => ArcColors.teal,
    _ => ArcColors.brandAzure,
  };
}

class _WidgetCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color accent;
  final Widget? trailing;
  final Widget child;

  const _WidgetCard({
    required this.title,
    required this.icon,
    required this.accent,
    this.trailing,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ArcSectionCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: accent),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _QuickActionBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
