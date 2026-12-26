import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/attachment_item.dart';
import '../models/journal_models.dart';
import '../models/note_item.dart';
import '../services/file_upload_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/arc_toast.dart';
import '../widgets/attachment_chips.dart';
import '../widgets/page_container.dart';
import '../widgets/voice_notes_bar.dart';

enum _NotesFilter { all, pinned, clips, archived }

/// Opens the true full-screen Google Keep / Apple Notes-inspired Note Editor page.
Future<void> showNoteEditorSheet(
  BuildContext context, {
  NoteItem? existing,
  bool startAsChecklist = false,
  String initialSourceUrl = '',
  String initialSourceTitle = '',
  List<AttachmentItem> initialAttachments = const [],
}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _NoteEditorSheet(
        existing: existing,
        startAsChecklist: startAsChecklist,
        initialSourceUrl: initialSourceUrl,
        initialSourceTitle: initialSourceTitle,
        initialAttachments: initialAttachments,
      ),
    ),
  );
}

/// Google Keep + Readwise Catcher tab:
/// - Instant thought catcher bar (Note, Checklist, Web Clip URL, Voice, PDF/Doc)
/// - Masonry multi-column grid or clean list toggle
/// - Rich Markdown blocks (#/##/### headings, > quote callouts, live interactive - [ ] checklists,
///   bold/italic/code, clickable source domain badges, #tags, 7 color tints, 1-tap Convert to Task)
class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final _searchCtrl = TextEditingController();
  _NotesFilter _filter = _NotesFilter.all;
  String? _selectedTag;
  bool _gridMode = true;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _quickClipUrl(BuildContext context) async {
    final att = await FileUploadService.promptForUrl(context);
    if (att == null || !context.mounted) return;
    final meta = FileUploadService.parseWebUrl(att.uri);
    await showNoteEditorSheet(
      context,
      initialSourceUrl: meta.cleanUrl.isNotEmpty ? meta.cleanUrl : att.uri,
      initialSourceTitle: att.label.isNotEmpty ? att.label : meta.suggestedTitle,
    );
  }

  Future<void> _quickAttachDoc(BuildContext context) async {
    final picked = await FileUploadService.pickFile(context: context);
    if (picked == null || !context.mounted) return;
    await showNoteEditorSheet(
      context,
      initialAttachments: [picked],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    final query = _searchCtrl.text.trim();
    final tags = state.allNoteTags;

    final baseList = _filter == _NotesFilter.archived
        ? state.archivedNotes
        : state.allActiveNotesUnfiltered;

    final filtered = baseList.where((n) {
      if (_filter == _NotesFilter.pinned && !n.isPinned) return false;
      if (_filter == _NotesFilter.clips && !n.isWebClip) return false;
      if (_selectedTag != null && !n.tags.contains(_selectedTag)) return false;
      if (query.isNotEmpty && !n.matchesQuery(query)) return false;
      return true;
    }).toList();

    final pinnedList = (_filter == _NotesFilter.all && _selectedTag == null && query.isEmpty)
        ? filtered.where((n) => n.isPinned).toList()
        : <NoteItem>[];
    final othersList = pinnedList.isNotEmpty
        ? filtered.where((n) => !n.isPinned).toList()
        : filtered;

    final isDesktop = MediaQuery.of(context).size.width >= 760;

    return ArcPageScroll(
      maxWidth: 960,
      children: [
        // 1. Header (omit duplicate New Note button on Phone where the FAB is the single primary add action)
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('THOUGHT CATCHER & CLIPS', style: theme.textTheme.labelMedium),
                  const SizedBox(height: 4),
                  Text('Notes', style: theme.textTheme.headlineMedium),
                ],
              ),
            ),
            IconButton.outlined(
              onPressed: () => setState(() => _gridMode = !_gridMode),
              tooltip: _gridMode ? 'Switch to List view' : 'Switch to Masonry Grid',
              style: IconButton.styleFrom(
                side: BorderSide(color: theme.colorScheme.outline),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
              ),
              icon: Icon(
                _gridMode ? Icons.view_agenda_outlined : Icons.grid_view_rounded,
                size: 19,
              ),
            ),
            if (isDesktop) ...[
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: () => showNoteEditorSheet(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('New Note'),
                style: FilledButton.styleFrom(
                  backgroundColor: ArcColors.brandAzure,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 18),

        // 2. Google Keep / Readwise Quick Catcher Bar
        InkWell(
          onTap: () => showNoteEditorSheet(context),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: theme.colorScheme.outline),
            ),
            child: Row(
              children: [
                const Icon(Icons.lightbulb_outline_rounded,
                    size: 20, color: ArcColors.amber),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Catch a thought, quote, checklist, or web clip...',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.textTheme.bodySmall?.color,
                    ),
                  ),
                ),
                Tooltip(
                  message: 'New Checklist',
                  child: IconButton(
                    onPressed: () => showNoteEditorSheet(context, startAsChecklist: true),
                    icon: const Icon(Icons.checklist_rounded, size: 20),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                Tooltip(
                  message: 'Clip Web URL (Readwise style)',
                  child: IconButton(
                    onPressed: () => _quickClipUrl(context),
                    icon: const Icon(Icons.add_link_rounded,
                        size: 20, color: ArcColors.brandSky),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                Tooltip(
                  message: 'Attach Document / PDF / Image',
                  child: IconButton(
                    onPressed: () => _quickAttachDoc(context),
                    icon: const Icon(Icons.attach_file_rounded, size: 19),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 3. Inline Search & Filter Pills
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 40,
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  style: theme.textTheme.bodyMedium,
                  decoration: InputDecoration(
                    hintText: 'Filter notes, highlights, domains, or #tags...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 18),
                    suffixIcon: query.isNotEmpty
                        ? IconButton(
                            onPressed: () => setState(() => _searchCtrl.clear()),
                            icon: const Icon(Icons.clear_rounded, size: 16),
                          )
                        : null,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _NoteFilterPill(
                label: 'All',
                icon: Icons.notes_rounded,
                selected: _filter == _NotesFilter.all && _selectedTag == null,
                onTap: () => setState(() {
                  _filter = _NotesFilter.all;
                  _selectedTag = null;
                }),
              ),
              _NoteFilterPill(
                label: 'Pinned',
                icon: Icons.push_pin_outlined,
                selected: _filter == _NotesFilter.pinned,
                onTap: () => setState(() {
                  _filter = _NotesFilter.pinned;
                  _selectedTag = null;
                }),
              ),
              _NoteFilterPill(
                label: 'Web Clips',
                icon: Icons.bookmarks_outlined,
                selected: _filter == _NotesFilter.clips,
                onTap: () => setState(() {
                  _filter = _NotesFilter.clips;
                  _selectedTag = null;
                }),
              ),
              ...tags.map(
                (tag) => _NoteFilterPill(
                  label: '#$tag',
                  selected: _selectedTag == tag,
                  onTap: () => setState(() {
                    if (_selectedTag == tag) {
                      _selectedTag = null;
                    } else {
                      _filter = _NotesFilter.all;
                      _selectedTag = tag;
                    }
                  }),
                ),
              ),
              _NoteFilterPill(
                label: 'Archived',
                icon: Icons.archive_outlined,
                selected: _filter == _NotesFilter.archived,
                onTap: () => setState(() {
                  _filter = _NotesFilter.archived;
                  _selectedTag = null;
                }),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // 4. Notes Display (Pinned + Others in Masonry Waterfall or Single List)
        if (filtered.isEmpty)
          ArcSectionCard(
            padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 20),
            child: Center(
              child: Column(
                children: [
                  Icon(
                    _filter == _NotesFilter.clips
                        ? Icons.bookmarks_outlined
                        : Icons.sticky_note_2_outlined,
                    size: 32,
                    color: ArcColors.brandSky.withValues(alpha: 0.8),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _filter == _NotesFilter.archived
                        ? 'No archived notes'
                        : (_filter == _NotesFilter.clips
                            ? 'No web clips saved yet'
                            : 'Your thought catcher is clear'),
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Capture rich Markdown notes, interactive checklists, Readwise quotes, voice memos, or PDFs.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          )
        else ...[
          if (pinnedList.isNotEmpty) ...[
            const ArcSectionHeader(
              title: 'PINNED',
              icon: Icons.push_pin_rounded,
              iconColor: ArcColors.amber,
            ),
            _NotesWaterfall(notes: pinnedList, gridMode: _gridMode),
            if (othersList.isNotEmpty) ...[
              const SizedBox(height: 22),
              const ArcSectionHeader(
                title: 'NOTES & CLIPS',
                icon: Icons.sticky_note_2_outlined,
                iconColor: ArcColors.brandSky,
              ),
            ],
          ],
          if (othersList.isNotEmpty)
            _NotesWaterfall(notes: othersList, gridMode: _gridMode),
        ],
      ],
    );
  }
}

class _NotesWaterfall extends StatelessWidget {
  final List<NoteItem> notes;
  final bool gridMode;

  const _NotesWaterfall({required this.notes, required this.gridMode});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = !gridMode
            ? 1
            : (constraints.maxWidth >= 780
                ? 3
                : (constraints.maxWidth >= 480 ? 2 : 1));
        if (cols == 1) {
          return Column(
            children: notes
                .map(
                  (n) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _RichNoteCard(note: n),
                  ),
                )
                .toList(),
          );
        }

        final buckets = List.generate(cols, (_) => <NoteItem>[]);
        for (var i = 0; i < notes.length; i++) {
          buckets[i % cols].add(notes[i]);
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: List.generate(cols, (colIdx) {
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  left: colIdx == 0 ? 0 : 6,
                  right: colIdx == cols - 1 ? 0 : 6,
                ),
                child: Column(
                  children: buckets[colIdx]
                      .map(
                        (n) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _RichNoteCard(note: n),
                        ),
                      )
                      .toList(),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

class _RichNoteCard extends StatelessWidget {
  final NoteItem note;

  const _RichNoteCard({required this.note});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.read<AppState>();
    final accent = NoteItem.accentForKey(note.colorKey);
    final stats = note.checklistStats;
    final dateStr = DateFormat('MMM d').format(note.updatedAt.toLocal());

    return Material(
      color: note.cardTint(theme),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: note.borderTint(theme)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showNoteEditorSheet(context, existing: note),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(15, 14, 15, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Web Clip Domain Header or Title Row
              if (note.isWebClip) ...[
                InkWell(
                  onTap: () async {
                    final raw = note.sourceUrl.startsWith('http')
                        ? note.sourceUrl
                        : 'https://${note.sourceUrl}';
                    final uri = Uri.tryParse(raw);
                    if (uri != null && await canLaunchUrl(uri)) {
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    }
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: ArcColors.brandSky.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.language_rounded,
                            size: 13, color: ArcColors.brandSky),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            note.sourceDomain.isNotEmpty
                                ? note.sourceDomain
                                : 'Web Clip',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: ArcColors.brandSky,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.open_in_new_rounded,
                            size: 11, color: ArcColors.brandSky),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: note.title.trim().isNotEmpty
                        ? Text(
                            note.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              height: 1.28,
                            ),
                          )
                        : Text(
                            note.isWebClip && note.sourceTitle.isNotEmpty
                                ? note.sourceTitle
                                : 'Quick Note',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: theme.textTheme.bodySmall?.color,
                            ),
                          ),
                  ),
                  const SizedBox(width: 4),
                  InkWell(
                    onTap: () => state.toggleNotePin(note.id),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        note.isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                        size: 17,
                        color: note.isPinned
                            ? ArcColors.amber
                            : theme.textTheme.bodySmall?.color?.withValues(alpha: 0.65),
                      ),
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Note Actions',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    icon: Icon(
                      Icons.more_horiz_rounded,
                      size: 18,
                      color: theme.textTheme.bodySmall?.color,
                    ),
                    onSelected: (action) async {
                      if (action == 'to_task') {
                        final task = await state.convertNoteToTask(note);
                        if (context.mounted) {
                          ArcToast.show(
                            context,
                            'Added "${task.title}" to Tasks',
                            icon: Icons.task_alt_rounded,
                            accent: ArcColors.emerald,
                          );
                        }
                      } else if (action == 'archive') {
                        await state.toggleNoteArchive(note.id);
                        if (context.mounted) {
                          ArcToast.show(
                            context,
                            note.isArchived ? 'Restored to Notes' : 'Note archived',
                            icon: Icons.archive_outlined,
                          );
                        }
                      } else if (action == 'delete') {
                        await state.deleteNote(note.id);
                        if (context.mounted) {
                          ArcToast.show(
                            context,
                            'Note deleted',
                            icon: Icons.delete_outline_rounded,
                            accent: ArcColors.coral,
                          );
                        }
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'to_task',
                        child: Row(
                          children: [
                            Icon(Icons.add_task_rounded, size: 18, color: ArcColors.emerald),
                            SizedBox(width: 10),
                            Text('Convert to Task'),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'archive',
                        child: Row(
                          children: [
                            const Icon(Icons.archive_outlined, size: 18),
                            const SizedBox(width: 10),
                            Text(note.isArchived ? 'Unarchive' : 'Archive'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline_rounded,
                                size: 18, color: ArcColors.coral),
                            SizedBox(width: 10),
                            Text('Delete'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              if (note.body.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                RichMarkdownBlockView(
                  markdown: note.body,
                  accent: accent,
                  maxLinesPreview: 10,
                  onToggleChecklist: (lineIdx) =>
                      state.toggleNoteChecklistLine(note.id, lineIdx),
                ),
              ],

              if (note.attachments.isNotEmpty) ...[
                const SizedBox(height: 10),
                AttachmentChips(attachments: note.attachments),
              ],

              if (note.tags.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: note.tags
                      .map(
                        (t) => Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '#$t',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: theme.textTheme.bodySmall?.color,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],

              const SizedBox(height: 10),
              Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: state.projectColor(note.project),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      '${state.projectLabel(note.project)} • $dateStr',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                    ),
                  ),
                  if (stats.total > 0) ...[
                    const SizedBox(width: 8),
                    Icon(
                      Icons.checklist_rounded,
                      size: 13,
                      color: stats.done == stats.total
                          ? ArcColors.emerald
                          : theme.textTheme.bodySmall?.color,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      '${stats.done}/${stats.total}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: stats.done == stats.total
                            ? ArcColors.emerald
                            : theme.textTheme.bodySmall?.color,
                      ),
                    ),
                  ],
                  if (note.voiceNotes.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    const Icon(Icons.mic_rounded, size: 13, color: ArcColors.violet),
                    const SizedBox(width: 2),
                    Text(
                      '${note.voiceNotes.length}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: ArcColors.violet,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Renders rich Markdown blocks (#/##/### headings, > Readwise quotes, interactive - [ ]
/// checklists, bullets, code blocks, and inline **bold**, *italic*, `code`) cleanly.
class RichMarkdownBlockView extends StatelessWidget {
  final String markdown;
  final Color accent;
  final int? maxLinesPreview;
  final void Function(int lineIndex)? onToggleChecklist;

  const RichMarkdownBlockView({
    super.key,
    required this.markdown,
    required this.accent,
    this.maxLinesPreview,
    this.onToggleChecklist,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rawLines = markdown.split('\n');
    final limit = maxLinesPreview != null && rawLines.length > maxLinesPreview!
        ? maxLinesPreview!
        : rawLines.length;
    final widgets = <Widget>[];

    for (var i = 0; i < limit; i++) {
      final line = rawLines[i];
      final trimmed = line.trimLeft();
      if (trimmed.isEmpty) {
        widgets.add(const SizedBox(height: 5));
        continue;
      }

      if (trimmed.startsWith('### ')) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 2),
            child: Text(
              trimmed.substring(4),
              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        );
      } else if (trimmed.startsWith('## ')) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 5, bottom: 3),
            child: Text(
              trimmed.substring(3),
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
        );
      } else if (trimmed.startsWith('# ')) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 4),
            child: Text(
              trimmed.substring(2),
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
        );
      } else if (trimmed.startsWith('- [ ]') ||
          trimmed.startsWith('- [x]') ||
          trimmed.startsWith('- [X]')) {
        final checked = trimmed.startsWith('- [x]') || trimmed.startsWith('- [X]');
        final text = trimmed.length > 5 ? trimmed.substring(5).trimLeft() : '';
        final lineIdx = i;
        widgets.add(
          InkWell(
            onTap: onToggleChecklist != null ? () => onToggleChecklist!(lineIdx) : null,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2.5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1.5),
                    child: Icon(
                      checked
                          ? Icons.check_box_rounded
                          : Icons.check_box_outline_blank_rounded,
                      size: 17,
                      color: checked
                          ? ArcColors.emerald
                          : theme.textTheme.bodySmall?.color,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text.rich(
                      _parseInlineSpans(
                        text,
                        theme.textTheme.bodyMedium!.copyWith(
                          height: 1.35,
                          decoration: checked ? TextDecoration.lineThrough : null,
                          color: checked
                              ? theme.textTheme.bodySmall?.color
                              : theme.colorScheme.onSurface,
                        ),
                        theme,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      } else if (trimmed.startsWith('> ')) {
        widgets.add(
          Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.09),
              borderRadius: const BorderRadius.only(
                topRight: Radius.circular(8),
                bottomRight: Radius.circular(8),
              ),
              border: Border(left: BorderSide(color: accent, width: 3)),
            ),
            child: Text.rich(
              _parseInlineSpans(
                trimmed.substring(2),
                theme.textTheme.bodyMedium!.copyWith(
                  fontStyle: FontStyle.italic,
                  height: 1.38,
                ),
                theme,
              ),
            ),
          ),
        );
      } else if (trimmed.startsWith('- ') || trimmed.startsWith('* ')) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(
                    _parseInlineSpans(
                      trimmed.substring(2),
                      theme.textTheme.bodyMedium!.copyWith(height: 1.36),
                      theme,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      } else {
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 1.5),
            child: Text.rich(
              _parseInlineSpans(
                line,
                theme.textTheme.bodyMedium!.copyWith(height: 1.4),
                theme,
              ),
            ),
          ),
        );
      }
    }

    if (rawLines.length > limit) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            '+ ${rawLines.length - limit} more lines...',
            style: theme.textTheme.bodySmall?.copyWith(
              color: accent,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }

  TextSpan _parseInlineSpans(String input, TextStyle baseStyle, ThemeData theme) {
    final regex = RegExp(r'(\*\*(.+?)\*\*|`([^`]+)`|\*(.+?)\*)');
    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final match in regex.allMatches(input)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: input.substring(cursor, match.start)));
      }
      if (match.group(2) != null) {
        spans.add(
          TextSpan(
            text: match.group(2),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        );
      } else if (match.group(3) != null) {
        spans.add(
          TextSpan(
            text: match.group(3),
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: (baseStyle.fontSize ?? 14) * 0.9,
              backgroundColor: theme.colorScheme.onSurface.withValues(alpha: 0.08),
            ),
          ),
        );
      } else if (match.group(4) != null) {
        spans.add(
          TextSpan(
            text: match.group(4),
            style: const TextStyle(fontStyle: FontStyle.italic),
          ),
        );
      }
      cursor = match.end;
    }
    if (cursor < input.length) {
      spans.add(TextSpan(text: input.substring(cursor)));
    }
    return TextSpan(style: baseStyle, children: spans);
  }
}

class _NoteEditorSheet extends StatefulWidget {
  final NoteItem? existing;
  final bool startAsChecklist;
  final String initialSourceUrl;
  final String initialSourceTitle;
  final List<AttachmentItem> initialAttachments;

  const _NoteEditorSheet({
    this.existing,
    this.startAsChecklist = false,
    this.initialSourceUrl = '',
    this.initialSourceTitle = '',
    this.initialAttachments = const [],
  });

  @override
  State<_NoteEditorSheet> createState() => _NoteEditorSheetState();
}

class _NoteEditorSheetState extends State<_NoteEditorSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _bodyCtrl;
  late final TextEditingController _urlCtrl;
  late final TextEditingController _tagsCtrl;
  late String _colorKey;
  late String _project;
  late bool _isPinned;
  late List<AttachmentItem> _attachments;
  late List<JournalVoiceNote> _voiceNotes;
  bool _previewMode = false;
  bool _showFormatBar = false;
  bool _showMetaDrawer = false;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    final ex = widget.existing;
    _titleCtrl = TextEditingController(
      text: ex?.title ?? widget.initialSourceTitle,
    );
    _bodyCtrl = TextEditingController(
      text: ex?.body ??
          (widget.startAsChecklist
              ? '- [ ] '
              : (widget.initialSourceUrl.isNotEmpty ? '> ' : '')),
    );
    _urlCtrl = TextEditingController(
      text: ex?.sourceUrl ?? widget.initialSourceUrl,
    );
    _tagsCtrl = TextEditingController(
      text: ex != null && ex.tags.isNotEmpty
          ? ex.tags.join(', ')
          : (widget.initialSourceUrl.isNotEmpty ? 'clip, readwise' : ''),
    );
    _colorKey = ex?.colorKey ?? 'default';
    final activeProjContext = state.destination == AppDestination.tasks &&
            state.tasksHubScope == TasksHubScope.projects
        ? state.selectedProjectFilter
        : null;
    _project = ex?.project ?? activeProjContext ?? 'personal';
    _isPinned = ex?.isPinned ?? false;
    _attachments = List<AttachmentItem>.from(
      ex?.attachments ?? widget.initialAttachments,
    );
    _voiceNotes = List<JournalVoiceNote>.from(ex?.voiceNotes ?? const []);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    _urlCtrl.dispose();
    _tagsCtrl.dispose();
    super.dispose();
  }

  void _insertMarkdown(String prefix, {String suffix = '', bool lineStart = false}) {
    final val = _bodyCtrl.value;
    final text = val.text;
    final sel = val.selection;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final selected = text.substring(start, end);

    String insertion;
    if (lineStart) {
      final needsNewline = start > 0 && text[start - 1] != '\n';
      insertion = '${needsNewline ? '\n' : ''}$prefix$selected$suffix';
    } else {
      insertion = '$prefix${selected.isEmpty ? 'text' : selected}$suffix';
    }

    final nextText = text.replaceRange(start, end, insertion);
    final cursorOffset = start + insertion.length;
    _bodyCtrl.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: cursorOffset),
    );
    if (_previewMode) setState(() => _previewMode = false);
  }

  Future<void> _save() async {
    final state = context.read<AppState>();
    final title = _titleCtrl.text.trim();
    final body = _bodyCtrl.text;
    final rawUrl = _urlCtrl.text.trim();
    if (title.isEmpty &&
        body.trim().isEmpty &&
        rawUrl.isEmpty &&
        _attachments.isEmpty &&
        _voiceNotes.isEmpty) {
      Navigator.of(context).pop();
      return;
    }

    final urlMeta = rawUrl.isNotEmpty
        ? FileUploadService.parseWebUrl(rawUrl)
        : (cleanUrl: '', suggestedTitle: '', domain: '');
    final tags = _tagsCtrl.text
        .split(RegExp(r'[,\s]+'))
        .map((e) => e.trim().replaceFirst('#', '').toLowerCase())
        .where((e) => e.isNotEmpty)
        .toList();

    await state.saveNote(
      existingId: widget.existing?.id,
      title: title.isEmpty && urlMeta.suggestedTitle.isNotEmpty
          ? urlMeta.suggestedTitle
          : title,
      body: body,
      sourceUrl: urlMeta.cleanUrl.isNotEmpty ? urlMeta.cleanUrl : rawUrl,
      sourceTitle: urlMeta.suggestedTitle,
      tags: tags,
      colorKey: _colorKey,
      project: _project,
      isPinned: _isPinned,
      attachments: _attachments,
      voiceNotes: _voiceNotes,
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    final accent = NoteItem.accentForKey(_colorKey);
    final bgTint = _colorKey == 'default'
        ? theme.scaffoldBackgroundColor
        : Color.alphaBlend(
            accent.withValues(
              alpha: theme.brightness == Brightness.dark ? 0.08 : 0.05,
            ),
            theme.scaffoldBackgroundColor,
          );

    return Scaffold(
      backgroundColor: bgTint,
      appBar: AppBar(
        backgroundColor: bgTint,
        leading: IconButton(
          onPressed: _save,
          tooltip: 'Save & Back',
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        actions: [
          IconButton(
            onPressed: () => setState(() => _isPinned = !_isPinned),
            tooltip: _isPinned ? 'Unpin' : 'Pin Note',
            icon: Icon(
              _isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
              size: 20,
              color: _isPinned ? ArcColors.amber : null,
            ),
          ),
          IconButton(
            onPressed: () => setState(() => _previewMode = !_previewMode),
            tooltip: _previewMode ? 'Edit Markdown' : 'Preview',
            icon: Icon(
              _previewMode
                  ? Icons.edit_outlined
                  : Icons.visibility_outlined,
              size: 20,
              color: _previewMode ? ArcColors.brandSky : null,
            ),
          ),
          if (widget.existing != null)
            PopupMenuButton<String>(
              tooltip: 'More Options',
              onSelected: (v) async {
                final nav = Navigator.of(context);
                if (v == 'to_task') {
                  final task = await state.convertNoteToTask(widget.existing!);
                  nav.pop();
                  if (context.mounted) {
                    ArcToast.show(
                      context,
                      'Converted "${task.title}" to Task',
                      icon: Icons.task_alt_rounded,
                      accent: ArcColors.emerald,
                    );
                  }
                } else if (v == 'archive') {
                  await state.toggleNoteArchive(widget.existing!.id);
                  nav.pop();
                } else if (v == 'delete') {
                  await state.deleteNote(widget.existing!.id);
                  nav.pop();
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'to_task',
                  child: Row(
                    children: [
                      Icon(Icons.add_task_rounded,
                          size: 18, color: ArcColors.emerald),
                      SizedBox(width: 10),
                      Text('Convert to Task'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'archive',
                  child: Row(
                    children: [
                      const Icon(Icons.archive_outlined, size: 18),
                      const SizedBox(width: 10),
                      Text(widget.existing!.isArchived
                          ? 'Unarchive'
                          : 'Archive'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline_rounded,
                          size: 18, color: ArcColors.coral),
                      SizedBox(width: 10),
                      Text('Delete'),
                    ],
                  ),
                ),
              ],
            ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: TextButton(
              onPressed: _save,
              child: const Text(
                'Save',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Distraction-free full-screen writing canvas
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_urlCtrl.text.trim().isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: ArcColors.brandSky.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.language_rounded,
                                  size: 13, color: ArcColors.brandSky),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  FileUploadService.parseWebUrl(_urlCtrl.text)
                                          .domain
                                          .isNotEmpty
                                      ? FileUploadService.parseWebUrl(
                                              _urlCtrl.text)
                                          .domain
                                      : _urlCtrl.text.trim(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: ArcColors.brandSky,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      TextField(
                        controller: _titleCtrl,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Title',
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_previewMode)
                        Container(
                          width: double.infinity,
                          constraints: const BoxConstraints(minHeight: 240),
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: _bodyCtrl.text.trim().isEmpty
                              ? Text(
                                  'Nothing written yet — tap Edit to write.',
                                  style: theme.textTheme.bodySmall,
                                )
                              : RichMarkdownBlockView(
                                  markdown: _bodyCtrl.text,
                                  accent: accent,
                                  onToggleChecklist: (lineIdx) {
                                    final lines = _bodyCtrl.text.split('\n');
                                    if (lineIdx < 0 || lineIdx >= lines.length) {
                                      return;
                                    }
                                    final t = lines[lineIdx].trimLeft();
                                    if (t.startsWith('- [ ]')) {
                                      lines[lineIdx] = lines[lineIdx]
                                          .replaceFirst('- [ ]', '- [x]');
                                    } else if (t.startsWith('- [x]') ||
                                        t.startsWith('- [X]')) {
                                      lines[lineIdx] = lines[lineIdx]
                                          .replaceFirst(
                                              RegExp(r'- \[[xX]\]'), '- [ ]');
                                    }
                                    setState(() =>
                                        _bodyCtrl.text = lines.join('\n'));
                                  },
                                ),
                        )
                      else
                        TextField(
                          controller: _bodyCtrl,
                          minLines: 12,
                          maxLines: null,
                          style: theme.textTheme.bodyLarge
                              ?.copyWith(fontSize: 16, height: 1.58),
                          decoration: const InputDecoration(
                            hintText:
                                'Start writing... Use # Heading, - [ ] checklist, > quote, or **bold**',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      if (_voiceNotes.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        VoiceNotesBar(
                          voiceNotes: _voiceNotes,
                          compact: true,
                          onChanged: (v) => setState(() => _voiceNotes = v),
                        ),
                      ],
                      if (_attachments.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        AttachmentChips(
                          attachments: _attachments,
                          onRemove: (id) => setState(() => _attachments
                              .removeWhere((a) => a.id == id)),
                        ),
                      ],
                      // Progressively disclosed details (URL, Tags, Project, Voice)
                      if (_showMetaDrawer) ...[
                        const SizedBox(height: 20),
                        const Divider(),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _urlCtrl,
                          onChanged: (_) => setState(() {}),
                          style: theme.textTheme.bodySmall,
                          decoration: const InputDecoration(
                            hintText: 'Web Clip URL (https://...)',
                            prefixIcon: Icon(Icons.link_rounded, size: 18),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _tagsCtrl,
                          style: theme.textTheme.bodySmall,
                          decoration: const InputDecoration(
                            hintText: 'Tags (e.g. idea, readwise, book)',
                            prefixIcon: Icon(Icons.tag_rounded, size: 18),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (_voiceNotes.isEmpty)
                          VoiceNotesBar(
                            voiceNotes: _voiceNotes,
                            compact: true,
                            onChanged: (v) => setState(() => _voiceNotes = v),
                          ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 12,
                          runSpacing: 10,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: NoteItem.colorKeys.map((k) {
                                final sel = _colorKey == k;
                                final swatch = k == 'default'
                                    ? theme.colorScheme.onSurface
                                        .withValues(alpha: 0.25)
                                    : NoteItem.accentForKey(k);
                                return GestureDetector(
                                  onTap: () => setState(() => _colorKey = k),
                                  child: Container(
                                    width: 24,
                                    height: 24,
                                    margin: const EdgeInsets.only(right: 7),
                                    decoration: BoxDecoration(
                                      color: swatch,
                                      shape: BoxShape.circle,
                                      border: sel
                                          ? Border.all(
                                              color:
                                                  theme.colorScheme.onSurface,
                                              width: 2.3,
                                            )
                                          : null,
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                            DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: state.projects
                                        .any((p) => p.id == _project)
                                    ? _project
                                    : state.projects.first.id,
                                isDense: true,
                                items: state.projects
                                    .map(
                                      (p) => DropdownMenuItem(
                                        value: p.id,
                                        child: Text(
                                          '#${p.name}',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: p.color,
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) setState(() => _project = v);
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Collapsible Markdown Formatting Bar (toggled by Aa)
          if (_showFormatBar)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border(
                  top: BorderSide(color: theme.colorScheme.outline),
                ),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _FormatBtn(
                      label: 'H1',
                      onTap: () => _insertMarkdown('# ', lineStart: true),
                    ),
                    _FormatBtn(
                      label: 'H2',
                      onTap: () => _insertMarkdown('## ', lineStart: true),
                    ),
                    _FormatBtn(
                      icon: Icons.format_bold_rounded,
                      tooltip: 'Bold',
                      onTap: () => _insertMarkdown('**', suffix: '**'),
                    ),
                    _FormatBtn(
                      icon: Icons.format_italic_rounded,
                      tooltip: 'Italic',
                      onTap: () => _insertMarkdown('*', suffix: '*'),
                    ),
                    _FormatBtn(
                      icon: Icons.checklist_rounded,
                      tooltip: 'Checklist',
                      onTap: () => _insertMarkdown('- [ ] ', lineStart: true),
                    ),
                    _FormatBtn(
                      icon: Icons.format_list_bulleted_rounded,
                      tooltip: 'Bullet',
                      onTap: () => _insertMarkdown('- ', lineStart: true),
                    ),
                    _FormatBtn(
                      icon: Icons.format_quote_rounded,
                      tooltip: 'Quote',
                      onTap: () => _insertMarkdown('> ', lineStart: true),
                    ),
                    _FormatBtn(
                      icon: Icons.code_rounded,
                      tooltip: 'Code',
                      onTap: () => _insertMarkdown('`', suffix: '`'),
                    ),
                  ],
                ),
              ),
            ),

          // Single Quiet Keep-Style Bottom Utility Bar
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: bgTint,
                border: Border(
                  top: BorderSide(
                    color: theme.colorScheme.outline.withValues(alpha: 0.7),
                  ),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () async {
                      final picked =
                          await FileUploadService.pickFile(context: context);
                      if (picked != null && mounted) {
                        setState(() => _attachments.add(picked));
                      }
                    },
                    tooltip: 'Attach File / PDF / Image',
                    icon: const Icon(Icons.add_box_outlined, size: 21),
                  ),
                  IconButton(
                    onPressed: () =>
                        setState(() => _showFormatBar = !_showFormatBar),
                    tooltip: 'Formatting Toolbar (Aa)',
                    icon: Icon(
                      Icons.text_fields_rounded,
                      size: 21,
                      color: _showFormatBar ? ArcColors.brandSky : null,
                    ),
                  ),
                  IconButton(
                    onPressed: () =>
                        setState(() => _showMetaDrawer = !_showMetaDrawer),
                    tooltip: 'Tags, URL, Color & Voice',
                    icon: Icon(
                      Icons.palette_outlined,
                      size: 20,
                      color: _showMetaDrawer ? ArcColors.brandSky : null,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '#${state.projectLabel(_project)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: state.projectColor(_project),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoteFilterPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  const _NoteFilterPill({
    required this.label,
    this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 7),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: selected
                ? ArcColors.brandSky.withValues(alpha: 0.15)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? ArcColors.brandSky.withValues(alpha: 0.6)
                  : theme.colorScheme.outline,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 14,
                  color: selected ? ArcColors.brandSky : theme.textTheme.bodySmall?.color,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? ArcColors.brandSky : theme.textTheme.bodySmall?.color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FormatBtn extends StatelessWidget {
  final String? label;
  final IconData? icon;
  final String? tooltip;
  final VoidCallback onTap;

  const _FormatBtn({
    this.label,
    this.icon,
    this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final child = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        margin: const EdgeInsets.only(right: 5),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          color: theme.colorScheme.onSurface.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(8),
        ),
        child: icon != null
            ? Icon(icon, size: 17)
            : Text(
                label ?? '',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              ),
      ),
    );
    return tooltip != null ? Tooltip(message: tooltip!, child: child) : child;
  }
}
