/// Namaz daily prayer status (richer than a simple checkbox).
enum PrayerStatus { none, onTime, jamaah, qaza, missed }

extension PrayerStatusLabel on PrayerStatus {
  String get shortLabel => switch (this) {
        PrayerStatus.none => '—',
        PrayerStatus.onTime => 'On time',
        PrayerStatus.jamaah => 'Jama\'ah',
        PrayerStatus.qaza => 'Qaza',
        PrayerStatus.missed => 'Missed',
      };

  bool get isCompleted =>
      this == PrayerStatus.onTime ||
      this == PrayerStatus.jamaah ||
      this == PrayerStatus.qaza;
}

/// Traditional Quran Para portion presets requested by user.
class QuranPortionPreset {
  final String label;
  final double paras;

  const QuranPortionPreset(this.label, this.paras);

  static const List<QuranPortionPreset> presets = [
    QuranPortionPreset('Rubah (¼)', 0.25),
    QuranPortionPreset('Nifs (½)', 0.50),
    QuranPortionPreset('Khulasah (¾)', 0.75),
    QuranPortionPreset('Mukammal (1)', 1.00),
    QuranPortionPreset('1.25 Para', 1.25),
    QuranPortionPreset('1.5 Para', 1.50),
    QuranPortionPreset('2 Paras', 2.00),
  ];
}

enum HabitType { quranPara, bookPages, exercise, custom }

/// Sync-ready Habit definition.
class HabitItem {
  final String id;
  final String name;
  final HabitType type;
  final String unit; // 'Para', 'pages', 'min', 'times'
  final double dailyGoal;
  final int colorValue;
  final String subtitle; // e.g., current book name
  final int totalBookPages; // for bookPages habit
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const HabitItem({
    required this.id,
    required this.name,
    required this.type,
    required this.unit,
    required this.dailyGoal,
    required this.colorValue,
    this.subtitle = '',
    this.totalBookPages = 0,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  bool get isDeleted => deletedAt != null;

  HabitItem copyWith({
    String? name,
    double? dailyGoal,
    int? colorValue,
    String? subtitle,
    int? totalBookPages,
    DateTime? updatedAt,
    DateTime? deletedAt,
  }) {
    return HabitItem(
      id: id,
      name: name ?? this.name,
      type: type,
      unit: unit,
      dailyGoal: dailyGoal ?? this.dailyGoal,
      colorValue: colorValue ?? this.colorValue,
      subtitle: subtitle ?? this.subtitle,
      totalBookPages: totalBookPages ?? this.totalBookPages,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now().toUtc(),
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'unit': unit,
        'dailyGoal': dailyGoal,
        'colorValue': colorValue,
        'subtitle': subtitle,
        'totalBookPages': totalBookPages,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'deletedAt': deletedAt?.toUtc().toIso8601String(),
      };

  factory HabitItem.fromJson(Map<String, dynamic> json) {
    final typeName = json['type'] as String? ?? 'custom';
    return HabitItem(
      id: json['id'] as String,
      name: json['name'] as String,
      type: HabitType.values.firstWhere(
        (t) => t.name == typeName,
        orElse: () => HabitType.custom,
      ),
      unit: json['unit'] as String? ?? 'times',
      dailyGoal: (json['dailyGoal'] as num?)?.toDouble() ?? 1.0,
      colorValue: json['colorValue'] as int? ?? 0xFF10B981,
      subtitle: json['subtitle'] as String? ?? '',
      totalBookPages: json['totalBookPages'] as int? ?? 0,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      deletedAt: json['deletedAt'] != null
          ? DateTime.parse(json['deletedAt'] as String)
          : null,
    );
  }
}

/// Sync-ready daily log entry for a Habit.
class HabitLog {
  final String id;
  final String habitId;
  final String dateKey; // YYYY-MM-DD
  final double value;
  final String label; // e.g., "Rubah (¼)"
  final DateTime updatedAt;

  const HabitLog({
    required this.id,
    required this.habitId,
    required this.dateKey,
    required this.value,
    this.label = '',
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'habitId': habitId,
        'dateKey': dateKey,
        'value': value,
        'label': label,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory HabitLog.fromJson(Map<String, dynamic> json) => HabitLog(
        id: json['id'] as String,
        habitId: json['habitId'] as String,
        dateKey: json['dateKey'] as String,
        value: (json['value'] as num).toDouble(),
        label: json['label'] as String? ?? '',
        updatedAt: DateTime.parse(json['updatedAt'] as String),
      );
}
