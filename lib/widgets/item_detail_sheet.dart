import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../models/attachment_item.dart';
import '../models/calendar_event.dart';
import '../models/focus_session.dart';
import '../models/journal_models.dart';
import '../models/task_item.dart';
import '../services/file_upload_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'arc_toast.dart';
import 'attachment_chips.dart';
import 'voice_notes_bar.dart';

Future<void> showTaskDetailSheet(BuildContext context, TaskItem task) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ItemDetailContent(task: task),
  );
}

Future<void> showEventDetailSheet(BuildContext context, CalendarEvent event) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ItemDetailContent(event: event),
  );
}

class _ItemDetailContent extends StatefulWidget {
  final TaskItem? task;
  final CalendarEvent? event;

  const _ItemDetailContent({this.task, this.event});

  @override
  State<_ItemDetailContent> createState() => _ItemDetailContentState();
}

class _ItemDetailContentState extends State<_ItemDetailContent> {
  final _uuid = const Uuid();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _notesCtrl;
  late final TextEditingController _locationCtrl;
  final _subtaskCtrl = TextEditingController();

  late String _project;
  late int _priority;
  DateTime? _dueDate;
  int? _dueTimeMinutes;
  late TaskRecurrence _recurrence;
  late List<SubTaskItem> _subtasks;
  late List<AttachmentItem> _attachments;
  late List<JournalVoiceNote> _voiceNotes;

