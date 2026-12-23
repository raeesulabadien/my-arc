import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// Soothing, organic acoustic-style harmonic chime synthesizer for My Arc.
/// Uses warm pentatonic intervals, soft overtones, and velvety envelopes
/// (zero harsh 8-bit beeps, zero external audio assets, 100% offline).
class SoundService {
  static bool enabled = true;
  static final AudioPlayer _player = AudioPlayer();

  // Soft wooden marimba droplet (G4 warm tap)
  static final Uint8List _createWav = _buildWarmChord([
    _Tone(freq: 392.00, startSec: 0.0, durSec: 0.14, gain: 0.22), // G4
    _Tone(freq: 587.33, startSec: 0.02, durSec: 0.14, gain: 0.10), // D5 shimmer
  ]);

  // Peaceful Things 3-inspired pentatonic kalimba bloom (E5 -> B5)
  static final Uint8List _completeWav = _buildWarmChord([
    _Tone(freq: 523.25, startSec: 0.00, durSec: 0.26, gain: 0.18), // C5
    _Tone(freq: 659.25, startSec: 0.055, durSec: 0.30, gain: 0.22), // E5
    _Tone(freq: 783.99, startSec: 0.11, durSec: 0.34, gain: 0.15), // G5
  ]);

  // Airy soft descending breeze for clearing completed tasks (D5 -> A4)
  static final Uint8List _clearWav = _buildWarmChord([
    _Tone(freq: 587.33, startSec: 0.00, durSec: 0.16, gain: 0.14), // D5
    _Tone(freq: 440.00, startSec: 0.05, durSec: 0.22, gain: 0.15), // A4
  ]);

  // Serene singing-bowl / warm Rhodes chord bloom for Focus timer completion
  static final Uint8List _timerDoneWav = _buildWarmChord([
    _Tone(freq: 261.63, startSec: 0.00, durSec: 1.05, gain: 0.18), // C4
    _Tone(freq: 392.00, startSec: 0.09, durSec: 1.00, gain: 0.17), // G4
    _Tone(freq: 587.33, startSec: 0.18, durSec: 0.95, gain: 0.15), // D5
    _Tone(freq: 659.25, startSec: 0.27, durSec: 0.95, gain: 0.14), // E5
  ]);

  static Future<void> _playBytes(Uint8List bytes) async {
    if (!enabled) return;
    try {
      await _player.stop();
      await _player.setVolume(0.58);
      await _player.play(BytesSource(bytes, mimeType: 'audio/wav'));
    } catch (_) {
      // Safe no-op in headless test environments or when audio is muted
    }
  }

  static void playCreate() {
    if (!enabled) return;
    HapticFeedback.selectionClick();
    _playBytes(_createWav);
  }

  static void playComplete() {
    if (!enabled) return;
    HapticFeedback.lightImpact();
    _playBytes(_completeWav);
  }

  static void playClear() {
    if (!enabled) return;
    HapticFeedback.selectionClick();
    _playBytes(_clearWav);
  }

  static void playTimerDone() {
    if (!enabled) return;
    HapticFeedback.mediumImpact();
    _playBytes(_timerDoneWav);
  }

  /// Mixes overlapping warm acoustic tones with gentle 2nd/3rd harmonics and
  /// raised-cosine soft attack + smooth exponential decay into a 16-bit PCM WAV.
  static Uint8List _buildWarmChord(List<_Tone> tones) {
    const sampleRate = 24000;
    final totalSec = tones.fold<double>(
      0.0,
      (maxEnd, t) => math.max(maxEnd, t.startSec + t.durSec),
    );
    final totalSamples = (totalSec * sampleRate).ceil();
    final mix = Float64List(totalSamples);

    for (final tone in tones) {
      final startIdx = (tone.startSec * sampleRate).round();
      final count = (tone.durSec * sampleRate).round();
      final attackSamples = math.max(1, (0.018 * sampleRate).round()); // 18ms velvety attack

      for (var i = 0; i < count && (startIdx + i) < totalSamples; i++) {
        final t = i / sampleRate;
        // Raised-cosine attack eliminates any digital click
        final attack = i < attackSamples
            ? 0.5 * (1 - math.cos(math.pi * i / attackSamples))
            : 1.0;
        final decay = math.exp(-4.2 * (i / count));
        final env = attack * decay * tone.gain;

        // Warm acoustic timbre: fundamental + gentle 2nd harmonic + faint 3rd harmonic
        final w = 2 * math.pi * tone.freq * t;
        final wave = math.sin(w) +
            0.22 * math.sin(2 * w) * math.exp(-6.0 * (i / count)) +
            0.06 * math.sin(3 * w) * math.exp(-9.0 * (i / count));

        mix[startIdx + i] += wave * env;
      }
    }

    final pcm = Int16List(totalSamples);
    for (var i = 0; i < totalSamples; i++) {
      // Soft tanh-like saturation keeps output warm and prevents clipping
      final s = mix[i].clamp(-0.98, 0.98);
      pcm[i] = (s * 32767).round().clamp(-32768, 32767);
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

class _Tone {
  final double freq;
  final double startSec;
  final double durSec;
  final double gain;

  const _Tone({
    required this.freq,
    required this.startSec,
    required this.durSec,
    required this.gain,
  });
}
