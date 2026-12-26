import 'attachment_item.dart';
import 'journal_models.dart';

/// Recurrence options for tasks, routines, and calendar events.
enum TaskRecurrence { none, daily, weekdays, weekly, monthly }

/// Lightweight Todoist-style checklist step inside a task.
class SubTaskItem {
  final String id;
  final String title;
  final bool isDone;

  const SubTaskItem({
    required this.id,
    required this.title,
    this.isDone = false,
  });

  SubTaskItem copyWith({String? title, bool? isDone}) => SubTaskItem(
        id: id,
        title: title ?? this.title,
        isDone: isDone ?? this.isDone,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'isDone': isDone,
      };

  factory SubTaskItem.fromJson(Map<String, dynamic> json) => SubTaskItem(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        isDone: json['isDone'] as bool? ?? false,
      );
}

/// Sync-ready local-first task model (Todoist / TickTick inspired).
/// Supports priority levels (P1..P4), subtasks, project workspaces, notes,
/// voice memos, clickable links, and quick-open file attachments.
class TaskItem {
  final String id;
  final String title;
  final String notes;
  final DateTime? dueDate; // Local calendar date (year, month, day)
  final int? dueTimeMinutes; // Minutes since midnight (0..1439)
  final TaskRecurrence recurrence;
  final String project; // personal, study, work, home, social, deen, or custom
  final int priority; // 1 = Urgent (P1), 2 = High (P2), 3 = Medium (P3), 4 = Normal (P4)
  final List<SubTaskItem> subtasks;
  final List<AttachmentItem> attachments;
  final List<JournalVoiceNote> voiceNotes;
  final bool isHighlight;
  final bool isCompleted;
  final DateTime? completedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const TaskItem({
    required this.id,
    required this.title,
    this.notes = '',
    this.dueDate,
    this.dueTimeMinutes,
    this.recurrence = TaskRecurrence.none,
    this.project = 'personal',
    this.priority = 4,
    this.subtasks = const [],
    this.attachments = const [],
    this.voiceNotes = const [],
    this.isHighlight = false,
    this.isCompleted = false,
    this.completedAt,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  bool get isDeleted => deletedAt != null;

  int get completedSubtasksCount => subtasks.where((s) => s.isDone).length;

  bool isDueOn(DateTime day) {
    if (dueDate == null) return false;
    return dueDate!.year == day.year &&
        dueDate!.month == day.month &&
        dueDate!.day == day.day;
  }

  bool isBeforeDay(DateTime day) {
    if (dueDate == null) return false;
    final d = DateTime(dueDate!.year, dueDate!.month, dueDate!.day);
    final target = DateTime(day.year, day.month, day.day);
    return d.isBefore(target);
  }

  String? get formattedTime {
    if (dueTimeMinutes == null) return null;
    final h24 = dueTimeMinutes! ~/ 60;
    final m = dueTimeMinutes! % 60;
    final period = h24 >= 12 ? 'PM' : 'AM';
    final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
    final minStr = m.toString().padLeft(2, '0');
    return '$h12:$minStr $period';
  }

  String get recurrenceLabel {
    switch (recurrence) {
      case TaskRecurrence.daily:
        return 'Daily';
      case TaskRecurrence.weekdays:
        return 'Weekdays';
      case TaskRecurrence.weekly:
        return 'Weekly';
      case TaskRecurrence.monthly:
        return 'Monthly';
      case TaskRecurrence.none:
        return '';
    }
  }

  /// Computes the next occurrence date when a recurring task is completed.
  /// Always advances from at least `today` so overdue daily tasks move cleanly
  /// to tomorrow (instead of staying stuck in the past / Today).
  DateTime? nextRecurringDueDate({DateTime? referenceNow}) {
    if (recurrence == TaskRecurrence.none) return null;
    final now = referenceNow ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = dueDate != null
        ? DateTime(dueDate!.year, dueDate!.month, dueDate!.day)
        : today;
    final base = due.isAfter(today) ? due : today;

    switch (recurrence) {
      case TaskRecurrence.daily:
        return base.add(const Duration(days: 1));
      case TaskRecurrence.weekdays:
        var next = base.add(const Duration(days: 1));
        while (next.weekday == DateTime.saturday || next.weekday == DateTime.sunday) {
          next = next.add(const Duration(days: 1));
        }
        return next;
      case TaskRecurrence.weekly:
        return base.add(const Duration(days: 7));
      case TaskRecurrence.monthly:
        final targetMonth = base.month + 1;
        final targetYear = base.year + (targetMonth > 12 ? 1 : 0);
        final normalizedMonth = targetMonth > 12 ? 1 : targetMonth;
        final daysInTargetMonth = DateTime(targetYear, normalizedMonth + 1, 0).day;
        final clampedDay = base.day > daysInTargetMonth ? daysInTargetMonth : base.day;
        return DateTime(targetYear, normalizedMonth, clampedDay);
      case TaskRecurrence.none:
        return null;
    }
  }

  TaskItem copyWith({
    String? id,
    String? title,
    String? notes,
    DateTime? dueDate,
    bool clearDueDate = false,
    int? dueTimeMinutes,
    bool clearDueTime = false,
    TaskRecurrence? recurrence,
    String? project,
    int? priority,
    List<SubTaskItem>? subtasks,
    List<AttachmentItem>? attachments,
    List<JournalVoiceNote>? voiceNotes,
    bool? isHighlight,
    bool? isCompleted,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
  }) {
    return TaskItem(
      id: id ?? this.id,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      dueTimeMinutes: clearDueTime ? null : (dueTimeMinutes ?? this.dueTimeMinutes),
      recurrence: recurrence ?? this.recurrence,
      project: project ?? this.project,
      priority: (priority ?? this.priority).clamp(1, 4),
      subtasks: subtasks ?? this.subtasks,
      attachments: attachments ?? this.attachments,
      voiceNotes: voiceNotes ?? this.voiceNotes,
      isHighlight: isHighlight ?? this.isHighlight,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? DateTime.now().toUtc(),
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'notes': notes,
      'dueDate': dueDate != null
          ? '${dueDate!.year.toString().padLeft(4, '0')}-${dueDate!.month.toString().padLeft(2, '0')}-${dueDate!.day.toString().padLeft(2, '0')}'
          : null,
      'dueTimeMinutes': dueTimeMinutes,
      'recurrence': recurrence.name,
      'project': project,
      'priority': priority,
      'subtasks': subtasks.map((s) => s.toJson()).toList(),
      'attachments': attachments.map((a) => a.toJson()).toList(),
      'voiceNotes': voiceNotes.map((v) => v.toJson()).toList(),
      'isHighlight': isHighlight,
      'isCompleted': isCompleted,
      'completedAt': completedAt?.toUtc().toIso8601String(),
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
      'deletedAt': deletedAt?.toUtc().toIso8601String(),
    };
  }

  factory TaskItem.fromJson(Map<String, dynamic> json) {
    DateTime? parsedDue;
    if (json['dueDate'] is String) {
      final parts = (json['dueDate'] as String).split('-');
      if (parts.length == 3) {
        parsedDue = DateTime(
          int.parse(parts[0]),
          int.parse(parts[1]),
          int.parse(parts[2]),
        );
      }
    }
    final recName = json['recurrence'] as String? ?? 'none';
    final rec = TaskRecurrence.values.firstWhere(
      (e) => e.name == recName,
      orElse: () => TaskRecurrence.none,
    );
    final rawAtt = json['attachments'] as List<dynamic>? ?? const [];
    final rawSub = json['subtasks'] as List<dynamic>? ?? const [];
    final rawVoice = json['voiceNotes'] as List<dynamic>? ?? const [];
    return TaskItem(
      id: json['id'] as String,
      title: json['title'] as String,
      notes: json['notes'] as String? ?? '',
      dueDate: parsedDue,
      dueTimeMinutes: json['dueTimeMinutes'] as int?,
      recurrence: rec,
      project: (json['project'] ?? json['category']) as String? ?? 'personal',
      priority: ((json['priority'] as num?)?.toInt() ?? 4).clamp(1, 4),
      subtasks: rawSub
          .map((e) => SubTaskItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      attachments: rawAtt
          .map((e) => AttachmentItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      voiceNotes: rawVoice
          .map((e) => JournalVoiceNote.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      isHighlight: json['isHighlight'] as bool? ?? false,
      isCompleted: json['isCompleted'] as bool? ?? false,
      completedAt: json['completedAt'] != null
          ? DateTime.parse(json['completedAt'] as String)
          : null,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      deletedAt: json['deletedAt'] != null
          ? DateTime.parse(json['deletedAt'] as String)
          : null,
    );
  }
}
