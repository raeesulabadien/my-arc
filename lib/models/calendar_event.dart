import 'attachment_item.dart';
import 'task_item.dart';

/// Sync-ready Calendar Event (e.g., "PDC Class, 2:00 PM – 3:00 PM, Classroom 3").
/// Holds start/end times, location, notes, clickable links, and quick-open file references (PDF, PSD, etc.).
class CalendarEvent {
  final String id;
  final String title;
  final DateTime date; // Local calendar date
  final int startTimeMinutes; // Minutes since midnight
  final int endTimeMinutes; // Minutes since midnight
  final String location;
  final String notes;
  final String project; // personal, study, work, home, social, deen
  final TaskRecurrence recurrence;
  final List<AttachmentItem> attachments;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const CalendarEvent({
    required this.id,
    required this.title,
    required this.date,
    required this.startTimeMinutes,
    required this.endTimeMinutes,
    this.location = '',
    this.notes = '',
    this.project = 'personal',
    this.recurrence = TaskRecurrence.none,
    this.attachments = const [],
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  bool get isDeleted => deletedAt != null;

  bool occursOn(DateTime day) {
    final target = DateTime(day.year, day.month, day.day);
    final base = DateTime(date.year, date.month, date.day);
    if (target.isBefore(base)) return false;
    if (target == base) return true;

    switch (recurrence) {
      case TaskRecurrence.none:
        return false;
      case TaskRecurrence.daily:
        return true;
      case TaskRecurrence.weekdays:
        return target.weekday != DateTime.saturday &&
            target.weekday != DateTime.sunday;
      case TaskRecurrence.weekly:
        return target.weekday == base.weekday;
      case TaskRecurrence.monthly:
        return target.day == base.day;
    }
  }

  String get formattedTimeRange =>
      '${_fmtMins(startTimeMinutes)} – ${_fmtMins(endTimeMinutes)}';

  static String _fmtMins(int mins) {
    final h24 = (mins ~/ 60) % 24;
    final m = mins % 60;
    final period = h24 >= 12 ? 'PM' : 'AM';
    final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
    return '$h12:${m.toString().padLeft(2, '0')} $period';
  }

  CalendarEvent copyWith({
    String? title,
    DateTime? date,
    int? startTimeMinutes,
    int? endTimeMinutes,
    String? location,
    String? notes,
    String? project,
    TaskRecurrence? recurrence,
    List<AttachmentItem>? attachments,
    DateTime? updatedAt,
    DateTime? deletedAt,
  }) {
    return CalendarEvent(
      id: id,
      title: title ?? this.title,
      date: date ?? this.date,
      startTimeMinutes: startTimeMinutes ?? this.startTimeMinutes,
      endTimeMinutes: endTimeMinutes ?? this.endTimeMinutes,
      location: location ?? this.location,
      notes: notes ?? this.notes,
      project: project ?? this.project,
      recurrence: recurrence ?? this.recurrence,
      attachments: attachments ?? this.attachments,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now().toUtc(),
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'date':
            '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
        'startTimeMinutes': startTimeMinutes,
        'endTimeMinutes': endTimeMinutes,
        'location': location,
        'notes': notes,
        'project': project,
        'recurrence': recurrence.name,
        'attachments': attachments.map((a) => a.toJson()).toList(),
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'deletedAt': deletedAt?.toUtc().toIso8601String(),
      };

  factory CalendarEvent.fromJson(Map<String, dynamic> json) {
    final parts = (json['date'] as String).split('-');
    final parsedDate = DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
    final recName = json['recurrence'] as String? ?? 'none';
    final rawAtt = json['attachments'] as List<dynamic>? ?? const [];
    return CalendarEvent(
      id: json['id'] as String,
      title: json['title'] as String,
      date: parsedDate,
      startTimeMinutes: json['startTimeMinutes'] as int? ?? 9 * 60,
      endTimeMinutes: json['endTimeMinutes'] as int? ?? 10 * 60,
      location: json['location'] as String? ?? '',
      notes: json['notes'] as String? ?? '',
      project: json['project'] as String? ?? 'personal',
      recurrence: TaskRecurrence.values.firstWhere(
        (r) => r.name == recName,
        orElse: () => TaskRecurrence.none,
      ),
      attachments: rawAtt
          .map((e) => AttachmentItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      deletedAt: json['deletedAt'] != null
          ? DateTime.parse(json['deletedAt'] as String)
          : null,
    );
  }
}
