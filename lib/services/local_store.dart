import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/calendar_event.dart';
import '../models/focus_session.dart';
import '../models/habit_models.dart';
import '../models/journal_models.dart';
import '../models/note_item.dart';
import '../models/project_tag.dart';
import '../models/task_item.dart';
import 'vault_crypto.dart';

/// 100% offline-first local storage engine for My Arc.
class LocalStore {
  static const _tasksKey = 'my_arc_tasks_v1';
  static const _eventsKey = 'my_arc_events_v1';
  static const _focusKey = 'my_arc_focus_v1';
  static const _projectsKey = 'my_arc_projects_v1';
  static const _habitsKey = 'my_arc_habits_v1';
  static const _habitLogsKey = 'my_arc_habit_logs_v1';
  static const _prayerTimesKey = 'my_arc_prayer_times_v1';
  static const _prayerLogsKey = 'my_arc_prayer_logs_v1';
  static const _prayerUpdatedAtKey = 'my_arc_prayer_updated_at_v1';
  static const _themeKey = 'my_arc_theme_mode_v1';
  static const _accentKey = 'my_arc_accent_preset_v1';
  static const _introSeededKey = 'my_arc_intro_seeded_v1';
  static const _soundKey = 'my_arc_sound_enabled_v1';
  static const _batteryKey = 'my_arc_battery_saving_v1';
  static const _notificationsKey = 'my_arc_notifications_enabled_v1';
  static const _profileKey = 'my_arc_profile_v1';
  static const _vaultConfigKey = 'my_arc_vault_config_v1';
  static const _vaultUpdatedAtKey = 'my_arc_vault_updated_at_v1';
  static const _journalRecordsKey = 'my_arc_journal_records_v1';
  static const _notesKey = 'my_arc_notes_v1';
  static const _nlpMemoryKey = 'my_arc_nlp_memory_v1';
  static const _onboardingKey = 'my_arc_onboarding_done_v1';
  static const _notifPrefsKey = 'my_arc_notif_prefs_v1';