  bool get _isEvent => widget.event != null;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(
      text: _isEvent ? widget.event!.title : widget.task!.title,
    );
    _notesCtrl = TextEditingController(
      text: _isEvent ? widget.event!.notes : widget.task!.notes,
    );
    _locationCtrl = TextEditingController(
      text: _isEvent ? widget.event!.location : '',
    );
    _project = _isEvent ? widget.event!.project : widget.task!.project;
    _priority = _isEvent ? 4 : widget.task!.priority;
    _dueDate = _isEvent ? widget.event!.date : widget.task!.dueDate;
    _dueTimeMinutes = _isEvent ? widget.event!.startTimeMinutes : widget.task!.dueTimeMinutes;
    _recurrence = _isEvent ? widget.event!.recurrence : widget.task!.recurrence;
    _subtasks = _isEvent ? [] : List<SubTaskItem>.from(widget.task!.subtasks);
    _attachments = List<AttachmentItem>.from(
      _isEvent ? widget.event!.attachments : widget.task!.attachments,
    );
    _voiceNotes = _isEvent
        ? []
        : List<JournalVoiceNote>.from(widget.task!.voiceNotes);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _notesCtrl.dispose();
    _locationCtrl.dispose();
    _subtaskCtrl.dispose();
    super.dispose();
  }

  Future<void> _uploadFile() async {
    final picked = await FileUploadService.pickFile(context: context);
    if (picked != null && mounted) {
      setState(() => _attachments.add(picked));
    }
  }

  Future<void> _addLinkDialog() async {
    final link = await FileUploadService.promptForUrl(context);
    if (link != null && mounted) {
      setState(() => _attachments.add(link));
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (picked != null && mounted) {
      setState(() => _dueDate = DateTime(picked.year, picked.month, picked.day));
    }
  }

  Future<void> _pickTime() async {
    final initial = _dueTimeMinutes != null
        ? TimeOfDay(hour: _dueTimeMinutes! ~/ 60, minute: _dueTimeMinutes! % 60)
        : const TimeOfDay(hour: 9, minute: 0);
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked != null && mounted) {
      setState(() => _dueTimeMinutes = picked.hour * 60 + picked.minute);
    }
  }

  void _addSubtask() {
    final text = _subtaskCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _subtasks.add(SubTaskItem(id: _uuid.v4(), title: text));
      _subtaskCtrl.clear();
    });
  }

  String _fmtTime(int mins) {
    final h24 = (mins ~/ 60) % 24;
    final m = mins % 60;
    final period = h24 >= 12 ? 'PM' : 'AM';
    final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
    return '$h12:${m.toString().padLeft(2, '0')} $period';
  }

  Future<void> _save() async {
    final state = context.read<AppState>();
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;

    if (_isEvent) {
      final start = _dueTimeMinutes ?? widget.event!.startTimeMinutes;
      final duration = (widget.event!.endTimeMinutes - widget.event!.startTimeMinutes).clamp(15, 720);
      await state.updateEvent(
        widget.event!.copyWith(
          title: title,
          date: _dueDate ?? widget.event!.date,
          startTimeMinutes: start,
          endTimeMinutes: start + duration,
          recurrence: _recurrence,
          location: _locationCtrl.text.trim(),
          notes: _notesCtrl.text.trim(),
          project: _project,
          attachments: _attachments,
        ),
      );
    } else {
      await state.updateTask(
        widget.task!.copyWith(
          title: title,
          notes: _notesCtrl.text.trim(),
          dueDate: _dueDate,
          clearDueDate: _dueDate == null,
          dueTimeMinutes: _dueTimeMinutes,
          clearDueTime: _dueTimeMinutes == null,
          recurrence: _recurrence,
          project: _project,
          priority: _priority,
          subtasks: _subtasks,
          attachments: _attachments,
          voiceNotes: _voiceNotes,
        ),
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final state = context.read<AppState>();
    if (_isEvent) {
      await state.deleteEvent(widget.event!.id);
    } else {
      await state.deleteTask(widget.task!.id);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    final maxSheetHeight =
        (MediaQuery.sizeOf(context).height - bottomInset - 36).clamp(320.0, 680.0);

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 680, maxHeight: maxSheetHeight),
          child: Container(
            margin: const EdgeInsets.all(14),
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 18),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: theme.colorScheme.outline),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      _isEvent ? 'CALENDAR EVENT' : 'TASK DETAILS',
                      style: theme.textTheme.labelMedium,
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: _delete,
                      tooltip: 'Delete',
                      icon: const Icon(Icons.delete_outline_rounded,
                          size: 19, color: ArcColors.coral),
                      visualDensity: VisualDensity.compact,
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      tooltip: 'Close',
                      icon: const Icon(Icons.close_rounded, size: 19),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                  TextField(
                    controller: _titleCtrl,
                    style: theme.textTheme.titleLarge,
                    decoration: const InputDecoration(
                      hintText: 'Title',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Date, Time & Recurrence Quick Bar
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.calendar_today_rounded, size: 15, color: ArcColors.sky),
                        label: Text(
                          _dueDate != null
                              ? DateFormat('EEE, MMM d').format(_dueDate!)
                              : 'Set Date',
                        ),
                        onPressed: _pickDate,
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.schedule_rounded, size: 15, color: ArcColors.amber),
                        label: Text(
                          _dueTimeMinutes != null ? _fmtTime(_dueTimeMinutes!) : 'Set Time',
                        ),
                        onPressed: _pickTime,
                      ),
                      if (!_isEvent && _dueDate != null)
                        ActionChip(
                          avatar: const Icon(Icons.inbox_outlined, size: 15),
                          label: const Text('Move to Inbox'),
                          onPressed: () => setState(() {
                            _dueDate = null;
                            _dueTimeMinutes = null;
                          }),
                        ),
                      if (!_isEvent && _dueTimeMinutes != null)
                        ActionChip(
                          label: const Text('Clear Time'),
                          onPressed: () => setState(() => _dueTimeMinutes = null),
                        ),
                      PopupMenuButton<TaskRecurrence>(
                        initialValue: _recurrence,
                        onSelected: (r) => setState(() => _recurrence = r),
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: TaskRecurrence.none, child: Text('Does not repeat')),
                          PopupMenuItem(value: TaskRecurrence.daily, child: Text('Every day')),
                          PopupMenuItem(value: TaskRecurrence.weekdays, child: Text('Weekdays')),
                          PopupMenuItem(value: TaskRecurrence.weekly, child: Text('Weekly')),
                          PopupMenuItem(value: TaskRecurrence.monthly, child: Text('Monthly')),
                        ],
                        child: Chip(
                          avatar: const Icon(Icons.repeat_rounded, size: 15, color: ArcColors.emerald),
                          label: Text(_recurrence == TaskRecurrence.none ? 'Repeat' : _recurrence.name),
                        ),
                      ),
                      if (!_isEvent && !widget.task!.isCompleted)
                        ActionChip(
                          avatar: const Icon(Icons.bolt_rounded, size: 15, color: ArcColors.amber),
                          label: const Text('Start 5m Focus'),
                          onPressed: () {
                            Navigator.of(context).pop();
                            state.startFocusTimer(
                              task: widget.task!,
                              mode: FocusMode.fiveMin,
                            );
                          },
                        ),
                    ],
                  ),

                  // Clear occurrence vs. series control for recurring tasks
                  if (!_isEvent && _recurrence != TaskRecurrence.none) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: ArcColors.emerald.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: ArcColors.emerald.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Text(
                            'Repeating series · Saving updates future repeats',
                            style: theme.textTheme.bodySmall,
                          ),
                          TextButton(
                            onPressed: () async {
                              final next = await state.skipRecurringOccurrence(widget.task!.id);
                              if (context.mounted) {
                                Navigator.of(context).pop();
                                if (next != null) {
                                  ArcToast.show(
                                    context,
                                    'Skipped to ${DateFormat('EEE, MMM d').format(next)}',
                                    icon: Icons.skip_next_rounded,
                                  );
                                }
                              }
                            },
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            child: const Text('Skip Occurrence'),
                          ),
                        ],
                      ),
                    ),
                  ],

                  if (!_isEvent) ...[
                    const SizedBox(height: 14),
                    Text('PRIORITY', style: theme.textTheme.labelMedium),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final p in const [
                          (1, 'P1 Urgent', ArcColors.coral),
                          (2, 'P2 High', ArcColors.amber),
                          (3, 'P3 Medium', ArcColors.sky),
                          (4, 'P4 Normal', ArcColors.teal),
                        ])
                          InkWell(
                            onTap: () => setState(() => _priority = p.$1),
                            borderRadius: BorderRadius.circular(9),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: _priority == p.$1
                                    ? p.$3.withValues(alpha: 0.16)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(
                                  color: _priority == p.$1 ? p.$3 : theme.colorScheme.outline,
                                ),
                              ),
                              child: Text(
                                p.$2,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: _priority == p.$1
                                      ? p.$3
                                      : theme.textTheme.bodySmall?.color,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],

                  if (_isEvent) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _locationCtrl,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.place_outlined, size: 18),
                        hintText: 'Location / Room / Meeting URL',
                      ),
                    ),
                  ],

                  const SizedBox(height: 12),
                  TextField(
                    controller: _notesCtrl,
                    maxLines: 3,
                    minLines: 2,
                    decoration: const InputDecoration(hintText: 'Notes or details...'),
                  ),

                  if (!_isEvent) ...[
                    const SizedBox(height: 16),
                    Text('SUBTASKS / STEPS', style: theme.textTheme.labelMedium),
                    const SizedBox(height: 8),
                    for (var i = 0; i < _subtasks.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            Checkbox(
                              value: _subtasks[i].isDone,
                              visualDensity: VisualDensity.compact,
                              onChanged: (v) => setState(() {
                                _subtasks[i] = _subtasks[i].copyWith(isDone: v ?? false);
                              }),
                            ),
                            Expanded(
                              child: Text(
                                _subtasks[i].title,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  decoration: _subtasks[i].isDone
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () => setState(() => _subtasks.removeAt(i)),
                              icon: const Icon(Icons.close_rounded, size: 16),
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _subtaskCtrl,
                            onSubmitted: (_) => _addSubtask(),
                            decoration: const InputDecoration(
                              hintText: 'Add a checklist step...',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.outlined(
                          onPressed: _addSubtask,
                          icon: const Icon(Icons.add_rounded, size: 18),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 14),
                  Text('PROJECT WORKSPACE', style: theme.textTheme.labelMedium),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: state.projects.map((proj) {
                      final selected = _project == proj.id;
                      return InkWell(
                        onTap: () => setState(() => _project = proj.id),
                        borderRadius: BorderRadius.circular(9),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 130),
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                          decoration: BoxDecoration(
                            color: selected ? proj.color.withValues(alpha: 0.16) : Colors.transparent,
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color: selected ? proj.color : theme.colorScheme.outline,
                            ),
                          ),
                          child: Text(
                            proj.name,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: selected ? proj.color : theme.textTheme.bodySmall?.color,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),

                  if (!_isEvent) ...[
                    const SizedBox(height: 16),
                    Text('VOICE MEMOS', style: theme.textTheme.labelMedium),
                    const SizedBox(height: 8),
                    VoiceNotesBar(
                      voiceNotes: _voiceNotes,
                      onChanged: (list) => setState(() => _voiceNotes = list),
                    ),
                  ],

                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text('LINKS & DOCUMENTS', style: theme.textTheme.labelMedium),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton.icon(
                            onPressed: _addLinkDialog,
                            icon: const Icon(Icons.link_rounded, size: 16),
                            label: const Text('Web URL'),
                            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                          ),
                          TextButton.icon(
                            onPressed: _uploadFile,
                            icon: const Icon(Icons.upload_file_rounded, size: 16),
                            label: const Text('Document'),
                            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (_attachments.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    AttachmentChips(
                      attachments: _attachments,
                      onRemove: (id) => setState(
                        () => _attachments.removeWhere((a) => a.id == id),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Divider(height: 1, color: theme.colorScheme.outline),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _save,
                    child: const Text('Save Changes'),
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
