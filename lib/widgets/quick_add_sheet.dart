import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/attachment_item.dart';
import '../models/task_item.dart';
import '../services/file_upload_service.dart';
import '../services/nlp_parser.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'attachment_chips.dart';

/// Instant, zero-lag Todoist-style Quick-Add sheet for both Tasks and Calendar Events.
Future<void> showQuickAddSheet(
  BuildContext context, {
  DateTime? defaultDate,
  bool startAsEvent = false,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _QuickAddContent(
      defaultDate: defaultDate,
      startAsEvent: startAsEvent,
    ),
  );
}

class _QuickAddContent extends StatefulWidget {
  final DateTime? defaultDate;
  final bool startAsEvent;

  const _QuickAddContent({
    this.defaultDate,
    this.startAsEvent = false,
  });

  @override
  State<_QuickAddContent> createState() => _QuickAddContentState();
}

class _QuickAddContentState extends State<_QuickAddContent> {
  final _controller = TextEditingController();
  late bool _isEventMode;
  bool _userPinnedMode = false;
  late ParsedTaskInput _parsed;
  final List<AttachmentItem> _extraAttachments = [];

  @override
  void initState() {
    super.initState();
    _isEventMode = widget.startAsEvent;
    _parsed = ParsedTaskInput(cleanTitle: '', dueDate: widget.defaultDate);
    _controller.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    final p = NlpTaskParser.parse(_controller.text);
    setState(() {
      _parsed = ParsedTaskInput(
        cleanTitle: p.cleanTitle,
        dueDate: p.dueDate ?? widget.defaultDate,
        dueTimeMinutes: p.dueTimeMinutes,
        endTimeMinutes: p.endTimeMinutes,
        location: p.location,
        recurrence: p.recurrence,
        project: p.project,
        isHighlight: p.isHighlight,
        extractedLinks: p.extractedLinks,
        suggestsEvent: p.suggestsEvent,
      );
      if (!_userPinnedMode && p.suggestsEvent) {
        _isEventMode = true;
      }
    });
  }

