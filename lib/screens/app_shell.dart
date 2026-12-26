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
import 'journal_screen.dart';
import 'notes_screen.dart';
import 'onboarding_flow.dart';
import 'settings_screen.dart';
import 'today_screen.dart';
import 'widget_hub_screen.dart';

/// Responsive shell for My Arc v3:
/// - 5 primary tabs: Tasks (Unified Tasks + Habits), Notes (Keep + Readwise Catcher),
///   Calendar, Focus, and Auto-Locking Encrypted Journal (+ Settings).
/// - Global Spotlight Search (Ctrl+F) strictly isolating Encrypted Journal.
/// - Desktop & Mobile Widget Companion Hub (Ctrl+Shift+M).
/// - Android Home-Screen Widget deep-link intent router.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  static const _screens = [
    TodayScreen(key: ValueKey('tasks')),
    NotesScreen(key: ValueKey('notes')),
    CalendarScreen(key: ValueKey('calendar')),
    FocusScreen(key: ValueKey('focus')),
    JournalScreen(key: ValueKey('journal')),
    SettingsScreen(key: ValueKey('settings')),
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
        state.setTab(0);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) showQuickAddSheet(context);
        });
        break;
      case 'quick_note':
        state.setTab(1);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) showNoteEditorSheet(context);
        });
        break;
      case 'habits':
        state.setTab(0);
        state.triggerQuickAction('open_habits_scope');
        break;
      case 'calendar':
        state.setTab(2);
        break;
      case 'focus':
        state.setTab(3);
        break;
      case 'journal':
        state.setTab(4);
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
      // Strict privacy: immediately lock Encrypted Journal & wipe RAM plaintext when backgrounded/closed!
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

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    // 1. First-run Welcome + 3 Motivational Quotes + Interactive App Tour Guide
    if (state.showOnboardingFlow) {
      return const OnboardingOverlay();
    }

    // 2. Cross-Platform Compact Widget Companion Hub (Ctrl+Shift+M)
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

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
            showQuickAddSheet(
              context,
              startAsEvent: state.selectedTab == 2,
              startAsNote: state.selectedTab == 1,
            ),
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () =>
            _openSearch(context, state),
        const SingleActivator(
          LogicalKeyboardKey.keyM,
          control: true,
          shift: true,
        ): state.toggleMiniWidgetMode,
        const SingleActivator(LogicalKeyboardKey.digit1, control: true): () =>
            state.setTab(0),
        const SingleActivator(LogicalKeyboardKey.digit2, control: true): () =>
            state.setTab(1),
        const SingleActivator(LogicalKeyboardKey.digit3, control: true): () =>
            state.setTab(2),
        const SingleActivator(LogicalKeyboardKey.digit4, control: true): () =>
            state.setTab(3),
        const SingleActivator(LogicalKeyboardKey.digit5, control: true): () =>
            state.setTab(4),
        const SingleActivator(LogicalKeyboardKey.digit6, control: true): () =>
            state.setTab(5),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: isDesktop
              ? null
              : AppBar(
                  title: const Row(
                    children: [
                      MyArcLogo(size: 30),
                      SizedBox(width: 10),
                      Text(
                        'My Arc',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 18.5,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    if (state.isFocusRunning)
                      ValueListenableBuilder<int>(
                        valueListenable: state.focusTick,
                        builder: (ctx, tick, child) => TextButton.icon(
                          onPressed: () => state.setTab(3),
                          icon: const Icon(Icons.timer_rounded,
                              size: 16, color: ArcColors.amber),
                          label: Text(
                            '${state.focusRemaining.inMinutes}:${(state.focusRemaining.inSeconds % 60).toString().padLeft(2, '0')}',
                            style: const TextStyle(
                              color: ArcColors.amber,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    IconButton(
                      onPressed: () => _openSearch(context, state),
                      tooltip: 'Search (Ctrl+F)',
                      icon: const Icon(Icons.search_rounded, size: 21),
                      visualDensity: VisualDensity.compact,
                    ),
                    IconButton(
                      onPressed: state.toggleMiniWidgetMode,
                      tooltip: 'Widget Hub',
                      icon: const Icon(Icons.widgets_outlined, size: 20),
                      visualDensity: VisualDensity.compact,
                    ),
                    const SizedBox(width: 4),
                    Padding(
                      padding: const EdgeInsets.only(right: 14),
                      child: GestureDetector(
                        onTap: () => state.setTab(5),
                        child: UserAvatar(
                          name: state.userName,
                          photoUrl: state.userPhotoUrl,
                          size: 34,
                        ),
                      ),
                    ),
                  ],
                ),
          body: isDesktop
              ? Row(
                  children: [
                    _DesktopSidebar(
                      state: state,
                      onOpenSearch: () => _openSearch(context, state),
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(
                      child: _TabTransition(
                        duration:
                            state.animDuration(const Duration(milliseconds: 180)),
                        child: _screens[state.selectedTab],
                      ),
                    ),
                  ],
                )
              : SafeArea(
                  top: false,
                  child: _TabTransition(
                    duration: state.animDuration(const Duration(milliseconds: 180)),
                    child: _screens[state.selectedTab],
                  ),
                ),
          floatingActionButton: (isDesktop || state.selectedTab == 5)
              ? null
              : SizedBox(
                  width: 56,
                  height: 56,
                  child: FloatingActionButton(
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      showQuickAddSheet(
                        context,
                        startAsEvent: state.selectedTab == 2,
                        startAsNote: state.selectedTab == 1,
                      );
                    },
                    tooltip: 'Quick Add (Ctrl+K)',
                    backgroundColor: ArcColors.brandAzure,
                    foregroundColor: Colors.white,
                    elevation: 4,
                    shape: const CircleBorder(),
                    child: const Icon(Icons.add_rounded, size: 28),
                  ),
                ),
          bottomNavigationBar: isDesktop
              ? null
              : Container(
                  decoration: BoxDecoration(
                    border:
                        Border(top: BorderSide(color: theme.colorScheme.outline)),
                  ),
                  child: NavigationBar(
                    selectedIndex: state.selectedTab.clamp(0, 4),
                    onDestinationSelected: (i) {
                      HapticFeedback.selectionClick();
                      state.setTab(i);
                    },
                    destinations: const [
                      NavigationDestination(
                        icon: Icon(Icons.task_alt_outlined, size: 23),
                        selectedIcon: Icon(Icons.task_alt_rounded,
                            size: 23, color: ArcColors.amber),
                        label: 'Tasks',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.sticky_note_2_outlined, size: 23),
                        selectedIcon: Icon(Icons.sticky_note_2_rounded,
                            size: 23, color: ArcColors.emerald),
                        label: 'Notes',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.calendar_month_outlined, size: 23),
                        selectedIcon: Icon(Icons.calendar_month_rounded,
                            size: 23, color: ArcColors.sky),
                        label: 'Calendar',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.timer_outlined, size: 23),
                        selectedIcon: Icon(Icons.timer_rounded,
                            size: 23, color: ArcColors.amber),
                        label: 'Focus',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.lock_outline_rounded, size: 23),
                        selectedIcon: Icon(Icons.lock_rounded,
                            size: 23, color: ArcColors.violet),
                        label: 'Journal',
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _TabTransition extends StatelessWidget {
  final Duration duration;
  final Widget child;

  const _TabTransition({required this.duration, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (widget, anim) => FadeTransition(
        opacity: anim,
        child: widget,
      ),
      child: child,
    );
  }
}

class _DesktopSidebar extends StatelessWidget {
  final AppState state;
  final VoidCallback onOpenSearch;

  const _DesktopSidebar({
    required this.state,
    required this.onOpenSearch,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: 236,
      color: theme.colorScheme.surface,
      padding: const EdgeInsets.fromLTRB(14, 20, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                const MyArcLogo(size: 32),
                const SizedBox(width: 11),
                const Expanded(
                  child: Text(
                    'My Arc',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.45,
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
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: Tooltip(
              message: 'Quick Add (Ctrl+K)',
              child: OutlinedButton(
                onPressed: () => showQuickAddSheet(
                  context,
                  startAsEvent: state.selectedTab == 2,
                  startAsNote: state.selectedTab == 1,
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.colorScheme.onSurface,
                  side: BorderSide(color: theme.colorScheme.outline),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.add_rounded, size: 17),
                    const SizedBox(width: 7),
                    const Expanded(
                      child: Text(
                        'Quick Add',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13.5),
                      ),
                    ),
                    Text('Ctrl+K',
                        style: theme.textTheme.bodySmall?.copyWith(fontSize: 11)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: Tooltip(
              message: 'Search Everywhere (Ctrl+F)',
              child: InkWell(
                onTap: onOpenSearch,
                borderRadius: BorderRadius.circular(11),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(11),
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
                          style:
                              theme.textTheme.bodySmall?.copyWith(fontSize: 11)),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          _SidebarItem(
            icon: Icons.task_alt_rounded,
            label: 'Tasks',
            accent: ArcColors.amber,
            selected: state.selectedTab == 0,
            onTap: () => state.setTab(0),
          ),
          _SidebarItem(
            icon: Icons.sticky_note_2_rounded,
            label: 'Notes',
            accent: ArcColors.emerald,
            selected: state.selectedTab == 1,
            badge: state.activeNotes.isNotEmpty ? '${state.activeNotes.length}' : null,
            badgeColor: ArcColors.emerald,
            onTap: () => state.setTab(1),
          ),
          _SidebarItem(
            icon: Icons.calendar_month_rounded,
            label: 'Calendar',
            accent: ArcColors.sky,
            selected: state.selectedTab == 2,
            onTap: () => state.setTab(2),
          ),
          ValueListenableBuilder<int>(
            valueListenable: state.focusTick,
            builder: (ctx, tick, child) => _SidebarItem(
              icon: Icons.timer_rounded,
              label: 'Focus',
              accent: ArcColors.amber,
              selected: state.selectedTab == 3,
              badge: state.isFocusRunning
                  ? '${state.focusRemaining.inMinutes}:${(state.focusRemaining.inSeconds % 60).toString().padLeft(2, '0')}'
                  : null,
              onTap: () => state.setTab(3),
            ),
          ),
          _SidebarItem(
            icon: Icons.lock_outline_rounded,
            label: 'Journal',
            accent: ArcColors.violet,
            selected: state.selectedTab == 4,
            onTap: () => state.setTab(4),
          ),
          const Spacer(),
          _SidebarItem(
            icon: Icons.settings_outlined,
            label: 'Settings',
            accent: theme.colorScheme.onSurface,
            selected: state.selectedTab == 5,
            onTap: () => state.setTab(5),
          ),
          const SizedBox(height: 10),
          const Divider(),
          const SizedBox(height: 10),
          InkWell(
            onTap: () => state.setTab(5),
            borderRadius: BorderRadius.circular(11),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              child: Row(
                children: [
                  UserAvatar(
                    name: state.userName,
                    photoUrl: state.userPhotoUrl,
                    size: 32,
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
                          state.userEmail.isNotEmpty
                              ? state.userEmail
                              : 'Local Profile',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              theme.textTheme.bodySmall?.copyWith(fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  if (state.googleConnected)
                    Icon(
                      state.isSyncing
                          ? Icons.sync_rounded
                          : Icons.cloud_done_rounded,
                      size: 16,
                      color: ArcColors.emerald,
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
    final bColor = badgeColor ?? ArcColors.amber;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? ArcColors.brandSky.withValues(
                    alpha: theme.brightness == Brightness.dark ? 0.14 : 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 19,
                color: selected ? accent : theme.textTheme.bodySmall?.color,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14.5,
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
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: bColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    badge!,
                    style: TextStyle(
                      fontSize: 11.5,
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
