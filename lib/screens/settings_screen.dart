import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

/// Dedicated Settings tab housing Profile (Google Account ready), Appearance (Light/Dark + adaptive icons),
/// Sound Effects, Custom Projects/Areas manager, and Custom Namaz Prayer Times.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();

    return ArcPageScroll(
      children: [
        Text('PREFERENCES', style: theme.textTheme.labelMedium),
        const SizedBox(height: 4),
        Text('Settings', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 22),

        // 1. Profile & Google Account
        Text('PROFILE & GOOGLE SYNC', style: theme.textTheme.labelMedium),
        const SizedBox(height: 8),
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
                          : 'Not signed in to Google (local only)',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              OutlinedButton(
                onPressed: () => _editProfileDialog(context, state),
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.colorScheme.onSurface,
                  side: BorderSide(color: theme.colorScheme.outline),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Edit'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),

        // 2. Appearance & Adaptive Icons + Sounds
        Text('APPEARANCE & FEEDBACK', style: theme.textTheme.labelMedium),
        const SizedBox(height: 8),
        ArcSectionCard(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Theme', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 2),
                        Text('Light pearl, Dim twilight slate, or Dark obsidian',
                            style: theme.textTheme.bodySmall),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _ThemeChoiceButton(
                          label: 'Light',
                          selected: state.themePreset == ArcThemePreset.light,
                          swatch: ArcColors.lightCanvas,
                          onTap: () => state.setThemePreset(ArcThemePreset.light),
                        ),
                        _ThemeChoiceButton(
                          label: 'Dim',
                          selected: state.themePreset == ArcThemePreset.dim,
                          swatch: ArcColors.dimCanvas,
                          onTap: () => state.setThemePreset(ArcThemePreset.dim),
                        ),
                        _ThemeChoiceButton(
                          label: 'Dark',
                          selected: state.themePreset == ArcThemePreset.dark,
                          swatch: ArcColors.darkCanvas,
                          onTap: () => state.setThemePreset(ArcThemePreset.dark),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                title: Text('Timed Notifications', style: theme.textTheme.titleMedium),
                subtitle: Text('Reminders for timed tasks, calendar events, prayers & focus timer',
                    style: theme.textTheme.bodySmall),
                value: state.notificationsEnabled,
                onChanged: state.setNotificationsEnabled,
              ),
              if (state.notificationsEnabled) ...[
                const Divider(height: 1),
                SwitchListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 0),
                  title: Text('Task Due Reminders', style: theme.textTheme.bodyMedium),
                  value: state.notificationPrefs['tasks'] ?? true,
                  onChanged: (v) => state.setNotificationCategory('tasks', v),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 0),
                  title: Text('Calendar Event Alerts (10m before)',
                      style: theme.textTheme.bodyMedium),
                  value: state.notificationPrefs['events'] ?? true,
                  onChanged: (v) => state.setNotificationCategory('events', v),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 0),
                  title: Text('Namaz Time Reminders', style: theme.textTheme.bodyMedium),
                  value: state.notificationPrefs['prayers'] ?? true,
                  onChanged: (v) => state.setNotificationCategory('prayers', v),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 0),
                  title: Text('Morning Plan & Evening Shutdown Digest',
                      style: theme.textTheme.bodyMedium),
                  value: state.notificationPrefs['digest'] ?? true,
                  onChanged: (v) => state.setNotificationCategory('digest', v),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.notifications_active_outlined, size: 20),
                  title: Text('Send Test Notification', style: theme.textTheme.titleMedium),
                  subtitle: Text('Verify reminders work on this device',
                      style: theme.textTheme.bodySmall),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () async {
                    await state.sendTestNotification();
                    if (context.mounted) {
                      ArcToast.show(context, 'Test notification sent',
                          icon: Icons.notifications_rounded);
                    }
                  },
                ),
              ],
              const Divider(height: 1),
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                title: Text('Interaction Sounds', style: theme.textTheme.titleMedium),
                subtitle: Text('Soft melodic chimes on create, complete, undo & timer end',
                    style: theme.textTheme.bodySmall),
                value: state.soundEnabled,
                onChanged: state.setSoundEnabled,
              ),
              const Divider(height: 1),
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                title: Text('Battery Saving Mode', style: theme.textTheme.titleMedium),
                subtitle: Text('Reduces animations and motion to save battery',
                    style: theme.textTheme.bodySmall),
                value: state.batterySavingMode,
                onChanged: state.setBatterySavingMode,
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),

        // 2b. Workspace Tools, Widgets, Tour & Smart Learning
        Text('WORKSPACE, WIDGETS & TOUR', style: theme.textTheme.labelMedium),
        const SizedBox(height: 8),
        ArcSectionCard(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.widgets_outlined,
                    size: 20, color: ArcColors.brandSky),
                title: Text('Open Widget Companion Hub',
                    style: theme.textTheme.titleMedium),
                subtitle: Text(
                  'Compact interactive dashboard for tasks, habits, quick capture, focus & schedule (Ctrl+Shift+M)',
                  style: theme.textTheme.bodySmall,
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: state.toggleMiniWidgetMode,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.explore_outlined,
                    size: 20, color: ArcColors.emerald),
                title: Text('Interactive App Tour Guide',
                    style: theme.textTheme.titleMedium),
                subtitle: Text(
                  'Walk through each tab and power shortcut in 60 seconds',
                  style: theme.textTheme.bodySmall,
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => state.startOnboarding(tourOnly: true),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.auto_awesome_outlined,
                    size: 20, color: ArcColors.amber),
                title: Text('Replay Full Welcome & Quotes',
                    style: theme.textTheme.titleMedium),
                subtitle: Text(
                  'Revisit the welcome setup and 3 motivational focus quotes',
                  style: theme.textTheme.bodySmall,
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => state.startOnboarding(tourOnly: false),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.psychology_outlined,
                    size: 20, color: ArcColors.violet),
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
        const SizedBox(height: 22),

        // 3. Custom Projects / Areas
        Row(
          children: [
            Text('PROJECTS & AREAS', style: theme.textTheme.labelMedium),
            const Spacer(),
            TextButton.icon(
              onPressed: () => _addProjectDialog(context),
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('Add Project'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ArcSectionCard(
          padding: const EdgeInsets.all(14),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: state.projects.map((p) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: p.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: p.color.withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(color: p.color, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      p.name,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    if (state.projects.length > 1) ...[
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () => state.deleteProject(p.id),
                        child: Icon(Icons.close_rounded,
                            size: 14, color: theme.textTheme.bodySmall?.color),
                      ),
                    ],
                  ],
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 22),

        // 4. Custom Prayer Times
        Text('CUSTOM PRAYER TIMES', style: theme.textTheme.labelMedium),
        const SizedBox(height: 8),
        ArcSectionCard(
          child: Column(
            children: state.prayerTimes.entries.toList().asMap().entries.map((entry) {
              final i = entry.key;
              final name = entry.value.key;
              final time = entry.value.value;
              return Column(
                children: [
                  if (i > 0) const Divider(height: 1),
                  ListTile(
                    dense: true,
                    title: Text(name, style: theme.textTheme.titleMedium),
                    trailing: Text(ArcTimeFormat.fromHHmm(time), style: theme.textTheme.bodyMedium),
                    onTap: () => _pickPrayerTime(context, state, name, time),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 22),

        // 5. Google Drive Sync & Offline Backup
        Text('GOOGLE DRIVE SYNC & BACKUP', style: theme.textTheme.labelMedium),
        const SizedBox(height: 8),
        ArcSectionCard(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.cloud_sync_outlined, size: 20),
                title: Text(
                  state.googleConnected ? 'Sync now' : 'Sign in with Google',
                  style: theme.textTheme.titleMedium,
                ),
                subtitle: Text(
                  !state.googleSignInAvailable
                      ? 'Not configured in this build (see GOOGLE_SIGNIN_SETUP.md)'
                      : state.googleConnected
                          ? (state.lastSyncedAt != null
                              ? 'Synced ${state.lastSyncedAt!.toLocal().toString().substring(0, 16)} - encrypted before upload'
                              : 'Connected - encrypted before upload')
                          : 'Syncs to your own Google Drive. Everything is encrypted before upload.',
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
                  leading: const Icon(Icons.logout_rounded, size: 20),
                  title: Text('Disconnect Google', style: theme.textTheme.titleMedium),
                  subtitle: Text(
                    'Revokes access and removes tokens from this device. Local data stays.',
                    style: theme.textTheme.bodySmall,
                  ),
                  onTap: state.isSyncing ? null : () => _googleDisconnectAction(context, state),
                ),
              ],
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.download_outlined, size: 20),
                title: Text('Export Full Backup File (.json)', style: theme.textTheme.titleMedium),
                subtitle: Text('Includes tasks, events, PDFs/files, voice notes & encrypted journal',
                    style: theme.textTheme.bodySmall),
                onTap: () async {
                  final jsonStr = state.exportBackupJson();
                  final stamp = DateTime.now().toIso8601String().split('T').first;
                  await file_opener.saveTextBackupFile(jsonStr, 'my_arc_backup_$stamp.json');
                  if (context.mounted) {
                    ArcToast.show(context, 'Backup file saved', icon: Icons.download_done_rounded);
                  }
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.upload_file_outlined, size: 20),
                title: Text('Restore & Merge Backup File', style: theme.textTheme.titleMedium),
                subtitle: Text('Pick a .json backup file to restore 100% of your data after reinstall',
                    style: theme.textTheme.bodySmall),
                onTap: () async {
                  final raw = await FileUploadService.pickBackupJsonFile();
                  if (raw == null || !context.mounted) return;
                  final ok = await state.importAndMergeBackupJson(raw);
                  if (context.mounted) {
                    ArcToast.show(
                      context,
                      ok ? 'All data restored & merged' : 'Invalid backup file',
                      icon: ok ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded,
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
              decoration: const InputDecoration(hintText: 'Google Email (optional)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: photoCtrl,
              decoration: const InputDecoration(hintText: 'Profile Photo URL (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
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
                decoration: const InputDecoration(hintText: 'e.g. Fitness, University, Side Project'),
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
                        border: sel ? Border.all(color: Colors.white, width: 2.5) : null,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create')),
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
    // Guided encryption setup (max 2 passes: set up / unlock, then sync again).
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

  Future<bool> _createSyncPassphraseFlow(BuildContext context, AppState state) async {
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
                  'Choose a sync passphrase. You will need it on your other devices. '
                  'Google and My Arc cannot recover it.',
                  style: TextStyle(fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: c1,
                  obscureText: true,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Passphrase (min 8 characters)'),
                ),
                TextField(
                  controller: c2,
                  obscureText: true,
                  decoration: InputDecoration(labelText: 'Repeat passphrase', errorText: err),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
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
                  'If you forget your passphrase, this key is the only way to get your synced data back. '
                  'Write it down or save it in a password manager. It is shown once.',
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
                  icon: Icon(copied ? Icons.check_rounded : Icons.copy_rounded, size: 16),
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
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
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
  Future<void> _googleDisconnectAction(BuildContext context, AppState state) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Disconnect Google?'),
        content: const Text(
          'My Arc will lose access to your Google Drive and sign-in tokens are removed from this device. '
          'Your local data and the synced file in Drive are not deleted.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Disconnect')),
        ],
      ),
    );
    if (ok == true) await state.disconnectGoogle();
  }
}

class _ThemeChoiceButton extends StatelessWidget {
  final String label;
  final bool selected;
  final Color swatch;
  final VoidCallback onTap;

  const _ThemeChoiceButton({
    required this.label,
    required this.selected,
    required this.swatch,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? theme.colorScheme.onSurface.withValues(alpha: 0.11)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: selected
                ? ArcColors.sky.withValues(alpha: 0.8)
                : theme.colorScheme.outline,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 15,
              height: 15,
              decoration: BoxDecoration(
                color: swatch,
                shape: BoxShape.circle,
                border: Border.all(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.25),
                ),
              ),
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
