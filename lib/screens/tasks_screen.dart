import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/project_tag.dart';
import '../models/task_item.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/page_container.dart';
import '../widgets/quick_add_sheet.dart';
import '../widgets/task_tile.dart';

/// Dedicated Tasks hub making Inbox, Upcoming, All Tasks, and Projects clearly discoverable.
class TasksScreen extends StatelessWidget {
  const TasksScreen({super.key});

  String _projectDescription(String projectId, String projectName) {
    return switch (projectId.toLowerCase()) {
      'personal' => 'Personal goals, daily routines, reading & self-care',
      'study' => 'Classes, labs, lecture notes, assignments & exam prep',
      'work' => 'Deliverables, projects, meetings & deep work blocks',
      'home' => 'Household tasks, groceries, maintenance & errands',
      'social' => 'Family, friends, check-ins & community events',
      'deen' => 'Quran, Salah, Islamic study & spiritual reflection',
      _ => 'Tasks, events & notes for $projectName',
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
    final scope = state.tasksHubScope;
    final inbox = state.inboxTasks;
    final upcoming = state.upcomingTasks;
    final selectedProject = state.selectedProjectFilter;

    return ArcPageScroll(
      children: [
        // Header
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tasks', style: theme.textTheme.headlineMedium),
                  const SizedBox(height: 3),
                  Text(
                    switch (scope) {
                      TasksHubScope.inbox =>
                        '${inbox.length} unscheduled in Inbox',
                      TasksHubScope.upcoming =>
                        '${upcoming.length} scheduled ahead',
                      TasksHubScope.all =>
                        '${state.activeTasks.where((t) => !t.isCompleted).length} active tasks across all projects',
                      TasksHubScope.projects => selectedProject != null
                          ? '${state.projectLabel(selectedProject)} workspace'
                          : '${state.projects.length} projects & areas',
                    },
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (scope == TasksHubScope.projects && selectedProject == null)
              OutlinedButton.icon(
                onPressed: () => _addProjectDialog(context),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('New Project'),
              ),
          ],
        ),
        const SizedBox(height: 14),

        // Single Clean Scope Strip: Inbox · Upcoming · All · Projects
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: theme.colorScheme.outline.withValues(alpha: 0.7),
              ),
            ),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _TasksScopeTab(
                  label: 'Inbox',
                  count: inbox.length,
                  selected: scope == TasksHubScope.inbox,
                  onTap: () => state.setTasksHubScope(TasksHubScope.inbox),
                ),
                _TasksScopeTab(
                  label: 'Upcoming',
                  count: upcoming.length,
                  selected: scope == TasksHubScope.upcoming,
                  onTap: () => state.setTasksHubScope(TasksHubScope.upcoming),
                ),
                _TasksScopeTab(
                  label: 'All',
                  selected: scope == TasksHubScope.all,
                  onTap: () => state.setTasksHubScope(TasksHubScope.all),
                ),
                _TasksScopeTab(
                  label: 'Projects',
                  selected: scope == TasksHubScope.projects,
                  onTap: () => state.setTasksHubScope(TasksHubScope.projects),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        // Scope Content
        switch (scope) {
          TasksHubScope.inbox => _buildInboxView(context, theme, inbox),
          TasksHubScope.upcoming =>
            _buildUpcomingView(context, theme, upcoming),
          TasksHubScope.all => _buildAllView(context, theme, state),
          TasksHubScope.projects => selectedProject != null
              ? _buildProjectDetail(context, theme, state, selectedProject)
              : _buildProjectsDirectory(context, theme, state),
        },
      ],
    );
  }

  Widget _buildInboxView(
      BuildContext context, ThemeData theme, List<TaskItem> inbox) {
    if (inbox.isEmpty) {
      return _EmptyStateBox(
        icon: Icons.inbox_rounded,
        iconColor: ArcColors.brandSky,
        title: 'Inbox is clear',
        subtitle:
            'Capture tasks without a date here, then schedule or move them to a project when ready.',
        actionLabel: 'Capture to Inbox',
        onAction: () => showQuickAddSheet(context),
      );
    }
    return ArcSectionCard(
      child: Column(
        children: inbox.asMap().entries.map((e) {
          return Column(
            children: [
              if (e.key > 0) const Divider(height: 1),
              TaskTile(task: e.value, showDateBadge: false),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _buildUpcomingView(
      BuildContext context, ThemeData theme, List<TaskItem> upcoming) {
    if (upcoming.isEmpty) {
      return _EmptyStateBox(
        icon: Icons.event_available_rounded,
        iconColor: ArcColors.emerald,
        title: 'Nothing upcoming yet',
        subtitle:
            'Add a date like "tomorrow" or "next monday" in Quick Add to plan ahead.',
        actionLabel: 'Schedule a Task',
        onAction: () => showQuickAddSheet(
          context,
          defaultDate: DateTime.now().add(const Duration(days: 1)),
        ),
      );
    }

    // Group upcoming tasks cleanly by calendar day (Todoist Upcoming style)
    final grouped = <String, List<TaskItem>>{};
    final now = DateTime.now();
    final tomorrow =
        DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    for (final t in upcoming) {
      final d = t.dueDate!;
      final normalized = DateTime(d.year, d.month, d.day);
      final label = normalized == tomorrow
          ? 'Tomorrow · ${DateFormat('EEE, MMM d').format(normalized)}'
          : DateFormat('EEEE, MMM d').format(normalized);
      grouped.putIfAbsent(label, () => []).add(t);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: grouped.entries.map((group) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 2, bottom: 8),
                child: Text(
                  group.key,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ArcSectionCard(
                child: Column(
                  children: group.value.asMap().entries.map((e) {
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
          ),
        );
      }).toList(),
    );
  }

  Widget _buildAllView(
      BuildContext context, ThemeData theme, AppState state) {
    final open =
        state.activeTasks.where((t) => !t.isCompleted).toList()
          ..sort((a, b) {
            final ad = a.dueDate ?? DateTime(2099);
            final bd = b.dueDate ?? DateTime(2099);
            final dc = ad.compareTo(bd);
            if (dc != 0) return dc;
            return a.priority.compareTo(b.priority);
          });

    if (open.isEmpty) {
      return _EmptyStateBox(
        icon: Icons.check_circle_outline_rounded,
        iconColor: ArcColors.emerald,
        title: 'No open tasks',
        subtitle: 'Everything is completed. Capture something new whenever it comes to mind.',
        actionLabel: 'Add Task',
        onAction: () => showQuickAddSheet(context),
      );
    }

    return ArcSectionCard(
      child: Column(
        children: open.asMap().entries.map((e) {
          return Column(
            children: [
              if (e.key > 0) const Divider(height: 1),
              TaskTile(task: e.value, showDateBadge: true),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _buildProjectsDirectory(
      BuildContext context, ThemeData theme, AppState state) {
    return ArcSectionCard(
      child: Column(
        children: state.projects.asMap().entries.map((entry) {
          final proj = entry.value;
          final projTasks = state.activeTasks
              .where((t) => t.project.toLowerCase() == proj.id.toLowerCase())
              .toList();
          final openCount = projTasks.where((t) => !t.isCompleted).length;
          final doneCount = projTasks.where((t) => t.isCompleted).length;
          final notesCount = state.allActiveNotesUnfiltered
              .where((n) => n.project.toLowerCase() == proj.id.toLowerCase())
              .length;

          return Column(
            children: [
              if (entry.key > 0) const Divider(height: 1),
              InkWell(
                onTap: () => state.openProjectWorkspace(proj.id),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 14),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: proj.color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(_projectIcon(proj.id),
                            size: 19, color: proj.color),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              proj.name,
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _projectDescription(proj.id, proj.name),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '$openCount open',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: openCount > 0
                                  ? proj.color
                                  : theme.textTheme.bodySmall?.color,
                            ),
                          ),
                          if (doneCount > 0 || notesCount > 0)
                            Text(
                              '$doneCount done · $notesCount notes',
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(fontSize: 11),
                            ),
                        ],
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 19,
                        color: theme.textTheme.bodySmall?.color
                            ?.withValues(alpha: 0.6),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _buildProjectDetail(
    BuildContext context,
    ThemeData theme,
    AppState state,
    String projectId,
  ) {
    final name = state.projectLabel(projectId);
    final color = state.projectColor(projectId);
    final allProjTasks = state.activeTasks
        .where((t) => t.project.toLowerCase() == projectId.toLowerCase())
        .toList();
    final openTasks = allProjTasks.where((t) => !t.isCompleted).toList()
      ..sort((a, b) => a.priority.compareTo(b.priority));
    final doneCount = allProjTasks.where((t) => t.isCompleted).length;
    final notesCount = state.allActiveNotesUnfiltered
        .where((n) => n.project.toLowerCase() == projectId.toLowerCase())
        .length;
    final progress = allProjTasks.isEmpty
        ? 0.0
        : (doneCount / allProjTasks.length).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Back to Projects Directory
        InkWell(
          onTap: () => state.setProjectFilter(null),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.arrow_back_rounded,
                    size: 16, color: theme.textTheme.bodySmall?.color),
                const SizedBox(width: 6),
                Text('All Projects', style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Dedicated Project Workspace Banner
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Color.alphaBlend(
                color.withValues(alpha: 0.07), theme.colorScheme.surface),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(_projectIcon(projectId), size: 20, color: color),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$name Workspace',
                          style: theme.textTheme.titleLarge,
                        ),
                        Text(
                          _projectDescription(projectId, name),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 4,
                  backgroundColor: color.withValues(alpha: 0.14),
                  valueColor: AlwaysStoppedAnimation(color),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 6,
                children: [
                  Text(
                    '${openTasks.length} open · $doneCount completed · $notesCount notes',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (notesCount > 0)
                        TextButton(
                          onPressed: () =>
                              state.setDestination(AppDestination.notes),
                          style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact),
                          child: Text('View Notes',
                              style: TextStyle(color: color)),
                        ),
                      FilledButton.tonalIcon(
                        onPressed: () => showQuickAddSheet(context,
                            defaultProject: projectId),
                        icon: Icon(Icons.add_rounded, size: 15, color: color),
                        label: Text('Add to $name',
                            style: TextStyle(
                                color: color, fontWeight: FontWeight.w700)),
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
        ),
        const SizedBox(height: 18),

        if (openTasks.isEmpty)
          _EmptyStateBox(
            icon: _projectIcon(projectId),
            iconColor: color,
            title: 'No open tasks in $name',
            subtitle: 'Add a task here to start organizing your $name work.',
            actionLabel: 'Add to $name',
            onAction: () =>
                showQuickAddSheet(context, defaultProject: projectId),
          )
        else
          ArcSectionCard(
            child: Column(
              children: openTasks.asMap().entries.map((e) {
                return Column(
                  children: [
                    if (e.key > 0) const Divider(height: 1),
                    TaskTile(task: e.value, showDateBadge: true),
                  ],
                );
              }).toList(),
            ),
          ),
      ],
    );
  }

  Future<void> _addProjectDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    var selectedColor = ProjectTag.paletteChoices.first;
    try {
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
                  decoration: const InputDecoration(
                      hintText: 'e.g. Fitness, University'),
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
                          border: sel
                              ? Border.all(color: Colors.white, width: 2.5)
                              : null,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel')),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Create')),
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

class _TasksScopeTab extends StatelessWidget {
  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  const _TasksScopeTab({
    required this.label,
    this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.fromLTRB(4, 9, 4, 10),
        margin: const EdgeInsets.only(right: 16),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? ArcColors.brandSky : Colors.transparent,
              width: 2.2,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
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
                  color: selected
                      ? ArcColors.brandSky
                      : theme.textTheme.bodySmall?.color,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmptyStateBox extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onAction;

  const _EmptyStateBox({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
      child: Center(
        child: Column(
          children: [
            Icon(icon, size: 34, color: iconColor.withValues(alpha: 0.8)),
            const SizedBox(height: 12),
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.add_rounded, size: 17),
              label: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
  }
}
