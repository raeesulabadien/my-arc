import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../models/attachment_item.dart';
import '../models/calendar_event.dart';
import '../models/task_item.dart';
import '../services/file_upload_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'attachment_chips.dart';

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
  late String _project;
  late List<AttachmentItem> _attachments;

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
    _attachments = List<AttachmentItem>.from(
      _isEvent ? widget.event!.attachments : widget.task!.attachments,
    );
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _notesCtrl.dispose();
    _locationCtrl.dispose();
    super.dispose();
  }

  Future<void> _uploadFile() async {
    final picked = await FileUploadService.pickFile();
    if (picked != null && mounted) {
      setState(() => _attachments.add(picked));
    }
  }

  Future<void> _addLinkDialog() async {
    final labelCtrl = TextEditingController();
    final uriCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Link'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: uriCtrl,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'https://...'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: labelCtrl,
              decoration: const InputDecoration(hintText: 'Name (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
        ],
      ),
    );

    if (confirmed == true && uriCtrl.text.trim().isNotEmpty) {
      final raw = uriCtrl.text.trim();
      final host = (Uri.tryParse(raw)?.host ?? '').replaceFirst('www.', '');
      setState(() {
        _attachments.add(
          AttachmentItem(
            id: _uuid.v4(),
            label: labelCtrl.text.trim().isNotEmpty
                ? labelCtrl.text.trim()
                : (host.isNotEmpty ? host : 'Link'),
            uri: raw,
            type: AttachmentType.link,
          ),
        );
      });
    }
  }

  Future<void> _save() async {
    final state = context.read<AppState>();
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;

    if (_isEvent) {
      await state.updateEvent(
        widget.event!.copyWith(
          title: title,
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
          project: _project,
          attachments: _attachments,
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

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Container(
            margin: const EdgeInsets.all(14),
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: theme.colorScheme.outline),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        _isEvent ? 'EVENT' : 'TASK',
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
                  if (_isEvent) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.schedule_rounded, size: 14, color: ArcColors.sky),
                        const SizedBox(width: 6),
                        Text(widget.event!.formattedTimeRange, style: theme.textTheme.bodySmall),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _locationCtrl,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.place_outlined, size: 18),
                        hintText: 'Location / Room',
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: _notesCtrl,
                    maxLines: 3,
                    minLines: 2,
                    decoration: const InputDecoration(hintText: 'Notes...'),
                  ),
                  const SizedBox(height: 14),
                  Text('PROJECT', style: theme.textTheme.labelMedium),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: state.projects.map((proj) {
                      final selected = _project == proj.id;
                      return InkWell(
                        onTap: () => setState(() => _project = proj.id),
                        borderRadius: BorderRadius.circular(8),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 130),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: selected ? proj.color.withValues(alpha: 0.16) : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: selected ? proj.color : theme.colorScheme.outline,
                            ),
                          ),
                          child: Text(
                            proj.name,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: selected ? proj.color : theme.textTheme.bodySmall?.color,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Text('ATTACHMENTS', style: theme.textTheme.labelMedium),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: _addLinkDialog,
                        icon: const Icon(Icons.link_rounded, size: 16),
                        label: const Text('Link'),
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                      ),
                      TextButton.icon(
                        onPressed: _uploadFile,
                        icon: const Icon(Icons.upload_file_rounded, size: 16),
                        label: const Text('Upload File'),
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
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
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _save,
                      style: FilledButton.styleFrom(
                        backgroundColor: theme.colorScheme.onSurface,
                        foregroundColor: theme.colorScheme.surface,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                      ),
                      child: const Text('Save', style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
