import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/attachment_item.dart';
import '../models/journal_models.dart';
import '../models/task_item.dart';
import '../services/file_upload_service.dart';
import '../services/nlp_parser.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'attachment_chips.dart';
import 'voice_notes_bar.dart';

enum QuickCaptureMode { task, note, event }

/// Instant, zero-lag Quick-Add sheet for Tasks (sensible Inbox default), Notes/Web Clips, and Events.
Future<void> showQuickAddSheet(
  BuildContext context, {
  DateTime? defaultDate,
  int? defaultStartMinutes,
  String? defaultProject,
  bool startAsEvent = false,
  bool startAsNote = false,
}) {
  final mode = startAsNote
      ? QuickCaptureMode.note
      : (startAsEvent ? QuickCaptureMode.event : QuickCaptureMode.task);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _QuickAddContent(
      defaultDate: defaultDate,
      defaultStartMinutes: defaultStartMinutes,
      defaultProject: defaultProject,
      initialMode: mode,
    ),
  );
}

class _QuickAddContent extends StatefulWidget {
  final DateTime? defaultDate;
  final int? defaultStartMinutes;
  final String? defaultProject;
  final QuickCaptureMode initialMode;

  const _QuickAddContent({
    this.defaultDate,
    this.defaultStartMinutes,
    this.defaultProject,
    this.initialMode = QuickCaptureMode.task,
  });

  @override
  State<_QuickAddContent> createState() => _QuickAddContentState();
}

