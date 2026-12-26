import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:uuid/uuid.dart';

import '../models/journal_models.dart';
import '../services/audio_bytes_loader.dart'
    if (dart.library.io) '../services/audio_bytes_loader_io.dart' as audio_loader;
import '../theme/app_theme.dart';
import 'arc_toast.dart';

/// Newly engineered, rock-solid Voice Recorder & Playback widget for Notes, Tasks, and Journal.
/// Works cleanly across Android, Windows, and Fedora Linux with live timer, portable audio bytes
/// (capped safely at 10 MB for cloud sync), and reliable playback fallback.
class VoiceNotesBar extends StatefulWidget {
  final List<JournalVoiceNote> voiceNotes;
  final ValueChanged<List<JournalVoiceNote>> onChanged;
  final bool compact;

  const VoiceNotesBar({
    super.key,
    required this.voiceNotes,
    required this.onChanged,
    this.compact = false,
  });

  @override
  State<VoiceNotesBar> createState() => _VoiceNotesBarState();
}

class _VoiceNotesBarState extends State<VoiceNotesBar> {
  static const _uuid = Uuid();
  static const int _maxVoiceBytes = 10 * 1024 * 1024; // 10 MB sync cap

  AudioRecorder? _recorder;
  AudioPlayer? _player;
  StreamSubscription<void>? _completeSub;

  bool _isRecording = false;
  int _recordSeconds = 0;
  Timer? _recordTimer;
  String? _playingId;

