import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'item_detail_sheet.dart';

/// Opens the full-app Spotlight / Command-Palette search across Tasks, Notes & Clips,
/// Calendar Events, and Habits — strictly excluding the encrypted private Journal.
Future<void> showGlobalSearchSheet(
  BuildContext context, {
  void Function(String noteId)? onOpenNote,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _GlobalSearchSheet(onOpenNote: onOpenNote),
  );
}

class _GlobalSearchSheet extends StatefulWidget {
  final void Function(String noteId)? onOpenNote;

  const _GlobalSearchSheet({this.onOpenNote});

  @override
  State<_GlobalSearchSheet> createState() => _GlobalSearchSheetState();
}

class _GlobalSearchSheetState extends State<_GlobalSearchSheet> {
  final _ctrl = TextEditingController();
  GlobalSearchKind? _filterKind;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  IconData _iconFor(GlobalSearchKind kind) {
    return switch (kind) {
      GlobalSearchKind.task => Icons.check_circle_outline_rounded,
      GlobalSearchKind.note => Icons.sticky_note_2_outlined,
      GlobalSearchKind.event => Icons.event_rounded,
      GlobalSearchKind.habit => Icons.auto_graph_rounded,
    };
  }

  void _handleTap(BuildContext context, AppState state, GlobalSearchHit hit) {
    Navigator.of(context).pop();
    switch (hit.kind) {
      case GlobalSearchKind.task:
        state.setDestination(
          hit.task?.dueDate == null ? AppDestination.tasks : AppDestination.today,
        );
        if (hit.task != null) {
          showTaskDetailSheet(context, hit.task!);
        }
        break;
      case GlobalSearchKind.note:
        state.setDestination(AppDestination.notes);
        if (widget.onOpenNote != null) {
          widget.onOpenNote!(hit.id);
        }
        break;
      case GlobalSearchKind.event:
        state.setDestination(AppDestination.calendar);
        if (hit.event != null) {
          showEventDetailSheet(context, hit.event!);
        }
        break;
      case GlobalSearchKind.habit:
        state.setDestination(AppDestination.habits);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final query = _ctrl.text.trim();
    final allHits = state.searchEverywhere(query);
    final filtered = _filterKind == null
        ? allHits
        : allHits.where((h) => h.kind == _filterKind).toList();

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700, maxHeight: 580),
          child: Container(
            margin: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: theme.colorScheme.outline),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.34),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 14, 10),
                  child: Row(
                    children: [
                      const Icon(Icons.search_rounded, color: ArcColors.brandSky, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _ctrl,
                          autofocus: true,
                          onChanged: (_) => setState(() {}),
                          style: theme.textTheme.titleMedium,
                          decoration: const InputDecoration(
                            hintText: 'Search tasks, notes, web clips, events & habits...',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      if (query.isNotEmpty)
                        IconButton(
                          onPressed: () => setState(() => _ctrl.clear()),
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          visualDensity: VisualDensity.compact,
                        ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded, size: 20),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _FilterChip(
                          label: 'All',
                          selected: _filterKind == null,
                          onTap: () => setState(() => _filterKind = null),
                        ),
                        _FilterChip(
                          label: 'Tasks',
                          selected: _filterKind == GlobalSearchKind.task,
                          onTap: () => setState(() => _filterKind = GlobalSearchKind.task),
                        ),
                        _FilterChip(
                          label: 'Notes & Clips',
                          selected: _filterKind == GlobalSearchKind.note,
                          onTap: () => setState(() => _filterKind = GlobalSearchKind.note),
                        ),
                        _FilterChip(
                          label: 'Events',
                          selected: _filterKind == GlobalSearchKind.event,
                          onTap: () => setState(() => _filterKind = GlobalSearchKind.event),
                        ),
                        _FilterChip(
                          label: 'Habits',
                          selected: _filterKind == GlobalSearchKind.habit,
                          onTap: () => setState(() => _filterKind = GlobalSearchKind.habit),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const Divider(height: 1),
                Flexible(
                  child: query.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.travel_explore_rounded,
                                size: 32,
                                color: ArcColors.brandSky.withValues(alpha: 0.75),
                              ),
                              const SizedBox(height: 10),
                              Text('Instant Search', style: theme.textTheme.titleMedium),
                              const SizedBox(height: 4),
                              Text(
                                'Find any task, note, web clip, #tag, attachment, or calendar event.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        )
                      : filtered.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
                              child: Text(
                                'No matches for "$query"',
                                style: theme.textTheme.bodyMedium,
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) => const Divider(height: 1),
                              itemBuilder: (ctx, i) {
                                final hit = filtered[i];
                                return ListTile(
                                  leading: Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: hit.accent.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(_iconFor(hit.kind), size: 18, color: hit.accent),
                                  ),
                                  title: Text(
                                    hit.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  subtitle: Text(
                                    hit.subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                  trailing: const Icon(Icons.north_east_rounded, size: 16),
                                  onTap: () => _handleTap(context, state, hit),
                                );
                              },
                            ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.lock_outline_rounded, size: 13, color: ArcColors.violet),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Private Encrypted Journal is isolated and never indexed here',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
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
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: selected
                ? ArcColors.brandSky.withValues(alpha: 0.16)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: selected
                  ? ArcColors.brandSky.withValues(alpha: 0.6)
                  : theme.colorScheme.outline,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? ArcColors.brandSky : theme.textTheme.bodySmall?.color,
            ),
          ),
        ),
      ),
    );
  }
}
