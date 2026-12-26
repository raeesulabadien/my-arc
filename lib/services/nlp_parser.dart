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
  final int priority; // 1..4
  final bool isHighlight;
  final bool projectLearnedFromHistory;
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
    this.priority = 4,
    this.isHighlight = false,
    this.projectLearnedFromHistory = false,
    this.extractedLinks = const [],
    this.suggestsEvent = false,
  });
}

/// 100% offline adaptive Todoist-style natural language parser with local user-query learning!
/// Parses dates, relative offsets ("in 2 hours", "this weekend"), time ranges, priorities (p1..p4),
/// recurrences ("every weekday", "every monday"), #projects, @locations, ! highlights, and URLs —
/// and learns keyword -> project habits from the user's own past tasks.
class NlpTaskParser {
  static const Set<String> _stopwords = {
    'the', 'and', 'for', 'with', 'from', 'that', 'this', 'have', 'will',
    'into', 'your', 'about', 'make', 'take', 'read', 'check', 'send',
    'open', 'finish', 'start', 'complete', 'new', 'some', 'more',
  };

  /// Built-in semantic hints before the user builds personal history.
  static const Map<String, String> _seedHints = {
    'quran': 'deen',
    'surah': 'deen',
    'fajr': 'deen',
    'namaz': 'deen',
    'prayer': 'deen',
    'masjid': 'deen',
    'jumuah': 'deen',
    'dhikr': 'deen',
    'class': 'study',
    'lecture': 'study',
    'exam': 'study',
    'quiz': 'study',
    'assignment': 'study',
    'homework': 'study',
    'lab': 'study',
    'study': 'study',
    'thesis': 'study',
    'meeting': 'work',
    'client': 'work',
    'deploy': 'work',
    'report': 'work',
    'invoice': 'work',
    'sprint': 'work',
    'standup': 'work',
    'groceries': 'home',
    'milk': 'home',
    'clean': 'home',
    'laundry': 'home',
    'kitchen': 'home',
    'dinner': 'social',
    'call': 'social',
    'birthday': 'social',
    'visit': 'social',
  };

