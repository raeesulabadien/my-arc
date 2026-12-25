import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/my_arc_logo.dart';
import '../widgets/quick_add_sheet.dart';
import '../widgets/user_avatar.dart';
import 'calendar_screen.dart';
import 'focus_screen.dart';
import 'habits_screen.dart';
import 'journal_screen.dart';
import 'settings_screen.dart';
import 'today_screen.dart';

/// Responsive shell for My Arc with lifecycle-aware silent auto-sync and smooth tab transitions:
/// - Desktop/Linux/Windows (>= 760px): Linear-style sidebar with Profile, Quick Add, and sync status.
/// - Mobile/Android (< 760px): Clean bottom bar + tactile "+" FAB + profile avatar -> Settings.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  static const _screens = [
    TodayScreen(key: ValueKey('today')),
    HabitsScreen(key: ValueKey('habits')),
    CalendarScreen(key: ValueKey('calendar')),
    FocusScreen(key: ValueKey('focus')),
    JournalScreen(key: ValueKey('journal')),
    SettingsScreen(key: ValueKey('settings')),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Silent initial pull from Google Drive if already connected & unlocked
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<AppState>().syncInBackgroundIfReady();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<AppState>().onAppResumed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    final isDesktop = MediaQuery.of(context).size.width >= 760;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
            showQuickAddSheet(context, startAsEvent: state.selectedTab == 2),
        const SingleActivator(LogicalKeyboardKey.digit1, control: true): () => state.setTab(0),
        const SingleActivator(LogicalKeyboardKey.digit2, control: true): () => state.setTab(1),
        const SingleActivator(LogicalKeyboardKey.digit3, control: true): () => state.setTab(2),
        const SingleActivator(LogicalKeyboardKey.digit4, control: true): () => state.setTab(3),
        const SingleActivator(LogicalKeyboardKey.digit5, control: true): () => state.setTab(4),
        const SingleActivator(LogicalKeyboardKey.digit6, control: true): () => state.setTab(5),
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
                    _DesktopSidebar(state: state),
                    const VerticalDivider(width: 1),
                    Expanded(
                      child: _TabTransition(
                        duration: state.animDuration(const Duration(milliseconds: 180)),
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
          // On Desktop the sidebar already has a dedicated "+ Quick Add" button (Todoist/Linear style);
          // keep the tactile "+" FAB exclusively on Mobile where it belongs.
          floatingActionButton: (isDesktop || state.selectedTab == 5)
              ? null
              : SizedBox(
                  width: 54,
                  height: 54,
                  child: FloatingActionButton(
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      showQuickAddSheet(context, startAsEvent: state.selectedTab == 2);
                    },
                    tooltip: 'Quick Add (Ctrl+K)',
                    backgroundColor: theme.colorScheme.onSurface,
                    foregroundColor: theme.colorScheme.surface,
                    elevation: 3,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    child: const Icon(Icons.add_rounded, size: 28),
                  ),
                ),
          bottomNavigationBar: isDesktop
              ? null
              : Container(
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: theme.colorScheme.outline)),
                  ),
                  child: NavigationBar(
                    selectedIndex: state.selectedTab.clamp(0, 4),
                    onDestinationSelected: (i) {
                      HapticFeedback.selectionClick();
                      state.setTab(i);
                    },
                    destinations: const [
                      NavigationDestination(
                        icon: Icon(Icons.wb_sunny_outlined, size: 23),
                        selectedIcon: Icon(Icons.wb_sunny_rounded, size: 23, color: ArcColors.amber),
                        label: 'Today',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.auto_graph_outlined, size: 23),
                        selectedIcon: Icon(Icons.auto_graph_rounded, size: 23, color: ArcColors.emerald),
                        label: 'Habits',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.calendar_month_outlined, size: 23),
                        selectedIcon: Icon(Icons.calendar_month_rounded, size: 23, color: ArcColors.sky),
                        label: 'Calendar',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.timer_outlined, size: 23),
                        selectedIcon: Icon(Icons.timer_rounded, size: 23, color: ArcColors.amber),
                        label: 'Focus',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.lock_outline_rounded, size: 23),
                        selectedIcon: Icon(Icons.lock_rounded, size: 23, color: ArcColors.violet),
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

  const _DesktopSidebar({required this.state});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: 232,
      color: theme.colorScheme.surface,
      padding: const EdgeInsets.fromLTRB(14, 20, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                MyArcLogo(size: 32),
                SizedBox(width: 11),
                Text(
                  'My Arc',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: Tooltip(
              message: 'Quick Add (Ctrl+K)',
              child: OutlinedButton(
                onPressed: () =>
                    showQuickAddSheet(context, startAsEvent: state.selectedTab == 2),
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.colorScheme.onSurface,
                  side: BorderSide(color: theme.colorScheme.outline),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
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
                    Text('Ctrl+K', style: theme.textTheme.bodySmall?.copyWith(fontSize: 11)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          _SidebarItem(
            icon: Icons.wb_sunny_rounded,
            label: 'Today',
            accent: ArcColors.amber,
            selected: state.selectedTab == 0,
            onTap: () => state.setTab(0),
          ),
          _SidebarItem(
            icon: Icons.auto_graph_rounded,
            label: 'Habits',
            accent: ArcColors.emerald,
            selected: state.selectedTab == 1,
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
                          style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          state.userEmail.isNotEmpty ? state.userEmail : 'Local Profile',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  if (state.googleConnected)
                    Icon(
                      state.isSyncing ? Icons.sync_rounded : Icons.cloud_done_rounded,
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
  final VoidCallback onTap;

  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.accent,
    required this.selected,
    this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
                ? theme.colorScheme.onSurface.withValues(alpha: 0.085)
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
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: ArcColors.amber.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    badge!,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: ArcColors.amber,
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