class _QuickAddContentState extends State<_QuickAddContent> {
  final _controller = TextEditingController();
  final _noteBodyCtrl = TextEditingController();
  late QuickCaptureMode _mode;
  bool _userPinnedMode = false;
  late ParsedTaskInput _parsed;
  final List<AttachmentItem> _extraAttachments = [];
  List<JournalVoiceNote> _voiceNotes = [];

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    _parsed = ParsedTaskInput(
      cleanTitle: '',
      dueDate: widget.defaultDate,
      dueTimeMinutes: widget.defaultStartMinutes,
    );
    _controller.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    final state = context.read<AppState>();
    final p = state.parseTaskInput(
      _controller.text,
      defaultProject: widget.defaultProject,
    );
    setState(() {
      _parsed = ParsedTaskInput(
        cleanTitle: p.cleanTitle,
        dueDate: p.dueDate ?? widget.defaultDate,
        dueTimeMinutes: p.dueTimeMinutes ?? widget.defaultStartMinutes,
        endTimeMinutes: p.endTimeMinutes,
        location: p.location,
        recurrence: p.recurrence,
        project: p.project,
        priority: p.priority,
        isHighlight: p.isHighlight,
        projectLearnedFromHistory: p.projectLearnedFromHistory,
        extractedLinks: p.extractedLinks,
        suggestsEvent: p.suggestsEvent,
      );
      if (!_userPinnedMode && _mode != QuickCaptureMode.note && p.suggestsEvent) {
        _mode = QuickCaptureMode.event;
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
    final picked = await FileUploadService.pickFile(context: context);
    if (picked != null && mounted) {
      setState(() => _extraAttachments.add(picked));
    }
  }

  Future<void> _attachUrlPrompt() async {
    final link = await FileUploadService.promptForUrl(context);
    if (link != null && mounted) {
      setState(() => _extraAttachments.add(link));
    }
  }

  Future<void> _submit() async {
    final titleRaw = _controller.text.trim();
    if (titleRaw.isEmpty &&
        _noteBodyCtrl.text.trim().isEmpty &&
        _voiceNotes.isEmpty &&
        _extraAttachments.isEmpty) {
      return;
    }
    final state = context.read<AppState>();
    if (_mode == QuickCaptureMode.note) {
      // Detect pasted URL clip automatically
      final firstLink = _parsed.extractedLinks.firstOrNull ??
          _extraAttachments.where((a) => a.type == AttachmentType.link).firstOrNull;
      final urlMeta = firstLink != null
          ? FileUploadService.parseWebUrl(firstLink.uri)
          : (cleanUrl: '', suggestedTitle: '', domain: '');
      final tags = RegExp(r'#([a-zA-Z0-9_]+)')
          .allMatches('$titleRaw ${_noteBodyCtrl.text}')
          .map((m) => m.group(1)!.toLowerCase())
          .toList();
      if (urlMeta.cleanUrl.isNotEmpty && !tags.contains('clip')) {
        tags.add('clip');
      }
      await state.saveNote(
        title: _parsed.cleanTitle.isNotEmpty && _parsed.cleanTitle != titleRaw
            ? _parsed.cleanTitle
            : (urlMeta.cleanUrl.isNotEmpty && _parsed.cleanTitle.isEmpty
                ? urlMeta.suggestedTitle
                : _parsed.cleanTitle),
        body: _noteBodyCtrl.text.trim(),
        sourceUrl: urlMeta.cleanUrl,
        sourceTitle: urlMeta.suggestedTitle,
        tags: tags,
        project: _parsed.project,
        attachments: _extraAttachments,
        voiceNotes: _voiceNotes,
      );
    } else if (_mode == QuickCaptureMode.event) {
      await state.addEventFromParsed(
        _parsed,
        overrideStartMinutes: _parsed.dueTimeMinutes,
        extraAttachments: _extraAttachments,
      );
    } else {
      await state.addTaskFromParsed(
        _parsed,
        extraAttachments: _extraAttachments,
        voiceNotes: _voiceNotes,
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _controller.dispose();
    _noteBodyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    final primary = theme.colorScheme.primary;
    final muted = theme.textTheme.bodySmall?.color ?? theme.colorScheme.onSurface;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isWide = MediaQuery.sizeOf(context).width >= 680;
    final allAttachments = [..._parsed.extractedLinks, ..._extraAttachments];

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        top: false,
        child: Align(
          alignment: isWide ? Alignment.center : Alignment.bottomCenter,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: isWide ? 640 : double.infinity,
              maxHeight: (MediaQuery.sizeOf(context).height - bottomInset - 32)
                  .clamp(280.0, 560.0),
            ),
            child: Container(
              margin: isWide ? const EdgeInsets.all(16) : EdgeInsets.zero,
              padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: isWide
                    ? BorderRadius.circular(20)
                    : const BorderRadius.vertical(top: Radius.circular(20)),
                border: Border.all(color: theme.colorScheme.outline),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.28),
                    blurRadius: 22,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _ModeTogglePill(
                                  label: 'Task',
                                  icon: Icons.check_circle_outline_rounded,
                                  selected: _mode == QuickCaptureMode.task,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setState(() {
                                      _mode = QuickCaptureMode.task;
                                      _userPinnedMode = true;
                                    });
                                  },
                                ),
                                const SizedBox(width: 6),
                                _ModeTogglePill(
                                  label: 'Note',
                                  icon: Icons.sticky_note_2_outlined,
                                  selected: _mode == QuickCaptureMode.note,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setState(() {
                                      _mode = QuickCaptureMode.note;
                                      _userPinnedMode = true;
                                    });
                                  },
                                ),
                                const SizedBox(width: 6),
                                _ModeTogglePill(
                                  label: 'Event',
                                  icon: Icons.event_rounded,
                                  selected: _mode == QuickCaptureMode.event,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setState(() {
                                      _mode = QuickCaptureMode.event;
                                      _userPinnedMode = true;
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          tooltip: 'Close',
                          icon: const Icon(Icons.close_rounded, size: 20),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _controller,
                      autofocus: true,
                      textInputAction: _mode == QuickCaptureMode.note
                          ? TextInputAction.next
                          : TextInputAction.done,
                      onSubmitted: (_) {
                        if (_mode != QuickCaptureMode.note) _submit();
                      },
                      style: theme.textTheme.titleMedium?.copyWith(fontSize: 16.5),
                      decoration: InputDecoration(
                        hintText: switch (_mode) {
                          QuickCaptureMode.task => 'Add a task...',
                          QuickCaptureMode.note => 'Note title...',
                          QuickCaptureMode.event => 'Add an event...',
                        },
                        hintStyle: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w400,
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.36),
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                    if (_mode == QuickCaptureMode.note) ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: _noteBodyCtrl,
                        minLines: 2,
                        maxLines: 5,
                        style: theme.textTheme.bodyMedium,
                        decoration: const InputDecoration(
                          hintText: 'Write your note...',
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 140),
                      curve: Curves.easeOutCubic,
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (_mode == QuickCaptureMode.task &&
                              _parsed.dueDate == null &&
                              _parsed.dueTimeMinutes == null &&
                              _parsed.recurrence == TaskRecurrence.none)
                            _ParsedPill(
                              icon: Icons.inbox_rounded,
                              label: 'Inbox',
                              color: primary,
                            ),
                          if (_mode != QuickCaptureMode.note && _parsed.dueDate != null)
                            _ParsedPill(
                              icon: Icons.calendar_today_rounded,
                              label: _formatDate(_parsed.dueDate!),
                              color: primary,
                            ),
                          if (_mode != QuickCaptureMode.note && _parsed.dueTimeMinutes != null)
                            _ParsedPill(
                              icon: Icons.schedule_rounded,
                              label: _parsed.endTimeMinutes != null
                                  ? '${_formatMinutes(_parsed.dueTimeMinutes!)} – ${_formatMinutes(_parsed.endTimeMinutes!)}'
                                  : _formatMinutes(_parsed.dueTimeMinutes!),
                              color: primary,
                            ),
                          if (_parsed.location.isNotEmpty)
                            _ParsedPill(
                              icon: Icons.place_outlined,
                              label: _parsed.location,
                              color: primary,
                            ),
                          if (_mode == QuickCaptureMode.task && _parsed.priority < 4)
                            _ParsedPill(
                              icon: Icons.flag_rounded,
                              label: 'P${_parsed.priority}',
                              color: _parsed.priority == 1 ? ArcColors.coral : primary,
                            ),
                          if (_mode != QuickCaptureMode.note &&
                              _parsed.recurrence != TaskRecurrence.none)
                            _ParsedPill(
                              icon: Icons.repeat_rounded,
                              label: _parsed.recurrence.name,
                              color: primary,
                            ),
                          if (_parsed.isHighlight && _mode == QuickCaptureMode.task)
                            _ParsedPill(
                              icon: Icons.star_rounded,
                              label: 'Highlight',
                              color: primary,
                            ),
                          _ParsedPill(
                            icon: _parsed.projectLearnedFromHistory
                                ? Icons.auto_awesome_rounded
                                : Icons.tag_rounded,
                            label: '#${state.projectLabel(_parsed.project)}',
                            color: muted,
                          ),
                        ],
                      ),
                    ),
                    if (_mode != QuickCaptureMode.event) ...[
                      const SizedBox(height: 10),
                      VoiceNotesBar(
                        voiceNotes: _voiceNotes,
                        compact: true,
                        onChanged: (list) => setState(() => _voiceNotes = list),
                      ),
                    ],
                    if (allAttachments.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      AttachmentChips(
                        attachments: allAttachments,
                        onRemove: (id) => setState(
                          () => _extraAttachments.removeWhere((a) => a.id == id),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    const Divider(),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          if (_mode == QuickCaptureMode.event)
                            _QuickTokenChip(
                                label: '@Location', onTap: () => _appendToken('@Location')),
                          if (_mode != QuickCaptureMode.note) ...[
                            _QuickTokenChip(label: 'today', onTap: () => _appendToken('today')),
                            _QuickTokenChip(
                                label: 'tomorrow', onTap: () => _appendToken('tomorrow')),
                            _QuickTokenChip(label: 'daily', onTap: () => _appendToken('daily')),
                          ],
                          if (_mode == QuickCaptureMode.task) ...[
                            _QuickTokenChip(label: 'P1', onTap: () => _appendToken('p1')),
                            _QuickTokenChip(label: 'P2', onTap: () => _appendToken('p2')),
                          ],
                          for (final proj in state.projects)
                            _QuickTokenChip(
                              label: '#${proj.name}',
                              onTap: () => _appendToken('#${proj.id}'),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        IconButton(
                          onPressed: _attachUrlPrompt,
                          tooltip: 'Attach Web Link / URL',
                          icon: const Icon(Icons.link_rounded, size: 19),
                          visualDensity: VisualDensity.compact,
                        ),
                        IconButton(
                          onPressed: _attachFilePrompt,
                          tooltip: 'Upload File (PDF / Doc / Image)',
                          icon: const Icon(Icons.attach_file_rounded, size: 19),
                          visualDensity: VisualDensity.compact,
                        ),
                        const Spacer(),
                        FilledButton.icon(
                          onPressed: (_controller.text.trim().isEmpty &&
                                  _noteBodyCtrl.text.trim().isEmpty &&
                                  _voiceNotes.isEmpty)
                              ? null
                              : _submit,
                          icon: const Icon(Icons.arrow_upward_rounded, size: 17),
                          label: Text(switch (_mode) {
                            QuickCaptureMode.event => 'Save Event',
                            QuickCaptureMode.note => 'Save Note',
                            QuickCaptureMode.task => 'Add',
                          }),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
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
    final primary = theme.colorScheme.primary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 130),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? primary.withValues(alpha: 0.14) : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: selected
                ? primary.withValues(alpha: 0.65)
                : theme.colorScheme.outline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected ? primary : theme.colorScheme.onSurface,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? primary : theme.colorScheme.onSurface,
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
        color: color.withValues(alpha: 0.14),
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
