import 'dart:async';
import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/attachment_item.dart';
import '../models/calendar_event.dart';
import '../models/focus_session.dart';
import '../models/habit_models.dart';
import '../models/journal_models.dart';
import '../models/note_item.dart';
import '../models/project_tag.dart';
import '../models/task_item.dart';
import '../services/google_auth_service.dart';
import '../services/local_store.dart';
import '../services/nlp_parser.dart';
import '../services/notification_service.dart';
import '../services/sound_service.dart';
import '../services/sync_crypto.dart';
import '../services/sync_engine.dart';
import '../services/vault_crypto.dart';
import '../services/widget_sync_service.dart';
import '../theme/app_theme.dart';

class TaskToggleResult {
  final bool completed;
  final DateTime? nextDueDate;
  final String? spawnedNextId;
  const TaskToggleResult({
    required this.completed,
    this.nextDueDate,
    this.spawnedNextId,
  });
}

enum GlobalSearchKind { task, note, event, habit }

/// Top-level app destinations shared across Phone (Today, Tasks, Calendar, Notes, More + sub-views)
/// and Desktop (persistent sidebar exposing every area + Projects, with Settings secondary).
enum AppDestination {
  today,
  tasks,
  calendar,
  notes,
  habits,
  focus,
  journal,
  settings,
  more,
}

/// Focused sub-scopes inside the dedicated Tasks hub.
enum TasksHubScope { inbox, upcoming, all, projects }

class GlobalSearchHit {
  final GlobalSearchKind kind;
  final String id;
  final String title;
  final String subtitle;
  final Color accent;
  final TaskItem? task;
  final NoteItem? note;
  final CalendarEvent? event;
  final HabitItem? habit;

  const GlobalSearchHit({
    required this.kind,
    required this.id,
    required this.title,
    required this.subtitle,
    required this.accent,
    this.task,
    this.note,
    this.event,
    this.habit,
  });
}

class AppState extends ChangeNotifier {
  final LocalStore _store;
  final _uuid = const Uuid();

  List<TaskItem> _tasks = [];
  List<CalendarEvent> _events = [];
  List<FocusSession> _focusSessions = [];
  List<ProjectTag> _projects = [];
  List<HabitItem> _habits = [];
  List<HabitLog> _habitLogs = [];
  List<NoteItem> _notes = [];
  Map<String, String> _nlpMemory = {};
  Map<String, String> _prayerTimes = {};
  Map<String, Map<String, String>> _prayerLogs = {};
  Map<String, String> _prayerUpdatedAt = {};
  Map<String, bool> _notificationPrefs = const {
    'tasks': true,
    'events': true,
    'prayers': true,
    'digest': true,
    'focus': true,
  };
  bool _onboardingCompleted = true;
  bool _showOnboardingFlow = false;
  bool _onboardingTourOnly = false;
  String? _pendingQuickAction;

  // Phase 3: Encrypted Journal Vault (plaintext ONLY in RAM while unlocked)
  VaultConfig? _vaultConfig;
  String? _vaultUpdatedAt;
  List<EncryptedJournalRecord> _journalRecords = [];
  SecretKey? _unlockedVaultKey;
  List<JournalEntry> _unlockedJournalEntries = [];

  ArcThemePreset _themePreset = ArcThemePreset.system;
  ArcAccentPreset _accentPreset = ArcAccentPreset.arcBlue;
  bool _soundEnabled = true;
  bool _batterySavingMode = false;
  bool _notificationsEnabled = true;
  String _userName = 'Friend';
  String _userEmail = '';
  String _userPhotoUrl = '';
  String? _selectedProjectFilter;
  DateTime? _lastSyncedAt;
  SyncStatus? _lastSyncStatus;
  String? _lastSyncError;
  String _lastSyncMessage = '';
  bool _syncInFlight = false;
  bool _isManualSyncing = false;
  int _localRevision = 0;
  final GoogleAuthService _googleAuth = GoogleAuthService();
  final SyncKeyStore _syncKeys = SyncKeyStore();
  VaultConfig? _pendingRemoteVault;
  bool _googleConnected = false;
  Timer? _autoSyncTimer;
  Timer? _syncPollTimer;
  bool _miniWidgetMode = false;

  // Timestamp-based Focus Timer (isolated ValueNotifier tick so other screens never rebuild every second!)
  Timer? _ticker;
  final ValueNotifier<int> focusTick = ValueNotifier<int>(0);
  DateTime? _focusStartedAt;
  DateTime? _focusEndTime;
  Duration? _pausedRemaining;
  int _plannedDurationSeconds = 5 * 60;
  int _customFocusMinutes = 15;
  FocusMode _activeFocusMode = FocusMode.fiveMin;
  String? _activeFocusTaskId;
  String _activeFocusTitle = '5-Minute Momentum Start';
  FocusSession? _recentlyCompletedSession;

  // Unified destination & back-navigation history
  AppDestination _destination = AppDestination.today;
  TasksHubScope _tasksHubScope = TasksHubScope.inbox;
  final List<AppDestination> _navHistory = [];

  AppState(this._store);

  Future<void> init({bool? forceShowOnboarding}) async {
    await _store.init();
    final alreadyOnboarded = _store.loadOnboardingCompleted();
    _tasks = _store.loadTasks();
    _events = _store.loadEvents();
    _focusSessions = _store.loadFocusSessions();
    _projects = _store.loadProjects();
    _habits = _store.loadHabits();
    _habitLogs = _store.loadHabitLogs();
    _notes = _store.loadNotes();
    _nlpMemory = _store.loadNlpMemory();
    _prayerTimes = _store.loadPrayerTimes();
    _prayerLogs = _store.loadPrayerLogs();
    _prayerUpdatedAt = _store.loadPrayerUpdatedAt();
    _vaultConfig = _store.loadVaultConfig();
    _vaultUpdatedAt = _store.loadVaultUpdatedAt() ?? _vaultConfig?.updatedAt;
    _journalRecords = _store.loadJournalRecords();
    final savedTheme = _store.loadThemeMode();
    _themePreset = switch (savedTheme) {
      'light' => ArcThemePreset.light,
      'oled' => ArcThemePreset.oled,
      'dark' || 'dim' => ArcThemePreset.dark,
      _ => ArcThemePreset.system,
    };
    _accentPreset = ArcAccentPreset.fromName(_store.loadAccentPreset());
    _soundEnabled = _store.loadSoundEnabled();
    _batterySavingMode = _store.loadBatterySaving();
    _notificationsEnabled = _store.loadNotificationsEnabled();
    _notificationPrefs = _store.loadNotificationPrefs();
    SoundService.enabled = _soundEnabled;

    final profile = _store.loadProfile();
    _userName = profile['name']?.isNotEmpty == true ? profile['name']! : 'Friend';
    _userEmail = profile['email'] ?? '';
    _userPhotoUrl = profile['photoUrl'] ?? '';

    _googleConnected = await _googleAuth.hasSession();
    if (_googleConnected) {
      _startSyncPolling();
    }

    _onboardingCompleted = alreadyOnboarded;
    if (forceShowOnboarding != null) {
      _showOnboardingFlow = forceShowOnboarding;
    } else {
      // Clean direct entry for new users — no mandatory tour/quote blocker.
      _showOnboardingFlow = false;
      if (!alreadyOnboarded) {
        _onboardingCompleted = true;
        await _store.saveOnboardingCompleted(true);
      }
    }

    final introAlreadySeeded = _store.loadIntroSeeded();
    if (!introAlreadySeeded) {
      if (_tasks.isEmpty) _seedIntroTasks();
      if (_events.isEmpty) _seedIntroEvents();
      if (_habits.isEmpty) _seedIntroHabits();
      if (_notes.isEmpty) _seedIntroNotes();
      await _store.saveIntroSeeded(true);
    }
    _pushWidgetSnapshot();
    _rescheduleNotifications();
    notifyListeners();
  }

  /// Epoch-old timestamp for introductory items so any user edit or deletion on any
  /// synced device ALWAYS has a newer timestamp and never resurrects deleted intro items.
  static final DateTime _introSeedEpoch = DateTime.utc(2025, 1, 1);