  /// Tokenizes meaningful keywords from a task title so My Arc learns user habits over time.
  static List<String> extractKeywords(String title) {
    return title
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.length >= 3 && !_stopwords.contains(w) && int.tryParse(w) == null)
        .toList();
  }

  /// Updates the user's personal keyword -> project memory map (capped cleanly at 400 entries).
  static Map<String, String> learnFromTask({
    required String cleanTitle,
    required String project,
    required Map<String, String> currentMemory,
    Set<String>? validProjectIds,
  }) {
    final proj = project.trim().toLowerCase();
    if (proj.isEmpty) return currentMemory;
    if (validProjectIds != null && !validProjectIds.contains(proj)) {
      return currentMemory;
    }
    final next = Map<String, String>.from(currentMemory);
    final words = extractKeywords(cleanTitle);
    for (final w in words.take(5)) {
      next.remove(w); // refresh insertion order (LRU)
      next[w] = proj;
    }
    while (next.length > 400) {
      next.remove(next.keys.first);
    }
    return next;
  }

  static ParsedTaskInput parse(
    String rawInput, {
    DateTime? referenceNow,
    String? defaultProject,
    Map<String, String> learnedMemory = const {},
    Set<String>? validProjectIds,
  }) {
    final now = referenceNow ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var text = rawInput.trim();

    DateTime? dueDate;
    int? dueTimeMinutes;
    int? endTimeMinutes;
    var location = '';
    var recurrence = TaskRecurrence.none;
    var explicitProject = false;
    var project = (defaultProject != null && defaultProject.trim().isNotEmpty)
        ? defaultProject.trim().toLowerCase()
        : 'personal';
    var priority = 4;
    var isHighlight = false;
    var learnedHit = false;
    final extractedLinks = <AttachmentItem>[];

    // 1. Extract URLs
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

    // 2. Priority markers: p1 / p2 / p3 / p4 or !!! / !!
    final prioToken = RegExp(r'(?:^|\s)(p[1-4]|!!!|!!)(?=\s|$)', caseSensitive: false);
    final prioMatch = prioToken.firstMatch(text);
    if (prioMatch != null) {
      final tok = prioMatch.group(1)!.toLowerCase();
      priority = switch (tok) {
        'p1' || '!!!' => 1,
        'p2' || '!!' => 2,
        'p3' => 3,
        _ => 4,
      };
      if (priority == 1) isHighlight = true;
      text = text.replaceFirst(prioToken, ' ');
    }

    // 3. Highlight marker: "!" or "#highlight"
    final highlightRegex = RegExp(r'(?:^|\s)(!|#highlight)(?=\s|$)', caseSensitive: false);
    if (highlightRegex.hasMatch(text)) {
      isHighlight = true;
      text = text.replaceAll(highlightRegex, ' ');
    }

    // 4. Explicit #project tag
    final projRegex = RegExp(r'(?:^|\s)#([a-zA-Z0-9_]+)\b', caseSensitive: false);
    final projMatch = projRegex.firstMatch(text);
    if (projMatch != null) {
      project = projMatch.group(1)!.toLowerCase();
      explicitProject = true;
      text = text.replaceFirst(projRegex, ' ');
    }

    // 5. Location marker: @Classroom 3, @Zoom
    final locRegex = RegExp(
      r'@([A-Za-z0-9][A-Za-z0-9 _\-.]{0,30}?)(?=\s+(?:#|!|p[1-4]\b|today|tomorrow|tmr|mon|tue|wed|thu|fri|sat|sun|every|in\s+\d|at\s+\d|\d{1,2}(?::\d{2})?\s*(?:am|pm|-))|$)',
      caseSensitive: false,
    );
    final locMatch = locRegex.firstMatch(text);
    if (locMatch != null) {
      location = locMatch.group(1)!.trim();
      text = text.replaceFirst(locRegex, ' ');
    }

    // 6. Recurrence patterns (including "every monday", "every fri", etc.)
    final dailyRegex = RegExp(r'\b(every\s+day|everyday|daily)\b', caseSensitive: false);
    final weekdayRegex = RegExp(r'\b(every\s+weekday|weekdays)\b', caseSensitive: false);
    final weeklyDayRegex = RegExp(
      r'\bevery\s+(monday|mon|tuesday|tue|wednesday|wed|thursday|thu|friday|fri|saturday|sat|sunday|sun)\b',
      caseSensitive: false,
    );
    final weeklyRegex = RegExp(r'\b(every\s+week|weekly)\b', caseSensitive: false);
    final monthlyRegex = RegExp(r'\b(every\s+month|monthly)\b', caseSensitive: false);

    const weekdaysMap = <String, int>{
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

    if (dailyRegex.hasMatch(text)) {
      recurrence = TaskRecurrence.daily;
      text = text.replaceFirst(dailyRegex, ' ');
      dueDate ??= today;
    } else if (weekdayRegex.hasMatch(text)) {
      recurrence = TaskRecurrence.weekdays;
      text = text.replaceFirst(weekdayRegex, ' ');
      dueDate ??= today;
    } else if (weeklyDayRegex.hasMatch(text)) {
      final m = weeklyDayRegex.firstMatch(text)!;
      final targetWd = weekdaysMap[m.group(1)!.toLowerCase()]!;
      var delta = (targetWd - today.weekday) % 7;
      dueDate = today.add(Duration(days: delta));
      recurrence = TaskRecurrence.weekly;
      text = text.replaceFirst(weeklyDayRegex, ' ');
    } else if (weeklyRegex.hasMatch(text)) {
      recurrence = TaskRecurrence.weekly;
      text = text.replaceFirst(weeklyRegex, ' ');
      dueDate ??= today;
    } else if (monthlyRegex.hasMatch(text)) {
      recurrence = TaskRecurrence.monthly;
      text = text.replaceFirst(monthlyRegex, ' ');
      dueDate ??= today;
    }

    // 7. Relative "in X hours / mins" offset
    final inHoursRegex = RegExp(r'\bin\s+(\d{1,2})\s*(?:hours?|hrs?|h)\b', caseSensitive: false);
    final inMinsRegex = RegExp(r'\bin\s+(\d{1,3})\s*(?:minutes?|mins?|m)\b', caseSensitive: false);
    if (inHoursRegex.hasMatch(text)) {
      final hrs = int.parse(inHoursRegex.firstMatch(text)!.group(1)!);
      final target = now.add(Duration(hours: hrs));
      dueDate = DateTime(target.year, target.month, target.day);
      dueTimeMinutes = target.hour * 60 + target.minute;
      text = text.replaceFirst(inHoursRegex, ' ');
    } else if (inMinsRegex.hasMatch(text)) {
      final mins = int.parse(inMinsRegex.firstMatch(text)!.group(1)!);
      final target = now.add(Duration(minutes: mins));
      dueDate = DateTime(target.year, target.month, target.day);
      dueTimeMinutes = target.hour * 60 + target.minute;
      text = text.replaceFirst(inMinsRegex, ' ');
    }

    // 8. Time range patterns: "2pm-3pm", "14:00-15:00"
    final rangeAmPm = RegExp(
      r'\b(?:from\s+)?(\d{1,2})(?::(\d{2}))?\s*(am|pm)?\s*(?:-|to)\s*(\d{1,2})(?::(\d{2}))?\s*(am|pm)\b',
      caseSensitive: false,
    );
    final rangeMil = RegExp(
      r'\b(?:from\s+)?([01]?\d|2[0-3]):([0-5]\d)\s*(?:-|to)\s*([01]?\d|2[0-3]):([0-5]\d)\b',
      caseSensitive: false,
    );

    if (dueTimeMinutes == null) {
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
          dueTimeMinutes =
              int.parse(rMilMatch.group(1)!) * 60 + int.parse(rMilMatch.group(2)!);
          endTimeMinutes =
              int.parse(rMilMatch.group(3)!) * 60 + int.parse(rMilMatch.group(4)!);
          text = text.replaceFirst(rangeMil, ' ');
        }
      }
    }

    // 9. Single time patterns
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
        final militaryRegex =
            RegExp(r'\b(?:at\s+)?([01]?\d|2[0-3]):([0-5]\d)\b', caseSensitive: false);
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
      const namedTimes = <String, int>{
        'morning': 7 * 60,
        'noon': 12 * 60,
        'afternoon': 15 * 60,
        'evening': 18 * 60,
        'tonight': 20 * 60,
        'night': 21 * 60,
      };
      for (final entry in namedTimes.entries) {
        final r =
            RegExp('\\b(?:in\\s+the\\s+|at\\s+)?${entry.key}\\b', caseSensitive: false);
        if (r.hasMatch(text)) {
          dueTimeMinutes = entry.value;
          if (entry.key == 'tonight') dueDate ??= today;
          text = text.replaceFirst(r, ' ');
          break;
        }
      }
    }

    // 10. Relative dates
    final todayRegex = RegExp(r'\b(today|tod)\b', caseSensitive: false);
    final tomorrowRegex = RegExp(r'\b(tomorrow|tom|tmr)\b', caseSensitive: false);
    final inDaysRegex = RegExp(r'\bin\s+(\d+)\s+days?\b', caseSensitive: false);
    final weekendRegex = RegExp(r'\b(?:this\s+)?weekend\b', caseSensitive: false);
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
    } else if (weekendRegex.hasMatch(text)) {
      var delta = (DateTime.saturday - today.weekday) % 7;
      if (delta <= 0) delta += 7;
      dueDate = today.add(Duration(days: delta));
      text = text.replaceFirst(weekendRegex, ' ');
    } else if (nextWeekRegex.hasMatch(text)) {
      dueDate = today.add(const Duration(days: 7));
      text = text.replaceFirst(nextWeekRegex, ' ');
    } else if (dueDate == null) {
      final wdRegex = RegExp(
        r'\b(?:(next|on)\s+)?(monday|mon|tuesday|tue|wednesday|wed|thursday|thu|friday|fri|saturday|sat|sunday|sun)\b',
        caseSensitive: false,
      );
      final wdMatch = wdRegex.firstMatch(text);
      if (wdMatch != null) {
        final targetWd = weekdaysMap[wdMatch.group(2)!.toLowerCase()]!;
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
    final finalTitle = cleanTitle.isEmpty ? rawInput.trim() : cleanTitle;

    // 11. Adaptive project prediction (when user didn't explicitly type #project and isn't inside a specific project filter)
    if (!explicitProject && (defaultProject == null || defaultProject.isEmpty)) {
      final words = extractKeywords(finalTitle);
      String? predicted;
      for (final w in words) {
        final learned = learnedMemory[w];
        if (learned != null &&
            (validProjectIds == null || validProjectIds.contains(learned))) {
          predicted = learned;
          break;
        }
      }
      predicted ??= words
          .map((w) => _seedHints[w])
          .whereType<String>()
          .where((p) => validProjectIds == null || validProjectIds.contains(p))
          .firstOrNull;
      if (predicted != null) {
        project = predicted;
        learnedHit = true;
      }
    }

    final suggestsEvent = endTimeMinutes != null || location.isNotEmpty;

    return ParsedTaskInput(
      cleanTitle: finalTitle,
      dueDate: dueDate,
      dueTimeMinutes: dueTimeMinutes,
      endTimeMinutes: endTimeMinutes,
      location: location,
      recurrence: recurrence,
      project: project,
      priority: priority,
      isHighlight: isHighlight,
      projectLearnedFromHistory: learnedHit,
      extractedLinks: extractedLinks,
      suggestsEvent: suggestsEvent,
    );
  }
}
