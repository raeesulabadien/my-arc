import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/focus_session.dart';
import '../models/task_item.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'attachment_chips.dart';
import 'item_detail_sheet.dart';

/// Clean Things 3 / Linear task row designed to sit seamlessly inside an ArcSectionCard.
class TaskTile extends StatelessWidget {
  final TaskItem task;
  final bool emphasizeHighlight;

  const TaskTile({
    super.key,
    required this.task,
    this.emphasizeHighlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    final projColor = state.projectColor(task.project);
    final projLabel = state.projectLabel(task.project);

    return Dismissible(
      key: ValueKey(task.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: ArcColors.coral.withValues(alpha: 0.14),
        child: const Icon(Icons.delete_outline_rounded, color: ArcColors.coral),
      ),
      onDismissed: (_) => state.deleteTask(task.id),
      child: Material(
        color: emphasizeHighlight
            ? ArcColors.amber.withValues(alpha: theme.brightness == Brightness.dark ? 0.045 : 0.04)
            : Colors.transparent,
        child: InkWell(
          onTap: () => showTaskDetailSheet(context, task),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Tactile checkbox
                    InkWell(
                      onTap: () => state.toggleTaskCompletion(task.id),
                      borderRadius: BorderRadius.circular(7),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: task.isCompleted ? projColor : Colors.transparent,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: task.isCompleted ? projColor : projColor.withValues(alpha: 0.7),
                            width: 1.7,
                          ),
                        ),
                        child: task.isCompleted
                            ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
                            : null,
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Title & subtle metadata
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
                          const SizedBox(height: 3),
                          Wrap(
                            spacing: 10,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (task.formattedTime != null)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.schedule_rounded,
                                        size: 11.5, color: theme.textTheme.bodySmall?.color),
                                    const SizedBox(width: 3),
                                    Text(task.formattedTime!, style: theme.textTheme.bodySmall),
                                  ],
                                ),
                              if (task.recurrence != TaskRecurrence.none)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.repeat_rounded,
                                        size: 11.5, color: ArcColors.emerald),
                                    const SizedBox(width: 3),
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
                                    width: 6.5,
                                    height: 6.5,
                                    decoration: BoxDecoration(
                                      color: projColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(projLabel, style: theme.textTheme.bodySmall),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    if (!task.isCompleted) ...[
                      Tooltip(
                        message: 'Just 5 minutes — start momentum timer',
                        child: InkWell(
                          onTap: () => state.startFocusTimer(
                            task: task,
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
                      const SizedBox(width: 2),
                      IconButton(
                        onPressed: () => state.toggleHighlight(task.id),
                        iconSize: 17,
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
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.only(left: 32),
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
