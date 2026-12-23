import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/project_tag.dart';
import '../services/file_upload_service.dart';
import '../services/time_format.dart';
import '../state/app_state.dart';
import '../widgets/arc_toast.dart';
import '../widgets/file_opener_stub.dart'
    if (dart.library.html) '../widgets/file_opener_web.dart' as file_opener;
import '../widgets/my_arc_logo.dart';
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
                          : 'Google Drive sync connects in Phase 4 (editable now)',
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
                        Text('Matte charcoal dark or crisp alabaster light',
                            style: theme.textTheme.bodySmall),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _ThemeChoiceButton(
                          label: 'Dark',
                          selected: state.themeMode == ThemeMode.dark,
                          brightness: Brightness.dark,
                          onTap: () => state.setThemeMode(ThemeMode.dark),
                        ),
                        const SizedBox(width: 8),
                        _ThemeChoiceButton(
                          label: 'Light',
                          selected: state.themeMode == ThemeMode.light,
                          brightness: Brightness.light,
                          onTap: () => state.setThemeMode(ThemeMode.light),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                title: Text('Interaction Sounds', style: theme.textTheme.titleMedium),
                subtitle: Text('Subtle chimes on create, complete, clear, and timer end',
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
                title: Text('Sync with Google Drive', style: theme.textTheme.titleMedium),
                subtitle: Text(
                  state.lastSyncedAt != null
                      ? 'Last synced cleanly • pulls Google profile + merges devices'
                      : 'Conflict-free merge sync (drive.file scope) + Google profile photo',
                  style: theme.textTheme.bodySmall,
                ),
                trailing: state.isSyncing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.chevron_right_rounded),
                onTap: state.isSyncing ? null : () => _googleSyncDialog(context, state),
              ),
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

  Future<void> _googleSyncDialog(BuildContext context, AppState state) async {
    final tokenCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Google Drive Sync'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Paste your Google OAuth access token (drive.file + profile scope) to sync & fetch your Google name/avatar.',
              style: TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: tokenCtrl,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'ya29....'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sync Now')),
        ],
      ),
    );
    if (ok == true && tokenCtrl.text.trim().isNotEmpty && context.mounted) {
      final msg = await state.syncWithGoogleDrive(tokenCtrl.text.trim());
      if (context.mounted) {
        ArcToast.show(context, msg, icon: Icons.cloud_done_rounded);
      }
    }
  }
}

class _ThemeChoiceButton extends StatelessWidget {
  final String label;
  final bool selected;
  final Brightness brightness;
  final VoidCallback onTap;

  const _ThemeChoiceButton({
    required this.label,
    required this.selected,
    required this.brightness,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? theme.colorScheme.onSurface.withValues(alpha: 0.10)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? theme.colorScheme.onSurface.withValues(alpha: 0.5)
                : theme.colorScheme.outline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            MyArcLogo(size: 18, brightnessOverride: brightness),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
