import 'dart:async';
import 'dart:convert';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';
import 'package:uuid/uuid.dart';
import '../models/focus_session.dart';
import '../models/journal_models.dart';
import '../services/audio_bytes_loader.dart'
    if (dart.library.io) '../services/audio_bytes_loader_io.dart' as audio_loader;
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/arc_toast.dart';
import '../widgets/my_arc_logo.dart';
import '../widgets/page_container.dart';

/// Phase 3: Private Encrypted Journal Vault (AES-256-GCM + Recovery Key).
/// Real microphone voice recording & playback, compressed photos, clean distraction-free writing.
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
          constraints: const BoxConstraints(maxWidth: 400),
          child: ArcSectionCard(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const MyArcLogo(size: 48),
                const SizedBox(height: 16),
                Text('Lock Your Journal', style: theme.textTheme.titleLarge),
                const SizedBox(height: 6),
                Text(
                  'AES-256 encrypted locally. Only your passphrase unlocks it.',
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
                    style: FilledButton.styleFrom(
                      backgroundColor: ArcColors.violet,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                    ),
                    child: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Text('Create Vault', style: TextStyle(fontWeight: FontWeight.w600)),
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
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Copied'),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy_rounded, size: 15),
                        label: const Text('Copy'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => setState(() => _pendingRecoveryKey = null),
                        style: FilledButton.styleFrom(
                          backgroundColor: theme.colorScheme.onSurface,
                          foregroundColor: theme.colorScheme.surface,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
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
          constraints: const BoxConstraints(maxWidth: 400),
          child: ArcSectionCard(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const MyArcLogo(size: 46),
                const SizedBox(height: 14),
                Text('Vault Locked', style: theme.textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  '${state.encryptedJournalCount} entr${state.encryptedJournalCount == 1 ? 'y' : 'ies'} encrypted',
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
                    style: FilledButton.styleFrom(
                      backgroundColor: ArcColors.violet,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                    ),
                    child: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Text('Unlock', style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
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
                      Text('ENCRYPTED', style: theme.textTheme.labelMedium),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('Journal', style: theme.textTheme.headlineMedium),
                ],
              ),
            ),
            OutlinedButton.icon(
              onPressed: state.lockJournalVault,
              icon: const Icon(Icons.lock_outline_rounded, size: 15),
              label: const Text('Lock', style: TextStyle(fontSize: 13)),
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.onSurface,
                side: BorderSide(color: theme.colorScheme.outline),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: () => _openEditor(context),
              icon: const Icon(Icons.edit_outlined, size: 15),
              label: const Text('Write', style: TextStyle(fontSize: 13)),
              style: FilledButton.styleFrom(
                backgroundColor: ArcColors.violet,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        TextField(
          controller: _searchCtrl,
          onChanged: (v) => setState(() => _searchQuery = v.trim()),
          decoration: const InputDecoration(
            hintText: 'Search journal...',
            prefixIcon: Icon(Icons.search_rounded, size: 18),
          ),
        ),
        const SizedBox(height: 20),

        if (entries.isEmpty)
          ArcSectionCard(
            padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
            child: Column(
              children: [
                const Icon(Icons.auto_stories_outlined, size: 28, color: ArcColors.violet),
                const SizedBox(height: 10),
                Text('No entries yet', style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text('Tap Write to capture a thought, photo, or voice memo.',
                    style: theme.textTheme.bodySmall),
              ],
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
                    padding: const EdgeInsets.all(16),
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
                        const SizedBox(height: 6),
                        Text(entry.title, style: theme.textTheme.titleMedium),
                        if (entry.body.isNotEmpty) ...[
                          const SizedBox(height: 4),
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
                                  label: '${entry.photos.length} photo${entry.photos.length == 1 ? '' : 's'}',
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
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _JournalEditorSheet(existing: existing),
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
  final _recorder = AudioRecorder();
  final _player = AudioPlayer();

  late final TextEditingController _titleCtrl;
  late final TextEditingController _bodyCtrl;
  EnergyTag? _energyTag;
  late List<JournalPhoto> _photos;
  late List<JournalVoiceNote> _voiceNotes;

  bool _isRecording = false;
  int _recordSeconds = 0;
  Timer? _recordTimer;
  String? _playingVoiceId;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.existing?.title ?? '');
    _bodyCtrl = TextEditingController(text: widget.existing?.body ?? '');
    _energyTag = widget.existing?.energyTag;
    _photos = List<JournalPhoto>.from(widget.existing?.photos ?? const []);
    _voiceNotes = List<JournalVoiceNote>.from(widget.existing?.voiceNotes ?? const []);

    _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playingVoiceId = null);
    });
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _recorder.dispose();
    _player.dispose();
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open photo picker.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _toggleVoiceRecording() async {
    if (_isRecording) {
      _recordTimer?.cancel();
      String? recordedPath;
      try {
        recordedPath = await _recorder.stop();
      } catch (_) {}
      final secs = _recordSeconds < 1 ? 1 : _recordSeconds;
      String audioB64 = '';
      if (recordedPath != null && recordedPath.isNotEmpty) {
        final rawBytes = await audio_loader.readRecordedAudioBytes(recordedPath);
        if (rawBytes != null && rawBytes.isNotEmpty) {
          audioB64 = base64Encode(rawBytes);
        }
      }
      if (mounted) {
        setState(() {
          _isRecording = false;
          _voiceNotes.add(
            JournalVoiceNote(
              id: _uuid.v4(),
              label: 'Voice ${_voiceNotes.length + 1}',
              durationSeconds: secs,
              audioPathOrUrl: recordedPath ?? '',
              audioBytesBase64: audioB64,
              mimeType: kIsWeb ? 'audio/webm' : 'audio/mp4',
              createdAt: DateTime.now().toUtc(),
            ),
          );
          _recordSeconds = 0;
        });
      }
    } else {
      try {
        final hasPerm = await _recorder.hasPermission();
        if (!hasPerm) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Microphone permission required to record voice notes.'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
          return;
        }
        String path = '';
        if (!kIsWeb) {
          final dir = await getApplicationDocumentsDirectory();
          path = '${dir.path}/my_arc_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
        }
        await _recorder.start(
          RecordConfig(
            encoder: kIsWeb ? AudioEncoder.opus : AudioEncoder.aacLc,
            bitRate: 64000,
          ),
          path: path,
        );
        if (mounted) {
          setState(() {
            _isRecording = true;
            _recordSeconds = 0;
          });
          _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
            if (mounted) setState(() => _recordSeconds++);
          });
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Mic unavailable: $e'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    }
  }

  Future<void> _togglePlayVoice(JournalVoiceNote note) async {
    if (_playingVoiceId == note.id) {
      await _player.stop();
      setState(() => _playingVoiceId = null);
      return;
    }
    try {
      await _player.stop();
      await _player.setVolume(1.0);
      if (note.audioBytesBase64.isNotEmpty) {
        final bytes = base64Decode(note.audioBytesBase64);
        await _player.play(BytesSource(bytes, mimeType: note.mimeType));
      } else if (note.audioPathOrUrl.isNotEmpty) {
        if (kIsWeb ||
            note.audioPathOrUrl.startsWith('http') ||
            note.audioPathOrUrl.startsWith('blob:')) {
          await _player.play(UrlSource(note.audioPathOrUrl));
        } else {
          await _player.play(DeviceFileSource(note.audioPathOrUrl));
        }
      } else {
        if (mounted) {
          ArcToast.show(context, 'Re-record voice memo to save audio bytes',
              icon: Icons.mic_none_rounded);
        }
        return;
      }
      setState(() => _playingVoiceId = note.id);
    } catch (_) {
      if (mounted) {
        ArcToast.show(context, 'Could not play voice memo', icon: Icons.volume_off_rounded);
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
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: Container(
            margin: const EdgeInsets.all(14),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: theme.colorScheme.outline),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.lock_rounded, size: 13, color: ArcColors.violet),
                      const SizedBox(width: 6),
                      Text('PRIVATE ENTRY', style: theme.textTheme.labelMedium),
                      const Spacer(),
                      if (widget.existing != null)
                        IconButton(
                          onPressed: _delete,
                          tooltip: 'Delete',
                          icon: const Icon(Icons.delete_outline_rounded,
                              size: 19, color: ArcColors.coral),
                          visualDensity: VisualDensity.compact,
                        ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        tooltip: 'Close',
                        icon: const Icon(Icons.close_rounded, size: 19),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Borderless Title (fixed focus border!)
                  TextField(
                    controller: _titleCtrl,
                    autofocus: widget.existing == null,
                    style: theme.textTheme.titleLarge,
                    decoration: const InputDecoration(
                      hintText: 'Title',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Clean padded distraction-free body (fixed focus border!)
                  TextField(
                    controller: _bodyCtrl,
                    maxLines: 8,
                    minLines: 4,
                    style: theme.textTheme.bodyLarge?.copyWith(height: 1.55),
                    decoration: const InputDecoration(
                      hintText: 'Start writing...',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Optional Energy Tag
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final tag in EnergyTag.values)
                        InkWell(
                          onTap: () => setState(
                            () => _energyTag = _energyTag == tag ? null : tag,
                          ),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: _energyTag == tag
                                  ? ArcColors.violet.withValues(alpha: 0.16)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: _energyTag == tag
                                    ? ArcColors.violet
                                    : theme.colorScheme.outline,
                              ),
                            ),
                            child: Text(
                              switch (tag) {
                                EnergyTag.energized => '⚡ Energized',
                                EnergyTag.neutral => '😌 Neutral',
                                EnergyTag.drained => '🔋 Drained',
                              },
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        ),
                    ],
                  ),

                  // Photos strip
                  if (_photos.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 84,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _photos.length,
                        separatorBuilder: (ctx, idx) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final p = _photos[i];
                          return Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Image.memory(
                                  base64Decode(p.bytesBase64),
                                  width: 84,
                                  height: 84,
                                  cacheWidth: 240,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Positioned(
                                top: 4,
                                right: 4,
                                child: GestureDetector(
                                  onTap: () => setState(() => _photos.removeAt(i)),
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

                  // Playable Voice Notes!
                  if (_voiceNotes.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _voiceNotes.asMap().entries.map((e) {
                        final v = e.value;
                        final isPlaying = _playingVoiceId == v.id;
                        return InkWell(
                          onTap: () => _togglePlayVoice(v),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                            decoration: BoxDecoration(
                              color: ArcColors.violet.withValues(alpha: isPlaying ? 0.25 : 0.14),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: ArcColors.violet.withValues(alpha: isPlaying ? 0.7 : 0.3),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isPlaying ? Icons.stop_circle_rounded : Icons.play_circle_fill_rounded,
                                  size: 18,
                                  color: ArcColors.violet,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${v.label} • ${v.formattedDuration}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: ArcColors.violet,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                GestureDetector(
                                  onTap: () {
                                    if (isPlaying) _player.stop();
                                    setState(() => _voiceNotes.removeAt(e.key));
                                  },
                                  child: const Icon(Icons.close_rounded,
                                      size: 14, color: ArcColors.violet),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],

                  const SizedBox(height: 14),
                  const Divider(),
                  const SizedBox(height: 10),

                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: _pickPhoto,
                        icon: const Icon(Icons.photo_outlined, size: 16),
                        label: const Text('Photo', style: TextStyle(fontSize: 12.5)),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: theme.colorScheme.onSurface,
                          side: BorderSide(color: theme.colorScheme.outline),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: _toggleVoiceRecording,
                        icon: Icon(
                          _isRecording ? Icons.stop_rounded : Icons.mic_none_rounded,
                          size: 16,
                          color: _isRecording ? ArcColors.coral : null,
                        ),
                        label: Text(
                          _isRecording ? 'Stop (${_recordSeconds}s)' : 'Record',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: _isRecording ? ArcColors.coral : null,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: theme.colorScheme.onSurface,
                          side: BorderSide(
                            color: _isRecording ? ArcColors.coral : theme.colorScheme.outline,
                          ),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                        ),
                      ),
                      const Spacer(),
                      FilledButton(
                        onPressed: _save,
                        style: FilledButton.styleFrom(
                          backgroundColor: ArcColors.violet,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('Save', style: TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    ],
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