  void _appendToken(String token) {
    final current = _controller.text.trim();
    final updated = current.isEmpty ? '$token ' : '$current $token ';
    _controller.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: updated.length),
    );
  }

  Future<void> _attachFilePrompt() async {
    final picked = await FileUploadService.pickFile();
    if (picked != null && mounted) {
      setState(() => _extraAttachments.add(picked));
    }
  }

  Future<void> _submit() async {
    if (_controller.text.trim().isEmpty) return;
    final state = context.read<AppState>();
    if (_isEventMode) {
      await state.addEventFromParsed(_parsed, extraAttachments: _extraAttachments);
    } else {
      await state.addTaskFromParsed(_parsed, extraAttachments: _extraAttachments);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final allAttachments = [..._parsed.extractedLinks, ..._extraAttachments];

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Container(
            margin: const EdgeInsets.all(14),
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: theme.colorScheme.outline),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.32),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _ModeTogglePill(
                      label: 'Task',
                      icon: Icons.check_circle_outline_rounded,
                      selected: !_isEventMode,
                      onTap: () => setState(() {
                        _isEventMode = false;
                        _userPinnedMode = true;
                      }),
                    ),
                    const SizedBox(width: 6),
                    _ModeTogglePill(
                      label: 'Calendar Event',
                      icon: Icons.event_rounded,
                      selected: _isEventMode,
                      onTap: () => setState(() {
                        _isEventMode = true;
                        _userPinnedMode = true;
                      }),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: _attachFilePrompt,
                      tooltip: 'Upload File (PDF / PSD / Doc)',
                      icon: const Icon(Icons.upload_file_rounded, size: 19),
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
                const SizedBox(height: 12),
                TextField(
                  controller: _controller,
                  autofocus: true,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  style: theme.textTheme.titleMedium?.copyWith(fontSize: 16.5),
                  decoration: InputDecoration(
                    hintText: _isEventMode ? 'Add your event...' : 'Add your task...',
                    hintStyle: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w400,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.34),
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const SizedBox(height: 10),
                AnimatedSize(
                  duration: const Duration(milliseconds: 140),
                  curve: Curves.easeOutCubic,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (_parsed.dueDate != null)
                        _ParsedPill(
                          icon: Icons.calendar_today_rounded,
                          label: _formatDate(_parsed.dueDate!),
                          color: ArcColors.sky,
                        ),
                      if (_parsed.dueTimeMinutes != null)
                        _ParsedPill(
                          icon: Icons.schedule_rounded,
                          label: _parsed.endTimeMinutes != null
                              ? '${_formatMinutes(_parsed.dueTimeMinutes!)} – ${_formatMinutes(_parsed.endTimeMinutes!)}'
                              : _formatMinutes(_parsed.dueTimeMinutes!),
                          color: ArcColors.amber,
                        ),
                      if (_parsed.location.isNotEmpty)
                        _ParsedPill(
                          icon: Icons.place_outlined,
                          label: _parsed.location,
                          color: ArcColors.teal,
                        ),
                      if (_parsed.recurrence != TaskRecurrence.none)
                        _ParsedPill(
                          icon: Icons.repeat_rounded,
                          label: _parsed.recurrence.name,
                          color: ArcColors.emerald,
                        ),
                      if (_parsed.isHighlight && !_isEventMode)
                        const _ParsedPill(
                          icon: Icons.star_rounded,
                          label: 'Highlight',
                          color: ArcColors.amber,
                        ),
                      _ParsedPill(
                        icon: Icons.circle,
                        label: '#${state.projectLabel(_parsed.project)}',
                        color: state.projectColor(_parsed.project),
                      ),
                    ],
                  ),
                ),
                if (allAttachments.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  AttachmentChips(
                    attachments: allAttachments,
                    onRemove: (id) => setState(
                      () => _extraAttachments.removeWhere((a) => a.id == id),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                const Divider(),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            if (_isEventMode)
                              _QuickTokenChip(
                                  label: '@Room', onTap: () => _appendToken('@Classroom 3')),
                            _QuickTokenChip(label: 'today', onTap: () => _appendToken('today')),
                            _QuickTokenChip(label: 'tomorrow', onTap: () => _appendToken('tomorrow')),
                            _QuickTokenChip(label: 'weekly', onTap: () => _appendToken('weekly')),
                            if (!_isEventMode)
                              _QuickTokenChip(label: '★ Highlight', onTap: () => _appendToken('!')),
                            for (final proj in state.projects)
                              _QuickTokenChip(
                                label: '#${proj.name}',
                                onTap: () => _appendToken('#${proj.id}'),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      onPressed: _controller.text.trim().isEmpty ? null : _submit,
                      icon: const Icon(Icons.arrow_upward_rounded, size: 17),
                      label: Text(_isEventMode ? 'Save Event' : 'Add'),
                      style: FilledButton.styleFrom(
                        backgroundColor: theme.colorScheme.onSurface,
                        foregroundColor: theme.colorScheme.surface,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = DateTime(date.year, date.month, date.day);
    if (d == today) return 'Today';
    if (d == today.add(const Duration(days: 1))) return 'Tomorrow';
    return DateFormat('EEE, MMM d').format(d);
  }

  String _formatMinutes(int mins) {
    final h24 = (mins ~/ 60) % 24;
    final m = mins % 60;
    final period = h24 >= 12 ? 'PM' : 'AM';
    final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
    return '$h12:${m.toString().padLeft(2, '0')} $period';
  }
}

class _ModeTogglePill extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ModeTogglePill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 130),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? theme.colorScheme.onSurface.withValues(alpha: 0.10) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected
                ? theme.colorScheme.onSurface.withValues(alpha: 0.35)
                : theme.colorScheme.outline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: theme.colorScheme.onSurface),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ParsedPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _ParsedPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: color),
          ),
        ],
      ),
    );
  }
}

class _QuickTokenChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _QuickTokenChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(7),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: theme.colorScheme.outline),
          ),
          child: Text(label, style: theme.textTheme.bodySmall),
        ),
      ),
    );
  }
}