  void _seedIntroTasks() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final displayName = _userName.trim().isNotEmpty && _userName != 'Friend'
        ? _userName.trim()
        : 'to My Arc';
    _tasks = [
      TaskItem(
        id: 'intro_task_welcome',
        title: 'Welcome $displayName — tap the circle to complete a task',
        notes: 'Tap any task to set a date, time, repeat schedule, or subtasks.',
        dueDate: today,
        project: 'personal',
        createdAt: _introSeedEpoch,
        updatedAt: _introSeedEpoch,
      ),
      TaskItem(
        id: 'intro_task_inbox',
        title: 'Drop quick tasks in Inbox and schedule them anytime',
        notes: 'Unscheduled tasks stay neatly in Tasks > Inbox until you pick a date.',
        dueDate: null,
        project: 'personal',
        createdAt: _introSeedEpoch,
        updatedAt: _introSeedEpoch,
      ),
    ];
    _store.saveTasks(_tasks);
  }

  void _seedIntroEvents() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _events = [
      CalendarEvent(
        id: 'intro_event_welcome',
        title: 'Sample Event — tap to edit time or location',
        date: today,
        startTimeMinutes: 14 * 60,
        endTimeMinutes: 15 * 60,
        location: '',
        notes: 'Add classes, meetings, or blocks in Calendar.',
        project: 'personal',
        createdAt: _introSeedEpoch,
        updatedAt: _introSeedEpoch,
      ),
    ];
    _store.saveEvents(_events);
  }

  void _seedIntroHabits() {
    _habits = [
      HabitItem(
        id: 'intro_habit_checkin',
        name: 'Daily Check-in',
        type: HabitType.custom,
        unit: 'done',
        dailyGoal: 1,
        colorValue: _accentPreset.lightColor.toARGB32(),
        subtitle: 'Tap + to track daily consistency',
        createdAt: _introSeedEpoch,
        updatedAt: _introSeedEpoch,
      ),
    ];
    _store.saveHabits(_habits);
  }

  void _seedIntroNotes() {
    _notes = [
      NoteItem(
        id: 'intro_note_welcome',
        title: 'Welcome to Notes',
        body: 'Write quick thoughts, ideas, or simple checklists here.\n'
            'Plain text — just type naturally without any markdown syntax.',
        project: 'personal',
        isPinned: false,
        createdAt: _introSeedEpoch,
        updatedAt: _introSeedEpoch,
      ),
    ];
    _store.saveNotes(_notes);
  }

  static String dateKey(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

  DateTime get _todayDate {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  // --- Getters ---

  ThemeMode get themeMode => switch (_themePreset) {
        ArcThemePreset.light => ThemeMode.light,
        ArcThemePreset.dark || ArcThemePreset.oled => ThemeMode.dark,
        ArcThemePreset.system => ThemeMode.system,
      };
  ArcThemePreset get themePreset => _themePreset;
  ArcAccentPreset get accentPreset => _accentPreset;
  bool get soundEnabled => _soundEnabled;
  bool get batterySavingMode => _batterySavingMode;
  bool get notificationsEnabled => _notificationsEnabled;
  int get customFocusMinutes => _customFocusMinutes;
  Duration animDuration(Duration normal) =>
      _batterySavingMode ? Duration.zero : normal;
  String get userName => _userName;
  String get userEmail => _userEmail;
  String get userPhotoUrl => _userPhotoUrl;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  SyncStatus? get lastSyncStatus => _lastSyncStatus;
  String? get lastSyncError => _lastSyncError;
  String get lastSyncMessage => _lastSyncMessage;
  bool get hasSyncIssue =>
      _googleConnected &&
      (_lastSyncError != null ||
          _lastSyncStatus == SyncStatus.needsUnlock ||
          _lastSyncStatus == SyncStatus.needsCreate ||
          _lastSyncStatus == SyncStatus.signInRequired);
  /// Only true during a user-initiated sync so quiet background auto-sync never spins the UI.
  bool get isSyncing => _isManualSyncing;
  bool get googleConnected => _googleConnected;
  bool get googleSignInAvailable => GoogleOAuthConfig.isConfigured;
  bool get miniWidgetMode => _miniWidgetMode;
  bool get showOnboardingFlow => _showOnboardingFlow;
  bool get onboardingTourOnly => _onboardingTourOnly;
  bool get onboardingCompleted => _onboardingCompleted;
  Map<String, bool> get notificationPrefs => Map.unmodifiable(_notificationPrefs);
  Map<String, String> get nlpMemory => Map.unmodifiable(_nlpMemory);
  String? get pendingQuickAction => _pendingQuickAction;

  void triggerQuickAction(String action) {
    _pendingQuickAction = action;
    notifyListeners();
  }

  String? consumePendingQuickAction() {
    final a = _pendingQuickAction;
    _pendingQuickAction = null;
    return a;
  }

  void startOnboarding({bool tourOnly = false}) {
    _onboardingTourOnly = tourOnly;
    _showOnboardingFlow = true;
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    _onboardingCompleted = true;
    _showOnboardingFlow = false;
    _onboardingTourOnly = false;
    await _store.saveOnboardingCompleted(true);
    notifyListeners();
  }

  void toggleMiniWidgetMode() {
    _miniWidgetMode = !_miniWidgetMode;
    notifyListeners();
  }

  void _pushWidgetSnapshot() {
    final today = _todayDate;
    final orderedActive = <TaskItem>[
      ...todayHighlights,
      ...todayTasks,
    ];
    final top = orderedActive.isNotEmpty ? orderedActive.first.title : '';
    final topTitles = orderedActive.take(4).map((t) {
      final time = t.formattedTime;
      return time != null ? '${t.title} · $time' : t.title;
    }).toList();
    final events = todayEvents;
    final nextEv = events.isNotEmpty
        ? '${events.first.title} (${events.first.formattedTimeRange})'
        : '';
    final habitsDoneToday =
        activeHabits.where((h) => habitTotalForDay(h.id, today) >= h.dailyGoal).length;
    final habitsSum = activeHabits.isEmpty
        ? 'No habits set'
        : '$habitsDoneToday/${activeHabits.length} daily habits hit';
    final focusStr = isFocusRunning
        ? '${focusRemaining.inMinutes}m left • $_activeFocusTitle'
        : '${todayFocusMinutes}m focused today';
    final activeN = activeNotes;
    final pinned = activeN.where((n) => n.isPinned).firstOrNull ?? activeN.firstOrNull;
    final cleanSnippet = (pinned?.body ?? '')
        .replaceAll(RegExp(r'[#*>`_\-\[\]]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    WidgetSyncService.updateHomeWidgets(
      accentColorValue: _accentPreset.lightColor.toARGB32(),
      arcPercent: (todayArcProgress * 100).round().clamp(0, 100),
      prayersDone: prayedCountFor(today),
      tasksDone: completedToday.length,
      tasksRemaining: unfinishedTodayOrEarlier.length,
      focusMinutes: todayFocusMinutes,
      focusStatus: focusStr,
      topHighlight: top,
      topTasks: topTitles,
      habitsSummary: habitsSum,
      nextEvent: nextEv,
      pinnedNoteTitle: pinned != null
          ? (pinned.title.isNotEmpty ? pinned.title : 'Quick Note')
          : 'Thought Catcher',
      pinnedNoteSnippet:
          cleanSnippet.isNotEmpty ? cleanSnippet : 'Tap + Note to capture an idea or clip',
      notesCount: activeN.length,
    );
  }

  void _rescheduleNotifications() {
    final today = _todayDate;
    final todayPrayers = <String, PrayerStatus>{
      for (final name in _prayerTimes.keys) name: prayerStatusFor(today, name),
    };
    NotificationService.syncSchedule(
      enabled: _notificationsEnabled,
      categoryPrefs: _notificationPrefs,
      tasks: _tasks,
      events: _events,
      prayerTimes: _prayerTimes,
      todayPrayerStatuses: todayPrayers,
    );
  }

  /// Debounced background sync after edits (fast 2s Todoist-style push — never interrupts UI).
  void _scheduleAutoSync() {
    _localRevision++;
    if (!_googleConnected) return;
    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer(const Duration(seconds: 2), () {
      syncInBackgroundIfReady();
    });
  }

  /// Starts lightweight foreground polling (every 12s) that checks Drive's `modifiedTime`
  /// (~200 bytes) and only downloads/merges when another device pushed an update.
  void _startSyncPolling() {
    _syncPollTimer?.cancel();
    if (!_googleConnected || SoundService.testSilentOverride) return;
    _syncPollTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      pollRemoteChangesIfReady();
    });
  }

  void _stopSyncPolling() {
    _syncPollTimer?.cancel();
    _syncPollTimer = null;
  }

  /// Checks if Drive's sync file changed on another device; if so, pulls & merges silently.
  Future<void> pollRemoteChangesIfReady() async {
    if (!_googleConnected || _syncInFlight) return;
    try {
      final key = await _syncKeys.loadKey();
      if (key == null) return;
      var token = await _googleAuth.getAccessToken();
      if (token == null) return;
      String? remoteMod;
      try {
        remoteMod = await SyncEngine.getRemoteModifiedTime(token);
      } on DriveUnauthorizedException {
        token = await _googleAuth.getAccessToken(forceRefresh: true);
        if (token == null) return;
        remoteMod = await SyncEngine.getRemoteModifiedTime(token);
      }
      if (remoteMod != null && remoteMod != SyncEngine.lastKnownModifiedTime) {
        await syncWithGoogleDrive(silent: true);
      }
    } catch (_) {
      // Transient offline / socket blip during background poll — retry cleanly next tick.
    }
  }

  /// Silently syncs with Google Drive if already signed in and the sync vault key is unlocked.
  Future<void> syncInBackgroundIfReady() async {
    if (!_googleConnected || _syncInFlight) return;
    try {
      final key = await _syncKeys.loadKey();
      if (key == null) return;
      await syncWithGoogleDrive(silent: true);
    } catch (_) {}
  }

  /// Call on app resume to refresh date-sensitive views (e.g. midnight rollover) and sync silently.
  void onAppResumed() {
    _pushWidgetSnapshot();
    _rescheduleNotifications();
    notifyListeners();
    if (_googleConnected) {
      _startSyncPolling();
      syncInBackgroundIfReady();
    }
  }

  /// Automatically locks the private Encrypted Journal Vault and wipes plaintext from RAM
  /// whenever the app is minimized, hidden, or closed! Also pauses foreground sync polling.
  void onAppBackgrounded() {
    _stopSyncPolling();
    if (_unlockedVaultKey != null || _unlockedJournalEntries.isNotEmpty) {
      lockJournalVault();
    }
  }
  AppDestination get destination => _destination;
  TasksHubScope get tasksHubScope => _tasksHubScope;
  bool get canGoBack => _navHistory.isNotEmpty;
  int get selectedTab => _destination.index;
  String? get selectedProjectFilter => _selectedProjectFilter;
  List<ProjectTag> get projects => List.unmodifiable(_projects);
  List<HabitItem> get activeHabits => _habits.where((h) => !h.isDeleted).toList();
  Map<String, String> get prayerTimes => Map.unmodifiable(_prayerTimes);
  List<FocusSession> get focusSessions => List.unmodifiable(_focusSessions);

  // Encrypted Journal Vault getters
  bool get isVaultConfigured => _vaultConfig != null;
  bool get isVaultUnlocked => _unlockedVaultKey != null;
  int get encryptedJournalCount =>
      _journalRecords.where((r) => !r.isDeleted).length;

  /// Returns true if an encrypted journal entry exists on [day] (no private content exposed).
  bool hasJournalEntryOnDay(DateTime day) {
    final key = dateKey(day);
    return _journalRecords.any((r) => !r.isDeleted && r.dateKey == key);
  }
  List<JournalEntry> get unlockedJournalEntries =>
      List.unmodifiable(_unlockedJournalEntries);

  Color projectColor(String projectId) {
    final match = _projects.where((p) => p.id.toLowerCase() == projectId.toLowerCase());
    if (match.isNotEmpty) return match.first.color;
    return const Color(0xFFF59E0B);
  }

  String projectLabel(String projectId) {
    final match = _projects.where((p) => p.id.toLowerCase() == projectId.toLowerCase());
    if (match.isNotEmpty) return match.first.name;
    if (projectId.isEmpty) return 'Personal';
    return projectId[0].toUpperCase() + projectId.substring(1);
  }

  List<TaskItem> get activeTasks => _tasks.where((t) => !t.isDeleted).toList();
  List<CalendarEvent> get activeEvents => _events.where((e) => !e.isDeleted).toList();

  bool _matchesProject(String project) {
    if (_selectedProjectFilter == null) return true;
    return project.toLowerCase() == _selectedProjectFilter!.toLowerCase();
  }

  List<CalendarEvent> get todayEvents =>
      eventsForDay(_todayDate, applyFilter: false);

  List<CalendarEvent> eventsForDay(DateTime day, {bool applyFilter = true}) {
    final list = activeEvents
        .where((e) => e.occursOn(day) && (!applyFilter || _matchesProject(e.project)))
        .toList();
    list.sort((a, b) => a.startTimeMinutes.compareTo(b.startTimeMinutes));
    return list;
  }

  List<TaskItem> get todayHighlights {
    final today = _todayDate;
    return activeTasks
        .where((t) =>
            t.isHighlight &&
            !t.isCompleted &&
            _matchesProject(t.project) &&
            (t.dueDate == null || t.isDueOn(today) || t.isBeforeDay(today)))
        .toList();
  }

  /// Unscheduled active captures (true Inbox: dueDate == null).
  List<TaskItem> get inboxTasks {
    final list = activeTasks.where((t) {
      if (t.isCompleted) return false;
      return t.dueDate == null;
    }).toList();
    list.sort((a, b) {
      if (a.priority != b.priority) return a.priority.compareTo(b.priority);
      return b.createdAt.compareTo(a.createdAt);
    });
    return list;
  }

  /// Overdue scheduled active tasks (dueDate strictly before today).
  List<TaskItem> get overdueTasks {
    final today = _todayDate;
    final list = activeTasks.where((t) {
      if (t.isCompleted || t.dueDate == null) return false;
      return t.isBeforeDay(today);
    }).toList();
    list.sort((a, b) {
      final dc = a.dueDate!.compareTo(b.dueDate!);
      if (dc != 0) return dc;
      return a.priority.compareTo(b.priority);
    });
    return list;
  }

  /// Active tasks scheduled specifically for Today (highlights first, then priority, then time).
  List<TaskItem> get todayDueTasks {
    final today = _todayDate;
    final list = activeTasks.where((t) {
      if (t.isCompleted || t.dueDate == null) return false;
      return t.isDueOn(today);
    }).toList();
    list.sort((a, b) {
      if (a.isHighlight != b.isHighlight) return a.isHighlight ? -1 : 1;
      if (a.priority != b.priority) return a.priority.compareTo(b.priority);
      final aTime = a.dueTimeMinutes ?? 9999;
      final bTime = b.dueTimeMinutes ?? 9999;
      return aTime.compareTo(bTime);
    });
    return list;
  }

  /// Active (incomplete) non-highlight tasks due today or overdue matching active filter.
  List<TaskItem> get todayTasks {
    final today = _todayDate;
    final list = activeTasks.where((t) {
      if (!_matchesProject(t.project)) return false;
      if (t.isCompleted) return false;
      if (t.isHighlight) return false;
      return t.dueDate != null && (t.isDueOn(today) || t.isBeforeDay(today));
    }).toList();

    list.sort((a, b) {
      if (a.priority != b.priority) return a.priority.compareTo(b.priority);
      final aTime = a.dueTimeMinutes ?? 9999;
      final bTime = b.dueTimeMinutes ?? 9999;
      return aTime.compareTo(bTime);
    });
    return list;
  }

  /// Completed tasks from today matching the active project filter (shown in collapsed drawer).
  List<TaskItem> get completedTodayFiltered {
    final today = _todayDate;
    final list = activeTasks.where((t) {
      if (!_matchesProject(t.project)) return false;
      if (!t.isCompleted || t.completedAt == null) return false;
      final c = t.completedAt!.toLocal();
      return c.year == today.year && c.month == today.month && c.day == today.day;
    }).toList();
    list.sort((a, b) => (b.completedAt ?? b.updatedAt).compareTo(a.completedAt ?? a.updatedAt));
    return list;
  }

  List<TaskItem> get upcomingTasks {
    final today = _todayDate;
    final list = activeTasks.where((t) {
      if (t.isCompleted || t.dueDate == null) return false;
      final d = DateTime(t.dueDate!.year, t.dueDate!.month, t.dueDate!.day);
      return d.isAfter(today);
    }).toList();
    list.sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
    return list;
  }

  List<TaskItem> get allFilteredTasks {
    final list = activeTasks.where((t) => _matchesProject(t.project)).toList();
    list.sort((a, b) {
      if (a.isCompleted != b.isCompleted) return a.isCompleted ? 1 : -1;
      final ad = a.dueDate ?? DateTime(2099);
      final bd = b.dueDate ?? DateTime(2099);
      return ad.compareTo(bd);
    });
    return list;
  }

  List<TaskItem> get unfinishedTodayOrEarlier {
    final today = _todayDate;
    return activeTasks
        .where((t) =>
            !t.isCompleted &&
            (t.dueDate == null || t.isDueOn(today) || t.isBeforeDay(today)))
        .toList();
  }

  List<TaskItem> get completedToday {
    final today = _todayDate;
    return activeTasks.where((t) {
      if (!t.isCompleted || t.completedAt == null) return false;
      final c = t.completedAt!.toLocal();
      return c.year == today.year && c.month == today.month && c.day == today.day;
    }).toList();
  }

  List<TaskItem> tasksForDay(DateTime day, {bool applyFilter = true}) {
    final list = activeTasks
        .where((t) => t.isDueOn(day) && (!applyFilter || _matchesProject(t.project)))
        .toList();
    list.sort((a, b) {
      if (a.isCompleted != b.isCompleted) return a.isCompleted ? 1 : -1;
      final aTime = a.dueTimeMinutes ?? 9999;
      final bTime = b.dueTimeMinutes ?? 9999;
      return aTime.compareTo(bTime);
    });
    return list;
  }

  List<FocusSession> focusSessionsForDay(DateTime day) =>
      _focusSessions.where((s) => s.isOnDay(day)).toList();

  int get todayFocusMinutes {
    final today = _todayDate;
    final secs = _focusSessions
        .where((s) => s.isOnDay(today))
        .fold<int>(0, (sum, s) => sum + s.durationSeconds);
    return (secs / 60).round();
  }

  /// Composite 0..1 momentum score strictly from TOTAL DAY stats (never affected by project filter).
  double get todayArcProgress {
    final today = _todayDate;
    final prayerRatio = (prayedCountFor(today) / 5.0).clamp(0.0, 1.0);
    final allTodayRelevant = activeTasks.where((t) {
      if (t.isCompleted) {
        if (t.completedAt == null) return false;
        final c = t.completedAt!.toLocal();
        return c.year == today.year && c.month == today.month && c.day == today.day;
      }
      return t.dueDate == null || t.isDueOn(today) || t.isBeforeDay(today);
    }).toList();
    final totalTodayTasks = allTodayRelevant.length;
    final taskRatio = totalTodayTasks == 0
        ? (completedToday.isNotEmpty ? 1.0 : 0.0)
        : (completedToday.length / totalTodayTasks).clamp(0.0, 1.0);
    final focusRatio = (todayFocusMinutes / 25.0).clamp(0.0, 1.0);
    return (prayerRatio * 0.45) + (taskRatio * 0.40) + (focusRatio * 0.15);
  }

  /// Clears all completed tasks from the active list (soft-delete tombstone) with clear sound.
  Future<int> clearCompletedTasks() async {
    final nowUtc = DateTime.now().toUtc();
    var cleared = 0;
    for (var i = 0; i < _tasks.length; i++) {
      if (!_tasks[i].isDeleted && _tasks[i].isCompleted) {
        _tasks[i] = _tasks[i].copyWith(deletedAt: nowUtc);
        cleared++;
      }
    }
    if (cleared > 0) {
      await _store.saveTasks(_tasks);
      SoundService.playClear();
      _pushWidgetSnapshot();
      _scheduleAutoSync();
      notifyListeners();
    }
    return cleared;
  }

  /// Full portable JSON snapshot of all local data (journal remains AES-256-GCM ciphertext).
  Map<String, dynamic> buildSnapshotMap() => {
        'app': 'My Arc',
        'exportedAt': DateTime.now().toUtc().toIso8601String(),
        'tasks': _tasks.map((t) => t.toJson()).toList(),
        'events': _events.map((e) => e.toJson()).toList(),
        'habits': _habits.map((h) => h.toJson()).toList(),
        'habitLogs': _habitLogs.map((l) => l.toJson()).toList(),
        'prayerTimes': _prayerTimes,
        'prayerLogs': _prayerLogs,
        'prayerUpdatedAt': _prayerUpdatedAt,
        'projects': _projects.map((p) => p.toJson()).toList(),
        'focusSessions': _focusSessions.map((s) => s.toJson()).toList(),
        'notes': _notes.map((n) => n.toJson()).toList(),
        'nlpMemory': _nlpMemory,
        'vaultConfig': _vaultConfig?.toJson(),
        if (_vaultUpdatedAt != null) 'vaultUpdatedAt': _vaultUpdatedAt,
        'encryptedJournal': _journalRecords.map((r) => r.toJson()).toList(),
      };

  String exportBackupJson() =>
      const JsonEncoder.withIndent('  ').convert(buildSnapshotMap());

  /// Imports and conflict-free merges a JSON backup snapshot into local storage.
  Future<bool> importAndMergeBackupJson(String rawJson) async {
    try {
      final remote = jsonDecode(rawJson) as Map<String, dynamic>;
      final merged = SyncEngine.mergeSnapshots(buildSnapshotMap(), remote);
      await _applyMergedSnapshot(merged);
      SoundService.playComplete();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Interactive Google sign-in (OAuth2 + PKCE). Then performs a first sync.
  Future<SyncResult> connectGoogle() async {
    if (_syncInFlight) return const SyncResult(SyncStatus.error, 'Sync already in progress');
    try {
      final account = await _googleAuth.signIn();
      _googleConnected = true;
      if (account.name.isNotEmpty) {
        await updateProfile(
          name: account.name,
          email: account.email,
          photoUrl: account.photoUrl,
        );
      }
      notifyListeners();
      _startSyncPolling();
    } catch (e) {
      return SyncResult(SyncStatus.error,
          e is GoogleAuthException ? e.message : 'Google sign-in failed');
    }
    return syncWithGoogleDrive();
  }

  /// Revokes Google access and wipes tokens + the sync key from this device.
  /// Local data is kept; the encrypted file in Drive is untouched.
  Future<void> disconnectGoogle() async {
    _autoSyncTimer?.cancel();
    _stopSyncPolling();
    await _googleAuth.signOut();
    await _syncKeys.clear();
    SyncEngine.clearCache();
    _pendingRemoteVault = null;
    _googleConnected = false;
    _lastSyncedAt = null;
    _lastSyncStatus = null;
    _lastSyncError = null;
    _lastSyncMessage = '';
    await updateProfile(name: _userName, email: '', photoUrl: '');
  }

  /// First device: creates the sync passphrase. Returns the one-time Recovery Key to show the user.
  Future<String> createSyncVault(String passphrase) async {
    final res = await VaultCrypto.createVault(passphrase);
    await _syncKeys.save(res.vaultKey, res.config);
    return res.recoveryKeyDisplay;
  }

  /// Another device / reinstall: unlock with sync passphrase or Recovery Key.
  Future<bool> unlockSyncVault(String secret) async {
    final cfg = _pendingRemoteVault;
    if (cfg == null) return false;
    final key = await VaultCrypto.unlockVault(cfg, secret);
    if (key == null) return false;
    await _syncKeys.save(key, cfg);
    _pendingRemoteVault = null;
    return true;
  }

  SyncResult _recordSyncResult(SyncResult res) {
    _lastSyncStatus = res.status;
    _lastSyncMessage = res.message;
    _lastSyncError = res.status == SyncStatus.ok ? null : res.message;
    return res;
  }

  Future<SyncResult> syncWithGoogleDrive({bool silent = false}) async {
    if (_syncInFlight) return const SyncResult(SyncStatus.error, 'Sync already in progress');
    _syncInFlight = true;
    final startRevision = _localRevision;
    if (!silent) {
      _isManualSyncing = true;
      notifyListeners();
    }
    try {
      var accessToken = await _googleAuth.getAccessToken();
      if (accessToken == null) {
        _googleConnected = await _googleAuth.hasSession();
    if (_googleConnected) {
      _startSyncPolling();
    }
        return _recordSyncResult(_googleConnected
            ? const SyncResult(SyncStatus.error, 'Offline — will retry sync when connected.')
            : const SyncResult(SyncStatus.signInRequired, 'Google session expired. Please sign in again.'));
      }

      // Fetch remote envelope (with automatic 1x refresh retry if cached Android/Desktop token expired)
      Map<String, dynamic>? envelope;
      try {
        envelope = await SyncEngine.fetchRemoteEnvelope(accessToken);
      } on DriveUnauthorizedException {
        accessToken = await _googleAuth.getAccessToken(forceRefresh: true);
        if (accessToken == null) {
          _googleConnected = await _googleAuth.hasSession();
    if (_googleConnected) {
      _startSyncPolling();
    }
          return _recordSyncResult(const SyncResult(
              SyncStatus.signInRequired, 'Google session expired. Please sign in again.'));
        }
        envelope = await SyncEngine.fetchRemoteEnvelope(accessToken);
      }

      if (envelope != null && SyncEnvelope.schemaOf(envelope) > SyncEngine.schemaVersion) {
        return _recordSyncResult(const SyncResult(
            SyncStatus.error, 'Your Drive data is from a newer My Arc. Please update this app.'));
      }

      var key = await _syncKeys.loadKey();
      var config = await _syncKeys.loadConfig();
      Map<String, dynamic>? remote;

      if (envelope != null) {
        if (key != null) remote = await SyncEnvelope.open(envelope, key);
        if (remote == null) {
          // No key here, or the Drive file uses a different key -> ask for passphrase.
          _pendingRemoteVault = SyncEnvelope.configOf(envelope);
          return _recordSyncResult(const SyncResult(SyncStatus.needsUnlock,
              'Enter your sync passphrase (or Recovery Key) to unlock your Drive data.'));
        }
        config ??= SyncEnvelope.configOf(envelope);
      } else if (key == null || config == null) {
        return _recordSyncResult(const SyncResult(SyncStatus.needsCreate,
            'Create a sync passphrase to encrypt your data before it goes to Drive.'));
      }

      final merged = remote != null
          ? SyncEngine.mergeSnapshots(buildSnapshotMap(), remote)
          : buildSnapshotMap();
      await _applyMergedSnapshot(merged);

      final sealed = await SyncEnvelope.seal(merged, key!, config);
      var uploaded = false;
      try {
        uploaded = await SyncEngine.uploadEnvelope(accessToken, sealed);
      } on DriveUnauthorizedException {
        final refreshed = await _googleAuth.getAccessToken(forceRefresh: true);
        if (refreshed != null) {
          uploaded = await SyncEngine.uploadEnvelope(refreshed, sealed);
        }
      }
      if (uploaded) {
        _lastSyncedAt = DateTime.now();
        if (!silent) SoundService.playComplete();
        return _recordSyncResult(
            const SyncResult(SyncStatus.ok, 'Synced securely with Google Drive'));
      }
      return _recordSyncResult(
          const SyncResult(SyncStatus.error, 'Could not upload to Google Drive. Try again.'));
    } catch (e) {
      final raw = e.toString().toLowerCase();
      final isTransientNet = raw.contains('socket') ||
          raw.contains('clientexception') ||
          raw.contains('timeout') ||
          raw.contains('handshake') ||
          raw.contains('failed host lookup') ||
          raw.contains('connection closed');
      if (silent && isTransientNet) {
        // Silent background sync hit a temporary network/socket blip — retry automatically on next tick.
        return const SyncResult(
            SyncStatus.error, 'Offline — will sync automatically when connected.');
      }
      return _recordSyncResult(SyncResult(
        SyncStatus.error,
        isTransientNet
            ? 'Network temporarily unavailable — will sync automatically when connected.'
            : 'Sync failed (${e.runtimeType}). Your local data is safe.',
      ));
    } finally {
      _syncInFlight = false;
      _isManualSyncing = false;
      notifyListeners();
      // If the user made new edits while sync was in-flight, push those edits right away.
      if (_localRevision != startRevision && _googleConnected) {
        _autoSyncTimer?.cancel();
        _autoSyncTimer = Timer(const Duration(seconds: 2), () {
          syncInBackgroundIfReady();
        });
      }
    }
  }

  Future<void> _applyMergedSnapshot(Map<String, dynamic> merged) async {
    _tasks = (merged['tasks'] as List<dynamic>? ?? const [])
        .map((e) => TaskItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    _events = (merged['events'] as List<dynamic>? ?? const [])
        .map((e) => CalendarEvent.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    _habits = (merged['habits'] as List<dynamic>? ?? const [])
        .map((e) => HabitItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    _habitLogs = (merged['habitLogs'] as List<dynamic>? ?? const [])
        .map((e) => HabitLog.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    _focusSessions = (merged['focusSessions'] as List<dynamic>? ?? const [])
        .map((e) => FocusSession.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    _projects = (merged['projects'] as List<dynamic>? ?? const [])
        .map((e) => ProjectTag.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    if (merged['notes'] is List) {
      _notes = (merged['notes'] as List<dynamic>)
          .map((e) => NoteItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    if (merged['nlpMemory'] is Map) {
      _nlpMemory = (merged['nlpMemory'] as Map)
          .map((k, v) => MapEntry(k.toString(), v.toString()));
    }
    if (merged['prayerTimes'] is Map) {
      _prayerTimes = (merged['prayerTimes'] as Map)
          .map((k, v) => MapEntry(k.toString(), v.toString()));
    }
    if (merged['prayerLogs'] is Map) {
      _prayerLogs = (merged['prayerLogs'] as Map).map(
        (day, m) => MapEntry(
          day.toString(),
          (m as Map).map((k, v) => MapEntry(k.toString(), v.toString())),
        ),
      );
    }
    if (merged['prayerUpdatedAt'] is Map) {
      _prayerUpdatedAt = (merged['prayerUpdatedAt'] as Map)
          .map((k, v) => MapEntry(k.toString(), v.toString()));
    }
    final prevVaultSalt = _vaultConfig?.passphraseSaltB64;
    if (merged['vaultUpdatedAt'] is String &&
        (merged['vaultUpdatedAt'] as String).isNotEmpty) {
      _vaultUpdatedAt = merged['vaultUpdatedAt'] as String;
      await _store.saveVaultUpdatedAt(_vaultUpdatedAt!);
    }
    if (merged['vaultConfig'] is Map) {
      final incomingVault = VaultConfig.fromJson(
        Map<String, dynamic>.from(merged['vaultConfig'] as Map),
      );
      _vaultConfig = incomingVault;
      await _store.saveVaultConfig(incomingVault);
      // If another device reset/recreated the Journal Vault with a different key, lock locally.
      if (prevVaultSalt != null &&
          prevVaultSalt != incomingVault.passphraseSaltB64) {
        _unlockedVaultKey = null;
        _unlockedJournalEntries = [];
      }
    } else if (merged.containsKey('vaultConfig') &&
        merged['vaultConfig'] == null &&
        merged['vaultUpdatedAt'] != null) {
      // Another device explicitly reset the Journal Vault — mirror that reset cleanly here.
      _vaultConfig = null;
      _unlockedVaultKey = null;
      _unlockedJournalEntries = [];
      await _store.clearVaultConfig();
    }
    _journalRecords = (merged['encryptedJournal'] as List<dynamic>? ?? const [])
        .map((e) => EncryptedJournalRecord.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();

    // If the journal is currently unlocked with the matching key, live-refresh decrypted entries!
    if (_unlockedVaultKey != null && _vaultConfig != null) {
      final decrypted = <JournalEntry>[];
      for (final rec in _journalRecords.where((r) => !r.isDeleted)) {
        try {
          final clearJsonStr = await VaultCrypto.decryptText(
            EncryptedPayload(
              ciphertextB64: rec.ciphertextB64,
              nonceB64: rec.nonceB64,
              macB64: rec.macB64,
            ),
            _unlockedVaultKey!,
          );
          final map = jsonDecode(clearJsonStr) as Map<String, dynamic>;
          decrypted.add(JournalEntry.fromDecrypted(record: rec, contentJson: map));
        } catch (_) {}
      }
      decrypted.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _unlockedJournalEntries = decrypted;
    }

    await _store.saveTasks(_tasks);
    await _store.saveEvents(_events);
    await _store.saveHabits(_habits);
    await _store.saveHabitLogs(_habitLogs);
    await _store.saveFocusSessions(_focusSessions);
    await _store.saveProjects(_projects);
    await _store.savePrayerTimes(_prayerTimes);
    await _store.savePrayerLogs(_prayerLogs);
    await _store.savePrayerUpdatedAt(_prayerUpdatedAt);
    await _store.saveNotes(_notes);
    await _store.saveNlpMemory(_nlpMemory);
    await _store.saveJournalRecords(_journalRecords);
    await _store.saveIntroSeeded(true);
    _pushWidgetSnapshot();
    _rescheduleNotifications();
    notifyListeners();
  }

  // --- Navigation, Settings, Profile & Projects ---

  void setDestination(AppDestination dest, {bool recordHistory = true}) {
    if (_destination == dest) return;
    if (recordHistory) {
      // Keep clean history for sub-destinations reached from Today/More/Tasks
      if (_navHistory.isEmpty || _navHistory.last != _destination) {
        _navHistory.add(_destination);
        if (_navHistory.length > 12) _navHistory.removeAt(0);
      }
    }
    _destination = dest;
    notifyListeners();
  }

  void selectPrimaryDestination(AppDestination dest) {
    _navHistory.clear();
    if (_destination == dest) return;
    _destination = dest;
    notifyListeners();
  }

  bool goBack() {
    if (_navHistory.isEmpty) return false;
    _destination = _navHistory.removeLast();
    notifyListeners();
    return true;
  }

  void openTasksScope(TasksHubScope scope, {String? projectId}) {
    _tasksHubScope = scope;
    if (scope == TasksHubScope.projects && projectId != null) {
      _selectedProjectFilter = projectId;
    } else if (scope != TasksHubScope.projects) {
      _selectedProjectFilter = null;
    }
    if (_destination == AppDestination.tasks) {
      notifyListeners();
    } else {
      setDestination(AppDestination.tasks);
    }
  }

  void setTasksHubScope(TasksHubScope scope) {
    if (_tasksHubScope == scope) return;
    _tasksHubScope = scope;
    if (scope != TasksHubScope.projects) {
      _selectedProjectFilter = null;
    }
    notifyListeners();
  }

  void openProjectWorkspace(String projectId) {
    _selectedProjectFilter = projectId;
    _tasksHubScope = TasksHubScope.projects;
    if (_destination == AppDestination.tasks) {
      notifyListeners();
    } else {
      setDestination(AppDestination.tasks);
    }
  }

  void setTab(int index) {
    if (index < 0 || index >= AppDestination.values.length) return;
    setDestination(AppDestination.values[index]);
  }

  void setProjectFilter(String? project) {
    _selectedProjectFilter = _selectedProjectFilter == project ? null : project;
    notifyListeners();
  }

  Future<void> addProject(String name, int colorValue) async {
    final clean = name.trim();
    if (clean.isEmpty) return;
    final id = clean.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    if (_projects.any((p) => p.id == id)) return;
    _projects.add(ProjectTag(id: id, name: clean, colorValue: colorValue));
    await _store.saveProjects(_projects);
    SoundService.playCreate();
    _scheduleAutoSync();
    notifyListeners();
  }

  Future<void> deleteProject(String id) async {
    _projects.removeWhere((p) => p.id == id);
    if (_selectedProjectFilter == id) _selectedProjectFilter = null;
    await _store.saveProjects(_projects);
    _scheduleAutoSync();
    notifyListeners();
  }

  Future<void> setThemePreset(ArcThemePreset preset) async {
    _themePreset = preset;
    notifyListeners();
    await _store.saveThemeMode(preset.name);
  }

  Future<void> setAccentPreset(ArcAccentPreset preset) async {
    _accentPreset = preset;
    notifyListeners();
    await _store.saveAccentPreset(preset.name);
    _pushWidgetSnapshot();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await setThemePreset(switch (mode) {
      ThemeMode.light => ArcThemePreset.light,
      ThemeMode.dark => ArcThemePreset.dark,
      ThemeMode.system => ArcThemePreset.system,
    });
  }

  Future<void> toggleThemeMode() async {
    await setThemePreset(
      _themePreset == ArcThemePreset.light ? ArcThemePreset.dark : ArcThemePreset.light,
    );
  }

  Future<void> setNotificationsEnabled(bool value) async {
    if (value) {
      await NotificationService.requestPermissions();
    }
    _notificationsEnabled = value;
    await _store.saveNotificationsEnabled(value);
    _rescheduleNotifications();
    notifyListeners();
  }

  Future<void> setNotificationCategory(String category, bool enabled) async {
    _notificationPrefs = {..._notificationPrefs, category: enabled};
    await _store.saveNotificationPrefs(_notificationPrefs);
    _rescheduleNotifications();
    notifyListeners();
  }

  Future<void> sendTestNotification() async {
    await NotificationService.requestPermissions();
    await NotificationService.showNow(
      id: 9999,
      title: 'My Arc Reminders Active',
      body: 'Tasks, calendar events, and prayer reminders are ready.',
    );
  }

  Future<void> setSoundEnabled(bool value) async {
    _soundEnabled = value;
    SoundService.enabled = value;
    await _store.saveSoundEnabled(value);
    if (value) SoundService.playCreate();
    notifyListeners();
  }

  Future<void> setBatterySavingMode(bool value) async {
    _batterySavingMode = value;
    await _store.saveBatterySaving(value);
    notifyListeners();
  }

  Future<void> updateProfile({
    required String name,
    String? email,
    String? photoUrl,
  }) async {
    _userName = name.trim().isNotEmpty ? name.trim() : _userName;
    if (email != null) _userEmail = email.trim();
    if (photoUrl != null) _userPhotoUrl = photoUrl.trim();
    await _store.saveProfile({
      'name': _userName,
      'email': _userEmail,
      'photoUrl': _userPhotoUrl,
    });
    notifyListeners();
  }

  // --- Phase 2: Namaz & Habit Tracking ---

  PrayerStatus prayerStatusFor(DateTime day, String prayerName) {
    final raw = _prayerLogs[dateKey(day)]?[prayerName];
    if (raw == null) return PrayerStatus.none;
    return PrayerStatus.values.firstWhere(
      (s) => s.name == raw,
      orElse: () => PrayerStatus.none,
    );
  }

  int prayedCountFor(DateTime day) {
    return _prayerTimes.keys
        .where((p) => prayerStatusFor(day, p).isCompleted)
        .length;
  }

  Future<void> setPrayerStatus(DateTime day, String prayerName, PrayerStatus status) async {
    final key = dateKey(day);
    _prayerLogs.putIfAbsent(key, () => {});
    _prayerLogs[key]![prayerName] = status.name;
    _prayerUpdatedAt['$key|$prayerName'] = DateTime.now().toUtc().toIso8601String();
    if (status.isCompleted) {
      SoundService.playComplete();
    } else {
      SoundService.playUndo();
    }
    notifyListeners();
    await _store.savePrayerLogs(_prayerLogs);
    await _store.savePrayerUpdatedAt(_prayerUpdatedAt);
    _pushWidgetSnapshot();
    _scheduleAutoSync();
  }

  /// Instant 1-tap toggle for Today's Namaz pills (done <-> none on the very first tap).
  Future<void> togglePrayerQuick(DateTime day, String prayerName) async {
    final current = prayerStatusFor(day, prayerName);
    await setPrayerStatus(
      day,
      prayerName,
      current.isCompleted ? PrayerStatus.none : PrayerStatus.onTime,
    );
  }

  Future<void> cyclePrayerStatus(DateTime day, String prayerName) async {
    final current = prayerStatusFor(day, prayerName);
    const order = [
      PrayerStatus.none,
      PrayerStatus.onTime,
      PrayerStatus.jamaah,
      PrayerStatus.qaza,
      PrayerStatus.missed,
    ];
    final next = order[(order.indexOf(current) + 1) % order.length];
    await setPrayerStatus(day, prayerName, next);
  }

  Future<void> updatePrayerTime(String prayerName, String hhMm) async {
    _prayerTimes[prayerName] = hhMm;
    await _store.savePrayerTimes(_prayerTimes);
    _rescheduleNotifications();
    _scheduleAutoSync();
    notifyListeners();
  }

  double habitTotalForDay(String habitId, DateTime day) {
    final key = dateKey(day);
    return _habitLogs
        .where((l) => l.habitId == habitId && l.dateKey == key)
        .fold<double>(0.0, (sum, l) => sum + l.value);
  }

  double habitAllTimeTotal(String habitId) {
    return _habitLogs
        .where((l) => l.habitId == habitId)
        .fold<double>(0.0, (sum, l) => sum + l.value);
  }

  /// Compassionate 30-day consistency (count of days with any positive progress).
  int habitActiveDaysLast30(String habitId) {
    final today = _todayDate;
    var activeDays = 0;
    for (var i = 0; i < 30; i++) {
      final d = today.subtract(Duration(days: i));
      if (habitTotalForDay(habitId, d) > 0) activeDays++;
    }
    return activeDays;
  }

  /// Current consecutive-day streak for a habit (counts backwards from today, or yesterday if today not logged yet).
  int habitCurrentStreak(String habitId) {
    final today = _todayDate;
    var streak = 0;
    var cursor = habitTotalForDay(habitId, today) > 0
        ? today
        : today.subtract(const Duration(days: 1));
    for (var i = 0; i < 365; i++) {
      if (habitTotalForDay(habitId, cursor) > 0) {
        streak++;
        cursor = cursor.subtract(const Duration(days: 1));
      } else {
        break;
      }
    }
    return streak;
  }

  /// Last-7-days consistency count (0..7).
  int habitActiveDaysLast7(String habitId) {
    final today = _todayDate;
    var count = 0;
    for (var i = 0; i < 7; i++) {
      if (habitTotalForDay(habitId, today.subtract(Duration(days: i))) > 0) {
        count++;
      }
    }
    return count;
  }

  /// Simple 1-tap habit toggle for today (done <-> undone).
  Future<bool> toggleHabitToday(String habitId) async {
    final today = _todayDate;
    final key = dateKey(today);
    final doneToday = habitTotalForDay(habitId, today) > 0;
    if (doneToday) {
      _habitLogs.removeWhere((l) => l.habitId == habitId && l.dateKey == key);
      await _store.saveHabitLogs(_habitLogs);
      SoundService.playUndo();
      _pushWidgetSnapshot();
      _scheduleAutoSync();
      notifyListeners();
      return false;
    } else {
      final habit = _habits.where((h) => h.id == habitId).firstOrNull;
      final amount = (habit != null && habit.dailyGoal > 0) ? habit.dailyGoal : 1.0;
      await logHabitProgress(habitId, amount, day: today);
      return true;
    }
  }

  Future<void> logHabitProgress(
    String habitId,
    double value, {
    DateTime? day,
    String label = '',
  }) async {
    final targetDay = day ?? _todayDate;
    _habitLogs.insert(
      0,
      HabitLog(
        id: _uuid.v4(),
        habitId: habitId,
        dateKey: dateKey(targetDay),
        value: value,
        label: label,
        updatedAt: DateTime.now().toUtc(),
      ),
    );
    await _store.saveHabitLogs(_habitLogs);
    SoundService.playComplete();
    _pushWidgetSnapshot();
    _scheduleAutoSync();
    notifyListeners();
  }

  Future<void> addCustomHabit({
    required String name,
    required String unit,
    required double dailyGoal,
    required int colorValue,
  }) async {
    final utc = DateTime.now().toUtc();
    _habits.add(
      HabitItem(
        id: _uuid.v4(),
        name: name.trim(),
        type: HabitType.custom,
        unit: unit.trim().isEmpty ? 'times' : unit.trim(),
        dailyGoal: dailyGoal <= 0 ? 1 : dailyGoal,
        colorValue: colorValue,
        createdAt: utc,
        updatedAt: utc,
      ),
    );
    await _store.saveHabits(_habits);
    SoundService.playCreate();
    _pushWidgetSnapshot();
    _scheduleAutoSync();
    notifyListeners();
  }

  Future<void> deleteHabit(String id) async {
    final idx = _habits.indexWhere((h) => h.id == id);
    if (idx == -1) return;
    final nowUtc = DateTime.now().toUtc();
    _habits[idx] = _habits[idx].copyWith(deletedAt: nowUtc, updatedAt: nowUtc);
    await _store.saveHabits(_habits);
    SoundService.playClear();
    _pushWidgetSnapshot();
    _scheduleAutoSync();
    notifyListeners();
  }

  Future<void> updateHabit(HabitItem updated) async {
    final idx = _habits.indexWhere((h) => h.id == updated.id);
    if (idx == -1) return;
    _habits[idx] = updated.copyWith(updatedAt: DateTime.now().toUtc());
    await _store.saveHabits(_habits);
    _pushWidgetSnapshot();
    _scheduleAutoSync();
    notifyListeners();
  }

  // --- Task Mutations ---

  /// Parses natural language task input using the user's active project context & learned keyword memory.
  ParsedTaskInput parseTaskInput(
    String rawInput, {
    DateTime? referenceNow,
    String? defaultProject,
  }) {
    final validIds = _projects.map((p) => p.id.toLowerCase()).toSet();
    return NlpTaskParser.parse(
      rawInput,
      referenceNow: referenceNow,
      defaultProject: defaultProject ?? _selectedProjectFilter,
      learnedMemory: _nlpMemory,
      validProjectIds: validIds,
    );
  }

  Future<void> _recordNlpLearning(String title, String project) async {
    final validIds = _projects.map((p) => p.id.toLowerCase()).toSet();
    final updated = NlpTaskParser.learnFromTask(
      cleanTitle: title,
      project: project,
      currentMemory: _nlpMemory,
      validProjectIds: validIds,
    );
    if (updated.length != _nlpMemory.length || updated != _nlpMemory) {
      _nlpMemory = updated;
      await _store.saveNlpMemory(_nlpMemory);
    }
  }

  Future<void> clearNlpMemory() async {
    _nlpMemory = {};
    await _store.saveNlpMemory(_nlpMemory);
    _scheduleAutoSync();
    notifyListeners();
  }

  /// Adds a task from parsed natural language.
  /// Sensible Inbox default: unscheduled captures without a date, time, or recurrence
  /// land cleanly in Inbox (`dueDate == null`) unless `defaultDueDate` is explicitly provided.
  Future<TaskItem> addTaskFromParsed(
    ParsedTaskInput parsed, {
    DateTime? defaultDueDate,
    List<AttachmentItem> extraAttachments = const [],
    List<JournalVoiceNote> voiceNotes = const [],
    List<SubTaskItem> subtasks = const [],
  }) async {
    final nowUtc = DateTime.now().toUtc();
    final needsStartDate =
        parsed.dueTimeMinutes != null || parsed.recurrence != TaskRecurrence.none;
    final resolvedDueDate =
        parsed.dueDate ?? defaultDueDate ?? (needsStartDate ? _todayDate : null);
    final task = TaskItem(
      id: _uuid.v4(),
      title: parsed.cleanTitle,
      dueDate: resolvedDueDate,
      dueTimeMinutes: parsed.dueTimeMinutes,
      recurrence: parsed.recurrence,
      project: parsed.project,
      priority: parsed.priority,
      subtasks: subtasks,
      attachments: [...parsed.extractedLinks, ...extraAttachments],
      voiceNotes: voiceNotes,
      isHighlight: parsed.isHighlight,
      createdAt: nowUtc,
      updatedAt: nowUtc,
    );
    _tasks.insert(0, task);
    await _store.saveTasks(_tasks);
    await _recordNlpLearning(task.title, task.project);
    SoundService.playCreate();
    _pushWidgetSnapshot();
    _rescheduleNotifications();
    _scheduleAutoSync();
    notifyListeners();
    return task;
  }

  /// Explicitly reschedules all overdue active tasks to Today (user-triggered action).
  Future<int> rescheduleOverdueToToday() async {
    final today = _todayDate;
    final nowUtc = DateTime.now().toUtc();
    var moved = 0;
    for (var i = 0; i < _tasks.length; i++) {
      final t = _tasks[i];
      if (!t.isDeleted && !t.isCompleted && t.dueDate != null && t.isBeforeDay(today)) {
        _tasks[i] = t.copyWith(dueDate: today, updatedAt: nowUtc);
        moved++;
      }
    }
    if (moved > 0) {
      await _store.saveTasks(_tasks);
      SoundService.playCreate();
      _pushWidgetSnapshot();
      _rescheduleNotifications();
      _scheduleAutoSync();
      notifyListeners();
    }
    return moved;
  }

  /// Advances a recurring task past just this occurrence without marking it completed
  /// or deleting the series.
  Future<DateTime?> skipRecurringOccurrence(String taskId) async {
    final idx = _tasks.indexWhere((t) => t.id == taskId);
    if (idx == -1) return null;
    final current = _tasks[idx];
    if (current.recurrence == TaskRecurrence.none) return null;
    final nextDate = current.nextRecurringDueDate();
    if (nextDate == null) return null;
    _tasks[idx] = current.copyWith(
      dueDate: nextDate,
      updatedAt: DateTime.now().toUtc(),
    );
    await _store.saveTasks(_tasks);
    SoundService.playUndo();
    _pushWidgetSnapshot();
    _rescheduleNotifications();
    _scheduleAutoSync();
    notifyListeners();
    return nextDate;
  }

  Future<void> updateTask(TaskItem updated) async {
    final idx = _tasks.indexWhere((t) => t.id == updated.id);
    if (idx == -1) return;
    _tasks[idx] = updated.copyWith(updatedAt: DateTime.now().toUtc());
    await _store.saveTasks(_tasks);
    await _recordNlpLearning(updated.title, updated.project);
    _pushWidgetSnapshot();
    _rescheduleNotifications();
    _scheduleAutoSync();
    notifyListeners();
  }

  Future<void> toggleSubtask(String taskId, String subtaskId) async {
    final idx = _tasks.indexWhere((t) => t.id == taskId);
    if (idx == -1) return;
    final task = _tasks[idx];
    final nextSubs = task.subtasks
        .map((s) => s.id == subtaskId ? s.copyWith(isDone: !s.isDone) : s)
        .toList();
    _tasks[idx] = task.copyWith(subtasks: nextSubs, updatedAt: DateTime.now().toUtc());
    await _store.saveTasks(_tasks);
    SoundService.playComplete();
    _scheduleAutoSync();
    notifyListeners();
  }

  Future<TaskToggleResult> toggleTaskCompletion(String id) async {
    final idx = _tasks.indexWhere((t) => t.id == id);
    if (idx == -1) return const TaskToggleResult(completed: false);
    final current = _tasks[idx];
    final nowUtc = DateTime.now().toUtc();
    final completing = !current.isCompleted;

    _tasks[idx] = current.copyWith(
      isCompleted: completing,
      completedAt: completing ? nowUtc : null,
      clearCompletedAt: !completing,
      updatedAt: nowUtc,
    );

    if (completing) {
      SoundService.playComplete();
    } else {
      SoundService.playUndo();
    }

    DateTime? nextDate;
    String? spawnedId;
    if (completing && current.recurrence != TaskRecurrence.none) {
      nextDate = current.nextRecurringDueDate();
      if (nextDate != null) {
        // Deterministic ID prevents duplicate recurring highlights if two devices complete offline
        final baseId = current.id.replaceFirst(RegExp(r'_rec_\d{4}-\d{2}-\d{2}$'), '');
        spawnedId = '${baseId}_rec_${dateKey(nextDate)}';
        final existingNextIdx = _tasks.indexWhere((t) => t.id == spawnedId);
        final nextTask = TaskItem(
          id: spawnedId,
          title: current.title,
          notes: current.notes,
          dueDate: nextDate,
          dueTimeMinutes: current.dueTimeMinutes,
          recurrence: current.recurrence,
          project: current.project,
          priority: current.priority,
          subtasks: current.subtasks
              .map((s) => s.copyWith(isDone: false))
              .toList(),
          attachments: current.attachments,
          voiceNotes: current.voiceNotes,
          isHighlight: current.isHighlight,
          createdAt: nowUtc,
          updatedAt: nowUtc,
        );
        if (existingNextIdx != -1) {
          _tasks[existingNextIdx] = nextTask;
        } else {
          _tasks.insert(0, nextTask);
        }
      }
    }

    notifyListeners();
    await _store.saveTasks(_tasks);
    _pushWidgetSnapshot();
    _rescheduleNotifications();
    _scheduleAutoSync();
    return TaskToggleResult(
      completed: completing,
      nextDueDate: nextDate,
      spawnedNextId: spawnedId,
    );
  }

  /// Reverses a task completion (and removes any next recurring occurrence it spawned).
  Future<void> undoTaskCompletion(String taskId, {String? spawnedNextId}) async {
    final nowUtc = DateTime.now().toUtc();
    final idx = _tasks.indexWhere((t) => t.id == taskId);
    if (idx != -1) {
      _tasks[idx] = _tasks[idx].copyWith(
        isCompleted: false,
        clearCompletedAt: true,
        updatedAt: nowUtc,
      );
    }
    if (spawnedNextId != null) {
      final sIdx = _tasks.indexWhere((t) => t.id == spawnedNextId);
      if (sIdx != -1) {
        _tasks[sIdx] = _tasks[sIdx].copyWith(deletedAt: nowUtc, updatedAt: nowUtc);
      }
    }
    SoundService.playUndo();
    notifyListeners();
    await _store.saveTasks(_tasks);
    _pushWidgetSnapshot();
    _rescheduleNotifications();
    _scheduleAutoSync();
  }

  Future<void> toggleHighlight(String id) async {
    final idx = _tasks.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    _tasks[idx] = _tasks[idx].copyWith(isHighlight: !_tasks[idx].isHighlight);
    notifyListeners();
    await _store.saveTasks(_tasks);
    _pushWidgetSnapshot();
    _scheduleAutoSync();
  }

  Future<void> deleteTask(String id) async {
    final idx = _tasks.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    final nowUtc = DateTime.now().toUtc();
    _tasks[idx] = _tasks[idx].copyWith(deletedAt: nowUtc, updatedAt: nowUtc);
    SoundService.playClear();
    notifyListeners();
    await _store.saveTasks(_tasks);
    _pushWidgetSnapshot();
    _scheduleAutoSync();
  }

  // --- Calendar Event Mutations ---

  Future<CalendarEvent> addEventFromParsed(
    ParsedTaskInput parsed, {
    String? overrideLocation,
    int? overrideStartMinutes,
    int? overrideEndMinutes,
    List<AttachmentItem> extraAttachments = const [],
  }) async {
    final nowUtc = DateTime.now().toUtc();
    final start = overrideStartMinutes ?? parsed.dueTimeMinutes ?? (14 * 60);
    final end = overrideEndMinutes ?? parsed.endTimeMinutes ?? (start + 60);
    final event = CalendarEvent(
      id: _uuid.v4(),
      title: parsed.cleanTitle,
      date: parsed.dueDate ?? _todayDate,
      startTimeMinutes: start,
      endTimeMinutes: end > start ? end : start + 60,
      location: (overrideLocation ?? '').trim().isNotEmpty
          ? overrideLocation!.trim()
          : parsed.location,
      project: parsed.project,
      recurrence: parsed.recurrence,
      attachments: [...parsed.extractedLinks, ...extraAttachments],
      createdAt: nowUtc,
      updatedAt: nowUtc,
    );
    _events.insert(0, event);
    await _store.saveEvents(_events);
    SoundService.playCreate();
    _pushWidgetSnapshot();
    _rescheduleNotifications();
    _scheduleAutoSync();
    notifyListeners();
    return event;
  }

  Future<void> updateEvent(CalendarEvent updated) async {
    final idx = _events.indexWhere((e) => e.id == updated.id);
    if (idx == -1) return;
    _events[idx] = updated.copyWith(updatedAt: DateTime.now().toUtc());
    await _store.saveEvents(_events);
    _pushWidgetSnapshot();
    _rescheduleNotifications();
    _scheduleAutoSync();
    notifyListeners();
  }

  Future<void> deleteEvent(String id) async {
    final idx = _events.indexWhere((e) => e.id == id);
    if (idx == -1) return;
    final nowUtc = DateTime.now().toUtc();
    _events[idx] = _events[idx].copyWith(deletedAt: nowUtc, updatedAt: nowUtc);
    await _store.saveEvents(_events);
    SoundService.playClear();
    _pushWidgetSnapshot();
    _rescheduleNotifications();
    _scheduleAutoSync();
    notifyListeners();
  }

  Future<int> rolloverUnfinishedToTomorrow() async {
    final today = _todayDate;
    final tomorrow = today.add(const Duration(days: 1));
    var moved = 0;
    for (var i = 0; i < _tasks.length; i++) {
      final t = _tasks[i];
      if (!t.isDeleted &&
          !t.isCompleted &&
          (t.dueDate == null || t.isDueOn(today) || t.isBeforeDay(today))) {
        _tasks[i] = t.copyWith(dueDate: tomorrow);
        moved++;
      }
    }
    if (moved > 0) {
      await _store.saveTasks(_tasks);
      notifyListeners();
    }
    return moved;
  }

  // --- Timestamp-Based Focus Timer (Fixed: selecting a preset does NOT auto-start) ---

  bool get isFocusRunning => _focusEndTime != null && _pausedRemaining == null;
  bool get isFocusPaused => _pausedRemaining != null;
  bool get hasActiveFocus => isFocusRunning || isFocusPaused;
  FocusMode get activeFocusMode => _activeFocusMode;
  String get activeFocusTitle => _activeFocusTitle;
  int get plannedDurationSeconds => _plannedDurationSeconds;
  FocusSession? get recentlyCompletedSession => _recentlyCompletedSession;

  Duration get focusRemaining {
    if (_pausedRemaining != null) return _pausedRemaining!;
    if (_focusEndTime == null) return Duration(seconds: _plannedDurationSeconds);
    final diff = _focusEndTime!.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  double get focusProgress {
    if (_plannedDurationSeconds <= 0) return 0;
    final elapsed = _plannedDurationSeconds - focusRemaining.inSeconds;
    return (elapsed / _plannedDurationSeconds).clamp(0.0, 1.0);
  }

  /// Selects a timer preset cleanly WITHOUT auto-starting it.
  void selectFocusMode(FocusMode mode, {int? customMinutes}) {
    if (hasActiveFocus) {
      cancelFocusTimer();
    }
    if (customMinutes != null && customMinutes > 0) {
      _customFocusMinutes = customMinutes.clamp(1, 180);
    }
    _activeFocusMode = mode;
    _activeFocusTaskId = null;
    _activeFocusTitle = switch (mode) {
      FocusMode.fiveMin => '5-Minute Start',
      FocusMode.pomodoro => 'Pomodoro Focus',
      FocusMode.deepWork => 'Deep Work',
      FocusMode.custom => '$_customFocusMinutes-Min Custom Focus',
    };
    _plannedDurationSeconds = switch (mode) {
      FocusMode.fiveMin => 5 * 60,
      FocusMode.pomodoro => 25 * 60,
      FocusMode.deepWork => 50 * 60,
      FocusMode.custom => _customFocusMinutes * 60,
    };
    notifyListeners();
  }

  void startFocusTimer({
    TaskItem? task,
    String? customTitle,
    FocusMode? mode,
    int? overrideSeconds,
    bool switchToFocusTab = true,
  }) {
    _ticker?.cancel();
    _recentlyCompletedSession = null;
    final targetMode = mode ?? _activeFocusMode;
    _activeFocusMode = targetMode;
    _activeFocusTaskId = task?.id ?? _activeFocusTaskId;
    _activeFocusTitle = customTitle ??
        task?.title ??
        switch (targetMode) {
          FocusMode.fiveMin => '5-Minute Start',
          FocusMode.pomodoro => 'Pomodoro Focus',
          FocusMode.deepWork => 'Deep Work',
          FocusMode.custom => '$_customFocusMinutes-Min Custom Focus',
        };

    _plannedDurationSeconds = overrideSeconds ??
        switch (targetMode) {
          FocusMode.fiveMin => 5 * 60,
          FocusMode.pomodoro => 25 * 60,
          FocusMode.deepWork => 50 * 60,
          FocusMode.custom => _customFocusMinutes * 60,
        };

    final now = DateTime.now();
    _focusStartedAt = now;
    _focusEndTime = now.add(Duration(seconds: _plannedDurationSeconds));
    _pausedRemaining = null;

    if (switchToFocusTab) {
      setDestination(AppDestination.focus);
    }

    SoundService.playCreate();
    _startTicker();
    notifyListeners();
  }

  /// Feel-Good 5-Minute Rule extension: after completing 5 min, continue for the
  /// remaining 20 minutes on the same task (25 min total including the 5 min spent).
  void extendFiveMinToPomodoro() {
    final recent = _recentlyCompletedSession;
    if (recent == null) return;
    startFocusTimer(
      customTitle: recent.title,
      mode: FocusMode.pomodoro,
      overrideSeconds: 20 * 60,
      switchToFocusTab: false,
    );
  }

  void pauseOrResumeFocus() {
    if (isFocusRunning) {
      _pausedRemaining = focusRemaining;
      _focusEndTime = null;
      _ticker?.cancel();
    } else if (isFocusPaused) {
      _focusEndTime = DateTime.now().add(_pausedRemaining!);
      _pausedRemaining = null;
      _startTicker();
    }
    notifyListeners();
  }

  void cancelFocusTimer() {
    _ticker?.cancel();
    _focusEndTime = null;
    _pausedRemaining = null;
    _focusStartedAt = null;
    notifyListeners();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_focusEndTime != null && !DateTime.now().isBefore(_focusEndTime!)) {
        _completeFocusSession();
      } else {
        // Only notifies timer widgets — avoids rebuilding Today/Habits/Calendar every second!
        focusTick.value++;
      }
    });
  }

  Future<void> completeFocusEarly() async => _completeFocusSession();

  Future<void> _completeFocusSession() async {
    _ticker?.cancel();
    final elapsed = _plannedDurationSeconds - focusRemaining.inSeconds;
    final actualSeconds = elapsed < 30 ? _plannedDurationSeconds : elapsed;
    final nowUtc = DateTime.now().toUtc();

    final session = FocusSession(
      id: _uuid.v4(),
      linkedTaskId: _activeFocusTaskId,
      title: _activeFocusTitle,
      mode: _activeFocusMode,
      startedAt: (_focusStartedAt ?? DateTime.now()).toUtc(),
      durationSeconds: actualSeconds,
      updatedAt: nowUtc,
    );

    _focusEndTime = null;
    _pausedRemaining = null;
    _focusStartedAt = null;
    _recentlyCompletedSession = session;

    _focusSessions.insert(0, session);
    await _store.saveFocusSessions(_focusSessions);
    SoundService.playTimerDone();
    if (_notificationsEnabled) {
      NotificationService.showNow(
        id: 7777,
        title: 'Focus session complete',
        body: '${session.title} — great work!',
      );
    }
    _pushWidgetSnapshot();
    _scheduleAutoSync();
    notifyListeners();
  }

  Future<void> tagRecentFocusEnergy(EnergyTag tag) async {
    final recent = _recentlyCompletedSession;
    if (recent == null) return;
    final idx = _focusSessions.indexWhere((s) => s.id == recent.id);
    if (idx != -1) {
      _focusSessions[idx] = FocusSession(
        id: recent.id,
        linkedTaskId: recent.linkedTaskId,
        title: recent.title,
        mode: recent.mode,
        startedAt: recent.startedAt,
        durationSeconds: recent.durationSeconds,
        energyTag: tag,
        updatedAt: DateTime.now().toUtc(),
      );
      await _store.saveFocusSessions(_focusSessions);
    }
    _recentlyCompletedSession = null;
    notifyListeners();
  }

  void dismissRecentFocusBanner() {
    _recentlyCompletedSession = null;
    notifyListeners();
  }

  // --- Phase 3: Encrypted Journal Vault Actions ---

  Future<String> setupJournalVault(String passphrase) async {
    final result = await VaultCrypto.createVault(passphrase);
    final nowIso = result.config.updatedAt ?? DateTime.now().toUtc().toIso8601String();
    _vaultConfig = result.config;
    _vaultUpdatedAt = nowIso;
    _unlockedVaultKey = result.vaultKey;
    _unlockedJournalEntries = [];
    notifyListeners();
    await _store.saveVaultConfig(result.config);
    await _store.saveVaultUpdatedAt(nowIso);
    SoundService.playCreate();
    _scheduleAutoSync();
    return result.recoveryKeyDisplay;
  }

  /// Explicitly resets the Journal Vault (when the user forgot their journal passphrase/key).
  /// Marks unreadable encrypted journal records as deleted and clears vault config so the
  /// user can set up a fresh journal vault — and syncs this reset cleanly across all devices.
  Future<void> resetJournalVault() async {
    final nowUtc = DateTime.now().toUtc();
    final nowIso = nowUtc.toIso8601String();
    _journalRecords = _journalRecords
        .map((r) => r.isDeleted
            ? r
            : EncryptedJournalRecord(
                id: r.id,
                dateKey: r.dateKey,
                ciphertextB64: r.ciphertextB64,
                nonceB64: r.nonceB64,
                macB64: r.macB64,
                createdAt: r.createdAt,
                updatedAt: nowUtc,
                deletedAt: nowUtc,
              ))
        .toList();
    _vaultConfig = null;
    _vaultUpdatedAt = nowIso;
    _unlockedVaultKey = null;
    _unlockedJournalEntries = [];
    SoundService.playClear();
    notifyListeners();
    await _store.clearVaultConfig();
    await _store.saveVaultUpdatedAt(nowIso);
    await _store.saveJournalRecords(_journalRecords);
    _scheduleAutoSync();
  }

  Future<bool> unlockJournalVault(String secret) async {
    final config = _vaultConfig;
    if (config == null) return false;
    final key = await VaultCrypto.unlockVault(config, secret);
    if (key == null) return false;

    final decrypted = <JournalEntry>[];
    for (final rec in _journalRecords.where((r) => !r.isDeleted)) {
      try {
        final clearJsonStr = await VaultCrypto.decryptText(
          EncryptedPayload(
            ciphertextB64: rec.ciphertextB64,
            nonceB64: rec.nonceB64,
            macB64: rec.macB64,
          ),
          key,
        );
        final map = jsonDecode(clearJsonStr) as Map<String, dynamic>;
        decrypted.add(JournalEntry.fromDecrypted(record: rec, contentJson: map));
      } catch (_) {
        // Skip any corrupted record safely
      }
    }
    decrypted.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    _unlockedVaultKey = key;
    _unlockedJournalEntries = decrypted;
    SoundService.playComplete();
    notifyListeners();
    return true;
  }

  void lockJournalVault() {
    _unlockedVaultKey = null;
    _unlockedJournalEntries = [];
    notifyListeners();
  }

  Future<void> saveJournalEntry({
    String? existingId,
    required String title,
    required String body,
    EnergyTag? energyTag,
    List<JournalPhoto> photos = const [],
    List<JournalVoiceNote> voiceNotes = const [],
  }) async {
    final key = _unlockedVaultKey;
    if (key == null) return;

    final nowUtc = DateTime.now().toUtc();
    final id = existingId ?? _uuid.v4();
    final existingIdx = _journalRecords.indexWhere((r) => r.id == id);
    final createdAt = existingIdx != -1 ? _journalRecords[existingIdx].createdAt : nowUtc;
    final dayKey = existingIdx != -1
        ? _journalRecords[existingIdx].dateKey
        : dateKey(_todayDate);

    final entry = JournalEntry(
      id: id,
      dateKey: dayKey,
      title: title.trim().isEmpty ? 'Untitled Reflection' : title.trim(),
      body: body.trim(),
      energyTag: energyTag,
      photos: photos,
      voiceNotes: voiceNotes,
      createdAt: createdAt,
      updatedAt: nowUtc,
    );

    final encrypted = await VaultCrypto.encryptText(
      jsonEncode(entry.contentToJson()),
      key,
    );

    final record = EncryptedJournalRecord(
      id: id,
      dateKey: dayKey,
      ciphertextB64: encrypted.ciphertextB64,
      nonceB64: encrypted.nonceB64,
      macB64: encrypted.macB64,
      createdAt: createdAt,
      updatedAt: nowUtc,
    );

    if (existingIdx != -1) {
      _journalRecords[existingIdx] = record;
    } else {
      _journalRecords.insert(0, record);
    }

    final memIdx = _unlockedJournalEntries.indexWhere((e) => e.id == id);
    if (memIdx != -1) {
      _unlockedJournalEntries[memIdx] = entry;
    } else {
      _unlockedJournalEntries.insert(0, entry);
    }

    await _store.saveJournalRecords(_journalRecords);
    SoundService.playCreate();
    _scheduleAutoSync();
    notifyListeners();
  }

  Future<void> deleteJournalEntry(String id) async {
    final idx = _journalRecords.indexWhere((r) => r.id == id);
    if (idx != -1) {
      final old = _journalRecords[idx];
      _journalRecords[idx] = EncryptedJournalRecord(
        id: old.id,
        dateKey: old.dateKey,
        ciphertextB64: old.ciphertextB64,
        nonceB64: old.nonceB64,
        macB64: old.macB64,
        createdAt: old.createdAt,
        updatedAt: DateTime.now().toUtc(),
        deletedAt: DateTime.now().toUtc(),
      );
      await _store.saveJournalRecords(_journalRecords);
      _scheduleAutoSync();
    }
    _unlockedJournalEntries.removeWhere((e) => e.id == id);
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _autoSyncTimer?.cancel();
    _syncPollTimer?.cancel();
    focusTick.dispose();
    super.dispose();
  }

  // --- Notes & Web Catcher (Google Keep + Readwise) ---

  List<NoteItem> get activeNotes {
    final list = _notes
        .where((n) => !n.isDeleted && !n.isArchived && _matchesProjectOrAll(n.project))
        .toList();
    list.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return list;
  }

  List<NoteItem> get allActiveNotesUnfiltered {
    final list = _notes.where((n) => !n.isDeleted && !n.isArchived).toList();
    list.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return list;
  }

  List<NoteItem> get archivedNotes {
    final list = _notes.where((n) => !n.isDeleted && n.isArchived).toList();
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  List<String> get allNoteTags {
    final set = <String>{};
    for (final n in _notes.where((n) => !n.isDeleted)) {
      for (final t in n.tags) {
        final clean = t.trim().toLowerCase();
        if (clean.isNotEmpty) set.add(clean);
      }
    }
    final sorted = set.toList()..sort();
    return sorted;
  }

  bool _matchesProjectOrAll(String project) => _matchesProject(project);

  Future<NoteItem> saveNote({
    String? existingId,
    required String title,
    required String body,
    String sourceUrl = '',
    String sourceTitle = '',
    List<String> tags = const [],
    String colorKey = 'default',
    String? project,
    bool? isPinned,
    bool? isArchived,
    List<AttachmentItem> attachments = const [],
    List<JournalVoiceNote> voiceNotes = const [],
  }) async {
    final nowUtc = DateTime.now().toUtc();
    final idx = existingId != null ? _notes.indexWhere((n) => n.id == existingId) : -1;
    final cleanTags = tags
        .map((t) => t.trim().replaceFirst('#', '').toLowerCase())
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList();

    final NoteItem saved;
    if (idx != -1) {
      final old = _notes[idx];
      saved = old.copyWith(
        title: title.trim(),
        body: body,
        sourceUrl: sourceUrl.trim(),
        sourceTitle: sourceTitle.trim(),
        tags: cleanTags,
        colorKey: colorKey,
        project: project ?? old.project,
        isPinned: isPinned ?? old.isPinned,
        isArchived: isArchived ?? old.isArchived,
        attachments: attachments,
        voiceNotes: voiceNotes,
        updatedAt: nowUtc,
      );
      _notes[idx] = saved;
    } else {
      saved = NoteItem(
        id: _uuid.v4(),
        title: title.trim(),
        body: body,
        sourceUrl: sourceUrl.trim(),
        sourceTitle: sourceTitle.trim(),
        tags: cleanTags,
        colorKey: colorKey,
        project: project ?? _selectedProjectFilter ?? 'personal',
        isPinned: isPinned ?? false,
        isArchived: isArchived ?? false,
        attachments: attachments,
        voiceNotes: voiceNotes,
        createdAt: nowUtc,
        updatedAt: nowUtc,
      );
      _notes.insert(0, saved);
    }

    await _store.saveNotes(_notes);
    SoundService.playCreate();
    _pushWidgetSnapshot();
    _scheduleAutoSync();
    notifyListeners();
    return saved;
  }

  Future<void> toggleNotePin(String id) async {
    final idx = _notes.indexWhere((n) => n.id == id);
    if (idx == -1) return;
    _notes[idx] = _notes[idx].copyWith(isPinned: !_notes[idx].isPinned);
    await _store.saveNotes(_notes);
    _pushWidgetSnapshot();
    _scheduleAutoSync();
    notifyListeners();
  }

  Future<void> toggleNoteArchive(String id) async {
    final idx = _notes.indexWhere((n) => n.id == id);
    if (idx == -1) return;
    _notes[idx] = _notes[idx].copyWith(
      isArchived: !_notes[idx].isArchived,
      isPinned: false,
    );
    await _store.saveNotes(_notes);
    _pushWidgetSnapshot();
    _scheduleAutoSync();
    notifyListeners();
  }

  Future<void> toggleNoteChecklistLine(String id, int lineIndex) async {
    final idx = _notes.indexWhere((n) => n.id == id);
    if (idx == -1) return;
    _notes[idx] = _notes[idx].toggleChecklistAtLine(lineIndex);
    await _store.saveNotes(_notes);
    SoundService.playComplete();
    _pushWidgetSnapshot();
    _scheduleAutoSync();
    notifyListeners();
  }

  Future<void> deleteNote(String id) async {
    final idx = _notes.indexWhere((n) => n.id == id);
    if (idx == -1) return;
    final nowUtc = DateTime.now().toUtc();
    _notes[idx] = _notes[idx].copyWith(deletedAt: nowUtc, updatedAt: nowUtc);
    await _store.saveNotes(_notes);
    SoundService.playClear();
    _pushWidgetSnapshot();
    _scheduleAutoSync();
    notifyListeners();
  }

  /// Converts a Note (or Web Clip) straight into an actionable Task!
  Future<TaskItem> convertNoteToTask(NoteItem note) async {
    final title = note.title.trim().isNotEmpty
        ? note.title.trim()
        : note.body.split('\n').firstWhere((l) => l.trim().isNotEmpty, orElse: () => 'Note Task');
    final cleanTitle = title.replaceAll(RegExp(r'^[#*>\-\[\]xX\s]+'), '').trim();
    final extraLinks = <AttachmentItem>[
      ...note.attachments,
      if (note.sourceUrl.isNotEmpty)
        AttachmentItem(
          id: _uuid.v4(),
          label: note.sourceTitle.isNotEmpty
              ? note.sourceTitle
              : (note.sourceDomain.isNotEmpty ? note.sourceDomain : 'Source Clip'),
          uri: note.sourceUrl,
          type: AttachmentType.link,
        ),
    ];
    final nowUtc = DateTime.now().toUtc();
    final task = TaskItem(
      id: _uuid.v4(),
      title: cleanTitle.isEmpty ? 'Action from Note' : cleanTitle,
      notes: note.body,
      dueDate: _todayDate,
      project: note.project,
      attachments: extraLinks,
      voiceNotes: note.voiceNotes,
      createdAt: nowUtc,
      updatedAt: nowUtc,
    );
    _tasks.insert(0, task);
    await _store.saveTasks(_tasks);
    SoundService.playComplete();
    _pushWidgetSnapshot();
    _rescheduleNotifications();
    _scheduleAutoSync();
    notifyListeners();
    return task;
  }

  // --- Full-App Global Search (STRICTLY EXCLUDES ENCRYPTED JOURNAL!) ---

  /// Searches Tasks, Notes & Web Clips, Calendar Events, and Habits.
  /// By strict security design, private Encrypted Journal records are NEVER searched or returned here.
  List<GlobalSearchHit> searchEverywhere(String rawQuery) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return const [];
    final hits = <GlobalSearchHit>[];

    // 1. Tasks
    for (final t in activeTasks) {
      final matches = t.title.toLowerCase().contains(q) ||
          t.notes.toLowerCase().contains(q) ||
          t.project.toLowerCase().contains(q) ||
          t.subtasks.any((s) => s.title.toLowerCase().contains(q)) ||
          t.attachments.any((a) => a.label.toLowerCase().contains(q));
      if (matches) {
        hits.add(
          GlobalSearchHit(
            kind: GlobalSearchKind.task,
            id: t.id,
            title: t.title,
            subtitle:
                '${t.isCompleted ? 'Completed' : 'Task'} • #${projectLabel(t.project)}${t.formattedTime != null ? ' • ${t.formattedTime}' : ''}',
            accent: projectColor(t.project),
            task: t,
          ),
        );
      }
    }

    // 2. Notes & Web Clips
    for (final n in _notes.where((n) => !n.isDeleted)) {
      if (n.matchesQuery(q)) {
        final snippet = n.body
            .replaceAll(RegExp(r'[#*>`_\-\[\]]'), '')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        hits.add(
          GlobalSearchHit(
            kind: GlobalSearchKind.note,
            id: n.id,
            title: n.title.isNotEmpty
                ? n.title
                : (snippet.isNotEmpty ? snippet : 'Note'),
            subtitle: n.isWebClip
                ? 'Clip • ${n.sourceDomain}'
                : (n.tags.isNotEmpty
                    ? 'Note • ${n.tags.map((t) => '#$t').join(' ')}'
                    : 'Note'),
            accent: NoteItem.accentForKey(n.colorKey),
            note: n,
          ),
        );
      }
    }

    // 3. Calendar Events
    for (final ev in activeEvents) {
      final matches = ev.title.toLowerCase().contains(q) ||
          ev.location.toLowerCase().contains(q) ||
          ev.notes.toLowerCase().contains(q) ||
          ev.project.toLowerCase().contains(q);
      if (matches) {
        hits.add(
          GlobalSearchHit(
            kind: GlobalSearchKind.event,
            id: ev.id,
            title: ev.title,
            subtitle:
                'Event • ${ev.formattedTimeRange}${ev.location.isNotEmpty ? ' • ${ev.location}' : ''}',
            accent: ArcColors.brandSky,
            event: ev,
          ),
        );
      }
    }

    // 4. Habits
    for (final h in activeHabits) {
      if (h.name.toLowerCase().contains(q) || h.subtitle.toLowerCase().contains(q)) {
        hits.add(
          GlobalSearchHit(
            kind: GlobalSearchKind.habit,
            id: h.id,
            title: h.name,
            subtitle: 'Habit • Goal ${h.dailyGoal} ${h.unit}',
            accent: Color(h.colorValue),
            habit: h,
          ),
        );
      }
    }

    return hits;
  }
}