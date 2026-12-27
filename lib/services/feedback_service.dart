import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import '../models/app_settings.dart';

/// V4.5 Self-Designed Bundled Audio & Tactile Feedback (100% OS-independent!):
/// - External UI Click (independent toggle): ② 现代 App 极轻点击 (ui_tick.wav) on dedicated player
/// - Start Recording: gentle crystalline iPhone-style soft "ding~" (rec_soft_ding.wav)
/// - Stop Recording: quiet light haptic only
/// - Single Pass (Alternating!): 🎹 温暖拇指琴「叮咚」 ⇄ 🎶 清亮「竖琴上行琶音」
/// - Error / Retry: 🪵 温和木琴双降「咚咚」
/// - Lesson Complete: 🎉 欢快木琴四连跳
class FeedbackService {
  FeedbackService._();
  static final FeedbackService instance = FeedbackService._();

  final AudioPlayer _sfxPlayer = AudioPlayer();
  final AudioPlayer _clickPlayer = AudioPlayer();
  final AudioPlayer _tauntPlayer = AudioPlayer();
  bool _enableExternalHaptics = true;
  bool _enableInternalHaptics = true;
  bool _enableUiClickSound = true;
  bool _enableSoundEffects = true;
  bool _audioConfigured = false;
  int _okAltCounter = 0;

  static const List<String> _alternatingOkAssets = [
    'sounds/ok_kalimba.wav',
    'sounds/ok_lls_harp.wav',
  ];

  void updateSettings(AppSettings settings) {
    _enableExternalHaptics = settings.enableHaptics;
    _enableInternalHaptics = settings.enableInternalHaptics;
    _enableUiClickSound = settings.enableUiClickSound;
    _enableSoundEffects = settings.enableSoundEffects;
  }

  Future<void> _ensureAudioReady() async {
    if (_audioConfigured) return;
    _audioConfigured = true;
    final ctx = AudioContext(
      iOS: AudioContextIOS(
        category: AVAudioSessionCategory.playback,
        options: const {
          AVAudioSessionOptions.defaultToSpeaker,
          AVAudioSessionOptions.mixWithOthers,
        },
      ),
      android: const AudioContextAndroid(
        isSpeakerphoneOn: false,
        stayAwake: false,
        contentType: AndroidContentType.sonification,
        usageType: AndroidUsageType.assistanceSonification,
        audioFocus: AndroidAudioFocus.none,
      ),
    );
    try {
      await _sfxPlayer.setAudioContext(ctx);
      await _sfxPlayer.setReleaseMode(ReleaseMode.stop);
      await _clickPlayer.setAudioContext(ctx);
      await _clickPlayer.setReleaseMode(ReleaseMode.stop);
      await _tauntPlayer.setAudioContext(ctx);
      await _tauntPlayer.setReleaseMode(ReleaseMode.stop);
    } catch (_) {}
  }

  Future<void> _playSfx(String assetPath, {double volume = 0.88}) async {
    try {
      await _ensureAudioReady();
      await _sfxPlayer.stop();
      await _sfxPlayer.setVolume(volume);
      await _sfxPlayer.play(
        AssetSource(assetPath),
        mode: PlayerMode.mediaPlayer,
      );
    } catch (_) {}
  }

  Future<void> _playClick() async {
    try {
      await _ensureAudioReady();
      await _clickPlayer.stop();
      await _clickPlayer.setVolume(0.45);
      await _clickPlayer.play(
        AssetSource('sounds/ui_tick.wav'),
        mode: PlayerMode.mediaPlayer,
      );
    } catch (_) {}
  }

  /// External UI tap: controlled by enableHaptics (external) + enableUiClickSound
  void tap({bool forceHaptic = false, bool forceSound = false}) {
    if (_enableExternalHaptics || forceHaptic) {
      HapticFeedback.lightImpact();
    }
    if (_enableUiClickSound || forceSound) {
      _playClick();
    }
  }

  /// External UI selection: controlled by enableHaptics (external) + enableUiClickSound
  void select() {
    if (_enableExternalHaptics) {
      HapticFeedback.selectionClick();
    }
    if (_enableUiClickSound) {
      _playClick();
    }
  }

  /// Internal learning haptic-only cue (card slow-read, tap word, next/skip/prev, spelling tiles)
  void innerTap({bool forceHaptic = false}) {
    if (_enableInternalHaptics || forceHaptic) {
      HapticFeedback.lightImpact();
    }
  }

  /// 🎙️ Start recording cue: gentle crystalline iPhone-style soft "ding~"
  void recordStart() {
    if (_enableInternalHaptics) {
      HapticFeedback.lightImpact();
    }
    if (_enableSoundEffects) {
      _playSfx('sounds/rec_soft_ding.wav', volume: 0.55);
    }
  }

  /// ⏹️ Stop recording cue: quiet light haptic only
  void recordStop() {
    if (_enableInternalHaptics) {
      HapticFeedback.lightImpact();
    }
  }

  /// ✅ Single pass cue: alternates between 🎹 温暖拇指琴「叮咚」 and 🎶 清亮「竖琴上行琶音」!
  void correct({bool forceHaptic = false, bool forceSound = false}) {
    if (_enableInternalHaptics || forceHaptic) {
      HapticFeedback.mediumImpact();
    }
    if (_enableSoundEffects || forceSound) {
      final asset =
          _alternatingOkAssets[_okAltCounter % _alternatingOkAssets.length];
      _okAltCounter++;
      _playSfx(asset, volume: 0.88);
    }
  }

  /// ⚠️ Error / retry cue: 🪵 温和木琴双降「咚咚」
  void wrong({bool forceSound = false}) {
    if (_enableInternalHaptics) {
      HapticFeedback.heavyImpact();
    }
    if (_enableSoundEffects || forceSound) {
      _playSfx('sounds/err_wood_drop.wav', volume: 0.84);
    }
  }

  /// 🎉 Lesson complete cue: 🎉 欢快木琴四连跳
  void complete({bool forceSound = false}) {
    if (_enableInternalHaptics) {
      HapticFeedback.mediumImpact();
    }
    if (_enableSoundEffects || forceSound) {
      _playSfx('sounds/win_bouncy_fanfare.wav', volume: 0.92);
    }
  }

  /// 🎭 Offline cartoon voice taunt / celebration MP3 (bundled in assets/sounds/taunts/)
  Future<void> playTaunt(String fileName, {bool forceSound = false}) async {
    if (!_enableSoundEffects && !forceSound) return;
    try {
      await _ensureAudioReady();
      await _tauntPlayer.stop();
      await _tauntPlayer.setVolume(1.0);
      await _tauntPlayer.play(
        AssetSource('sounds/taunts/$fileName'),
        mode: PlayerMode.mediaPlayer,
      );
    } catch (_) {}
  }

  Future<void> stopTaunt() async {
    try {
      await _tauntPlayer.stop();
    } catch (_) {}
  }
}
