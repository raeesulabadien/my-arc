import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// Minimal, melodic, felt-piano / warm acoustic harp synthesizer for My Arc.
/// Zero harsh synthetic pops or shrill high harmonics — gentle, soothing, low-volume
/// acoustic tones in the warm middle register (44.1 kHz, 100% offline).
class SoundService {
  static bool enabled = true;
  static bool testSilentOverride = false;
  static AudioPlayer? _player;

  // Whisper-soft single warm felt note when adding an item (A4)
  static final Uint8List _createWav = _buildAcousticChord(const [
    _AcousticNote(freq: 440.00, start: 0.000, dur: 0.19, gain: 0.24, decay: 9.5), // A4
  ]);

  // Soothing, melodic 2-note Todoist/Calm-style ascending fifth (D5 -> A5 felt harp)
  static final Uint8List _completeWav = _buildAcousticChord(const [
    _AcousticNote(freq: 587.33, start: 0.000, dur: 0.28, gain: 0.24, decay: 7.2), // D5
    _AcousticNote(freq: 880.00, start: 0.068, dur: 0.36, gain: 0.22, decay: 5.8), // A5
  ]);

  // Gentle, reassuring downward felt tone for Undo / Uncheck / Clear (E5 -> C5)
  static final Uint8List _undoWav = _buildAcousticChord(const [
    _AcousticNote(freq: 659.25, start: 0.000, dur: 0.16, gain: 0.18, decay: 10.0), // E5
    _AcousticNote(freq: 523.25, start: 0.055, dur: 0.24, gain: 0.20, decay: 8.0),  // C5
  ]);

  // Warm, peaceful 3-note acoustic arpeggio for Focus timer completion (C4 - G4 - D5)
  static final Uint8List _timerDoneWav = _buildAcousticChord(const [
    _AcousticNote(freq: 261.63, start: 0.000, dur: 1.25, gain: 0.22, decay: 2.8), // C4
    _AcousticNote(freq: 392.00, start: 0.120, dur: 1.15, gain: 0.20, decay: 3.1), // G4
    _AcousticNote(freq: 587.33, start: 0.240, dur: 1.15, gain: 0.18, decay: 3.2), // D5
  ]);

  static void _haptic(Future<void> Function() fn) {
    try {
      fn();
    } catch (_) {}
  }

  static Future<void> _playBytes(Uint8List bytes, {double volume = 0.45}) async {
    if (!enabled || testSilentOverride) return;
    try {
      final player = _player ??= AudioPlayer();
      await player.stop();
      await player.setVolume(volume);
      await player.play(BytesSource(bytes, mimeType: 'audio/wav'));
    } catch (_) {
      // Safe no-op in headless tests or muted environments
    }
  }

  static void playCreate() {
    if (testSilentOverride) return;
    _haptic(HapticFeedback.selectionClick);
    if (!enabled) return;
    _playBytes(_createWav, volume: 0.38);
  }

  static void playComplete() {
    if (testSilentOverride) return;
    _haptic(HapticFeedback.mediumImpact);
    if (!enabled) return;
    _playBytes(_completeWav, volume: 0.44);
  }

  static void playUndo() {
    if (testSilentOverride) return;
    _haptic(HapticFeedback.lightImpact);
    if (!enabled) return;
    _playBytes(_undoWav, volume: 0.36);
  }

  static void playClear() {
    if (testSilentOverride) return;
    _haptic(HapticFeedback.selectionClick);
    if (!enabled) return;
    _playBytes(_undoWav, volume: 0.38);
  }

  static void playTimerDone() {
    if (testSilentOverride) return;
    _haptic(HapticFeedback.heavyImpact);
    if (!enabled) return;
    _playBytes(_timerDoneWav, volume: 0.52);
  }

  /// Synthesizes velvety warm felt-piano / kalimba tones (pure fundamental + gentle
  /// soft 2nd harmonic that melts away immediately, smooth 16ms cosine attack, zero clicks).
  static Uint8List _buildAcousticChord(List<_AcousticNote> notes) {
    const sampleRate = 44100;
    final totalSec = notes.fold<double>(
      0.05,
      (maxEnd, n) => math.max(maxEnd, n.start + n.dur),
    );
    final totalSamples = (totalSec * sampleRate).ceil();
    final mix = Float64List(totalSamples);

    for (final n in notes) {
      final startIdx = (n.start * sampleRate).round();
      final count = (n.dur * sampleRate).round();
      final attackSamples = math.max(1, (0.016 * sampleRate).round()); // 16ms velvety felt attack
      final releaseSamples = math.max(1, (0.040 * sampleRate).round());

      for (var i = 0; i < count && (startIdx + i) < totalSamples; i++) {
        final t = i / sampleRate;
        final attack = i < attackSamples
            ? 0.5 * (1.0 - math.cos(math.pi * i / attackSamples))
            : 1.0;
        final remain = count - i;
        final release = remain < releaseSamples
            ? 0.5 * (1.0 - math.cos(math.pi * remain / releaseSamples))
            : 1.0;
        final env = attack * release * math.exp(-n.decay * t) * n.gain;

        // Warm felt timbre: pure sine + whisper-soft 2nd harmonic that fades fast
        final w = 2 * math.pi * n.freq * t;
        final warmth = 0.08 * math.sin(2.0 * w) * math.exp(-(n.decay * 2.8) * t);
        mix[startIdx + i] += (math.sin(w) + warmth) * env;
      }
    }

    final pcm = Int16List(totalSamples);
    for (var i = 0; i < totalSamples; i++) {
      final s = mix[i].clamp(-0.95, 0.95);
      pcm[i] = (s * 32767).round();
    }

    final dataSize = pcm.length * 2;
    final header = ByteData(44);
    void writeStr(int o, String s) {
      for (var i = 0; i < s.length; i++) {
        header.setUint8(o + i, s.codeUnitAt(i));
      }
    }

    writeStr(0, 'RIFF');
    header.setUint32(4, 36 + dataSize, Endian.little);
    writeStr(8, 'WAVE');
    writeStr(12, 'fmt ');
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little);
    header.setUint16(22, 1, Endian.little);
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, sampleRate * 2, Endian.little);
    header.setUint16(32, 2, Endian.little);
    header.setUint16(34, 16, Endian.little);
    writeStr(36, 'data');
    header.setUint32(40, dataSize, Endian.little);

    final out = Uint8List(44 + dataSize);
    out.setRange(0, 44, header.buffer.asUint8List());
    out.setRange(44, 44 + dataSize, pcm.buffer.asUint8List());
    return out;
  }
}

class _AcousticNote {
  final double freq;
  final double start;
  final double dur;
  final double gain;
  final double decay;

  const _AcousticNote({
    required this.freq,
    required this.start,
    required this.dur,
    required this.gain,
    required this.decay,
  });
}