  late final SharedPreferences _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  List<TaskItem> loadTasks() {
    final raw = _prefs.getString(_tasksKey);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list.map((e) => TaskItem.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> saveTasks(List<TaskItem> tasks) async {
    await _prefs.setString(_tasksKey, jsonEncode(tasks.map((t) => t.toJson()).toList()));
  }

  List<CalendarEvent> loadEvents() {
    final raw = _prefs.getString(_eventsKey);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list.map((e) => CalendarEvent.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> saveEvents(List<CalendarEvent> events) async {
    await _prefs.setString(_eventsKey, jsonEncode(events.map((e) => e.toJson()).toList()));
  }

  List<FocusSession> loadFocusSessions() {
    final raw = _prefs.getString(_focusKey);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list.map((e) => FocusSession.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> saveFocusSessions(List<FocusSession> sessions) async {
    await _prefs.setString(_focusKey, jsonEncode(sessions.map((s) => s.toJson()).toList()));
  }

  List<ProjectTag> loadProjects() {
    final raw = _prefs.getString(_projectsKey);
    if (raw == null || raw.isEmpty) return List<ProjectTag>.from(ProjectTag.defaults);
    final list = jsonDecode(raw) as List<dynamic>;
    return list.map((e) => ProjectTag.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> saveProjects(List<ProjectTag> projects) async {
    await _prefs.setString(_projectsKey, jsonEncode(projects.map((p) => p.toJson()).toList()));
  }

  List<HabitItem> loadHabits() {
    final raw = _prefs.getString(_habitsKey);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list.map((e) => HabitItem.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> saveHabits(List<HabitItem> habits) async {
    await _prefs.setString(_habitsKey, jsonEncode(habits.map((h) => h.toJson()).toList()));
  }

  List<HabitLog> loadHabitLogs() {
    final raw = _prefs.getString(_habitLogsKey);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list.map((e) => HabitLog.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> saveHabitLogs(List<HabitLog> logs) async {
    await _prefs.setString(_habitLogsKey, jsonEncode(logs.map((l) => l.toJson()).toList()));
  }

  Map<String, String> loadPrayerTimes() {
    final raw = _prefs.getString(_prayerTimesKey);
    if (raw == null || raw.isEmpty) {
      return {
        'Fajr': '05:30',
        'Dhuhr': '12:45',
        'Asr': '16:15',
        'Maghrib': '17:45',
        'Isha': '19:15',
      };
    }
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map((k, v) => MapEntry(k, v.toString()));
  }

  Future<void> savePrayerTimes(Map<String, String> times) async {
    await _prefs.setString(_prayerTimesKey, jsonEncode(times));
  }

  /// dateKey (YYYY-MM-DD) -> { prayerName: statusName }
  Map<String, Map<String, String>> loadPrayerLogs() {
    final raw = _prefs.getString(_prayerLogsKey);
    if (raw == null || raw.isEmpty) return {};
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map(
      (day, map) => MapEntry(
        day,
        (map as Map<String, dynamic>).map((k, v) => MapEntry(k, v.toString())),
      ),
    );
  }

  Future<void> savePrayerLogs(Map<String, Map<String, String>> logs) async {
    await _prefs.setString(_prayerLogsKey, jsonEncode(logs));
  }

  /// "YYYY-MM-DD|PrayerName" -> UTC ISO-8601 timestamp for conflict-free LWW sync.
  Map<String, String> loadPrayerUpdatedAt() {
    final raw = _prefs.getString(_prayerUpdatedAtKey);
    if (raw == null || raw.isEmpty) return {};
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map((k, v) => MapEntry(k, v.toString()));
  }

  Future<void> savePrayerUpdatedAt(Map<String, String> map) async {
    await _prefs.setString(_prayerUpdatedAtKey, jsonEncode(map));
  }

  String loadThemeMode() => _prefs.getString(_themeKey) ?? 'dark';
  Future<void> saveThemeMode(String mode) => _prefs.setString(_themeKey, mode);

  bool loadSoundEnabled() => _prefs.getBool(_soundKey) ?? true;
  Future<void> saveSoundEnabled(bool enabled) => _prefs.setBool(_soundKey, enabled);

  bool loadBatterySaving() => _prefs.getBool(_batteryKey) ?? false;
  Future<void> saveBatterySaving(bool enabled) => _prefs.setBool(_batteryKey, enabled);

  bool loadNotificationsEnabled() => _prefs.getBool(_notificationsKey) ?? true;
  Future<void> saveNotificationsEnabled(bool enabled) =>
      _prefs.setBool(_notificationsKey, enabled);

  Map<String, String> loadProfile() {
    final raw = _prefs.getString(_profileKey);
    if (raw == null || raw.isEmpty) {
      return {'name': 'Friend', 'email': '', 'photoUrl': ''};
    }
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map((k, v) => MapEntry(k, v.toString()));
  }

  Future<void> saveProfile(Map<String, String> profile) async {
    await _prefs.setString(_profileKey, jsonEncode(profile));
  }

  VaultConfig? loadVaultConfig() {
    final raw = _prefs.getString(_vaultConfigKey);
    if (raw == null || raw.isEmpty) return null;
    return VaultConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveVaultConfig(VaultConfig config) async {
    await _prefs.setString(_vaultConfigKey, jsonEncode(config.toJson()));
  }

  Future<void> clearVaultConfig() async {
    await _prefs.remove(_vaultConfigKey);
  }

  String? loadVaultUpdatedAt() => _prefs.getString(_vaultUpdatedAtKey);

  Future<void> saveVaultUpdatedAt(String isoUtc) async {
    await _prefs.setString(_vaultUpdatedAtKey, isoUtc);
  }

  List<EncryptedJournalRecord> loadJournalRecords() {
    final raw = _prefs.getString(_journalRecordsKey);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => EncryptedJournalRecord.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveJournalRecords(List<EncryptedJournalRecord> records) async {
    await _prefs.setString(
      _journalRecordsKey,
      jsonEncode(records.map((r) => r.toJson()).toList()),
    );
  }

  List<NoteItem> loadNotes() {
    final raw = _prefs.getString(_notesKey);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list.map((e) => NoteItem.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> saveNotes(List<NoteItem> notes) async {
    await _prefs.setString(
      _notesKey,
      jsonEncode(notes.map((n) => n.toJson()).toList()),
    );
  }

  Map<String, String> loadNlpMemory() {
    final raw = _prefs.getString(_nlpMemoryKey);
    if (raw == null || raw.isEmpty) return {};
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map((k, v) => MapEntry(k, v.toString()));
  }

  Future<void> saveNlpMemory(Map<String, String> memory) async {
    await _prefs.setString(_nlpMemoryKey, jsonEncode(memory));
  }

  /// True if the user already completed onboarding OR already has pre-existing profile/tasks data.
  bool loadOnboardingCompleted() {
    final explicit = _prefs.getBool(_onboardingKey);
    if (explicit != null) return explicit;
    return _prefs.containsKey(_profileKey) || _prefs.containsKey(_tasksKey);
  }

  Future<void> saveOnboardingCompleted(bool done) async {
    await _prefs.setBool(_onboardingKey, done);
  }

  Map<String, bool> loadNotificationPrefs() {
    final raw = _prefs.getString(_notifPrefsKey);
    if (raw == null || raw.isEmpty) {
      return const {
        'tasks': true,
        'events': true,
        'prayers': true,
        'digest': true,
        'focus': true,
      };
    }
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return {
      'tasks': decoded['tasks'] as bool? ?? true,
      'events': decoded['events'] as bool? ?? true,
      'prayers': decoded['prayers'] as bool? ?? true,
      'digest': decoded['digest'] as bool? ?? true,
      'focus': decoded['focus'] as bool? ?? true,
    };
  }

  String loadAccentPreset() => _prefs.getString(_accentKey) ?? 'arcBlue';

  Future<void> saveAccentPreset(String preset) async {
    await _prefs.setString(_accentKey, preset);
  }

  bool loadIntroSeeded() {
    final explicit = _prefs.getBool(_introSeededKey);
    if (explicit != null) return explicit;
    return _prefs.containsKey(_tasksKey) ||
        _prefs.containsKey(_eventsKey) ||
        _prefs.containsKey(_notesKey);
  }

  Future<void> saveIntroSeeded(bool seeded) async {
    await _prefs.setBool(_introSeededKey, seeded);
  }

  Future<void> saveNotificationPrefs(Map<String, bool> prefs) async {
    await _prefs.setString(_notifPrefsKey, jsonEncode(prefs));
  }
}
