import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/calendar_event.dart';
import '../models/task_item.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'attachment_chips.dart';
import 'item_detail_sheet.dart';

/// Clean Calendar Event row designed to sit seamlessly inside an ArcSectionCard.
class EventCard extends StatelessWidget {
  final CalendarEvent event;

  const EventCard({super.key, required this.event});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    final accent = state.projectColor(event.project);
    final projLabel = state.projectLabel(event.project);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => showEventDetailSheet(context, event),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 3.5,
                height: 40,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(event.title, style: theme.textTheme.titleMedium),
                        ),
                        Text(
                          projLabel,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: accent,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.schedule_rounded,
                                size: 12.5, color: theme.textTheme.bodySmall?.color),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                event.formattedTimeRange,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                        if (event.location.isNotEmpty)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.place_outlined,
                                  size: 12.5, color: ArcColors.teal),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  event.location,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: ArcColors.teal,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        if (event.recurrence != TaskRecurrence.none)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.repeat_rounded,
                                  size: 11.5, color: ArcColors.emerald),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  event.recurrence.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall
                                      ?.copyWith(color: ArcColors.emerald),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                    if (event.notes.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        event.notes,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                    if (event.attachments.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      AttachmentChips(attachments: event.attachments),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
