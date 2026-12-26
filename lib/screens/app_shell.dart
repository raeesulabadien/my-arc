import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/global_search_sheet.dart';
import '../widgets/my_arc_logo.dart';
import '../widgets/quick_add_sheet.dart';
import '../widgets/user_avatar.dart';
import 'calendar_screen.dart';
import 'focus_screen.dart';
import 'habits_screen.dart';
import 'journal_screen.dart';
import 'more_screen.dart';
import 'notes_screen.dart';
import 'onboarding_flow.dart';
import 'settings_screen.dart';
import 'tasks_screen.dart';
import 'today_screen.dart';
import 'widget_hub_screen.dart';

/// Cohesive Cross-Platform Shell for My Arc:
/// - Phone (< 760px): Bottom bar with Today, Tasks, Calendar, Notes, and More
///   (More exposes Habits/Deen, Focus, Journal, Widget Hub, Evening Shutdown & Settings
///   with proper back-navigation via PopScope + AppBar back arrow).
/// - Desktop (>= 760px): Persistent sidebar exposing Today, Tasks, Calendar, Notes,
///   Habits & Deen, Focus, Journal, and Projects directly, with Settings secondary.
/// - Uses IndexedStack to preserve scroll positions and entered filter state across tabs.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  // Ordered identically to AppDestination.values
  static const _screens = [
    TodayScreen(key: ValueKey('today')),
    TasksScreen(key: ValueKey('tasks')),
    CalendarScreen(key: ValueKey('calendar')),
    NotesScreen(key: ValueKey('notes')),
    HabitsScreen(key: ValueKey('habits')),
    FocusScreen(key: ValueKey('focus')),
    JournalScreen(key: ValueKey('journal')),
    SettingsScreen(key: ValueKey('settings')),
    MoreScreen(key: ValueKey('more')),
  ];

  StreamSubscription<Uri?>? _widgetClickSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AppState>().syncInBackgroundIfReady();
      _setupAndroidWidgetDeepLinks();
    });
  }

  Future<void> _setupAndroidWidgetDeepLinks() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final initialUri = await HomeWidget.initiallyLaunchedFromHomeWidget();
      if (initialUri != null && mounted) {
        _handleWidgetDeepLink(initialUri);
      }
      _widgetClickSub = HomeWidget.widgetClicked.listen((uri) {
        if (uri != null && mounted) {
          _handleWidgetDeepLink(uri);
        }
      });
    } catch (_) {}
  }

  void _handleWidgetDeepLink(Uri uri) {
    final state = context.read<AppState>();
    final action = uri.host == 'action'
        ? (uri.pathSegments.isNotEmpty ? uri.pathSegments.first : '')
        : uri.host;
    switch (action) {
      case 'quick_task':
        state.setDestination(AppDestination.today);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) showQuickAddSheet(context);
        });
        break;
      case 'quick_note':
        state.setDestination(AppDestination.notes);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) showNoteEditorSheet(context);
        });
        break;
      case 'habits':
        state.setDestination(AppDestination.habits);
        break;
      case 'calendar':
        state.setDestination(AppDestination.calendar);
        break;
      case 'focus':
        state.setDestination(AppDestination.focus);
        break;
      case 'journal':
        state.setDestination(AppDestination.journal);
        break;
      default:
        break;
    }
  }

  @override
  void dispose() {
    _widgetClickSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (!mounted) return;
    final state = context.read<AppState>();
    if (lifecycle == AppLifecycleState.resumed) {
      state.onAppResumed();
    } else if (lifecycle == AppLifecycleState.paused ||
        lifecycle == AppLifecycleState.hidden ||
        lifecycle == AppLifecycleState.detached) {
      state.onAppBackgrounded();
    }
  }

  void _openSearch(BuildContext context, AppState state) {
    showGlobalSearchSheet(
      context,
      onOpenNote: (noteId) {
        final match = state.allActiveNotesUnfiltered
                .where((n) => n.id == noteId)
                .firstOrNull ??
            state.archivedNotes.where((n) => n.id == noteId).firstOrNull;
        if (match != null && context.mounted) {
          showNoteEditorSheet(context, existing: match);
        }
      },
    );
  }

  void _openPrimaryCapture(BuildContext context, AppState state) {
    if (state.destination == AppDestination.notes) {
      showNoteEditorSheet(context);
      return;
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final defaultDate = switch (state.destination) {
      AppDestination.today => today,
      AppDestination.calendar => today,
      _ => null, // Tasks > Inbox defaults to Inbox (unscheduled)
    };
    showQuickAddSheet(
      context,
      defaultDate: defaultDate,
      startAsEvent: state.destination == AppDestination.calendar,
      defaultProject: state.destination == AppDestination.tasks &&
              state.tasksHubScope == TasksHubScope.projects
          ? state.selectedProjectFilter
          : null,
    );
  }

  bool _isMobileSubDestination(AppDestination d) =>
      d == AppDestination.habits ||
      d == AppDestination.focus ||
      d == AppDestination.journal ||
      d == AppDestination.settings;

  int _phoneNavIndex(AppDestination d) {
    return switch (d) {
      AppDestination.today => 0,
      AppDestination.tasks => 1,
      AppDestination.calendar => 2,
      AppDestination.notes => 3,
      _ => 4, // More & sub-destinations (Habits, Focus, Journal, Settings)
    };
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    if (state.showOnboardingFlow) {
      return const OnboardingOverlay();
    }

    if (state.miniWidgetMode) {
      return CallbackShortcuts(
        bindings: {
          const SingleActivator(
            LogicalKeyboardKey.keyM,
            control: true,
            shift: true,
          ): state.toggleMiniWidgetMode,
        },
        child: const Focus(
          autofocus: true,
          child: WidgetHubScreen(),
        ),
      );
    }

    final theme = Theme.of(context);
    final isDesktop = MediaQuery.of(context).size.width >= 760;
    final dest = state.destination;
    // If window resized to desktop while on Phone's "More" hub, show Today cleanly
    final effectiveDest =
        (isDesktop && dest == AppDestination.more) ? AppDestination.today : dest;
    final showMobileBack = !isDesktop && _isMobileSubDestination(effectiveDest);
    final showPhoneFab = !isDesktop &&
        (effectiveDest == AppDestination.today ||
            effectiveDest == AppDestination.tasks ||
            effectiveDest == AppDestination.calendar ||
            effectiveDest == AppDestination.notes);

    return PopScope(
      canPop: isDesktop || !showMobileBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && showMobileBack) {
          if (!state.goBack()) {
            state.selectPrimaryDestination(AppDestination.more);
          }
        }
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
              _openPrimaryCapture(context, state),
          const SingleActivator(LogicalKeyboardKey.keyF, control: true): () =>
              _openSearch(context, state),
          const SingleActivator(
            LogicalKeyboardKey.keyM,
            control: true,
            shift: true,
          ): state.toggleMiniWidgetMode,
          const SingleActivator(LogicalKeyboardKey.digit1, control: true): () =>
              state.selectPrimaryDestination(AppDestination.today),
          const SingleActivator(LogicalKeyboardKey.digit2, control: true): () =>
              state.selectPrimaryDestination(AppDestination.tasks),
          const SingleActivator(LogicalKeyboardKey.digit3, control: true): () =>
              state.selectPrimaryDestination(AppDestination.calendar),
          const SingleActivator(LogicalKeyboardKey.digit4, control: true): () =>
              state.selectPrimaryDestination(AppDestination.notes),
          const SingleActivator(LogicalKeyboardKey.digit5, control: true): () =>
              state.selectPrimaryDestination(AppDestination.habits),
          const SingleActivator(LogicalKeyboardKey.digit6, control: true): () =>
              state.selectPrimaryDestination(AppDestination.focus),
          const SingleActivator(LogicalKeyboardKey.digit7, control: true): () =>
              state.selectPrimaryDestination(AppDestination.journal),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            appBar: isDesktop
                ? null
                : AppBar(
                    leading: showMobileBack
                        ? IconButton(
                            onPressed: () {
                              if (!state.goBack()) {
                                state.selectPrimaryDestination(
                                    AppDestination.more);
                              }
                            },
                            tooltip: 'Back',
                            icon: const Icon(Icons.arrow_back_rounded),
                          )
                        : null,
                    title: showMobileBack
                        ? Text(
                            switch (effectiveDest) {
                              AppDestination.habits => 'Habits & Deen',
                              AppDestination.focus => 'Focus',
                              AppDestination.journal => 'Journal',
                              AppDestination.settings => 'Settings',
                              _ => 'My Arc',
                            },
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 18,
                            ),
                          )
                        : const Row(
                            children: [
                              MyArcLogo(size: 28),
                              SizedBox(width: 9),
                              Text(
                                'My Arc',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 18,
                                  letterSpacing: -0.4,
                                ),
                              ),
                            ],
                          ),
                    actions: [
                      if (state.isFocusRunning &&
                          effectiveDest != AppDestination.focus)
                        ValueListenableBuilder<int>(
                          valueListenable: state.focusTick,
                          builder: (ctx, tick, child) => TextButton.icon(
                            onPressed: () =>
                                state.setDestination(AppDestination.focus),
                            icon: const Icon(Icons.timer_rounded,
                                size: 15, color: ArcColors.amber),
                            label: Text(
                              '${state.focusRemaining.inMinutes}:${(state.focusRemaining.inSeconds % 60).toString().padLeft(2, '0')}',
                              style: const TextStyle(
                                color: ArcColors.amber,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                        ),
                      IconButton(
                        onPressed: () => _openSearch(context, state),
                        tooltip: 'Search (Ctrl+F)',
                        icon: const Icon(Icons.search_rounded, size: 22),
                      ),
                      const SizedBox(width: 4),
                    ],
                  ),
            body: isDesktop
                ? Row(
                    children: [
                      _DesktopSidebar(
                        state: state,
                        effectiveDest: effectiveDest,
                        onOpenSearch: () => _openSearch(context, state),
                        onQuickAdd: () => _openPrimaryCapture(context, state),
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(
                        child: IndexedStack(
                          index: effectiveDest.index,
                          children: _screens
                              .asMap()
                              .entries
                              .map(
                                (e) => TickerMode(
                                  enabled: e.key == effectiveDest.index,
                                  child: e.value,
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ],
                  )
                : SafeArea(
                    top: false,
                    child: IndexedStack(
                      index: effectiveDest.index,
                      children: _screens
                          .asMap()
                          .entries
                          .map(
                            (e) => TickerMode(
                              enabled: e.key == effectiveDest.index,
                              child: e.value,
                            ),
                          )
                          .toList(),
                    ),
                  ),
            floatingActionButton: showPhoneFab
                ? SizedBox(
                    width: 56,
                    height: 56,
                    child: FloatingActionButton(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        _openPrimaryCapture(context, state);
                      },
                      tooltip: effectiveDest == AppDestination.notes
                          ? 'New Note'
                          : 'Quick Add (Ctrl+K)',
                      backgroundColor: theme.colorScheme.primary,
                      foregroundColor: theme.colorScheme.onPrimary,
                      elevation: 3,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(Icons.add_rounded, size: 28),
                    ),
                  )
                : null,
            bottomNavigationBar: isDesktop
                ? null
                : Container(
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(color: theme.colorScheme.outline),
                      ),
                    ),
                    child: NavigationBar(
                      selectedIndex: _phoneNavIndex(effectiveDest),
                      onDestinationSelected: (i) {
                        HapticFeedback.selectionClick();
                        const phoneTargets = [
                          AppDestination.today,
                          AppDestination.tasks,
                          AppDestination.calendar,
                          AppDestination.notes,
                          AppDestination.more,
                        ];
                        state.selectPrimaryDestination(phoneTargets[i]);
                      },
                      destinations: [
                        NavigationDestination(
                          icon: const Icon(Icons.today_outlined, size: 22),
                          selectedIcon: Icon(Icons.today_rounded,
                              size: 22, color: theme.colorScheme.primary),
                          label: 'Today',
                        ),
                        NavigationDestination(
                          icon: const Icon(Icons.inbox_outlined, size: 22),
                          selectedIcon: Icon(Icons.inbox_rounded,
                              size: 22, color: theme.colorScheme.primary),
                          label: 'Tasks',
                        ),
                        NavigationDestination(
                          icon: const Icon(Icons.calendar_month_outlined, size: 22),
                          selectedIcon: Icon(Icons.calendar_month_rounded,
                              size: 22, color: theme.colorScheme.primary),
                          label: 'Calendar',
                        ),
                        NavigationDestination(
                          icon: const Icon(Icons.sticky_note_2_outlined, size: 22),
                          selectedIcon: Icon(Icons.sticky_note_2_rounded,
                              size: 22, color: theme.colorScheme.primary),
                          label: 'Notes',
                        ),
                        NavigationDestination(
                          icon: const Icon(Icons.grid_view_outlined, size: 22),
                          selectedIcon: Icon(Icons.grid_view_rounded,
                              size: 22, color: theme.colorScheme.primary),
                          label: 'More',
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _DesktopSidebar extends StatelessWidget {
  final AppState state;
  final AppDestination effectiveDest;
  final VoidCallback onOpenSearch;
  final VoidCallback onQuickAdd;

  const _DesktopSidebar({
    required this.state,
    required this.effectiveDest,
    required this.onOpenSearch,
    required this.onQuickAdd,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inboxCount = state.inboxTasks.length;
    final notesCount = state.allActiveNotesUnfiltered.length;
    final selectedProj = effectiveDest == AppDestination.tasks &&
            state.tasksHubScope == TasksHubScope.projects
        ? state.selectedProjectFilter
        : null;

    return Container(
      width: 248,
      color: theme.colorScheme.surfaceContainerLow,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Brand Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                const MyArcLogo(size: 30),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'My Arc',
                    style: TextStyle(
                      fontSize: 17.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                ),
                Tooltip(
                  message: 'Widget Hub (Ctrl+Shift+M)',
                  child: IconButton(
                    onPressed: state.toggleMiniWidgetMode,
                    icon: const Icon(Icons.widgets_outlined, size: 18),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Primary Capture + Search
          SizedBox(
            width: double.infinity,
            child: Tooltip(
              message: 'Quick Add (Ctrl+K)',
              child: FilledButton(
                onPressed: onQuickAdd,
                style: FilledButton.styleFrom(
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: theme.colorScheme.onPrimary,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.add_rounded, size: 18),
                    const SizedBox(width: 7),
                    const Expanded(
                      child: Text(
                        'Quick Add',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text('Ctrl+K',
                        style: TextStyle(
                          fontSize: 11,
                          color: theme.colorScheme.onPrimary.withValues(alpha: 0.72),
                        )),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 7),
          SizedBox(
            width: double.infinity,
            child: Tooltip(
              message: 'Search Everywhere (Ctrl+F)',
              child: InkWell(
                onTap: onOpenSearch,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 8.5),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.045),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.search_rounded,
                          size: 16, color: theme.textTheme.bodySmall?.color),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Search',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text('Ctrl+F',
                          style: theme.textTheme.bodySmall
                              ?.copyWith(fontSize: 11)),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Scrollable Navigation Areas + Projects
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SidebarItem(
                    icon: Icons.today_rounded,
                    label: 'Today',
                    accent: theme.colorScheme.primary,
                    selected: effectiveDest == AppDestination.today,
                    badge: state.overdueTasks.isNotEmpty
                        ? '${state.overdueTasks.length}'
                        : null,
                    badgeColor: ArcColors.coral,
                    onTap: () =>
                        state.selectPrimaryDestination(AppDestination.today),
                  ),
                  _SidebarItem(
                    icon: Icons.inbox_rounded,
                    label: 'Tasks',
                    accent: theme.colorScheme.primary,
                    selected: effectiveDest == AppDestination.tasks &&
                        selectedProj == null,
                    badge: inboxCount > 0 ? '$inboxCount' : null,
                    badgeColor: theme.colorScheme.primary,
                    onTap: () {
                      if (state.tasksHubScope == TasksHubScope.projects &&
                          state.selectedProjectFilter != null) {
                        state.openTasksScope(TasksHubScope.inbox);
                      } else {
                        state.selectPrimaryDestination(AppDestination.tasks);
                      }
                    },
                  ),
                  _SidebarItem(
                    icon: Icons.calendar_month_rounded,
                    label: 'Calendar',
                    accent: theme.colorScheme.primary,
                    selected: effectiveDest == AppDestination.calendar,
                    onTap: () =>
                        state.selectPrimaryDestination(AppDestination.calendar),
                  ),
                  _SidebarItem(
                    icon: Icons.sticky_note_2_rounded,
                    label: 'Notes',
                    accent: theme.colorScheme.primary,
                    selected: effectiveDest == AppDestination.notes,
                    badge: notesCount > 0 ? '$notesCount' : null,
                    badgeColor: theme.colorScheme.primary,
                    onTap: () =>
                        state.selectPrimaryDestination(AppDestination.notes),
                  ),

                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
                    child: Text('RHYTHM & REFLECTION',
                        style: theme.textTheme.labelMedium
                            ?.copyWith(fontSize: 10.5)),
                  ),
                  _SidebarItem(
                    icon: Icons.auto_graph_rounded,
                    label: 'Habits & Deen',
                    accent: theme.colorScheme.primary,
                    selected: effectiveDest == AppDestination.habits,
                    onTap: () =>
                        state.selectPrimaryDestination(AppDestination.habits),
                  ),
                  ValueListenableBuilder<int>(
                    valueListenable: state.focusTick,
                    builder: (ctx, tick, child) => _SidebarItem(
                      icon: Icons.timer_rounded,
                      label: 'Focus',
                      accent: theme.colorScheme.primary,
                      selected: effectiveDest == AppDestination.focus,
                      badge: state.isFocusRunning
                          ? '${state.focusRemaining.inMinutes}:${(state.focusRemaining.inSeconds % 60).toString().padLeft(2, '0')}'
                          : null,
                      badgeColor: theme.colorScheme.primary,
                      onTap: () =>
                          state.selectPrimaryDestination(AppDestination.focus),
                    ),
                  ),
                  _SidebarItem(
                    icon: Icons.lock_outline_rounded,
                    label: 'Journal',
                    accent: theme.colorScheme.primary,
                    selected: effectiveDest == AppDestination.journal,
                    onTap: () =>
                        state.selectPrimaryDestination(AppDestination.journal),
                  ),

                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 0, 6, 3),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text('PROJECTS',
                              style: theme.textTheme.labelMedium
                                  ?.copyWith(fontSize: 10.5)),
                        ),
                        InkWell(
                          onTap: () =>
                              state.openTasksScope(TasksHubScope.projects),
                          borderRadius: BorderRadius.circular(6),
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: Text(
                              'All',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 11,
                                color: ArcColors.brandSky,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ...state.projects.map((proj) {
                    final openCount = state.activeTasks
                        .where((t) =>
                            !t.isCompleted &&
                            t.project.toLowerCase() == proj.id.toLowerCase())
                        .length;
                    final isSel = selectedProj == proj.id;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 1),
                      child: InkWell(
                        onTap: () => state.openProjectWorkspace(proj.id),
                        borderRadius: BorderRadius.circular(9),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5.5),
                          decoration: BoxDecoration(
                            color: isSel
                                ? theme.colorScheme.primary.withValues(alpha: 0.14)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.tag_rounded,
                                size: 14,
                                color: isSel
                                    ? theme.colorScheme.primary
                                    : theme.textTheme.bodySmall?.color
                                        ?.withValues(alpha: 0.7),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Text(
                                  proj.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: isSel
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: isSel
                                        ? theme.colorScheme.onSurface
                                        : theme.textTheme.bodySmall?.color,
                                  ),
                                ),
                              ),
                              if (openCount > 0)
                                Text(
                                  '$openCount',
                                  style: theme.textTheme.bodySmall
                                      ?.copyWith(fontSize: 11.5),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),

          const Divider(height: 12),
          // Secondary Settings & Profile Footer
          _SidebarItem(
            icon: Icons.settings_outlined,
            label: 'Settings',
            accent: theme.colorScheme.onSurface,
            selected: effectiveDest == AppDestination.settings,
            onTap: () =>
                state.selectPrimaryDestination(AppDestination.settings),
          ),
          const SizedBox(height: 4),
          InkWell(
            onTap: () =>
                state.selectPrimaryDestination(AppDestination.settings),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                children: [
                  UserAvatar(
                    name: state.userName,
                    photoUrl: state.userPhotoUrl,
                    size: 30,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          state.userName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          state.hasSyncIssue
                              ? 'Sync needs attention'
                              : (state.userEmail.isNotEmpty
                                  ? state.userEmail
                                  : 'Local Profile'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 11,
                            color: state.hasSyncIssue ? ArcColors.amber : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (state.googleConnected)
                    Icon(
                      state.isSyncing
                          ? Icons.sync_rounded
                          : (state.hasSyncIssue
                              ? Icons.sync_problem_rounded
                              : Icons.cloud_done_rounded),
                      size: 16,
                      color: state.hasSyncIssue
                          ? ArcColors.amber
                          : ArcColors.emerald,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color accent;
  final bool selected;
  final String? badge;
  final Color? badgeColor;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.accent,
    required this.selected,
    this.badge,
    this.badgeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bColor = badgeColor ?? theme.colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 130),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: selected
                ? theme.colorScheme.primary.withValues(
                    alpha: theme.brightness == Brightness.dark ? 0.14 : 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 18.5,
                color: selected ? accent : theme.textTheme.bodySmall?.color,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected
                        ? theme.colorScheme.onSurface
                        : theme.textTheme.bodySmall?.color,
                  ),
                ),
              ),
              if (badge != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: bColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    badge!,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: bColor,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
