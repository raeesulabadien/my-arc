import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../models/focus_session.dart';
import '../models/journal_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/arc_toast.dart';
import '../widgets/my_arc_logo.dart';
import '../widgets/page_container.dart';
import '../widgets/voice_notes_bar.dart';

/// Private End-to-End Encrypted Journal Vault (AES-256-GCM + Recovery Key).
/// - Plaintext lives ONLY in RAM while unlocked.
/// - Automatically locks whenever My Arc is minimized, backgrounded, or closed.
/// - Never indexed in global app search; synced strictly as AES-256-GCM ciphertext.
class JournalScreen extends StatefulWidget {
  const JournalScreen({super.key});

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen> {
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _errorMsg;
  String? _pendingRecoveryKey;
  String _searchQuery = '';

  @override
  void dispose() {
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _createVault() async {
    final p1 = _passCtrl.text.trim();
    final p2 = _confirmCtrl.text.trim();
    if (p1.length < 4) {
      setState(() => _errorMsg = 'Minimum 4 characters.');
      return;
    }
    if (p1 != p2) {
      setState(() => _errorMsg = 'Passphrases don\'t match.');
      return;
    }
    setState(() {
      _busy = true;
      _errorMsg = null;
    });
    final recovery = await context.read<AppState>().setupJournalVault(p1);
    _passCtrl.clear();
    _confirmCtrl.clear();
    if (mounted) {
      setState(() {
        _busy = false;
        _pendingRecoveryKey = recovery;
      });
    }
  }

  Future<void> _unlockVault() async {
    final secret = _passCtrl.text.trim();
    if (secret.isEmpty) return;
    setState(() {
      _busy = true;
      _errorMsg = null;
    });
    final ok = await context.read<AppState>().unlockJournalVault(secret);
    if (mounted) {
      setState(() {
        _busy = false;
        if (ok) {
          _passCtrl.clear();
        } else {
          _errorMsg = 'Wrong passphrase or recovery key.';
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    if (_pendingRecoveryKey != null) {
      return _buildRecoveryKeyCard(context, _pendingRecoveryKey!);
    }
    if (!state.isVaultConfigured) {
      return _buildSetupView(context);
    }
    if (!state.isVaultUnlocked) {
      return _buildLockedView(context, state);
    }
    return _buildUnlockedVault(context, state);
  }

  Widget _buildSetupView(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: ArcSectionCard(
            padding: const EdgeInsets.all(26),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const MyArcLogo(size: 50),
                const SizedBox(height: 16),
                Text('Lock Your Journal', style: theme.textTheme.titleLarge),
                const SizedBox(height: 6),
                Text(
                  'AES-256-GCM encrypted locally. Auto-locks whenever you close the app and is never indexed in global search.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _passCtrl,
                  obscureText: _obscure,
                  decoration: InputDecoration(
                    hintText: 'Passphrase',
                    prefixIcon: const Icon(Icons.lock_outline_rounded, size: 18),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                        size: 18,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _confirmCtrl,
                  obscureText: _obscure,
                  onSubmitted: (_) => _createVault(),
                  decoration: const InputDecoration(
                    hintText: 'Confirm passphrase',
                    prefixIcon: Icon(Icons.verified_user_outlined, size: 18),
                  ),
                ),
                if (_errorMsg != null) ...[
                  const SizedBox(height: 10),
                  Text(_errorMsg!, style: const TextStyle(color: ArcColors.coral, fontSize: 12.5)),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _busy ? null : _createVault,
                    child: _busy
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: theme.colorScheme.onPrimary),
                          )
                        : const Text('Create Encrypted Vault'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRecoveryKeyCard(BuildContext context, String recoveryKey) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: ArcSectionCard(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.key_rounded, color: ArcColors.amber, size: 34),
                const SizedBox(height: 12),
                Text('Recovery Key', style: theme.textTheme.titleLarge),
                const SizedBox(height: 6),
                Text(
                  'Keep this somewhere safe. It unlocks your vault if you forget your passphrase.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: BoxDecoration(
                    color: ArcColors.amber.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: ArcColors.amber.withValues(alpha: 0.40)),
                  ),
                  child: SelectableText(
                    recoveryKey,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                      color: ArcColors.amber,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: recoveryKey));
                          ArcToast.show(context, 'Recovery Key copied',
                              icon: Icons.check_rounded);
                        },
                        icon: const Icon(Icons.copy_rounded, size: 15),
                        label: const Text('Copy'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => setState(() => _pendingRecoveryKey = null),
                        child: const Text('Continue'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLockedView(BuildContext context, AppState state) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: ArcSectionCard(
            padding: const EdgeInsets.all(26),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const MyArcLogo(size: 48),
                const SizedBox(height: 14),
                Text('Vault Locked', style: theme.textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  '${state.encryptedJournalCount} entr${state.encryptedJournalCount == 1 ? 'y' : 'ies'} encrypted • auto-locks on exit',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: _passCtrl,
                  autofocus: true,
                  obscureText: _obscure,
                  onSubmitted: (_) => _unlockVault(),
                  decoration: InputDecoration(
                    hintText: 'Passphrase or Recovery Key',
                    prefixIcon: const Icon(Icons.key_outlined, size: 18),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                        size: 18,
                      ),
                    ),
                  ),
                ),
                if (_errorMsg != null) ...[
                  const SizedBox(height: 10),
                  Text(_errorMsg!, style: const TextStyle(color: ArcColors.coral, fontSize: 12.5)),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _busy ? null : _unlockVault,
                    child: _busy
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: theme.colorScheme.onPrimary),
                          )
                        : const Text('Unlock Vault'),
                  ),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _busy ? null : () => _confirmResetVault(context, state),
                  child: Text(
                    'Forgot passphrase? Reset Journal Vault',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: theme.textTheme.bodySmall?.color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmResetVault(BuildContext context, AppState state) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Journal Vault?'),
        content: Text(
          state.encryptedJournalCount > 0
              ? 'This clears the locked journal passphrase and ${state.encryptedJournalCount} unreadable encrypted journal entr${state.encryptedJournalCount == 1 ? 'y' : 'ies'} so you can create a fresh Journal passphrase. Your Tasks, Calendar, Notes, and Habits are NOT affected.'
              : 'This clears the locked journal passphrase so you can set a new one. Your Tasks, Calendar, Notes, and Habits are NOT affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: ArcColors.coral,
              foregroundColor: Colors.white,
            ),
            child: const Text('Reset Vault'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await state.resetJournalVault();
      _passCtrl.clear();
      setState(() => _errorMsg = null);
    }
  }

  Widget _buildUnlockedVault(BuildContext context, AppState state) {
    final theme = Theme.of(context);
    final entries = state.unlockedJournalEntries.where((e) {
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return e.title.toLowerCase().contains(q) || e.body.toLowerCase().contains(q);
    }).toList();

    return ArcPageScroll(
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.verified_user_rounded, size: 13, color: ArcColors.violet),
                      const SizedBox(width: 5),
                      Text('AES-256 ENCRYPTED • AUTO-LOCKS ON CLOSE',
                          style: theme.textTheme.labelMedium),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('Private Journal', style: theme.textTheme.headlineMedium),
                ],
              ),
            ),
            OutlinedButton.icon(
              onPressed: state.lockJournalVault,
              icon: const Icon(Icons.lock_outline_rounded, size: 15),
              label: const Text('Lock'),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: () => _openEditor(context),
              icon: const Icon(Icons.edit_outlined, size: 15),
              label: const Text('Write'),
              style: FilledButton.styleFrom(
                backgroundColor: ArcColors.violet,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        TextField(
          controller: _searchCtrl,
          onChanged: (v) => setState(() => _searchQuery = v.trim()),
          decoration: const InputDecoration(
            hintText: 'Search inside unlocked journal (RAM only)...',
            prefixIcon: Icon(Icons.search_rounded, size: 18),
          ),
        ),
        const SizedBox(height: 20),

        if (entries.isEmpty)
          SizedBox(
            width: double.infinity,
            child: ArcSectionCard(
              padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 20),
              child: Column(
                children: [
                  const Icon(Icons.auto_stories_outlined, size: 30, color: ArcColors.violet),
                  const SizedBox(height: 10),
                  Text('Your private reflection space', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    'Tap Write to capture thoughts, photos, or voice memos. Everything stays encrypted.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          )
        else
          ...entries.map(
            (entry) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ArcSectionCard(
                child: InkWell(
                  onTap: () => _openEditor(context, existing: entry),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              DateFormat('EEE, MMM d • h:mm a')
                                  .format(entry.createdAt.toLocal()),
                              style: theme.textTheme.bodySmall,
                            ),
                            const Spacer(),
                            if (entry.energyTag != null)
                              Text(
                                switch (entry.energyTag!) {
                                  EnergyTag.energized => '⚡ Energized',
                                  EnergyTag.neutral => '😌 Neutral',
                                  EnergyTag.drained => '🔋 Drained',
                                },
                                style: theme.textTheme.bodySmall,
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(entry.title, style: theme.textTheme.titleMedium),
                        if (entry.body.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Text(
                            entry.body,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.textTheme.bodySmall?.color,
                            ),
                          ),
                        ],
                        if (entry.photos.isNotEmpty || entry.voiceNotes.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (entry.photos.isNotEmpty)
                                _MediaBadge(
                                  icon: Icons.photo_outlined,
                                  label:
                                      '${entry.photos.length} photo${entry.photos.length == 1 ? '' : 's'}',
                                  color: ArcColors.sky,
                                ),
                              if (entry.voiceNotes.isNotEmpty)
                                _MediaBadge(
                                  icon: Icons.mic_none_rounded,
                                  label: '${entry.voiceNotes.length} voice',
                                  color: ArcColors.violet,
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _openEditor(BuildContext context, {JournalEntry? existing}) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _JournalEditorSheet(existing: existing),
      ),
    );
  }
}

class _JournalEditorSheet extends StatefulWidget {
  final JournalEntry? existing;

  const _JournalEditorSheet({this.existing});

  @override
  State<_JournalEditorSheet> createState() => _JournalEditorSheetState();
}

class _JournalEditorSheetState extends State<_JournalEditorSheet> {
  final _uuid = const Uuid();
  final _picker = ImagePicker();

  late final TextEditingController _titleCtrl;
  late final TextEditingController _bodyCtrl;
  EnergyTag? _energyTag;
  late List<JournalPhoto> _photos;
  late List<JournalVoiceNote> _voiceNotes;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.existing?.title ?? '');
    _bodyCtrl = TextEditingController(text: widget.existing?.body ?? '');
    _energyTag = widget.existing?.energyTag;
    _photos = List<JournalPhoto>.from(widget.existing?.photos ?? const []);
    _voiceNotes = List<JournalVoiceNote>.from(widget.existing?.voiceNotes ?? const []);
    _bodyCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  int get _wordCount {
    final t = _bodyCtrl.text.trim();
    if (t.isEmpty) return 0;
    return t.split(RegExp(r'\s+')).length;
  }

  Future<void> _pickPhoto() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 65,
        maxWidth: 1200,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _photos.add(
          JournalPhoto(
            id: _uuid.v4(),
            name: file.name,
            bytesBase64: base64Encode(bytes),
          ),
        );
      });
    } catch (_) {
      if (mounted) {
        ArcToast.show(context, 'Could not open photo picker',
            icon: Icons.photo_outlined);
      }
    }
  }

  Future<void> _save() async {
    if (_titleCtrl.text.trim().isEmpty &&
        _bodyCtrl.text.trim().isEmpty &&
        _photos.isEmpty &&
        _voiceNotes.isEmpty) {
      return;
    }
    await context.read<AppState>().saveJournalEntry(
          existingId: widget.existing?.id,
          title: _titleCtrl.text,
          body: _bodyCtrl.text,
          energyTag: _energyTag,
          photos: _photos,
          voiceNotes: _voiceNotes,
        );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    if (widget.existing == null) return;
    await context.read<AppState>().deleteJournalEntry(widget.existing!.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateHeader = DateFormat('EEEE, MMMM d · h:mm a')
        .format((widget.existing?.createdAt ?? DateTime.now()).toLocal());

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          tooltip: 'Back to Entries',
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: ArcColors.violet.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_rounded, size: 12, color: ArcColors.violet),
              SizedBox(width: 5),
              Text(
                'AES-256 · Auto-locks',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: ArcColors.violet,
                ),
              ),
            ],
          ),
        ),
        centerTitle: true,
        actions: [
          if (widget.existing != null)
            IconButton(
              onPressed: _delete,
              tooltip: 'Delete Entry',
              icon: const Icon(Icons.delete_outline_rounded,
                  size: 20, color: ArcColors.coral),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: TextButton(
              onPressed: _save,
              child: const Text(
                'Save',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: ArcColors.violet,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Distraction-free Day One digital paper writing canvas
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 740),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        dateHeader.toUpperCase(),
                        style: theme.textTheme.labelMedium?.copyWith(
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _titleCtrl,
                        autofocus: widget.existing == null,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Entry title...',
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _bodyCtrl,
                        maxLines: null,
                        minLines: 14,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontSize: 16,
                          height: 1.68,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Write freely and privately...',
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      if (_photos.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        SizedBox(
                          height: 92,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _photos.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 8),
                            itemBuilder: (_, i) {
                              final p = _photos[i];
                              return Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(11),
                                    child: Image.memory(
                                      base64Decode(p.bytesBase64),
                                      width: 92,
                                      height: 92,
                                      cacheWidth: 240,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  Positioned(
                                    top: 4,
                                    right: 4,
                                    child: GestureDetector(
                                      onTap: () =>
                                          setState(() => _photos.removeAt(i)),
                                      child: Container(
                                        padding: const EdgeInsets.all(2),
                                        decoration: const BoxDecoration(
                                          color: Colors.black54,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(Icons.close_rounded,
                                            size: 14, color: Colors.white),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      VoiceNotesBar(
                        voiceNotes: _voiceNotes,
                        compact: true,
                        onChanged: (list) =>
                            setState(() => _voiceNotes = list),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Quiet Day One bottom bar (Photo, Energy Tag, Word Count)
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                border: Border(
                  top: BorderSide(
                    color: theme.colorScheme.outline.withValues(alpha: 0.7),
                  ),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _pickPhoto,
                    tooltip: 'Add Photo',
                    icon: const Icon(Icons.photo_outlined, size: 20),
                    visualDensity: VisualDensity.compact,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final tag in EnergyTag.values)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: InkWell(
                                onTap: () => setState(
                                  () =>
                                      _energyTag = _energyTag == tag ? null : tag,
                                ),
                                borderRadius: BorderRadius.circular(9),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: _energyTag == tag
                                        ? ArcColors.violet
                                            .withValues(alpha: 0.16)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(9),
                                    border: Border.all(
                                      color: _energyTag == tag
                                          ? ArcColors.violet
                                          : theme.colorScheme.outline
                                              .withValues(alpha: 0.6),
                                    ),
                                  ),
                                  child: Text(
                                    switch (tag) {
                                      EnergyTag.energized => '⚡ Energized',
                                      EnergyTag.neutral => '😌 Neutral',
                                      EnergyTag.drained => '🔋 Drained',
                                    },
                                    style: theme.textTheme.bodySmall
                                        ?.copyWith(fontSize: 12),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$_wordCount words',
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 11.5),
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

class _MediaBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _MediaBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: color),
          ),
        ],
      ),
    );
  }
}
