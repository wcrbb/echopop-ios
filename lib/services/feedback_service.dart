import 'dart:math';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import '../models/app_settings.dart';

/// Tactile haptic feedback + crisp offline procedural sound effects.
/// Both haptics and sound effects can be independently toggled in Settings.
class FeedbackService {
  FeedbackService._();
  static final FeedbackService instance = FeedbackService._();

  final AudioPlayer _player = AudioPlayer();
  bool _enableHaptics = true;
  bool _enableSoundEffects = true;
  bool _audioConfigured = false;

  Uint8List? _tapWav;
  Uint8List? _correctWav;
  Uint8List? _wrongWav;
  Uint8List? _completeWav;

  void updateSettings(AppSettings settings) {
    _enableHaptics = settings.enableHaptics;
    _enableSoundEffects = settings.enableSoundEffects;
  }

  Future<void> _ensureAudioReady() async {
    if (_audioConfigured) return;
    _audioConfigured = true;
    try {
      await _player.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            isSpeakerphoneOn: false,
            stayAwake: false,
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.assistanceSonification,
            audioFocus: AndroidAudioFocus.none,
          ),
        ),
      );
      await _player.setReleaseMode(ReleaseMode.stop);
    } catch (_) {
      // Ignore if platform rejects audio context
    }
  }

  Future<void> _playWav(Uint8List wav) async {
    try {
      await _ensureAudioReady();
      await _player.stop();
      await _player.play(BytesSource(wav), mode: PlayerMode.lowLatency);
    } catch (_) {
      // Never crash UI on sound playback failure
    }
  }

  void tap({bool forceHaptic = false, bool forceSound = false}) {
    if (_enableHaptics || forceHaptic) {
      HapticFeedback.lightImpact();
    }
    if (_enableSoundEffects || forceSound) {
      _tapWav ??= _buildMultiToneWav([
        const _ToneSegment(freq: 840, durationMs: 22, amplitude: 0.20),
      ]);
      _playWav(_tapWav!);
    }
  }

  void select() {
    if (_enableHaptics) {
      HapticFeedback.selectionClick();
    }
    if (_enableSoundEffects) {
      _tapWav ??= _buildMultiToneWav([
        const _ToneSegment(freq: 840, durationMs: 22, amplitude: 0.20),
      ]);
      _playWav(_tapWav!);
    }
  }

  void correct({bool forceHaptic = false, bool forceSound = false}) {
    if (_enableHaptics || forceHaptic) {
      HapticFeedback.mediumImpact();
    }
    if (_enableSoundEffects || forceSound) {
      _correctWav ??= _buildMultiToneWav([
        const _ToneSegment(freq: 1046.5, durationMs: 85, amplitude: 0.26), // C6
        const _ToneSegment(freq: 1318.5, durationMs: 150, amplitude: 0.28), // E6
      ]);
      _playWav(_correctWav!);
    }
  }

  void wrong() {
    if (_enableHaptics) {
      HapticFeedback.heavyImpact();
    }
    if (_enableSoundEffects) {
      _wrongWav ??= _buildMultiToneWav([
        const _ToneSegment(freq: 330, durationMs: 85, amplitude: 0.22),
        const _ToneSegment(freq: 245, durationMs: 130, amplitude: 0.22),
      ]);
      _playWav(_wrongWav!);
    }
  }

  void complete() {
    if (_enableHaptics) {
      HapticFeedback.mediumImpact();
    }
    if (_enableSoundEffects) {
      _completeWav ??= _buildMultiToneWav([
        const _ToneSegment(freq: 523.25, durationMs: 80, amplitude: 0.24), // C5
        const _ToneSegment(freq: 659.25, durationMs: 80, amplitude: 0.26), // E5
        const _ToneSegment(freq: 783.99, durationMs: 85, amplitude: 0.28), // G5
        const _ToneSegment(freq: 1046.5, durationMs: 180, amplitude: 0.30), // C6
      ]);
      _playWav(_completeWav!);
    }
  }

  /// Synthesizes a clean 16-bit mono PCM WAV in memory with smooth attack/decay envelopes.
  Uint8List _buildMultiToneWav(List<_ToneSegment> segments) {
    const sampleRate = 22050;
    final totalSamples = segments.fold<int>(
      0,
      (sum, s) => sum + ((sampleRate * s.durationMs) ~/ 1000),
    );
    final dataSize = totalSamples * 2;
    final byteData = ByteData(44 + dataSize);

    // RIFF header
    void writeAscii(int offset, String s) {
      for (int i = 0; i < s.length; i++) {
        byteData.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    byteData.setUint32(4, 36 + dataSize, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    byteData.setUint32(16, 16, Endian.little); // PCM chunk size
    byteData.setUint16(20, 1, Endian.little); // PCM format
    byteData.setUint16(22, 1, Endian.little); // mono
    byteData.setUint32(24, sampleRate, Endian.little);
    byteData.setUint32(28, sampleRate * 2, Endian.little); // byte rate
    byteData.setUint16(32, 2, Endian.little); // block align
    byteData.setUint16(34, 16, Endian.little); // bits per sample
    writeAscii(36, 'data');
    byteData.setUint32(40, dataSize, Endian.little);

    int cursor = 0;
    for (final seg in segments) {
      final count = (sampleRate * seg.durationMs) ~/ 1000;
      for (int i = 0; i < count; i++) {
        final t = i / sampleRate;
        final norm = i / max(1, count - 1);
        // Smooth attack (first 10%) and exponential decay envelope
        final attack = norm < 0.1 ? (norm / 0.1) : 1.0;
        final decay = pow(1.0 - norm, 1.35).toDouble();
        final env = attack * decay;
        final wave = sin(2 * pi * seg.freq * t) * 0.85 +
            sin(2 * pi * seg.freq * 2 * t) * 0.15;
        final sample = (wave * seg.amplitude * env * 32767)
            .round()
            .clamp(-32768, 32767);
        byteData.setInt16(44 + cursor * 2, sample, Endian.little);
        cursor++;
      }
    }

    return byteData.buffer.asUint8List();
  }
}

class _ToneSegment {
  final double freq;
  final int durationMs;
  final double amplitude;

  const _ToneSegment({
    required this.freq,
    required this.durationMs,
    required this.amplitude,
  });
}