  AudioPlayer _ensurePlayer() {
    if (_player != null) return _player!;
    final p = AudioPlayer();
    _player = p;
    _completeSub = p.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playingId = null);
    });
    return p;
  }

  AudioRecorder _ensureRecorder() => _recorder ??= AudioRecorder();

  @override
  void dispose() {
    _recordTimer?.cancel();
    _completeSub?.cancel();
    _recorder?.dispose();
    _player?.dispose();
    super.dispose();
  }

  String _fmtSecs(int secs) {
    final m = (secs ~/ 60).toString().padLeft(2, '0');
    final s = (secs % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<String> _buildRecordingPath(String ext) async {
    if (kIsWeb) return '';
    Directory dir;
    try {
      dir = await getApplicationSupportDirectory();
    } catch (_) {
      dir = await getTemporaryDirectory();
    }
    final voiceDir = Directory('${dir.path}${Platform.pathSeparator}voice_memos');
    if (!await voiceDir.exists()) {
      await voiceDir.create(recursive: true);
    }
    final ts = DateTime.now().millisecondsSinceEpoch;
    return '${voiceDir.path}${Platform.pathSeparator}arc_voice_$ts.$ext';
  }

  Future<void> _toggleRecord() async {
    if (_isRecording) {
      _recordTimer?.cancel();
      String? path;
      try {
        path = await _recorder?.stop();
      } catch (_) {}
      final duration = _recordSeconds < 1 ? 1 : _recordSeconds;
      var b64 = '';
      var mime = kIsWeb ? 'audio/webm' : 'audio/mp4';

      if (path != null && path.isNotEmpty) {
        if (path.endsWith('.wav')) mime = 'audio/wav';
        final bytes = await audio_loader.readRecordedAudioBytes(path);
        if (bytes != null && bytes.isNotEmpty && bytes.length <= _maxVoiceBytes) {
          b64 = base64Encode(bytes);
        }
      }

      if (!mounted) return;
      setState(() {
        _isRecording = false;
        _recordSeconds = 0;
      });
      final next = [
        ...widget.voiceNotes,
        JournalVoiceNote(
          id: _uuid.v4(),
          label: 'Voice ${widget.voiceNotes.length + 1}',
          durationSeconds: duration,
          audioPathOrUrl: path ?? '',
          audioBytesBase64: b64,
          mimeType: mime,
          createdAt: DateTime.now().toUtc(),
        ),
      ];
      widget.onChanged(next);
      return;
    }

    try {
      final recorder = _ensureRecorder();
      final permitted = await recorder.hasPermission();
      if (!permitted) {
        if (mounted) {
          ArcToast.show(
            context,
            'Microphone permission is required to record voice memos',
            icon: Icons.mic_off_rounded,
            accent: ArcColors.coral,
          );
        }
        return;
      }

      // AAC-LC on Android/Windows, fallback to WAV on Linux if AAC encoder is absent
      final useWav = !kIsWeb && Platform.isLinux;
      final path = await _buildRecordingPath(useWav ? 'wav' : 'm4a');
      final config = RecordConfig(
        encoder: kIsWeb
            ? AudioEncoder.opus
            : (useWav ? AudioEncoder.wav : AudioEncoder.aacLc),
        bitRate: 64000,
        sampleRate: 22050,
        numChannels: 1,
      );

      await recorder.start(config, path: path);
      if (!mounted) return;
      setState(() {
        _isRecording = true;
        _recordSeconds = 0;
      });
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _recordSeconds++);
      });
    } catch (_) {
      if (mounted) {
        ArcToast.show(
          context,
          'Microphone unavailable on this device',
          icon: Icons.mic_off_rounded,
          accent: ArcColors.coral,
        );
      }
    }
  }

  Future<void> _togglePlay(JournalVoiceNote note) async {
    if (_playingId == note.id) {
      await _player?.stop();
      if (mounted) setState(() => _playingId = null);
      return;
    }
    try {
      final player = _ensurePlayer();
      await player.stop();
      await player.setVolume(1.0);
      if (note.audioBytesBase64.isNotEmpty) {
        final bytes = base64Decode(note.audioBytesBase64);
        await player.play(BytesSource(bytes, mimeType: note.mimeType));
      } else if (note.audioPathOrUrl.isNotEmpty) {
        if (kIsWeb ||
            note.audioPathOrUrl.startsWith('http') ||
            note.audioPathOrUrl.startsWith('blob:')) {
          await player.play(UrlSource(note.audioPathOrUrl));
        } else {
          await player.play(DeviceFileSource(note.audioPathOrUrl));
        }
      } else {
        if (mounted) {
          ArcToast.show(context, 'Audio data unavailable', icon: Icons.volume_off_rounded);
        }
        return;
      }
      if (mounted) setState(() => _playingId = note.id);
    } catch (_) {
      if (mounted) {
        ArcToast.show(context, 'Could not play voice memo', icon: Icons.volume_off_rounded);
      }
    }
  }

  void _removeNote(String id) {
    if (_playingId == id) {
      _player?.stop();
      _playingId = null;
    }
    widget.onChanged(widget.voiceNotes.where((v) => v.id != id).toList());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            InkWell(
              onTap: _toggleRecord,
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: EdgeInsets.symmetric(
                  horizontal: widget.compact ? 10 : 12,
                  vertical: widget.compact ? 6 : 8,
                ),
                decoration: BoxDecoration(
                  color: _isRecording
                      ? ArcColors.coral.withValues(alpha: 0.16)
                      : theme.colorScheme.onSurface.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _isRecording
                        ? ArcColors.coral
                        : theme.colorScheme.outline,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _isRecording ? Icons.stop_circle_rounded : Icons.mic_none_rounded,
                      size: 16,
                      color: _isRecording ? ArcColors.coral : ArcColors.brandSky,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _isRecording ? 'Stop · ${_fmtSecs(_recordSeconds)}' : 'Voice Memo',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _isRecording
                            ? ArcColors.coral
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            for (final note in widget.voiceNotes)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: ArcColors.violet.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: ArcColors.violet.withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: () => _togglePlay(note),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _playingId == note.id
                                ? Icons.stop_rounded
                                : Icons.play_arrow_rounded,
                            size: 17,
                            color: ArcColors.violet,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${note.label} (${_fmtSecs(note.durationSeconds)})',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: ArcColors.violet,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () => _removeNote(note.id),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 14,
                        color: ArcColors.violet,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}
