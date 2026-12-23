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

/// Responsive shell for My Arc:
/// - Desktop/Linux (>= 760px): Linear-style sidebar with Profile, Quick Add, and full-edge scrollbars.
/// - Mobile/Android (< 760px): Clean bottom bar + compact circular "+" FAB (zero overlap) + profile avatar -> Settings.
class AppShell extends StatelessWidget {
  const AppShell({super.key});

  static const _screens = [
    TodayScreen(key: ValueKey('today')),
    HabitsScreen(key: ValueKey('habits')),
    CalendarScreen(key: ValueKey('calendar')),
    FocusScreen(key: ValueKey('focus')),
    JournalScreen(key: ValueKey('journal')),
    SettingsScreen(key: ValueKey('settings')),
  ];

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
                      MyArcLogo(size: 26),
                      SizedBox(width: 9),
                      Text(
                        'My Arc',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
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
                              size: 15, color: ArcColors.amber),
                          label: Text(
                            '${state.focusRemaining.inMinutes}:${(state.focusRemaining.inSeconds % 60).toString().padLeft(2, '0')}',
                            style: const TextStyle(
                              color: ArcColors.amber,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: GestureDetector(
                        onTap: () => state.setTab(5),
                        child: UserAvatar(
                          name: state.userName,
                          photoUrl: state.userPhotoUrl,
                          size: 30,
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
                      child: AnimatedSwitcher(
                        duration: state.animDuration(const Duration(milliseconds: 150)),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        child: _screens[state.selectedTab],
                      ),
                    ),
                  ],
                )
              : SafeArea(
                  top: false,
                  child: AnimatedSwitcher(
                    duration: state.animDuration(const Duration(milliseconds: 150)),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    child: _screens[state.selectedTab],
                  ),
                ),
          // Compact circular "+" icon button only (never overlaps buttons or cards)
          floatingActionButton: state.selectedTab == 5
              ? null
              : SizedBox(
                  width: 48,
                  height: 48,
                  child: FloatingActionButton(
                    onPressed: () =>
                        showQuickAddSheet(context, startAsEvent: state.selectedTab == 2),
                    tooltip: 'Quick Add (Ctrl+K)',
                    backgroundColor: theme.colorScheme.onSurface,
                    foregroundColor: theme.colorScheme.surface,
                    elevation: 2,
                    shape: const CircleBorder(),
                    child: const Icon(Icons.add_rounded, size: 24),
                  ),
                ),
          bottomNavigationBar: isDesktop
              ? null
              : NavigationBar(
                  selectedIndex: state.selectedTab.clamp(0, 4),
                  onDestinationSelected: state.setTab,
                  backgroundColor: theme.colorScheme.surface,
                  indicatorColor: theme.colorScheme.onSurface.withValues(alpha: 0.09),
                  height: 64,
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.wb_sunny_outlined, size: 21),
                      selectedIcon: Icon(Icons.wb_sunny_rounded, size: 21, color: ArcColors.amber),
                      label: 'Today',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.auto_graph_outlined, size: 21),
                      selectedIcon: Icon(Icons.auto_graph_rounded, size: 21, color: ArcColors.emerald),
                      label: 'Habits',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.calendar_month_outlined, size: 21),
                      selectedIcon: Icon(Icons.calendar_month_rounded, size: 21, color: ArcColors.sky),
                      label: 'Calendar',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.timer_outlined, size: 21),
                      selectedIcon: Icon(Icons.timer_rounded, size: 21, color: ArcColors.amber),
                      label: 'Focus',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.lock_outline_rounded, size: 21),
                      selectedIcon: Icon(Icons.lock_rounded, size: 21, color: ArcColors.violet),
                      label: 'Journal',
                    ),
                  ],
                ),
        ),
      ),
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
      width: 220,
      color: theme.colorScheme.surface,
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                MyArcLogo(size: 30),
                SizedBox(width: 10),
                Text(
                  'My Arc',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () =>
                  showQuickAddSheet(context, startAsEvent: state.selectedTab == 2),
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.onSurface,
                side: BorderSide(color: theme.colorScheme.outline),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.add_rounded, size: 16),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Text(
                      'Quick Add',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                  Text('Ctrl+K', style: theme.textTheme.bodySmall?.copyWith(fontSize: 10.5)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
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
          const SizedBox(height: 8),
          const Divider(),
          const SizedBox(height: 10),
          InkWell(
            onTap: () => state.setTab(5),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                children: [
                  UserAvatar(
                    name: state.userName,
                    photoUrl: state.userPhotoUrl,
                    size: 28,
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
                          style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                        ),
                      ],
                    ),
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
      padding: const EdgeInsets.only(bottom: 3),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 130),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: selected
                ? theme.colorScheme.onSurface.withValues(alpha: 0.08)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? accent : theme.textTheme.bodySmall?.color,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected
                        ? theme.colorScheme.onSurface
                        : theme.textTheme.bodySmall?.color,
                  ),
                ),
              ),
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: ArcColors.amber.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    badge!,
                    style: const TextStyle(
                      fontSize: 11,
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
