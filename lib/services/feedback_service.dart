import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import '../models/app_settings.dart';

/// V4.4 Tactile Haptics + Bundled Studio Acoustic Instrument Sound Effects:
/// - Start Recording: 🪵 轻脆木槌「嗒」 (rec_wood.wav)
/// - Stop Recording: 轻快木槌落音 (rec_end.wav)
/// - Single Pass (Alternating!): 🎹 温暖拇指琴「叮咚」 ⇄ 🎶 流利说高分「竖琴上行琶音」
/// - Error / Retry: 🪵 温和木琴双降「咚咚」 (err_wood_drop.wav)
/// - Lesson Complete: 🎉 欢快木琴四连跳 (win_bouncy_fanfare.wav)
class FeedbackService {
  FeedbackService._();
  static final FeedbackService instance = FeedbackService._();

  final AudioPlayer _player = AudioPlayer();
  bool _enableHaptics = true;
  bool _enableSoundEffects = true;
  bool _audioConfigured = false;
  int _okAltCounter = 0;

  static const List<String> _alternatingOkAssets = [
    'sounds/ok_kalimba.wav',
    'sounds/ok_lls_harp.wav',
  ];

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
        ),
      );
      await _player.setReleaseMode(ReleaseMode.stop);
      await _player.setVolume(0.95);
    } catch (_) {
      // Ignore if platform rejects audio context
    }
  }

  Future<void> _playAsset(String assetPath, {double volume = 0.92}) async {
    try {
      await _ensureAudioReady();
      await _player.stop();
      await _player.setVolume(volume);
      await _player.play(
        AssetSource(assetPath),
        mode: PlayerMode.mediaPlayer,
      );
    } catch (_) {
      // Never crash UI on sound playback failure
    }
  }

  /// Crisp warm wooden tactile click on day cards, tiles & buttons
  void tap({bool forceHaptic = false, bool forceSound = false}) {
    if (_enableHaptics || forceHaptic) {
      HapticFeedback.lightImpact();
    }
    if (_enableSoundEffects || forceSound) {
      _playAsset('sounds/rec_end.wav', volume: 0.52);
    }
  }

  void select() {
    if (_enableHaptics) {
      HapticFeedback.selectionClick();
    }
    if (_enableSoundEffects) {
      _playAsset('sounds/rec_end.wav', volume: 0.56);
    }
  }

  /// 🎙️ Start recording cue: 🪵 轻脆木槌「嗒」
  void recordStart() {
    if (_enableHaptics) {
      HapticFeedback.mediumImpact();
    }
    if (_enableSoundEffects) {
      _playAsset('sounds/rec_wood.wav', volume: 0.90);
    }
  }

  /// ⏹️ Stop recording cue: subtle wood drop
  void recordStop() {
    if (_enableHaptics) {
      HapticFeedback.lightImpact();
    }
    if (_enableSoundEffects) {
      _playAsset('sounds/rec_end.wav', volume: 0.72);
    }
  }

  /// ✅ Single pass cue: alternates between 🎹 温暖拇指琴「叮咚」 and 🎶 流利说高分「竖琴上行琶音」!
  void correct({bool forceHaptic = false, bool forceSound = false}) {
    if (_enableHaptics || forceHaptic) {
      HapticFeedback.mediumImpact();
    }
    if (_enableSoundEffects || forceSound) {
      final asset =
          _alternatingOkAssets[_okAltCounter % _alternatingOkAssets.length];
      _okAltCounter++;
      _playAsset(asset, volume: 0.95);
    }
  }

  /// ⚠️ Error / retry cue: 🪵 温和木琴双降「咚咚」
  void wrong({bool forceSound = false}) {
    if (_enableHaptics) {
      HapticFeedback.heavyImpact();
    }
    if (_enableSoundEffects || forceSound) {
      _playAsset('sounds/err_wood_drop.wav', volume: 0.92);
    }
  }

  /// 🎉 Lesson complete cue: 🎉 欢快木琴四连跳
  void complete({bool forceSound = false}) {
    if (_enableHaptics) {
      HapticFeedback.mediumImpact();
    }
    if (_enableSoundEffects || forceSound) {
      _playAsset('sounds/win_bouncy_fanfare.wav', volume: 1.0);
    }
  }
}
