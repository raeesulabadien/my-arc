import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/task_item.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'arc_toast.dart';
import 'attachment_chips.dart';
import 'item_detail_sheet.dart';

/// Flat, accessible Todoist-inspired task row:
/// - One crisp 44x44 accessible circular completion control
/// - Clear title (handles long titles & large text scaling without overflow)
/// - Useful date/priority/recurrence/#project metadata only; tap row to open details
class TaskTile extends StatelessWidget {
  final TaskItem task;
  final bool emphasizeHighlight;
  final bool showDateBadge;

  const TaskTile({
    super.key,
    required this.task,
    this.emphasizeHighlight = false,
    this.showDateBadge = false,
  });

  String _formatNextDue(DateTime nextDue) {
    final now = DateTime.now();
    final tomorrow =
        DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    if (nextDue.year == tomorrow.year &&
        nextDue.month == tomorrow.month &&
        nextDue.day == tomorrow.day) {
      return 'tomorrow';
    }
    return DateFormat('EEE, MMM d').format(nextDue);
  }

  Color _priorityColor(int prio, Brightness brightness) {
    return switch (prio) {
      1 => const Color(0xFFD1453B), // P1 Urgent
      2 => const Color(0xFFEB8909), // P2 High
      3 => const Color(0xFF246FE0), // P3 Medium
      _ => brightness == Brightness.dark
          ? const Color(0xFF666666)
          : const Color(0xFF808080), // P4 Default neutral
    };
  }

  Future<void> _handleToggle(BuildContext context, AppState state) async {
    final primary = Theme.of(context).colorScheme.primary;
    HapticFeedback.mediumImpact();
    final res = await state.toggleTaskCompletion(task.id);
    if (!context.mounted) return;
    if (res.completed) {
      final msg = res.nextDueDate != null
          ? 'Occurrence done · Next scheduled ${_formatNextDue(res.nextDueDate!)}'
          : 'Completed';
      ArcToast.show(
        context,
        msg,
        icon: res.nextDueDate != null
            ? Icons.repeat_rounded
            : Icons.check_circle_rounded,
        accent: primary,
        actionLabel: 'Undo',
        onAction: () {
          try {
            HapticFeedback.lightImpact();
          } catch (_) {}
          state.undoTaskCompletion(
            task.id,
            spawnedNextId: res.spawnedNextId,
          );
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    final primary = theme.colorScheme.primary;
    final projLabel = state.projectLabel(task.project);
    final checkColor = _priorityColor(task.priority, theme.brightness);
    final muted = theme.textTheme.bodySmall?.color;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final isOverdue =
        !task.isCompleted && task.dueDate != null && task.isBeforeDay(today);
    final dateText = task.dueDate == null
        ? null
        : (task.isDueOn(today)
            ? 'Today'
            : (task.isDueOn(today.add(const Duration(days: 1)))
                ? 'Tomorrow'
                : DateFormat('MMM d').format(task.dueDate!)));

    return Dismissible(
      key: ValueKey(task.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 22),
        color: ArcColors.coral.withValues(alpha: 0.14),
        child: const Icon(Icons.delete_outline_rounded,
            color: ArcColors.coral, size: 21),
      ),
      onDismissed: (_) => state.deleteTask(task.id),
      child: InkWell(
        onTap: () => showTaskDetailSheet(context, task),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Accessible 44x44 circular completion target
                  Semantics(
                    button: true,
                    checked: task.isCompleted,
                    label: task.isCompleted
                        ? 'Mark ${task.title} incomplete'
                        : 'Complete ${task.title}',
                    child: InkResponse(
                      onTap: () => _handleToggle(context, state),
                      radius: 22,
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(
                          child: AnimatedContainer(
                            duration: state
                                .animDuration(const Duration(milliseconds: 160)),
                            curve: Curves.easeOutBack,
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: task.isCompleted
                                  ? (task.priority == 4 ? primary : checkColor)
                                  : (task.priority <= 3
                                      ? checkColor.withValues(alpha: 0.10)
                                      : Colors.transparent),
                              border: Border.all(
                                color: task.isCompleted
                                    ? (task.priority == 4 ? primary : checkColor)
                                    : checkColor,
                                width: task.priority <= 2 ? 2.0 : 1.7,
                              ),
                            ),
                            child: AnimatedScale(
                              scale: task.isCompleted ? 1.0 : 0.0,
                              duration: state.animDuration(
                                  const Duration(milliseconds: 140)),
                              child: Icon(
                                Icons.check_rounded,
                                size: 14,
                                color: task.priority == 1
                                    ? Colors.white
                                    : theme.colorScheme.onPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Title & concise metadata (gracefully wraps on long titles & large text)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            task.title,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontSize: 15,
                              fontWeight: emphasizeHighlight
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              height: 1.32,
                              decoration: task.isCompleted
                                  ? TextDecoration.lineThrough
                                  : null,
                              color: task.isCompleted
                                  ? muted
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
                                    fontWeight: FontWeight.w700,
                                    color: checkColor,
                                  ),
                                ),
                              if ((showDateBadge || isOverdue) &&
                                  dateText != null)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.calendar_today_rounded,
                                      size: 11.5,
                                      color: isOverdue ? ArcColors.coral : muted,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      dateText,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: isOverdue
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                        color: isOverdue ? ArcColors.coral : muted,
                                      ),
                                    ),
                                  ],
                                ),
                              if (task.formattedTime != null)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.schedule_rounded,
                                        size: 12.5, color: muted),
                                    const SizedBox(width: 3),
                                    Text(
                                      task.formattedTime!,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(fontSize: 12),
                                    ),
                                  ],
                                ),
                              if (task.recurrence != TaskRecurrence.none)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.repeat_rounded,
                                        size: 12.5, color: primary),
                                    const SizedBox(width: 3),
                                    Text(
                                      task.recurrenceLabel,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: primary,
                                      ),
                                    ),
                                  ],
                                ),
                              if (task.subtasks.isNotEmpty)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.checklist_rounded,
                                        size: 13, color: muted),
                                    const SizedBox(width: 3),
                                    Text(
                                      '${task.completedSubtasksCount}/${task.subtasks.length}',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(fontSize: 12),
                                    ),
                                  ],
                                ),
                              if (task.voiceNotes.isNotEmpty)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.mic_none_rounded,
                                        size: 13, color: primary),
                                    const SizedBox(width: 2),
                                    Text(
                                      '${task.voiceNotes.length}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: primary,
                                      ),
                                    ),
                                  ],
                                ),
                              Text(
                                '#$projLabel',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: muted,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Subtle star toggle for Daily Highlights (accessible target)
                  if (!task.isCompleted && task.isHighlight)
                    Padding(
                      padding: const EdgeInsets.only(top: 10, left: 6),
                      child: Icon(
                        Icons.star_rounded,
                        size: 16,
                        color: primary,
                      ),
                    ),
                ],
              ),
              if (task.attachments.isNotEmpty) ...[
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(left: 44),
                  child: AttachmentChips(attachments: task.attachments),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
