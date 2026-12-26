import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/focus_session.dart';
import '../models/task_item.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'arc_toast.dart';
import 'attachment_chips.dart';
import 'item_detail_sheet.dart';

/// Clean, tactile Todoist × Things 3 task row with priority-tinted checkbox,
/// inline subtask counter, voice/doc badges, and 1-tap Undo toast.
class TaskTile extends StatelessWidget {
  final TaskItem task;
  final bool emphasizeHighlight;

  const TaskTile({
    super.key,
    required this.task,
    this.emphasizeHighlight = false,
  });

  String _formatNextDue(DateTime nextDue) {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    if (nextDue.year == tomorrow.year &&
        nextDue.month == tomorrow.month &&
        nextDue.day == tomorrow.day) {
      return 'tomorrow';
    }
    return DateFormat('EEE, MMM d').format(nextDue);
  }

  Color _priorityColor(int prio, Color fallback) {
    return switch (prio) {
      1 => ArcColors.coral,
      2 => ArcColors.amber,
      3 => ArcColors.brandSky,
      _ => fallback,
    };
  }

  Future<void> _handleToggle(BuildContext context, AppState state) async {
    final res = await state.toggleTaskCompletion(task.id);
    if (!context.mounted) return;
    if (res.completed) {
      final msg = res.nextDueDate != null
          ? 'Done · Repeats ${_formatNextDue(res.nextDueDate!)}'
          : 'Completed';
      ArcToast.show(
        context,
        msg,
        icon: res.nextDueDate != null ? Icons.repeat_rounded : Icons.check_circle_rounded,
        accent: ArcColors.emerald,
        actionLabel: 'Undo',
        onAction: () => state.undoTaskCompletion(
          task.id,
          spawnedNextId: res.spawnedNextId,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    final projColor = state.projectColor(task.project);
    final projLabel = state.projectLabel(task.project);
    final checkColor = _priorityColor(task.priority, projColor);

    return Dismissible(
      key: ValueKey(task.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 22),
        color: ArcColors.coral.withValues(alpha: 0.16),
        child: const Icon(Icons.delete_outline_rounded, color: ArcColors.coral, size: 22),
      ),
      onDismissed: (_) => state.deleteTask(task.id),
      child: Material(
        color: emphasizeHighlight
            ? ArcColors.amber.withValues(alpha: theme.brightness == Brightness.dark ? 0.05 : 0.045)
            : Colors.transparent,
        child: InkWell(
          onTap: () => showTaskDetailSheet(context, task),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Priority-tinted tactile checkbox
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _handleToggle(context, state),
                      child: Padding(
                        padding: const EdgeInsets.only(right: 14, top: 2, bottom: 2),
                        child: AnimatedContainer(
                          duration: state.animDuration(const Duration(milliseconds: 180)),
                          curve: Curves.easeOutBack,
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: task.isCompleted
                                ? checkColor
                                : (task.priority <= 2
                                    ? checkColor.withValues(alpha: 0.11)
                                    : Colors.transparent),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: task.isCompleted
                                  ? checkColor
                                  : checkColor.withValues(alpha: 0.8),
                              width: task.priority <= 2 ? 2.1 : 1.85,
                            ),
                          ),
                          child: AnimatedScale(
                            scale: task.isCompleted ? 1.0 : 0.0,
                            duration: state.animDuration(const Duration(milliseconds: 160)),
                            child: const Icon(
                              Icons.check_rounded,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Title & clean metadata
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            task.title,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: emphasizeHighlight ? FontWeight.w600 : FontWeight.w500,
                              decoration: task.isCompleted ? TextDecoration.lineThrough : null,
                              color: task.isCompleted
                                  ? theme.textTheme.bodySmall?.color
                                  : theme.textTheme.bodyLarge?.color,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 10,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (task.priority < 4)
                                Text(
                                  'P${task.priority}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: checkColor,
                                  ),
                                ),
                              if (task.formattedTime != null)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.schedule_rounded,
                                        size: 13, color: theme.textTheme.bodySmall?.color),
                                    const SizedBox(width: 4),
                                    Text(task.formattedTime!, style: theme.textTheme.bodySmall),
                                  ],
                                ),
                              if (task.subtasks.isNotEmpty)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.checklist_rounded,
                                        size: 13.5, color: theme.textTheme.bodySmall?.color),
                                    const SizedBox(width: 3),
                                    Text(
                                      '${task.completedSubtasksCount}/${task.subtasks.length}',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              if (task.voiceNotes.isNotEmpty)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.mic_none_rounded,
                                        size: 13.5, color: ArcColors.violet),
                                    const SizedBox(width: 2),
                                    Text(
                                      '${task.voiceNotes.length}',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(color: ArcColors.violet),
                                    ),
                                  ],
                                ),
                              if (task.recurrence != TaskRecurrence.none)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.repeat_rounded,
                                        size: 13, color: ArcColors.emerald),
                                    const SizedBox(width: 4),
                                    Text(
                                      task.recurrenceLabel,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(color: ArcColors.emerald),
                                    ),
                                  ],
                                ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: projColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(projLabel, style: theme.textTheme.bodySmall),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    if (!task.isCompleted) ...[
                      const SizedBox(width: 6),
                      Tooltip(
                        message: 'Just 5 minutes — start momentum timer',
                        child: InkWell(
                          onTap: () => state.startFocusTimer(
                            task: task,
                            mode: FocusMode.fiveMin,
                          ),
                          borderRadius: BorderRadius.circular(9),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5.5),
                            decoration: BoxDecoration(
                              color: ArcColors.amber.withValues(alpha: 0.13),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.bolt_rounded, size: 14, color: ArcColors.amber),
                                SizedBox(width: 2),
                                Text(
                                  '5m',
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
                      ),
                      const SizedBox(width: 2),
                      IconButton(
                        onPressed: () => state.toggleHighlight(task.id),
                        iconSize: 20,
                        visualDensity: VisualDensity.compact,
                        tooltip: task.isHighlight ? 'Remove Highlight' : 'Pin as Daily Highlight',
                        icon: Icon(
                          task.isHighlight ? Icons.star_rounded : Icons.star_outline_rounded,
                          color: task.isHighlight
                              ? ArcColors.amber
                              : theme.textTheme.bodySmall?.color?.withValues(alpha: 0.45),
                        ),
                      ),
                    ],
                  ],
                ),

                if (task.attachments.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.only(left: 38),
                    child: AttachmentChips(attachments: task.attachments),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
