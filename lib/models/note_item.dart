import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'attachment_item.dart';
import 'journal_models.dart';

/// Rich Note & Readwise-style Web Clipper model (Google Keep + Readwise Catcher).
/// Supports Markdown headings, bold/italic, interactive checklists, quote callouts,
/// code blocks, source URL clips, tags, color accents, pinned/archived states,
/// voice recordings, and file/PDF attachments — synced end-to-end encrypted.
class NoteItem {
  final String id;
  final String title;
  final String body;
  final String sourceUrl;
  final String sourceTitle;
  final List<String> tags;
  final String colorKey; // default, sky, emerald, amber, violet, coral, teal
  final String project;
  final bool isPinned;
  final bool isArchived;
  final List<AttachmentItem> attachments;
  final List<JournalVoiceNote> voiceNotes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const NoteItem({
    required this.id,
    this.title = '',
    this.body = '',
    this.sourceUrl = '',
    this.sourceTitle = '',
    this.tags = const [],
    this.colorKey = 'default',
    this.project = 'personal',
    this.isPinned = false,
    this.isArchived = false,
    this.attachments = const [],
    this.voiceNotes = const [],
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  bool get isDeleted => deletedAt != null;
  bool get isWebClip => sourceUrl.trim().isNotEmpty;

  String get sourceDomain {
    if (sourceUrl.trim().isEmpty) return '';
    final raw = sourceUrl.startsWith('http') ? sourceUrl : 'https://$sourceUrl';
    final host = (Uri.tryParse(raw)?.host ?? '').replaceFirst('www.', '');
    return host;
  }

  /// Counts `(- [ ] / - [x])` checklist items inside the note body.
  ({int done, int total}) get checklistStats {
    var done = 0;
    var total = 0;
    for (final line in body.split('\n')) {
      final t = line.trimLeft();
      if (t.startsWith('- [ ] ') || t == '- [ ]') {
        total++;
      } else if (t.startsWith('- [x] ') ||
          t.startsWith('- [X] ') ||
          t == '- [x]' ||
          t == '- [X]') {
        total++;
        done++;
      }
    }
    return (done: done, total: total);
  }

  /// Toggles an interactive `- [ ]` / `- [x]` checkbox at [lineIndex] directly from a card or preview!
  NoteItem toggleChecklistAtLine(int lineIndex) {
    final lines = body.split('\n');
    if (lineIndex < 0 || lineIndex >= lines.length) return this;
    final line = lines[lineIndex];
    final trimmed = line.trimLeft();
    final leading = line.substring(0, line.length - trimmed.length);
    if (trimmed.startsWith('- [ ]')) {
      lines[lineIndex] = '$leading- [x]${trimmed.substring(5)}';
    } else if (trimmed.startsWith('- [x]') || trimmed.startsWith('- [X]')) {
      lines[lineIndex] = '$leading- [ ]${trimmed.substring(5)}';
    } else {
      return this;
    }
    return copyWith(body: lines.join('\n'));
  }

  bool matchesQuery(String rawQuery) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return true;
    return title.toLowerCase().contains(q) ||
        body.toLowerCase().contains(q) ||
        sourceUrl.toLowerCase().contains(q) ||
        sourceTitle.toLowerCase().contains(q) ||
        tags.any((t) => t.toLowerCase().contains(q)) ||
        attachments.any((a) => a.label.toLowerCase().contains(q));
  }

  static const List<String> colorKeys = [
    'default',
    'sky',
    'emerald',
    'amber',
    'violet',
    'coral',
    'teal',
  ];

  static Color accentForKey(String key) {
    return switch (key) {
      'sky' => ArcColors.brandSky,
      'emerald' => ArcColors.emerald,
      'amber' => ArcColors.amber,
      'violet' => ArcColors.violet,
      'coral' => ArcColors.coral,
      'teal' => ArcColors.teal,
      _ => ArcColors.brandAzure,
    };
  }

  Color cardTint(ThemeData theme) {
    if (colorKey == 'default') return theme.colorScheme.surface;
    final c = accentForKey(colorKey);
    final alpha = theme.brightness == Brightness.dark ? 0.11 : 0.08;
    return Color.alphaBlend(c.withValues(alpha: alpha), theme.colorScheme.surface);
  }

  Color borderTint(ThemeData theme) {
    if (colorKey == 'default') return theme.colorScheme.outline;
    final c = accentForKey(colorKey);
    return Color.alphaBlend(c.withValues(alpha: 0.36), theme.colorScheme.outline);
  }

  NoteItem copyWith({
    String? title,
    String? body,
    String? sourceUrl,
    String? sourceTitle,
    List<String>? tags,
    String? colorKey,
    String? project,
    bool? isPinned,
    bool? isArchived,
    List<AttachmentItem>? attachments,
    List<JournalVoiceNote>? voiceNotes,
    DateTime? updatedAt,
    DateTime? deletedAt,
  }) {
    return NoteItem(
      id: id,
      title: title ?? this.title,
      body: body ?? this.body,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      sourceTitle: sourceTitle ?? this.sourceTitle,
      tags: tags ?? this.tags,
      colorKey: colorKey ?? this.colorKey,
      project: project ?? this.project,
      isPinned: isPinned ?? this.isPinned,
      isArchived: isArchived ?? this.isArchived,
      attachments: attachments ?? this.attachments,
      voiceNotes: voiceNotes ?? this.voiceNotes,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now().toUtc(),
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'sourceUrl': sourceUrl,
        'sourceTitle': sourceTitle,
        'tags': tags,
        'colorKey': colorKey,
        'project': project,
        'isPinned': isPinned,
        'isArchived': isArchived,
        'attachments': attachments.map((a) => a.toJson()).toList(),
        'voiceNotes': voiceNotes.map((v) => v.toJson()).toList(),
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'deletedAt': deletedAt?.toUtc().toIso8601String(),
      };

  factory NoteItem.fromJson(Map<String, dynamic> json) {
    final rawTags = json['tags'] as List<dynamic>? ?? const [];
    final rawAtt = json['attachments'] as List<dynamic>? ?? const [];
    final rawVoice = json['voiceNotes'] as List<dynamic>? ?? const [];
    return NoteItem(
      id: json['id'] as String,
      title: json['title'] as String? ?? '',
      body: json['body'] as String? ?? '',
      sourceUrl: json['sourceUrl'] as String? ?? '',
      sourceTitle: json['sourceTitle'] as String? ?? '',
      tags: rawTags.map((e) => e.toString()).toList(),
      colorKey: json['colorKey'] as String? ?? 'default',
      project: json['project'] as String? ?? 'personal',
      isPinned: json['isPinned'] as bool? ?? false,
      isArchived: json['isArchived'] as bool? ?? false,
      attachments: rawAtt
          .map((e) => AttachmentItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      voiceNotes: rawVoice
          .map((e) => JournalVoiceNote.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now().toUtc(),
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? DateTime.now().toUtc(),
      deletedAt: json['deletedAt'] != null
          ? DateTime.tryParse(json['deletedAt'] as String)
          : null,
    );
  }
}
