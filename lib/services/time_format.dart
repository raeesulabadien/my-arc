/// Shared 12-hour time formatting utilities for My Arc (e.g., "1:00 PM", never "13:00").
class ArcTimeFormat {
  /// Formats minutes since midnight (0..1439) as "2:00 PM" or "5:30 AM".
  static String fromMinutes(int mins) {
    final h24 = (mins ~/ 60) % 24;
    final m = mins % 60;
    final period = h24 >= 12 ? 'PM' : 'AM';
    final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
    return '$h12:${m.toString().padLeft(2, '0')} $period';
  }

  /// Formats an hour integer (0..23) as "12 AM", "1 PM", etc.
  static String hourLabel(int hour24) {
    final h = hour24 % 24;
    final period = h >= 12 ? 'PM' : 'AM';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12 $period';
  }

  /// Converts stored "HH:mm" (e.g. "16:15") to "4:15 PM".
  static String fromHHmm(String hhMm) {
    final mins = parseHHmmToMinutes(hhMm);
    if (mins == null) return hhMm;
    return fromMinutes(mins);
  }

  /// Parses "HH:mm" into minutes since midnight.
  static int? parseHHmmToMinutes(String hhMm) {
    final parts = hhMm.split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0].trim());
    final m = int.tryParse(parts[1].trim());
    if (h == null || m == null) return null;
    return h * 60 + m;
  }
}
