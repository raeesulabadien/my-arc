import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/project_tag.dart';
import '../services/file_upload_service.dart';
import '../services/sync_crypto.dart';
import '../services/time_format.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/arc_toast.dart';
import '../widgets/file_opener_stub.dart'
    if (dart.library.html) '../widgets/file_opener_web.dart' as file_opener;
import '../widgets/page_container.dart';
import '../widgets/user_avatar.dart';

/// Clean, hierarchical Todoist-inspired Settings screen:
/// Organized into concise categories with hairline dividers; each category opens a focused sub-page.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  String _syncSubtitle(AppState state) {
    if (!state.googleSignInAvailable) return 'Local profile only';
    if (!state.googleConnected) {
      return 'Sign in with Google for encrypted Drive sync';
    }
    if (state.hasSyncIssue && state.lastSyncError != null) {
      return 'Sync issue: ${state.lastSyncError}';
    }
    if (state.lastSyncedAt != null) {
      return 'Synced ${DateFormat('MMM d, h:mm a').format(state.lastSyncedAt!.toLocal())}';
    }
    return state.userEmail.isNotEmpty
        ? '${state.userEmail} · Connected'
        : 'Connected · Encrypted Drive sync';
  }

  String _themeLabel(ArcThemePreset p) => switch (p) {
        ArcThemePreset.light => 'Light',
        ArcThemePreset.dark => 'Dark',
        ArcThemePreset.oled => 'Dark (OLED)',
        ArcThemePreset.system => 'System',
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    final isDesktop = MediaQuery.of(context).size.width >= 760;

    return ArcPageScroll(
      maxWidth: 740,
      children: [
        if (isDesktop) ...[
          Text('Settings', style: theme.textTheme.headlineMedium),
          const SizedBox(height: 18),
        ],

        // 1. Account & Sync Summary Row
        _SettingsRow(
          leading: UserAvatar(
            name: state.userName,
            photoUrl: state.userPhotoUrl,
            size: 36,
          ),
          title: state.userName,
          subtitle: _syncSubtitle(state),
          subtitleColor: state.hasSyncIssue ? ArcColors.amber : null,
          onTap: () => _pushSubPage(
            context,
            'Account & Google Sync',
            (ctx) => _buildAccountPage(ctx),
          ),
        ),
        const Divider(height: 1),
        _SettingsRow(
          icon: Icons.tune_rounded,
          title: 'General',
          subtitle:
              '${state.soundEnabled ? 'Sounds on' : 'Muted'} · ${state.batterySavingMode ? 'Battery saver on' : 'Standard motion'} · ${state.nlpMemory.length} NLP patterns',
          onTap: () => _pushSubPage(
            context,
            'General',
            (ctx) => _buildGeneralPage(ctx),
          ),
        ),
        const Divider(height: 1),
        _SettingsRow(
          icon: Icons.mosque_outlined,
          title: 'Prayer Times',
          subtitle: state.prayerTimes.entries
              .take(3)
              .map((e) => '${e.key} ${ArcTimeFormat.fromHHmm(e.value)}')
              .join(' · '),
          onTap: () => _pushSubPage(
            context,
            'Prayer Times',
            (ctx) => _buildPrayerTimesPage(ctx),
          ),
        ),

        // 2. Personalization
        _SectionLabel('Personalization'),
        _SettingsRow(
          icon: Icons.palette_outlined,
          title: 'Theme',
          subtitle: '${_themeLabel(state.themePreset)} · ${state.accentPreset.label}',
          onTap: () => _pushSubPage(
            context,
            'Theme',
            (ctx) => _buildThemePage(ctx),
          ),
        ),
        const Divider(height: 1),
        _SettingsRow(
          icon: Icons.folder_outlined,
          title: 'Projects & Areas',
          subtitle: state.projects.map((p) => p.name).join(', '),
          onTap: () => _pushSubPage(
            context,
            'Projects & Areas',
            (ctx) => _buildProjectsPage(ctx),
          ),
        ),
        const Divider(height: 1),
        _SettingsRow(
          icon: Icons.widgets_outlined,
          title: 'Widget Companion Hub',
          subtitle: 'Compact interactive dashboard (Ctrl+Shift+M)',
          onTap: state.toggleMiniWidgetMode,
        ),

        // 3. Productivity & Privacy
        _SectionLabel('Productivity & Privacy'),
        _SettingsRow(
          icon: Icons.notifications_none_rounded,
          title: 'Reminders & Notifications',
          subtitle: state.notificationsEnabled
              ? 'Tasks, events, Namaz & daily digest active'
              : 'Notifications paused',
          onTap: () => _pushSubPage(
            context,
            'Reminders & Notifications',
            (ctx) => _buildNotificationsPage(ctx),
          ),
        ),
        const Divider(height: 1),
        _SettingsRow(
          icon: Icons.cloud_download_outlined,
          title: 'Backup & Restore',
          subtitle: 'Export or merge encrypted .json backup file',
          onTap: () => _pushSubPage(
            context,
            'Backup & Restore',
            (ctx) => _buildBackupPage(ctx),
          ),
        ),
      ],
    );
  }

  void _pushSubPage(
    BuildContext context,
    String title,
    Widget Function(BuildContext) builder,
  ) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          appBar: AppBar(title: Text(title)),
          body: Builder(builder: builder),
        ),
      ),
    );
  }

  Widget _buildAccountPage(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    return ArcPageScroll(
      maxWidth: 740,
      children: [
        ArcSectionCard(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              UserAvatar(
                name: state.userName,
                photoUrl: state.userPhotoUrl,
                size: 48,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(state.userName, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      state.userEmail.isNotEmpty
                          ? state.userEmail
                          : 'Local profile',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              OutlinedButton(
                onPressed: () => _editProfileDialog(context, state),
                child: const Text('Edit'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ArcSectionCard(
          child: Column(
            children: [
              ListTile(
                leading: Icon(
                  state.hasSyncIssue
                      ? Icons.sync_problem_rounded
                      : Icons.cloud_sync_outlined,
                  color: state.hasSyncIssue
                      ? ArcColors.amber
                      : (state.googleConnected ? ArcColors.emerald : null),
                ),
                title: Text(
                  state.googleConnected ? 'Sync now' : 'Sign in with Google',
                  style: theme.textTheme.titleMedium,
                ),
                subtitle: Text(
                  _syncSubtitle(state),
                  style: theme.textTheme.bodySmall,
                ),
                trailing: state.isSyncing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.chevron_right_rounded),
                onTap: (state.isSyncing || !state.googleSignInAvailable)
                    ? null
                    : () => _googleSyncAction(context, state),
              ),
              if (state.googleConnected) ...[
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.logout_rounded),
                  title: Text('Disconnect Google',
                      style: theme.textTheme.titleMedium),
                  subtitle: Text(
                    'Removes tokens from this device. Local data & Drive backup stay safe.',
                    style: theme.textTheme.bodySmall,
                  ),
                  onTap: state.isSyncing
                      ? null
                      : () => _googleDisconnectAction(context, state),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGeneralPage(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    return ArcPageScroll(
      maxWidth: 740,
      children: [
        ArcSectionCard(
          child: Column(
            children: [
              SwitchListTile(
                title: Text('Interaction Sounds',
                    style: theme.textTheme.titleMedium),
                subtitle: Text(
                  'Soft chimes on create, complete, undo & timer end',
                  style: theme.textTheme.bodySmall,
                ),
                value: state.soundEnabled,
                onChanged: state.setSoundEnabled,
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: Text('Battery Saving Mode',
                    style: theme.textTheme.titleMedium),
                subtitle: Text(
                  'Reduces motion & animations to save battery',
                  style: theme.textTheme.bodySmall,
                ),
                value: state.batterySavingMode,
                onChanged: state.setBatterySavingMode,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.psychology_outlined,
                    color: ArcColors.violet),
                title: Text('Smart NLP Task Learning',
                    style: theme.textTheme.titleMedium),
                subtitle: Text(
                  '${state.nlpMemory.length} learned keyword-to-project patterns active locally',
                  style: theme.textTheme.bodySmall,
                ),
                trailing: state.nlpMemory.isEmpty
                    ? null
                    : TextButton(
                        onPressed: () async {
                          await state.clearNlpMemory();
                          if (context.mounted) {
                            ArcToast.show(
                              context,
                              'Reset learned task suggestions',
                              icon: Icons.refresh_rounded,
                            );
                          }
                        },
                        child: const Text('Reset'),
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildThemePage(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    return ArcPageScroll(
      maxWidth: 740,
      children: [
        Text('APPEARANCE', style: theme.textTheme.labelMedium),
        const SizedBox(height: 8),
        ArcSectionCard(
          child: Column(
            children: [
              _ThemeOptionTile(
                label: 'System',
                description: 'Match your device light or dark appearance',
                swatch: brightness == Brightness.dark
                    ? ArcColors.darkCanvas
                    : ArcColors.lightCanvas,
                selected: state.themePreset == ArcThemePreset.system,
                onTap: () => state.setThemePreset(ArcThemePreset.system),
              ),
              const Divider(height: 1),
              _ThemeOptionTile(
                label: 'Light',
                description: 'Warm neutral white canvas for bright daylight focus',
                swatch: ArcColors.lightCanvas,
                selected: state.themePreset == ArcThemePreset.light,
                onTap: () => state.setThemePreset(ArcThemePreset.light),
              ),
              const Divider(height: 1),
              _ThemeOptionTile(
                label: 'Dark',
                description: 'Low-glare neutral charcoal for comfortable focus',
                swatch: ArcColors.darkCanvas,
                selected: state.themePreset == ArcThemePreset.dark,
                onTap: () => state.setThemePreset(ArcThemePreset.dark),
              ),
              const Divider(height: 1),
              _ThemeOptionTile(
                label: 'Dark (OLED)',
                description: 'Pure black Lights Out canvas for OLED screens',
                swatch: ArcColors.oledCanvas,
                selected: state.themePreset == ArcThemePreset.oled,
                onTap: () => state.setThemePreset(ArcThemePreset.oled),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Text('ACCENT COLOR', style: theme.textTheme.labelMedium),
        const SizedBox(height: 8),
        ArcSectionCard(
          child: Column(
            children: ArcAccentPreset.values.asMap().entries.map((entry) {
              final preset = entry.value;
              final swatch = preset.forBrightness(brightness);
              final selected = state.accentPreset == preset;
              return Column(
                children: [
                  if (entry.key > 0) const Divider(height: 1),
                  InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      state.setAccentPreset(preset);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 13),
                      child: Row(
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: swatch,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: theme.colorScheme.outline,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              preset.label,
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          if (selected)
                            Icon(
                              Icons.check_circle_rounded,
                              size: 20,
                              color: theme.colorScheme.primary,
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildNotificationsPage(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    return ArcPageScroll(
      maxWidth: 740,
      children: [
        ArcSectionCard(
          child: Column(
            children: [
              SwitchListTile(
                title: Text('Timed Notifications',
                    style: theme.textTheme.titleMedium),
                subtitle: Text(
                  'Master switch for all reminders on this device',
                  style: theme.textTheme.bodySmall,
                ),
                value: state.notificationsEnabled,
                onChanged: state.setNotificationsEnabled,
              ),
              if (state.notificationsEnabled) ...[
                const Divider(height: 1),
                SwitchListTile(
                  title: Text('Task Due Reminders',
                      style: theme.textTheme.bodyMedium),
                  value: state.notificationPrefs['tasks'] ?? true,
                  onChanged: (v) => state.setNotificationCategory('tasks', v),
                ),
                SwitchListTile(
                  title: Text('Calendar Event Alerts (10m before)',
                      style: theme.textTheme.bodyMedium),
                  value: state.notificationPrefs['events'] ?? true,
                  onChanged: (v) => state.setNotificationCategory('events', v),
                ),
                SwitchListTile(
                  title: Text('Namaz Time Reminders',
                      style: theme.textTheme.bodyMedium),
                  value: state.notificationPrefs['prayers'] ?? true,
                  onChanged: (v) => state.setNotificationCategory('prayers', v),
                ),
                SwitchListTile(
                  title: Text('Morning Plan & Evening Digest',
                      style: theme.textTheme.bodyMedium),
                  value: state.notificationPrefs['digest'] ?? true,
                  onChanged: (v) => state.setNotificationCategory('digest', v),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.notifications_active_outlined),
                  title: Text('Send Test Notification',
                      style: theme.textTheme.titleMedium),
                  onTap: () async {
                    await state.sendTestNotification();
                    if (context.mounted) {
                      ArcToast.show(context, 'Test notification sent',
                          icon: Icons.notifications_rounded);
                    }
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProjectsPage(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    return ArcPageScroll(
      maxWidth: 740,
      children: [
        Row(
          children: [
            Text('YOUR PROJECTS', style: theme.textTheme.labelMedium),
            const Spacer(),
            TextButton.icon(
              onPressed: () => _addProjectDialog(context),
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('Add Project'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ArcSectionCard(
          child: Column(
            children: state.projects.asMap().entries.map((entry) {
              final p = entry.value;
              return Column(
                children: [
                  if (entry.key > 0) const Divider(height: 1),
                  ListTile(
                    leading: Container(
                      width: 11,
                      height: 11,
                      decoration:
                          BoxDecoration(color: p.color, shape: BoxShape.circle),
                    ),
                    title: Text(p.name, style: theme.textTheme.titleMedium),
                    trailing: state.projects.length > 1
                        ? IconButton(
                            onPressed: () => state.deleteProject(p.id),
                            icon: const Icon(Icons.delete_outline_rounded,
                                size: 18),
                          )
                        : null,
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildPrayerTimesPage(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    return ArcPageScroll(
      maxWidth: 740,
      children: [
        ArcSectionCard(
          child: Column(
            children: state.prayerTimes.entries
                .toList()
                .asMap()
                .entries
                .map((entry) {
              final name = entry.value.key;
              final time = entry.value.value;
              return Column(
                children: [
                  if (entry.key > 0) const Divider(height: 1),
                  ListTile(
                    title: Text(name, style: theme.textTheme.titleMedium),
                    trailing: Text(
                      ArcTimeFormat.fromHHmm(time),
                      style: theme.textTheme.bodyMedium,
                    ),
                    onTap: () => _pickPrayerTime(context, state, name, time),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildBackupPage(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    return ArcPageScroll(
      maxWidth: 740,
      children: [
        ArcSectionCard(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.download_outlined),
                title: Text('Export Full Backup File (.json)',
                    style: theme.textTheme.titleMedium),
                subtitle: Text(
                  'Includes tasks, notes, events, files, voice memos & encrypted journal',
                  style: theme.textTheme.bodySmall,
                ),
                onTap: () async {
                  final jsonStr = state.exportBackupJson();
                  final stamp =
                      DateTime.now().toIso8601String().split('T').first;
                  await file_opener.saveTextBackupFile(
                      jsonStr, 'my_arc_backup_$stamp.json');
                  if (context.mounted) {
                    ArcToast.show(context, 'Backup file saved',
                        icon: Icons.download_done_rounded);
                  }
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.upload_file_outlined),
                title: Text('Restore & Merge Backup File',
                    style: theme.textTheme.titleMedium),
                subtitle: Text(
                  'Merge a .json backup cleanly without deleting local items',
                  style: theme.textTheme.bodySmall,
                ),
                onTap: () async {
                  final raw = await FileUploadService.pickBackupJsonFile();
                  if (raw == null || !context.mounted) return;
                  final ok = await state.importAndMergeBackupJson(raw);
                  if (context.mounted) {
                    ArcToast.show(
                      context,
                      ok ? 'All data restored & merged' : 'Invalid backup file',
                      icon: ok
                          ? Icons.check_circle_outline_rounded
                          : Icons.error_outline_rounded,
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _editProfileDialog(BuildContext context, AppState state) async {
    final nameCtrl = TextEditingController(text: state.userName);
    final emailCtrl = TextEditingController(text: state.userEmail);
    final photoCtrl = TextEditingController(text: state.userPhotoUrl);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Your Profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Display Name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: emailCtrl,
              decoration:
                  const InputDecoration(hintText: 'Google Email (optional)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: photoCtrl,
              decoration: const InputDecoration(
                  hintText: 'Profile Photo URL (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save')),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await state.updateProfile(
        name: nameCtrl.text,
        email: emailCtrl.text,
        photoUrl: photoCtrl.text,
      );
    }
  }

  Future<void> _addProjectDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    var selectedColor = ProjectTag.paletteChoices.first;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('New Project / Area'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                    hintText: 'e.g. Fitness, University, Side Project'),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                children: ProjectTag.paletteChoices.map((c) {
                  final sel = c == selectedColor;
                  return GestureDetector(
                    onTap: () => setLocal(() => selectedColor = c),
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: Color(c),
                        shape: BoxShape.circle,
                        border: sel
                            ? Border.all(color: Colors.white, width: 2.5)
                            : null,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Create')),
          ],
        ),
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty && context.mounted) {
      await context.read<AppState>().addProject(nameCtrl.text, selectedColor);
    }
  }

  Future<void> _pickPrayerTime(
    BuildContext context,
    AppState state,
    String prayerName,
    String currentHHmm,
  ) async {
    final parts = currentHHmm.split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts.first) ?? 5,
      minute: parts.length > 1 ? (int.tryParse(parts[1]) ?? 30) : 0,
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked != null) {
      final hh = picked.hour.toString().padLeft(2, '0');
      final mm = picked.minute.toString().padLeft(2, '0');
      await state.updatePrayerTime(prayerName, '$hh:$mm');
    }
  }

  Future<void> _googleSyncAction(BuildContext context, AppState state) async {
    var res = state.googleConnected
        ? await state.syncWithGoogleDrive()
        : await state.connectGoogle();
    for (var i = 0; i < 2; i++) {
      if (!context.mounted) return;
      if (res.status == SyncStatus.needsCreate) {
        final ok = await _createSyncPassphraseFlow(context, state);
        if (!ok) return;
      } else if (res.status == SyncStatus.needsUnlock) {
        final ok = await _unlockSyncFlow(context, state);
        if (!ok) return;
      } else {
        break;
      }
      res = await state.syncWithGoogleDrive();
    }
    if (context.mounted) {
      ArcToast.show(context, res.message, icon: Icons.cloud_done_rounded);
    }
  }

  Future<bool> _createSyncPassphraseFlow(
      BuildContext context, AppState state) async {
    final c1 = TextEditingController();
    final c2 = TextEditingController();
    String? err;
    final String? pass;
    try {
      pass = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setS) => AlertDialog(
            title: const Text('Protect your sync'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Everything is encrypted on this device before it goes to Google Drive. '
                  'Choose a sync passphrase (min 8 characters).',
                  style: TextStyle(fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: c1,
                  obscureText: true,
                  autofocus: true,
                  decoration: const InputDecoration(
                      labelText: 'Passphrase (min 8 characters)'),
                ),
                TextField(
                  controller: c2,
                  obscureText: true,
                  decoration: InputDecoration(
                      labelText: 'Repeat passphrase', errorText: err),
                ),
              ],
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel')),
              FilledButton(
                onPressed: () {
                  if (c1.text.trim().length < 8) {
                    setS(() => err = 'At least 8 characters');
                  } else if (c1.text != c2.text) {
                    setS(() => err = 'Passphrases do not match');
                  } else {
                    Navigator.pop(ctx, c1.text);
                  }
                },
                child: const Text('Continue'),
              ),
            ],
          ),
        ),
      );
    } finally {
      c1.dispose();
      c2.dispose();
    }
    if (pass == null || !context.mounted) return false;
    final recovery = await state.createSyncVault(pass);
    if (!context.mounted) return true;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        var copied = false;
        return StatefulBuilder(
          builder: (ctx, setS) => AlertDialog(
            title: const Text('Save your Recovery Key'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'If you forget your passphrase, this key is the only way to recover your synced data. Shown once.',
                  style: TextStyle(fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                SelectableText(
                  recovery,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: recovery));
                    setS(() => copied = true);
                  },
                  icon: Icon(
                      copied ? Icons.check_rounded : Icons.copy_rounded,
                      size: 16),
                  label: Text(copied ? 'Copied' : 'Copy Recovery Key'),
                ),
              ],
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text("I've saved it"),
              ),
            ],
          ),
        );
      },
    );
    return true;
  }

  Future<bool> _unlockSyncFlow(BuildContext context, AppState state) async {
    final c = TextEditingController();
    String? err;
    try {
      while (true) {
        if (!context.mounted) return false;
        final secret = await showDialog<String>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: const Text('Unlock your synced data'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Enter the sync passphrase you chose on your first device, or your Recovery Key.',
                  style: TextStyle(fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: c,
                  obscureText: true,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: 'Passphrase or Recovery Key',
                    errorText: err,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel')),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, c.text),
                child: const Text('Unlock'),
              ),
            ],
          ),
        );
        if (secret == null) return false;
        if (await state.unlockSyncVault(secret)) return true;
        c.clear();
        err = 'Wrong passphrase or key';
      }
    } finally {
      c.dispose();
    }
  }

  Future<void> _googleDisconnectAction(
      BuildContext context, AppState state) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Disconnect Google?'),
        content: const Text(
          'Removes Google sign-in tokens from this device. Your local data and Drive backup are kept.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Disconnect')),
        ],
      ),
    );
    if (ok == true) await state.disconnectGoogle();
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: ArcColors.brandSky,
        ),
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  final IconData? icon;
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Color? subtitleColor;
  final VoidCallback onTap;

  const _SettingsRow({
    this.icon,
    this.leading,
    required this.title,
    this.subtitle,
    this.subtitleColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
        child: Row(
          children: [
            leading ??
                Icon(
                  icon,
                  size: 21,
                  color: theme.textTheme.bodySmall?.color,
                ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: subtitleColor,
                      ),
                    ),
                  ],
                ],
              ),
            ),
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

class _ThemeOptionTile extends StatelessWidget {
  final String label;
  final String description;
  final Color swatch;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeOptionTile({
    required this.label,
    required this.description,
    required this.swatch,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: swatch,
          shape: BoxShape.circle,
          border: Border.all(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.25),
          ),
        ),
      ),
      title: Text(label, style: theme.textTheme.titleMedium),
      subtitle: Text(description, style: theme.textTheme.bodySmall),
      trailing: selected
          ? const Icon(Icons.check_circle_rounded, color: ArcColors.brandSky)
          : null,
      onTap: onTap,
    );
  }
}
