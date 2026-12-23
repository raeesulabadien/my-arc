/// Energy feeling after a focus session (Feel-Good Productivity "Energize" loop).
enum EnergyTag { energized, neutral, drained }

enum FocusMode { fiveMin, pomodoro, deepWork, custom }

/// Sync-ready Focus / Pomodoro session log.
class FocusSession {
  final String id;
  final String? linkedTaskId;
  final String title;
  final FocusMode mode;
  final DateTime startedAt;
  final int durationSeconds;
  final EnergyTag? energyTag;
  final DateTime updatedAt;

  const FocusSession({
    required this.id,
    this.linkedTaskId,
    required this.title,
    required this.mode,
    required this.startedAt,
    required this.durationSeconds,
    this.energyTag,
    required this.updatedAt,
  });

  bool isOnDay(DateTime day) {
    final local = startedAt.toLocal();
    return local.year == day.year &&
        local.month == day.month &&
        local.day == day.day;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'linkedTaskId': linkedTaskId,
        'title': title,
        'mode': mode.name,
        'startedAt': startedAt.toUtc().toIso8601String(),
        'durationSeconds': durationSeconds,
        'energyTag': energyTag?.name,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory FocusSession.fromJson(Map<String, dynamic> json) {
    final modeName = json['mode'] as String? ?? 'pomodoro';
    final energyName = json['energyTag'] as String?;
    return FocusSession(
      id: json['id'] as String,
      linkedTaskId: json['linkedTaskId'] as String?,
      title: json['title'] as String? ?? 'Focus Session',
      mode: FocusMode.values.firstWhere(
        (m) => m.name == modeName,
        orElse: () => FocusMode.pomodoro,
      ),
      startedAt: DateTime.parse(json['startedAt'] as String),
      durationSeconds: json['durationSeconds'] as int? ?? 300,
      energyTag: energyName != null
          ? EnergyTag.values.firstWhere(
              (e) => e.name == energyName,
              orElse: () => EnergyTag.neutral,
            )
          : null,
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }
}
