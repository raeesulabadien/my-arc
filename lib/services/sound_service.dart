import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// Studio-quality 44.1 kHz crystalline marimba & soft-pop sound synthesizer for My Arc.
/// Crisp, tactile, warm, and deeply satisfying (Things 3 / Apple-style feedback) with
/// zero external audio assets and 100% offline playback.
class SoundService {
  static bool enabled = true;
  static final AudioPlayer _player = AudioPlayer();

  // Tactile soft droplet tap when adding a new task/habit (F5 -> C6 whisper)
  static final Uint8List _createWav = _synthesize(
    tones: const [
      _Note(freq: 698.46, start: 0.000, dur: 0.11, gain: 0.24, decayRate: 18.0, bright: 0.15),
      _Note(freq: 1046.50, start: 0.032, dur: 0.14, gain: 0.14, decayRate: 14.0, bright: 0.10),
    ],
    popFreq: 420,
    popGain: 0.08,
  );

  // Crisp, uplifting Things 3-style glassy pop + sparkling fifth bloom (E5 -> B5 -> E6 shimmer)
  static final Uint8List _completeWav = _synthesize(
    tones: const [
      _Note(freq: 659.25, start: 0.000, dur: 0.22, gain: 0.26, decayRate: 11.5, bright: 0.18), // E5
      _Note(freq: 987.77, start: 0.052, dur: 0.30, gain: 0.28, decayRate: 9.0, bright: 0.22),  // B5
      _Note(freq: 1318.51, start: 0.095, dur: 0.36, gain: 0.15, decayRate: 8.5, bright: 0.12), // E6 sparkle
    ],
    popFreq: 520,
    popGain: 0.12,
  );

  // Light silky breeze chime for clearing completed items (A5 -> E5)
  static final Uint8List _clearWav = _synthesize(
    tones: const [
      _Note(freq: 880.00, start: 0.000, dur: 0.15, gain: 0.18, decayRate: 14.0, bright: 0.12),
      _Note(freq: 659.25, start: 0.045, dur: 0.22, gain: 0.18, decayRate: 11.0, bright: 0.10),
    ],
  );

  // Serene resonant crystal bell chord for Focus timer completion (C5 - G5 - B5 - D6)
  static final Uint8List _timerDoneWav = _synthesize(
    tones: const [
      _Note(freq: 523.25, start: 0.000, dur: 1.10, gain: 0.22, decayRate: 3.6, bright: 0.16), // C5
      _Note(freq: 783.99, start: 0.085, dur: 1.05, gain: 0.20, decayRate: 3.8, bright: 0.18), // G5
      _Note(freq: 987.77, start: 0.170, dur: 1.00, gain: 0.16, decayRate: 4.0, bright: 0.15), // B5
      _Note(freq: 1174.66, start: 0.255, dur: 1.05, gain: 0.14, decayRate: 4.2, bright: 0.12), // D6
    ],
  );

  static Future<void> _playBytes(Uint8List bytes) async {
    if (!enabled) return;
    try {
      await _player.stop();
      await _player.setVolume(0.65);
      await _player.play(BytesSource(bytes, mimeType: 'audio/wav'));
    } catch (_) {
      // Safe no-op in headless test environments or muted systems
    }
  }

  static void _haptic(Future<void> Function() fn) {
    try {
      fn();
    } catch (_) {}
  }

  static void playCreate() {
    if (!enabled) return;
    _haptic(HapticFeedback.selectionClick);
    _playBytes(_createWav);
  }

  static void playComplete() {
    if (!enabled) return;
    _haptic(HapticFeedback.lightImpact);
    _playBytes(_completeWav);
  }

  static void playClear() {
    if (!enabled) return;
    _haptic(HapticFeedback.selectionClick);
    _playBytes(_clearWav);
  }

  static void playTimerDone() {
    if (!enabled) return;
    _haptic(HapticFeedback.mediumImpact);
    _playBytes(_timerDoneWav);
  }

  /// Synthesizes crisp 44.1 kHz 16-bit PCM WAV audio with optional tactile pitch-drop pop
  /// and glassy bell/marimba overtones.
  static Uint8List _synthesize({
    required List<_Note> tones,
    double popFreq = 0,
    double popGain = 0,
  }) {
    const sampleRate = 44100;
    final totalSec = tones.fold<double>(
      0.05,
      (maxEnd, n) => math.max(maxEnd, n.start + n.dur),
    );
    final totalSamples = (totalSec * sampleRate).ceil();
    final mix = Float64List(totalSamples);

    // Optional subtle tactile pop transient (like a crisp checkmark snap)
    if (popGain > 0 && popFreq > 0) {
      final popSamples = math.min(totalSamples, (0.022 * sampleRate).round());
      var phase = 0.0;
      for (var i = 0; i < popSamples; i++) {
        final frac = i / popSamples;
        final instFreq = popFreq * (1.0 + 1.15 * (1.0 - frac));
        phase += 2 * math.pi * instFreq / sampleRate;
        final env = math.sin(math.pi * frac) * math.exp(-5.0 * frac) * popGain;
        mix[i] += math.sin(phase) * env;
      }
    }

    for (final n in tones) {
      final startIdx = (n.start * sampleRate).round();
      final count = (n.dur * sampleRate).round();
      final attackSamples = math.max(1, (0.0055 * sampleRate).round()); // crisp 5.5ms attack

      for (var i = 0; i < count && (startIdx + i) < totalSamples; i++) {
        final t = i / sampleRate;
        final attack = i < attackSamples
            ? 0.5 * (1.0 - math.cos(math.pi * i / attackSamples))
            : 1.0;
        final env = attack * math.exp(-n.decayRate * t) * n.gain;

        // Pure crystal marimba timbre: fundamental + quick-fading octave + shimmer overtone
        final w = 2 * math.pi * n.freq * t;
        final overtoneDecay = math.exp(-(n.decayRate * 2.2) * t);
        final wave = math.sin(w) +
            n.bright * math.sin(2.0 * w) * overtoneDecay +
            (n.bright * 0.35) * math.sin(3.0 * w) * overtoneDecay * overtoneDecay;

        mix[startIdx + i] += wave * env;
      }
    }

    // Gentle soft-clipping normalizer (prevents harsh digital clipping)
    final pcm = Int16List(totalSamples);
    for (var i = 0; i < totalSamples; i++) {
      final x = mix[i];
      final soft = x / (1.0 + 0.18 * x.abs());
      pcm[i] = (soft.clamp(-0.98, 0.98) * 32767).round();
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

class _Note {
  final double freq;
  final double start;
  final double dur;
  final double gain;
  final double decayRate;
  final double bright;

  const _Note({
    required this.freq,
    required this.start,
    required this.dur,
    required this.gain,
    required this.decayRate,
    required this.bright,
  });
}
