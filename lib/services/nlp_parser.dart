import '../models/attachment_item.dart';
import '../models/task_item.dart';

class ParsedTaskInput {
  final String cleanTitle;
  final DateTime? dueDate;
  final int? dueTimeMinutes;
  final int? endTimeMinutes;
  final String location;
  final TaskRecurrence recurrence;
  final String project;
  final bool isHighlight;
  final List<AttachmentItem> extractedLinks;
  final bool suggestsEvent;

  const ParsedTaskInput({
    required this.cleanTitle,
    this.dueDate,
    this.dueTimeMinutes,
    this.endTimeMinutes,
    this.location = '',
    this.recurrence = TaskRecurrence.none,
    this.project = 'personal',
    this.isHighlight = false,
    this.extractedLinks = const [],
    this.suggestsEvent = false,
  });
}

/// 100% offline Todoist-style natural language parser for both Tasks and Calendar Events.
/// Examples:
/// - "PDC Class 2pm-3pm @Classroom 3 #study"
/// - "Read Quran tomorrow at 6:30am #deen !"
/// - "Buy mechanical keyboard https://example.com/item #personal"
/// - "Team sync every week 10:00-11:00 @Zoom #work"
class NlpTaskParser {
  static ParsedTaskInput parse(String rawInput, {DateTime? referenceNow}) {
    final now = referenceNow ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var text = rawInput.trim();

    DateTime? dueDate;
    int? dueTimeMinutes;
    int? endTimeMinutes;
    var location = '';
    var recurrence = TaskRecurrence.none;
    var project = 'personal';
    var isHighlight = false;
    final extractedLinks = <AttachmentItem>[];

    // 1. Extract URLs (online class links, shopping links, docs)
    final urlRegex = RegExp(r'https?://[^\s]+', caseSensitive: false);
    final urlMatches = urlRegex.allMatches(text).toList();
    for (var i = 0; i < urlMatches.length; i++) {
      final url = urlMatches[i].group(0)!;
      final uri = Uri.tryParse(url);
      final host = (uri?.host ?? '').replaceFirst('www.', '');
      extractedLinks.add(
        AttachmentItem(
          id: 'link_${now.microsecondsSinceEpoch}_$i',
          label: host.isNotEmpty ? host : 'Open Link',
          uri: url,
          type: AttachmentType.link,
        ),
      );
    }
    if (urlMatches.isNotEmpty) {
      text = text.replaceAll(urlRegex, ' ');
    }

    // 2. Highlight marker: "!" or "#highlight"
    final highlightRegex = RegExp(r'(?:^|\s)(!|#highlight)(?=\s|$)', caseSensitive: false);
    if (highlightRegex.hasMatch(text)) {
      isHighlight = true;
      text = text.replaceAll(highlightRegex, ' ');
    }

    // 3. Any custom #project tag (e.g. #personal, #study, #deen, #fitness)
    final projRegex = RegExp(
      r'(?:^|\s)#([a-zA-Z0-9_]+)\b',
      caseSensitive: false,
    );
    final projMatch = projRegex.firstMatch(text);
    if (projMatch != null) {
      project = projMatch.group(1)!.toLowerCase();
      text = text.replaceFirst(projRegex, ' ');
    }

    // 4. Location marker: @Classroom 3, @Room 203, @Zoom (reads up to next #/!/time or end)
    final locRegex = RegExp(
      r'@([A-Za-z0-9][A-Za-z0-9 _\-.]{0,30}?)(?=\s+(?:#|!|today|tomorrow|mon|tue|wed|thu|fri|sat|sun|every|at\s+\d|\d{1,2}(?::\d{2})?\s*(?:am|pm|-))|$)',
      caseSensitive: false,
    );
    final locMatch = locRegex.firstMatch(text);
    if (locMatch != null) {
      location = locMatch.group(1)!.trim();
      text = text.replaceFirst(locRegex, ' ');
    }

    // 5. Recurrence patterns
    final dailyRegex = RegExp(r'\b(every\s+day|everyday|daily)\b', caseSensitive: false);
    final weekdayRegex = RegExp(r'\b(every\s+weekday|weekdays)\b', caseSensitive: false);
    final weeklyRegex = RegExp(r'\b(every\s+week|weekly)\b', caseSensitive: false);
    final monthlyRegex = RegExp(r'\b(every\s+month|monthly)\b', caseSensitive: false);

    if (dailyRegex.hasMatch(text)) {
      recurrence = TaskRecurrence.daily;
      text = text.replaceFirst(dailyRegex, ' ');
      dueDate ??= today;
    } else if (weekdayRegex.hasMatch(text)) {
      recurrence = TaskRecurrence.weekdays;
      text = text.replaceFirst(weekdayRegex, ' ');
      dueDate ??= today;
    } else if (weeklyRegex.hasMatch(text)) {
      recurrence = TaskRecurrence.weekly;
      text = text.replaceFirst(weeklyRegex, ' ');
      dueDate ??= today;
    } else if (monthlyRegex.hasMatch(text)) {
      recurrence = TaskRecurrence.monthly;
      text = text.replaceFirst(monthlyRegex, ' ');
      dueDate ??= today;
    }

    // 6. Time range patterns: "2pm-3pm", "2-3pm", "14:00-15:00", "from 2pm to 3:30pm"
    final rangeAmPm = RegExp(
      r'\b(?:from\s+)?(\d{1,2})(?::(\d{2}))?\s*(am|pm)?\s*(?:-|to)\s*(\d{1,2})(?::(\d{2}))?\s*(am|pm)\b',
      caseSensitive: false,
    );
    final rangeMil = RegExp(
      r'\b(?:from\s+)?([01]?\d|2[0-3]):([0-5]\d)\s*(?:-|to)\s*([01]?\d|2[0-3]):([0-5]\d)\b',
      caseSensitive: false,
    );

    final rAmPmMatch = rangeAmPm.firstMatch(text);
    if (rAmPmMatch != null) {
      var sh = int.parse(rAmPmMatch.group(1)!);
      final sm = int.tryParse(rAmPmMatch.group(2) ?? '0') ?? 0;
      final endMeridiem = rAmPmMatch.group(6)!.toLowerCase();
      final startMeridiem = (rAmPmMatch.group(3) ?? endMeridiem).toLowerCase();
      var eh = int.parse(rAmPmMatch.group(4)!);
      final em = int.tryParse(rAmPmMatch.group(5) ?? '0') ?? 0;

      if (sh >= 1 && sh <= 12 && eh >= 1 && eh <= 12) {
        if (startMeridiem == 'pm' && sh != 12) sh += 12;
        if (startMeridiem == 'am' && sh == 12) sh = 0;
        if (endMeridiem == 'pm' && eh != 12) eh += 12;
        if (endMeridiem == 'am' && eh == 12) eh = 0;
        dueTimeMinutes = sh * 60 + sm;
        endTimeMinutes = eh * 60 + em;
        text = text.replaceFirst(rangeAmPm, ' ');
      }
    } else {
      final rMilMatch = rangeMil.firstMatch(text);
      if (rMilMatch != null) {
        dueTimeMinutes = int.parse(rMilMatch.group(1)!) * 60 + int.parse(rMilMatch.group(2)!);
        endTimeMinutes = int.parse(rMilMatch.group(3)!) * 60 + int.parse(rMilMatch.group(4)!);
        text = text.replaceFirst(rangeMil, ' ');
      }
    }

    // 7. Single time patterns if no range matched
    if (dueTimeMinutes == null) {
      final amPmRegex = RegExp(
        r'\b(?:at\s+)?(\d{1,2})(?::(\d{2}))?\s*(am|pm)\b',
        caseSensitive: false,
      );
      final amPmMatch = amPmRegex.firstMatch(text);
      if (amPmMatch != null) {
        var hour = int.parse(amPmMatch.group(1)!);
        final minute = int.tryParse(amPmMatch.group(2) ?? '0') ?? 0;
        final meridiem = amPmMatch.group(3)!.toLowerCase();
        if (hour >= 1 && hour <= 12 && minute >= 0 && minute < 60) {
          if (meridiem == 'pm' && hour != 12) hour += 12;
          if (meridiem == 'am' && hour == 12) hour = 0;
          dueTimeMinutes = hour * 60 + minute;
          text = text.replaceFirst(amPmRegex, ' ');
        }
      } else {
        final militaryRegex = RegExp(r'\b(?:at\s+)?([01]?\d|2[0-3]):([0-5]\d)\b', caseSensitive: false);
        final milMatch = militaryRegex.firstMatch(text);
        if (milMatch != null) {
          final hour = int.parse(milMatch.group(1)!);
          final minute = int.parse(milMatch.group(2)!);
          dueTimeMinutes = hour * 60 + minute;
          text = text.replaceFirst(militaryRegex, ' ');
        }
      }
    }

    // Named times of day
    if (dueTimeMinutes == null) {
      final namedTimes = <String, int>{
        'morning': 7 * 60,
        'noon': 12 * 60,
        'afternoon': 15 * 60,
        'evening': 18 * 60,
        'tonight': 20 * 60,
        'night': 21 * 60,
      };
      for (final entry in namedTimes.entries) {
        final r = RegExp('\\b(?:in\\s+the\\s+|at\\s+)?${entry.key}\\b', caseSensitive: false);
        if (r.hasMatch(text)) {
          dueTimeMinutes = entry.value;
          if (entry.key == 'tonight') dueDate ??= today;
          text = text.replaceFirst(r, ' ');
          break;
        }
      }
    }

    // 8. Relative dates
    final todayRegex = RegExp(r'\b(today|tod)\b', caseSensitive: false);
    final tomorrowRegex = RegExp(r'\b(tomorrow|tom|tmr)\b', caseSensitive: false);
    final inDaysRegex = RegExp(r'\bin\s+(\d+)\s+days?\b', caseSensitive: false);
    final nextWeekRegex = RegExp(r'\bnext\s+week\b', caseSensitive: false);

    if (tomorrowRegex.hasMatch(text)) {
      dueDate = today.add(const Duration(days: 1));
      text = text.replaceFirst(tomorrowRegex, ' ');
    } else if (todayRegex.hasMatch(text)) {
      dueDate = today;
      text = text.replaceFirst(todayRegex, ' ');
    } else if (inDaysRegex.hasMatch(text)) {
      final m = inDaysRegex.firstMatch(text)!;
      dueDate = today.add(Duration(days: int.parse(m.group(1)!)));
      text = text.replaceFirst(inDaysRegex, ' ');
    } else if (nextWeekRegex.hasMatch(text)) {
      dueDate = today.add(const Duration(days: 7));
      text = text.replaceFirst(nextWeekRegex, ' ');
    } else {
      final weekdays = <String, int>{
        'monday': DateTime.monday,
        'mon': DateTime.monday,
        'tuesday': DateTime.tuesday,
        'tue': DateTime.tuesday,
        'wednesday': DateTime.wednesday,
        'wed': DateTime.wednesday,
        'thursday': DateTime.thursday,
        'thu': DateTime.thursday,
        'friday': DateTime.friday,
        'fri': DateTime.friday,
        'saturday': DateTime.saturday,
        'sat': DateTime.saturday,
        'sunday': DateTime.sunday,
        'sun': DateTime.sunday,
      };
      final wdRegex = RegExp(
        r'\b(?:(next|on)\s+)?(monday|mon|tuesday|tue|wednesday|wed|thursday|thu|friday|fri|saturday|sat|sunday|sun)\b',
        caseSensitive: false,
      );
      final wdMatch = wdRegex.firstMatch(text);
      if (wdMatch != null) {
        final targetWd = weekdays[wdMatch.group(2)!.toLowerCase()]!;
        var delta = (targetWd - today.weekday) % 7;
        if (delta <= 0) delta += 7;
        dueDate = today.add(Duration(days: delta));
        text = text.replaceFirst(wdRegex, ' ');
      }
    }

    if (dueTimeMinutes != null && dueDate == null) {
      dueDate = today;
    }

    final cleanTitle = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    final suggestsEvent = endTimeMinutes != null || location.isNotEmpty;

    return ParsedTaskInput(
      cleanTitle: cleanTitle.isEmpty ? rawInput.trim() : cleanTitle,
      dueDate: dueDate,
      dueTimeMinutes: dueTimeMinutes,
      endTimeMinutes: endTimeMinutes,
      location: location,
      recurrence: recurrence,
      project: project,
      isHighlight: isHighlight,
      extractedLinks: extractedLinks,
      suggestsEvent: suggestsEvent,
    );
  }
}
