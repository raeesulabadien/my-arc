import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/evening_shutdown_sheet.dart';
import '../widgets/page_container.dart';
import '../widgets/user_avatar.dart';

/// Clean Phone "More" destination exposing Habits & Deen, Focus Timer, Private Journal,
/// Widget Companion Hub, Evening Shutdown, and Settings with accessible 48px+ rows.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    final today = DateTime.now();
    final prayed = state.prayedCountFor(today);
    final habits = state.activeHabits;
    final habitsHit = habits
        .where((h) => state.habitTotalForDay(h.id, today) >= h.dailyGoal)
        .length;

    return ArcPageScroll(
      maxWidth: 740,
      children: [
        Text('More', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 18),

        // Profile & Sync quick card -> Settings
        ArcSectionCard(
          child: InkWell(
            onTap: () => state.setDestination(AppDestination.settings),
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Row(
                children: [
                  UserAvatar(
                    name: state.userName,
                    photoUrl: state.userPhotoUrl,
                    size: 42,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(state.userName, style: theme.textTheme.titleMedium),
                        const SizedBox(height: 2),
                        Text(
                          state.hasSyncIssue && state.lastSyncError != null
                              ? 'Sync issue · Tap to fix'
                              : (state.googleConnected
                                  ? (state.userEmail.isNotEmpty
                                      ? state.userEmail
                                      : 'Google Drive Sync Active')
                                  : 'Local profile · Settings'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: state.hasSyncIssue ? ArcColors.amber : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    state.hasSyncIssue
                        ? Icons.sync_problem_rounded
                        : Icons.chevron_right_rounded,
                    color: state.hasSyncIssue
                        ? ArcColors.amber
                        : theme.textTheme.bodySmall?.color,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),

        // Core Areas
        Text('AREAS', style: theme.textTheme.labelMedium),
        const SizedBox(height: 8),
        ArcSectionCard(
          child: Column(
            children: [
              _MoreRow(
                icon: Icons.auto_graph_rounded,
                accent: theme.colorScheme.primary,
                title: 'Habits & Deen',
                subtitle: '$prayed/5 Namaz · $habitsHit/${habits.length} habits today',
                onTap: () => state.setDestination(AppDestination.habits),
              ),
              const Divider(height: 1),
              ValueListenableBuilder<int>(
                valueListenable: state.focusTick,
                builder: (_, __, ___) => _MoreRow(
                  icon: Icons.timer_outlined,
                  accent: theme.colorScheme.primary,
                  title: 'Focus',
                  subtitle: state.isFocusRunning
                      ? '${state.focusRemaining.inMinutes}:${(state.focusRemaining.inSeconds % 60).toString().padLeft(2, '0')} running · ${state.activeFocusTitle}'
                      : '${state.todayFocusMinutes}m focused today · 5m Start & Pomodoro',
                  onTap: () => state.setDestination(AppDestination.focus),
                ),
              ),
              const Divider(height: 1),
              _MoreRow(
                icon: Icons.lock_outline_rounded,
                accent: theme.colorScheme.primary,
                title: 'Journal',
                subtitle: state.isVaultUnlocked
                    ? 'Unlocked · ${state.unlockedJournalEntries.length} private entries'
                    : 'Locked · AES-256 encrypted reflection space',
                onTap: () => state.setDestination(AppDestination.journal),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Tools & Preferences
        Text('TOOLS & PREFERENCES', style: theme.textTheme.labelMedium),
        const SizedBox(height: 8),
        ArcSectionCard(
          child: Column(
            children: [
              _MoreRow(
                icon: Icons.nights_stay_outlined,
                accent: theme.colorScheme.primary,
                title: 'Evening Shutdown',
                subtitle: 'Review unfinished tasks & roll over to tomorrow',
                onTap: () => showEveningShutdownSheet(context),
              ),
              const Divider(height: 1),
              _MoreRow(
                icon: Icons.widgets_outlined,
                accent: theme.colorScheme.primary,
                title: 'Widget Companion Hub',
                subtitle: 'Compact dashboard for tasks, focus & quick capture',
                onTap: state.toggleMiniWidgetMode,
              ),
              const Divider(height: 1),
              _MoreRow(
                icon: Icons.settings_outlined,
                accent: theme.colorScheme.primary,
                title: 'Settings',
                subtitle: 'Account, theme, notifications, prayer times & backup',
                onTap: () => state.setDestination(AppDestination.settings),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MoreRow extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MoreRow({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 19, color: accent),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.55),
            ),
          ],
        ),
      ),
    );
  }
}
