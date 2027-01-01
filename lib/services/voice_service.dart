import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;
import '../models/app_settings.dart';
import '../models/course_models.dart';

class WordMatch {
  final String word;
  final bool matched;
  const WordMatch(this.word, this.matched);
}

class PronunciationResult {
  final int scorePercent;
  final String recognizedText;
  final List<WordMatch> wordMatches;
  final String? audioPath;

  const PronunciationResult({
    required this.scorePercent,
    required this.recognizedText,
    required this.wordMatches,
    this.audioPath,
  });
}

/// V3.4 Studio-Grade Voice & Tablet Microphone Engine:
/// 1) Tablet Far-Field Mic Pipeline:
///    - Android dedicated `voiceRecognition` audio source (no consonant-eating call noise gate)
///    - Lossless 16kHz 16-bit mono WAV recording + 240ms tail buffer so endings are never clipped
///    - Software PCM Peak Normalizer (auto-boosts quiet tablet desk recordings up to 7.5x cleanly)
///    - 300ms leading & trailing digital silence padding (eliminates Whisper edge word drops)
/// 2) Whisper Context Guidance + Dead-Silence Guard (no phantom hallucinations on silence)
/// 3) Phonetic Skeleton & Accent-Tolerant Scoring (evaluates spoken sound similarity, not strict spelling!)
/// Background Worker Isolate for Kokoro-82M neural TTS synthesis & WAV writing.
/// Keeps iOS/Android Main UI Thread 100% free (zero frame drops during dialogue card flips!).
void _kokoroWorkerEntry(SendPort mainPort) {
  final workerRx = ReceivePort();
  mainPort.send(workerRx.sendPort);

  sherpa.OfflineTts? tts;

  void writeWavFile(String outPath, Float32List samples, int sampleRate) {
    double maxAbs = 0.0;
    for (int i = 0; i < samples.length; i++) {
      final a = samples[i].abs();
      if (a > maxAbs) maxAbs = a;
    }
    // Warm, natural peak normalization (-2.2 dBFS so voice sounds soft & pleasant, never harsh!)
    final gain = maxAbs > 0.02 ? (0.78 / maxAbs).clamp(0.55, 2.4) : 1.0;

    final dataBytes = samples.length * 2;
    final bd = ByteData(44 + dataBytes);
    void writeAscii(int pos, String s) {
      for (int i = 0; i < s.length; i++) {
        bd.setUint8(pos + i, s.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    bd.setUint32(4, 36 + dataBytes, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    bd.setUint32(16, 16, Endian.little);
    bd.setUint16(20, 1, Endian.little);
    bd.setUint16(22, 1, Endian.little);
    bd.setUint32(24, sampleRate, Endian.little);
    bd.setUint32(28, sampleRate * 2, Endian.little);
    bd.setUint16(32, 2, Endian.little);
    bd.setUint16(34, 16, Endian.little);
    writeAscii(36, 'data');
    bd.setUint32(40, dataBytes, Endian.little);

    for (int i = 0; i < samples.length; i++) {
      final v = (samples[i] * gain * 32767.0).round().clamp(-32767, 32767);
      bd.setInt16(44 + i * 2, v, Endian.little);
    }

    final tmpFile = File('$outPath.tmp');
    tmpFile.writeAsBytesSync(bd.buffer.asUint8List(), flush: true);
    tmpFile.renameSync(outPath);
  }

  workerRx.listen((dynamic rawMsg) {
    if (rawMsg is! Map) return;
    final cmd = rawMsg['cmd'];
    final id = rawMsg['id'] as int? ?? 0;

    if (cmd == 'init') {
      try {
        sherpa.initBindings();
        final cfg = sherpa.OfflineTtsConfig(
          model: sherpa.OfflineTtsModelConfig(
            kokoro: sherpa.OfflineTtsKokoroModelConfig(
              model: rawMsg['onnxPath'] as String,
              voices: rawMsg['voicesPath'] as String,
              tokens: rawMsg['tokensPath'] as String,
              dataDir: rawMsg['espeakDir'] as String,
            ),
            numThreads: 2,
            debug: false,
          ),
        );
        tts = sherpa.OfflineTts(cfg);
        mainPort.send({'id': id, 'ok': true});
      } catch (e) {
        tts = null;
        mainPort.send({'id': id, 'ok': false, 'error': '$e'});
      }
      return;
    }

    if (cmd == 'synth') {
      final outPath = rawMsg['outPath'] as String;
      try {
        final existing = File(outPath);
        if (existing.existsSync() && existing.lengthSync() >= 200) {
          mainPort.send({'id': id, 'ok': true, 'path': outPath});
          return;
        }
        if (tts == null) {
          mainPort.send({'id': id, 'ok': false});
          return;
        }
        final generated = tts!.generate(
          text: rawMsg['text'] as String,
          sid: rawMsg['sid'] as int,
          speed: (rawMsg['speed'] as num).toDouble(),
        );
        if (generated.samples.isNotEmpty) {
          final formant = (rawMsg['formantRatio'] as num).toDouble();
          final effectiveSr = (generated.sampleRate * formant).round();
          writeWavFile(outPath, generated.samples, effectiveSr);
          mainPort.send({'id': id, 'ok': true, 'path': outPath});
        } else {
          mainPort.send({'id': id, 'ok': false});
        }
      } catch (_) {
        mainPort.send({'id': id, 'ok': false});
      }
    }
  });
}

/// Background Worker Isolate for local offline Sherpa-ONNX Whisper-tiny.en ASR (~0.3s latency!).
void _asrWorkerEntry(SendPort mainPort) {
  final workerRx = ReceivePort();
  mainPort.send(workerRx.sendPort);

  sherpa.OfflineRecognizer? recognizer;

  workerRx.listen((dynamic rawMsg) {
    if (rawMsg is! Map) return;
    final cmd = rawMsg['cmd'];
    final id = rawMsg['id'] as int? ?? 0;

    if (cmd == 'init') {
      try {
        sherpa.initBindings();
        final cfg = sherpa.OfflineRecognizerConfig(
          model: sherpa.OfflineModelConfig(
            whisper: sherpa.OfflineWhisperModelConfig(
              encoder: rawMsg['encoderPath'] as String,
              decoder: rawMsg['decoderPath'] as String,
              language: 'en',
              task: 'transcribe',
            ),
            tokens: rawMsg['tokensPath'] as String,
            modelType: 'whisper',
            numThreads: 2,
            debug: false,
          ),
        );
        recognizer = sherpa.OfflineRecognizer(cfg);
        mainPort.send({'id': id, 'ok': true});
      } catch (e) {
        recognizer = null;
        mainPort.send({'id': id, 'ok': false, 'error': '$e'});
      }
      return;
    }

    if (cmd == 'decode') {
      try {
        if (recognizer == null) {
          mainPort.send({'id': id, 'ok': false, 'error': 'not_ready'});
          return;
        }
        final wavPath = rawMsg['wavPath'] as String;
        final wave = sherpa.readWave(wavPath);
        if (wave.samples.isEmpty) {
          mainPort.send({'id': id, 'ok': true, 'text': ''});
          return;
        }
        final stream = recognizer!.createStream();
        stream.acceptWaveform(
          samples: wave.samples,
          sampleRate: wave.sampleRate,
        );
        recognizer!.decode(stream);
        final text = recognizer!.getResult(stream).text.trim();
        stream.free();
        mainPort.send({'id': id, 'ok': true, 'text': text});
      } catch (e) {
        mainPort.send({'id': id, 'ok': false, 'error': '$e'});
      }
    }
  });
}

class VoiceService {
  final FlutterTts _tts = FlutterTts();
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();

  bool _ttsReady = false;
  bool _isRecording = false;
  String? _currentRecordPath;
  AppSettings _latestSettings = const AppSettings();
  Map<String, String>? _cachedMaleVoice;
  Map<String, String>? _cachedFemaleVoice;

  // Kokoro-82M Multi-Speaker Neural Human TTS Engine (11 studio voices, 100% free & offline!)
  static const String kokoroPackUrl =
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/kokoro-int8-en-v0_19.tar.bz2';
  Isolate? _kokoroIsolate;
  ReceivePort? _kokoroMainRx;
  SendPort? _kokoroWorkerPort;
  final Map<int, Completer<Map<String, dynamic>>> _kokoroPending = {};
  final Map<String, Future<String?>> _kokoroInflight = {};
  int _kokoroSeq = 0;
  int _speakTicket = 0;
  String? _synthesizingSpeakKey;
  bool _kokoroInstalled = false;
  bool _downloadingKokoro = false;

  bool get isKokoroReady => _kokoroWorkerPort != null && _kokoroInstalled;
  bool get isDownloadingKokoro => _downloadingKokoro;

  // V6.2 Local Offline Sherpa-ONNX Whisper-tiny.en ASR (~0.3s instant scoring, 100% free & offline!)
  static const List<String> localAsrPackUrls = [
    'https://ghfast.top/https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-whisper-tiny.en.tar.bz2',
    'https://gh-proxy.com/https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-whisper-tiny.en.tar.bz2',
    'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-whisper-tiny.en.tar.bz2',
  ];
  Isolate? _asrIsolate;
  ReceivePort? _asrMainRx;
  SendPort? _asrWorkerPort;
  final Map<int, Completer<Map<String, dynamic>>> _asrPending = {};
  int _asrSeq = 0;
  bool _localAsrInstalled = false;
  bool _downloadingLocalAsr = false;

  bool get isLocalAsrReady => _asrWorkerPort != null && _localAsrInstalled;
  bool get isDownloadingLocalAsr => _downloadingLocalAsr;

  // Diagnostics exposed for Settings -> Tablet Mic Self-Test
  int lastRawPeakPercent = 0;
  int lastBoostedPeakPercent = 0;
  double lastAppliedGain = 1.0;

  bool get isRecording => _isRecording;

  /// Short isolated function words that Whisper often treats as filler ("uh"/"um") when spoken alone.
  /// Taught in Step 1 & Step 3 and spoken naturally inside full sentences in Step 6!
  static const Set<String> _tinyIsolatedFunctionWords = {
    'a',
    'an',
    'the',
    'to',
    'of',
    'in',
    'on',
    'at',
    'am',
    'is',
    'it',
    'or',
    'as',
    'by',
  };

  static bool isTinyFunctionWord(String raw) {
    final clean = raw.trim().toLowerCase().replaceAll(RegExp(r"[^a-z']"), '');
    return _tinyIsolatedFunctionWords.contains(clean);
  }

  void updateSettings(AppSettings settings) {
    _latestSettings = settings;
  }

  /// Restores iOS AVAudioSession back to full-volume bottom loudspeaker
  /// (fixes iOS routing audio to the tiny earpiece after microphone recording!).
  Future<void> _restoreLoudspeakerRoute() async {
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
            contentType: AndroidContentType.speech,
            usageType: AndroidUsageType.media,
            audioFocus: AndroidAudioFocus.gainTransientMayDuck,
          ),
        ),
      );
    } catch (_) {}
    try {
      await _tts.setIosAudioCategory(
        IosTextToSpeechAudioCategory.playback,
        [
          IosTextToSpeechAudioCategoryOptions.allowBluetooth,
          IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
          IosTextToSpeechAudioCategoryOptions.defaultToSpeaker,
        ],
        IosTextToSpeechAudioMode.voicePrompt,
      );
    } catch (_) {}
  }

  Future<void> init() async {
    if (!_ttsReady) {
      await _tts.setLanguage('en-US');
      await _tts.setPitch(1.0);
      await _tts.setVolume(1.0);
      await _tts.setSpeechRate(0.46);
      await _restoreLoudspeakerRoute();
      await _discoverNativeVoices();
      await _tryInitInstalledKokoro();
      await _tryInitInstalledLocalAsr();
      _ttsReady = true;
    }
  }

  Future<Directory> _kokoroRootDir() async {
    final doc = await getApplicationSupportDirectory();
    return Directory('${doc.path}/kokoro_neural_v1');
  }

  Future<bool> _tryInitInstalledKokoro() async {
    if (_kokoroWorkerPort != null && _kokoroInstalled) return true;
    try {
      final root = await _kokoroRootDir();
      if (!root.existsSync()) return false;

      String? onnxPath;
      String? voicesPath;
      String? tokensPath;
      String? espeakDir;

      for (final entity in root.listSync(recursive: true)) {
        final p = entity.path.replaceAll('\\', '/');
        final name = p.split('/').last;
        if (entity is File) {
          if (name.endsWith('.onnx')) onnxPath = entity.path;
          if (name == 'voices.bin') voicesPath = entity.path;
          if (name == 'tokens.txt') tokensPath = entity.path;
        } else if (entity is Directory && name == 'espeak-ng-data') {
          espeakDir = entity.path;
        }
      }

      if (onnxPath == null ||
          voicesPath == null ||
          tokensPath == null ||
          espeakDir == null) {
        return false;
      }

      final rx = ReceivePort();
      final readyPort = Completer<SendPort>();
      rx.listen((dynamic msg) {
        if (msg is SendPort) {
          if (!readyPort.isCompleted) readyPort.complete(msg);
          return;
        }
        if (msg is Map) {
          final id = msg['id'] as int? ?? 0;
          final c = _kokoroPending.remove(id);
          if (c != null && !c.isCompleted) {
            c.complete(Map<String, dynamic>.from(msg));
          }
        }
      });

      _kokoroMainRx?.close();
      _kokoroIsolate?.kill(priority: Isolate.immediate);
      _kokoroMainRx = rx;
      _kokoroIsolate = await Isolate.spawn(_kokoroWorkerEntry, rx.sendPort);
      final workerPort =
          await readyPort.future.timeout(const Duration(seconds: 10));

      final initId = ++_kokoroSeq;
      final initDone = Completer<Map<String, dynamic>>();
      _kokoroPending[initId] = initDone;
      workerPort.send({
        'cmd': 'init',
        'id': initId,
        'onnxPath': onnxPath,
        'voicesPath': voicesPath,
        'tokensPath': tokensPath,
        'espeakDir': espeakDir,
      });

      final resp = await initDone.future.timeout(const Duration(seconds: 25));
      if (resp['ok'] == true) {
        _kokoroWorkerPort = workerPort;
        _kokoroInstalled = true;
        return true;
      }
      _kokoroWorkerPort = null;
      _kokoroInstalled = false;
      return false;
    } catch (_) {
      _kokoroWorkerPort = null;
      _kokoroInstalled = false;
      return false;
    }
  }

  /// Synthesizes (or retrieves cached) Kokoro WAV completely off the UI thread.
  Future<String?> _ensureKokoroWavPath(
    String clean, {
    required bool slow,
    required AiTutorProfile activeTutor,
    int? overrideSid,
  }) async {
    final port = _kokoroWorkerPort;
    if (port == null) return null;

    final doc = await getApplicationSupportDirectory();
    final cacheDir = Directory('${doc.path}/kokoro_audio_cache');
    if (!cacheDir.existsSync()) cacheDir.createSync(recursive: true);

    final int effectiveSid = overrideSid ??
        (_latestSettings.preferredKokoroSid >= 0 &&
                _latestSettings.preferredKokoroSid <= 10
            ? _latestSettings.preferredKokoroSid
            : activeTutor.kokoroSid);
    final double effectiveFormant = (overrideSid != null ||
            (_latestSettings.preferredKokoroSid >= 0 &&
                _latestSettings.preferredKokoroSid <= 10))
        ? 1.0
        : activeTutor.voiceFormantRatio;
    final double effectiveRateMul = (overrideSid != null ||
            (_latestSettings.preferredKokoroSid >= 0 &&
                _latestSettings.preferredKokoroSid <= 10))
        ? 1.0
        : activeTutor.rateMultiplier;

    final cacheKey =
        'v2_sid${effectiveSid}_f${effectiveFormant.toStringAsFixed(2)}_${slow ? "slow2" : "norm"}_${clean.toLowerCase()}';
    final hash = sha256.convert(utf8.encode(cacheKey)).toString();
    final outPath = '${cacheDir.path}/$hash.wav';
    final wavFile = File(outPath);
    if (wavFile.existsSync() && wavFile.lengthSync() >= 200) {
      return outPath;
    }

    final inflight = _kokoroInflight[outPath];
    if (inflight != null) return inflight;

    final baseSpeed = slow ? 0.58 : 0.94;
    final genSpeed =
        ((baseSpeed * effectiveRateMul) / effectiveFormant).clamp(0.48, 1.25);

    final fut = () async {
      try {
        final id = ++_kokoroSeq;
        final c = Completer<Map<String, dynamic>>();
        _kokoroPending[id] = c;
        port.send({
          'cmd': 'synth',
          'id': id,
          'text': clean,
          'sid': effectiveSid,
          'speed': genSpeed,
          'formantRatio': effectiveFormant,
          'outPath': outPath,
        });
        final resp = await c.future.timeout(const Duration(seconds: 15));
        if (resp['ok'] == true) return resp['path'] as String?;
        return null;
      } catch (_) {
        return null;
      } finally {
        _kokoroInflight.remove(outPath);
      }
    }();

    _kokoroInflight[outPath] = fut;
    return fut;
  }

  /// Silently pre-synthesizes the next card's sentence in the background worker Isolate
  /// so flipping to the next dialogue card plays instantaneously with zero lag!
  Future<void> prewarm(
    String text, {
    bool slow = false,
    AiTutorProfile? tutor,
  }) async {
    final clean = text.trim();
    if (clean.isEmpty || _kokoroWorkerPort == null) return;
    final activeTutor =
        tutor ?? AiTutorProfile.byId(_latestSettings.activeTutorId);
    await _ensureKokoroWavPath(clean, slow: slow, activeTutor: activeTutor);
  }

  /// One-tap download & background decompression of Kokoro-82M 11-Speaker Neural Human Voice Pack (~98MB).
  /// Downloaded once, permanently stored offline, 100% free & unlimited!
  Future<void> downloadAndInstallKokoroVoicePack({
    required void Function(double progress, String statusText) onProgress,
  }) async {
    if (_downloadingKokoro) return;
    _downloadingKokoro = true;
    try {
      final root = await _kokoroRootDir();
      if (!root.existsSync()) root.createSync(recursive: true);
      final archiveFile = File('${root.path}/kokoro.tar.bz2');

      onProgress(0.02, '正在连接高速语音源（Kokoro 多角色真人语音包）...');
      final client = http.Client();
      try {
        final req = http.Request('GET', Uri.parse(kokoroPackUrl));
        final resp =
            await client.send(req).timeout(const Duration(seconds: 30));
        if (resp.statusCode < 200 || resp.statusCode >= 300) {
          throw Exception('下载失败 (HTTP ${resp.statusCode})');
        }

        final total = resp.contentLength ?? 103248205;
        int received = 0;
        final sink = archiveFile.openWrite();
        await for (final chunk in resp.stream) {
          sink.add(chunk);
          received += chunk.length;
          final pct = (received / total).clamp(0.0, 1.0);
          final mb = (received / (1024 * 1024)).toStringAsFixed(1);
          final totalMb = (total / (1024 * 1024)).toStringAsFixed(1);
          onProgress(
            pct * 0.82,
            '正在下载真人多角色语音包：$mb / $totalMb MB (${(pct * 100).round()}%)',
          );
        }
        await sink.flush();
        await sink.close();
      } finally {
        client.close();
      }

      onProgress(0.86, '下载完成，正在后台解压 11 位真人音色引擎...');
      final targetDirPath = root.path;
      final archivePath = archiveFile.path;

      await Isolate.run(() {
        final compressed = File(archivePath).readAsBytesSync();
        final tarBytes = BZip2Decoder().decodeBytes(compressed);
        final archive = TarDecoder().decodeBytes(tarBytes);
        for (final f in archive) {
          final outPath = '$targetDirPath/${f.name}';
          if (f.isFile) {
            final outFile = File(outPath);
            outFile.parent.createSync(recursive: true);
            outFile.writeAsBytesSync(f.content as List<int>, flush: true);
          } else {
            Directory(outPath).createSync(recursive: true);
          }
        }
      });

      if (archiveFile.existsSync()) {
        await archiveFile.delete();
      }

      onProgress(0.96, '正在激活多角色真人神经网络声学引擎...');
      final ok = await _tryInitInstalledKokoro();
      if (!ok) {
        throw Exception('语音包解压后未能完成初始化，请重试');
      }
      onProgress(1.0, '✅ 真人多角色语音引擎已就绪！');
    } finally {
      _downloadingKokoro = false;
    }
  }

  Future<void> _discoverNativeVoices() async {
    try {
      final raw = await _tts.getVoices;
      if (raw is! List) return;
      for (final item in raw) {
        if (item is! Map) continue;
        final locale = (item['locale'] ?? '').toString().toLowerCase();
        final name = (item['name'] ?? '').toString();
        final gender = (item['gender'] ?? '').toString().toLowerCase();
        if (!locale.startsWith('en-us') && !locale.startsWith('en_us')) continue;
        final lowerName = name.toLowerCase();
        final map = {'name': name, 'locale': item['locale'].toString()};
        if (_cachedMaleVoice == null &&
            (gender == 'male' ||
                lowerName.contains('male') ||
                lowerName.contains('aaron') ||
                lowerName.contains('alex') ||
                lowerName.contains('fred') ||
                lowerName.contains('nicky') == false &&
                    (lowerName.contains('iom') ||
                        lowerName.contains('en-us-x-iom') ||
                        lowerName.contains('en-us-x-tpd') ||
                        lowerName.contains('reed') ||
                        lowerName.contains('evan')))) {
          _cachedMaleVoice = map;
        } else if (_cachedFemaleVoice == null &&
            (gender == 'female' ||
                lowerName.contains('samantha') ||
                lowerName.contains('ava') ||
                lowerName.contains('allison') ||
                lowerName.contains('sfg') ||
                lowerName.contains('iob') ||
                lowerName.contains('tpf'))) {
          _cachedFemaleVoice = map;
        }
      }
    } catch (_) {}
  }

  Future<void> speak(
    String text, {
    bool slow = false,
    AiTutorProfile? tutor,
    int? overrideKokoroSid,
  }) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    final activeTutor =
        tutor ?? AiTutorProfile.byId(_latestSettings.activeTutorId);
    final reqKey =
        '${overrideKokoroSid ?? _latestSettings.preferredKokoroSid}_${activeTutor.id}_${slow ? "slow2" : "norm"}_${clean.toLowerCase()}';

    // If this exact (voice, slow, text) is already synthesizing in background,
    // don't cancel it on impatient double-tap — let it finish and play right away!
    if (_synthesizingSpeakKey == reqKey) return;

    final ticket = ++_speakTicket;

    await init();
    if (ticket != _speakTicket) return;
    await _restoreLoudspeakerRoute();
    await _player.stop();
    await _tts.stop();

    // 1. Primary: Local Kokoro-82M 11-Speaker Neural Human Voice (100% offline, off-UI-thread Isolate!)
    if (_kokoroWorkerPort != null) {
      _synthesizingSpeakKey = reqKey;
      try {
        final wavPath = await _ensureKokoroWavPath(
          clean,
          slow: slow,
          activeTutor: activeTutor,
          overrideSid: overrideKokoroSid,
        );
        if (ticket != _speakTicket) return;
        if (wavPath != null) {
          await _player.setVolume(1.0);
          await _player.setPlaybackRate(1.0);
          await _player.play(DeviceFileSource(wavPath));
          return;
        }
      } catch (_) {
      } finally {
        if (_synthesizingSpeakKey == reqKey) {
          _synthesizingSpeakKey = null;
        }
      }
    }

    if (_latestSettings.ttsMode == 'youdao_us' && tutor == null) {
      try {
        final cacheFile = await _getOrFetchYoudaoUsAudio(clean);
        if (cacheFile != null && cacheFile.existsSync()) {
          await _player.setVolume(1.0);
          await _player.setPlaybackRate(slow ? 0.65 : 1.0);
          await _player.play(DeviceFileSource(cacheFile.path));
          return;
        }
      } catch (_) {}
    }

    await _tts.setLanguage('en-US');
    try {
      final targetVoice =
          activeTutor.prefersMaleVoice ? _cachedMaleVoice : _cachedFemaleVoice;
      if (targetVoice != null) {
        await _tts.setVoice(targetVoice);
      }
    } catch (_) {}
    await _tts.setVolume(1.0);
    await _tts.setPitch(activeTutor.pitch);
    final baseRate = slow ? 0.26 : 0.48;
    await _tts.setSpeechRate((baseRate * activeTutor.rateMultiplier).clamp(0.20, 0.62));
    await _tts.speak(clean);
  }

  /// V6.2 Offline Local Chinese Meaning Reader:
  /// Strips ALL English part-of-speech prefixes (pron., excl., n., v., adj., adv., prep., etc.)
  /// and stray ASCII letters so Chinese TTS ONLY speaks pure Chinese!
  Future<void> speakChinese(String cnText) async {
    final clean = cnText
        .replaceAll(RegExp(r'\([^)]*\)|（[^）]*）'), '')
        .replaceAll(RegExp(r'\b[a-zA-Z]+\.\s*'), '')
        .replaceAll(RegExp(r'[a-zA-Z0-9\.\-_~]+'), '')
        .split(RegExp(r'[；;、/，,]'))
        .map((s) => s.trim())
        .firstWhere((s) => s.isNotEmpty, orElse: () => '');
    if (clean.isEmpty) return;
    try {
      await init();
      await _tts.stop();
      await _tts.setLanguage('zh-CN');
      await _tts.setVolume(0.95);
      await _tts.setPitch(1.0);
      await _tts.setSpeechRate(0.50);
      await _tts.speak(clean);
    } catch (_) {}
  }

  /// V6.2 Local Bilingual Word Playback:
  /// Plays English word via offline Kokoro-82M, waits cleanly for completion,
  /// then seamlessly speaks pure Chinese meaning when [enableBilingualWordAudio] is enabled.
  Future<void> speakWordBilingual(
    String enWord,
    String cnMeaning, {
    bool slow = false,
  }) async {
    final ticketBefore = _speakTicket + 1;
    final completionFuture = _player.onPlayerComplete.first;
    await speak(enWord, slow: slow);
    if (!_latestSettings.enableBilingualWordAudio || cnMeaning.trim().isEmpty) {
      return;
    }
    try {
      await completionFuture.timeout(const Duration(milliseconds: 2200));
    } catch (_) {
      await Future.delayed(const Duration(milliseconds: 700));
    }
    if (_speakTicket != ticketBefore) return;
    await Future.delayed(const Duration(milliseconds: 140));
    if (_speakTicket != ticketBefore) return;
    await speakChinese(cnMeaning);
  }

  Future<File?> _getOrFetchYoudaoUsAudio(String text) async {
    final cacheDir = await getApplicationSupportDirectory();
    final ttsDir = Directory('${cacheDir.path}/tts_cache_us_v2');
    if (!ttsDir.existsSync()) ttsDir.createSync(recursive: true);

    final hash = sha256.convert(utf8.encode(text.toLowerCase())).toString();
    final mp3File = File('${ttsDir.path}/$hash.mp3');
    if (mp3File.existsSync() && mp3File.lengthSync() > 1000) {
      return mp3File;
    }

    final wordCount =
        text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    if (wordCount <= 4) {
      try {
        final safeText =
            Uri.encodeComponent(text.replaceAll(RegExp(r'[?!,.]'), ''));
        final resp = await http
            .get(Uri.parse(
                'https://dict.youdao.com/dictvoice?audio=$safeText&type=2'))
            .timeout(const Duration(seconds: 5));
        if (resp.statusCode == 200 &&
            resp.bodyBytes.length > 1000 &&
            (resp.headers['content-type']?.contains('audio') ?? false)) {
          await mp3File.writeAsBytes(resp.bodyBytes, flush: true);
          return mp3File;
        }
      } catch (_) {}
    }

    return null;
  }

  Future<void> stopSpeaking() async {
    await _tts.stop();
    await _player.stop();
  }

  // ---- Lossless 16kHz WAV Recording + Auto Human-Voice Amplifier + 300ms Silence Padding ----

  Future<bool> startRecording({String tag = 'clip'}) async {
    await stopSpeaking();
    final hasPerm = await _recorder.hasPermission();
    if (!hasPerm) return false;

    final dir = await getTemporaryDirectory();
    final safeTag = tag.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '_');
    final path =
        '${dir.path}/rec_${safeTag}_${DateTime.now().millisecondsSinceEpoch}.wav';

    try {
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 16000,
          numChannels: 1,
          autoGain: true,
          noiseSuppress: false,
          echoCancel: false,
          androidConfig: AndroidRecordConfig(
            audioSource: AndroidAudioSource.voiceRecognition,
          ),
        ),
        path: path,
      );
    } catch (_) {
      // Safe fallback if a device HAL rejects voiceRecognition source
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 16000,
          numChannels: 1,
          autoGain: true,
        ),
        path: path,
      );
    }

    _isRecording = true;
    _currentRecordPath = path;
    return true;
  }

  Future<String?> stopRecording({int tailDelayMs = 240}) async {
    if (!_isRecording) return null;
    if (tailDelayMs > 0) {
      await Future.delayed(Duration(milliseconds: tailDelayMs));
    }
    final path = await _recorder.stop();
    _isRecording = false;
    // Immediately restore iOS loudspeaker audio session after mic stops!
    await _restoreLoudspeakerRoute();
    final finalPath = path ?? _currentRecordPath;
    if (finalPath != null) {
      await _enhanceWavInPlace(finalPath);
    }
    return finalPath;
  }

  /// Parses recorded 16-bit mono WAV, amplifies quiet far-field tablet voice up to -1.5 dBFS (max 7.5x),
  /// and pads 300ms clean silence at both ends so Whisper never drops leading/trailing phonemes.
  Future<void> _enhanceWavInPlace(String path) async {
    try {
      final file = File(path);
      if (!file.existsSync()) return;
      final bytes = await file.readAsBytes();
      if (bytes.length < 60) return;

      // Verify RIFF..WAVE header
      if (String.fromCharCodes(bytes.sublist(0, 4)) != 'RIFF' ||
          String.fromCharCodes(bytes.sublist(8, 12)) != 'WAVE') {
        return;
      }

      final bd = ByteData.sublistView(bytes);
      int sampleRate = 16000;
      int channels = 1;
      int bitsPerSample = 16;
      int dataOffset = -1;
      int dataSize = 0;

      int offset = 12;
      while (offset + 8 <= bytes.length) {
        final chunkId = String.fromCharCodes(bytes.sublist(offset, offset + 4));
        final chunkLen = bd.getUint32(offset + 4, Endian.little);
        if (chunkId == 'fmt ' && offset + 8 + chunkLen <= bytes.length) {
          channels = bd.getUint16(offset + 10, Endian.little);
          sampleRate = bd.getUint32(offset + 12, Endian.little);
          bitsPerSample = bd.getUint16(offset + 22, Endian.little);
        } else if (chunkId == 'data') {
          dataOffset = offset + 8;
          dataSize = min(chunkLen, bytes.length - dataOffset);
          break;
        }
        offset += 8 + chunkLen + (chunkLen.isOdd ? 1 : 0);
      }

      if (dataOffset < 0 || dataSize <= 0 || bitsPerSample != 16) return;

      final sampleCount = dataSize ~/ 2;
      int maxAbs = 0;
      for (int i = 0; i < sampleCount; i++) {
        final s = bd.getInt16(dataOffset + i * 2, Endian.little).abs();
        if (s > maxAbs) maxAbs = s;
      }

      lastRawPeakPercent = ((maxAbs / 32767.0) * 100).round().clamp(0, 100);

      // Compute clean digital gain boost (only boost if real speech energy > ~1.8% floor)
      double gain = 1.0;
      if (maxAbs >= 580 && maxAbs < 27500) {
        gain = (27500.0 / maxAbs).clamp(1.0, 7.5);
      }
      lastAppliedGain = double.parse(gain.toStringAsFixed(1));
      lastBoostedPeakPercent =
          (((maxAbs * gain) / 32767.0) * 100).round().clamp(0, 100);

      // Pad 300ms leading + 300ms trailing silence
      final padSamples = ((sampleRate * channels * 300) ~/ 1000);
      final outSamples = padSamples + sampleCount + padSamples;
      final outDataBytes = outSamples * 2;
      final out = ByteData(44 + outDataBytes);

      void writeAscii(int pos, String s) {
        for (int i = 0; i < s.length; i++) {
          out.setUint8(pos + i, s.codeUnitAt(i));
        }
      }

      writeAscii(0, 'RIFF');
      out.setUint32(4, 36 + outDataBytes, Endian.little);
      writeAscii(8, 'WAVE');
      writeAscii(12, 'fmt ');
      out.setUint32(16, 16, Endian.little);
      out.setUint16(20, 1, Endian.little); // PCM
      out.setUint16(22, channels, Endian.little);
      out.setUint32(24, sampleRate, Endian.little);
      out.setUint32(28, sampleRate * channels * 2, Endian.little);
      out.setUint16(32, channels * 2, Endian.little);
      out.setUint16(34, 16, Endian.little);
      writeAscii(36, 'data');
      out.setUint32(40, outDataBytes, Endian.little);

      for (int i = 0; i < sampleCount; i++) {
        final raw = bd.getInt16(dataOffset + i * 2, Endian.little);
        final boosted = (raw * gain).round().clamp(-32767, 32767);
        out.setInt16(44 + (padSamples + i) * 2, boosted, Endian.little);
      }

      await file.writeAsBytes(out.buffer.asUint8List(), flush: true);
    } catch (_) {
      // Keep original file untouched if anything unexpected happens
    }
  }

  Future<void> playRecording(String path) async {
    if (!File(path).existsSync()) return;
    await _restoreLoudspeakerRoute();
    await _tts.stop();
    await _player.stop();
    await _player.setVolume(1.0);
    await _player.setPlaybackRate(1.0);
    await _player.play(DeviceFileSource(path));
  }

  Future<Directory> _localAsrRootDir() async {
    final doc = await getApplicationSupportDirectory();
    return Directory('${doc.path}/sherpa_asr_whisper_tiny_en_v1');
  }

  Future<bool> _tryInitInstalledLocalAsr() async {
    if (_asrWorkerPort != null && _localAsrInstalled) return true;
    try {
      final root = await _localAsrRootDir();
      if (!root.existsSync()) return false;

      String? encInt8, encFp32, decInt8, decFp32, tokensPath;
      for (final entity in root.listSync(recursive: true)) {
        if (entity is! File) continue;
        final name = entity.path.replaceAll('\\', '/').split('/').last;
        if (name.endsWith('encoder.int8.onnx')) encInt8 = entity.path;
        if (name.endsWith('encoder.onnx') && !name.contains('int8')) {
          encFp32 = entity.path;
        }
        if (name.endsWith('decoder.int8.onnx')) decInt8 = entity.path;
        if (name.endsWith('decoder.onnx') && !name.contains('int8')) {
          decFp32 = entity.path;
        }
        if (name.endsWith('tokens.txt')) tokensPath = entity.path;
      }

      final encoderPath = encInt8 ?? encFp32;
      final decoderPath = decInt8 ?? decFp32;
      if (encoderPath == null || decoderPath == null || tokensPath == null) {
        return false;
      }

      final rx = ReceivePort();
      final readyPort = Completer<SendPort>();
      rx.listen((dynamic msg) {
        if (msg is SendPort) {
          if (!readyPort.isCompleted) readyPort.complete(msg);
          return;
        }
        if (msg is Map) {
          final id = msg['id'] as int?;
          if (id != null && _asrPending.containsKey(id)) {
            _asrPending.remove(id)!.complete(Map<String, dynamic>.from(msg));
          }
        }
      });

      _asrMainRx?.close();
      _asrIsolate?.kill(priority: Isolate.immediate);
      _asrMainRx = rx;
      _asrIsolate = await Isolate.spawn(_asrWorkerEntry, rx.sendPort);
      final workerPort =
          await readyPort.future.timeout(const Duration(seconds: 10));

      final initId = ++_asrSeq;
      final initDone = Completer<Map<String, dynamic>>();
      _asrPending[initId] = initDone;
      workerPort.send({
        'cmd': 'init',
        'id': initId,
        'encoderPath': encoderPath,
        'decoderPath': decoderPath,
        'tokensPath': tokensPath,
      });

      final resp = await initDone.future.timeout(const Duration(seconds: 25));
      if (resp['ok'] == true) {
        _asrWorkerPort = workerPort;
        _localAsrInstalled = true;
        return true;
      }
      _asrWorkerPort = null;
      _localAsrInstalled = false;
      return false;
    } catch (_) {
      _asrWorkerPort = null;
      _localAsrInstalled = false;
      return false;
    }
  }

  /// One-tap download of local offline Whisper-tiny.en INT8 ASR pack (~115MB archive, extracts INT8 models only!)
  Future<void> downloadLocalAsrModel({
    required void Function(double progress, String statusText) onProgress,
  }) async {
    if (_downloadingLocalAsr) return;
    _downloadingLocalAsr = true;
    try {
      final root = await _localAsrRootDir();
      if (!root.existsSync()) root.createSync(recursive: true);
      final archiveFile = File('${root.path}/whisper_tiny_en.tar.bz2');

      bool downloaded = false;
      Object? lastErr;
      for (int i = 0; i < localAsrPackUrls.length; i++) {
        final url = localAsrPackUrls[i];
        onProgress(
          0.02,
          i == 0
              ? '正在通过国内加速节点下载本地离线英语识别包...'
              : '正在切换备用高速线路 (${i + 1}/${localAsrPackUrls.length})...',
        );
        final client = http.Client();
        try {
          final req = http.Request('GET', Uri.parse(url));
          final resp =
              await client.send(req).timeout(const Duration(seconds: 25));
          if (resp.statusCode < 200 || resp.statusCode >= 300) {
            throw Exception('HTTP ${resp.statusCode}');
          }
          final total = resp.contentLength ?? 120000000;
          int received = 0;
          final sink = archiveFile.openWrite();
          await for (final chunk in resp.stream) {
            sink.add(chunk);
            received += chunk.length;
            final pct = (received / total).clamp(0.0, 1.0);
            final mb = (received / (1024 * 1024)).toStringAsFixed(1);
            final totalMb = (total / (1024 * 1024)).toStringAsFixed(1);
            onProgress(
              pct * 0.80,
              '正在下载本地离线英语识别包：$mb / $totalMb MB (${(pct * 100).round()}%)',
            );
          }
          await sink.flush();
          await sink.close();
          if (archiveFile.existsSync() && archiveFile.lengthSync() > 5000000) {
            downloaded = true;
            break;
          }
        } catch (e) {
          lastErr = e;
        } finally {
          client.close();
        }
      }

      if (!downloaded) {
        throw Exception('离线识别包下载失败：$lastErr');
      }

      onProgress(0.85, '下载完成，正在解压轻量 INT8 极速英语模型...');
      final targetDirPath = root.path;
      final archivePath = archiveFile.path;

      await Isolate.run(() {
        final compressed = File(archivePath).readAsBytesSync();
        final tarBytes = BZip2Decoder().decodeBytes(compressed);
        final archive = TarDecoder().decodeBytes(tarBytes);
        for (final f in archive) {
          if (!f.isFile) continue;
          final base = f.name.replaceAll('\\', '/').split('/').last;
          // Save disk space: only extract INT8 encoder/decoder + tokens.txt!
          if (base.endsWith('int8.onnx') || base.endsWith('tokens.txt')) {
            final outFile = File('$targetDirPath/$base');
            outFile.parent.createSync(recursive: true);
            outFile.writeAsBytesSync(f.content as List<int>, flush: true);
          }
        }
      });

      if (archiveFile.existsSync()) {
        await archiveFile.delete();
      }

      onProgress(0.95, '正在激活本地 0.3 秒极速语音识别引擎...');
      final ok = await _tryInitInstalledLocalAsr();
      if (!ok) {
        throw Exception('离线识别模型解压后未能完成初始化，请重试');
      }
      onProgress(1.0, '✅ 本地离线极速语音识别已就绪！（0.3 秒出分）');
    } finally {
      _downloadingLocalAsr = false;
    }
  }

  Future<String?> _transcribeLocalSherpa(String wavPath) async {
    if (!isLocalAsrReady) {
      await _tryInitInstalledLocalAsr();
    }
    if (_asrWorkerPort == null) return null;
    final id = ++_asrSeq;
    final c = Completer<Map<String, dynamic>>();
    _asrPending[id] = c;
    _asrWorkerPort!.send({'cmd': 'decode', 'id': id, 'wavPath': wavPath});
    final resp = await c.future.timeout(const Duration(seconds: 12));
    if (resp['ok'] == true) {
      return (resp['text'] as String? ?? '').trim();
    }
    return null;
  }

  Future<String> _transcribeAliyunDashScope(
    String filePath,
    String apiKey, {
    bool forceEnglish = true,
  }) async {
    final bytes = await File(filePath).readAsBytes();
    final dataUri = 'data:audio/wav;base64,${base64Encode(bytes)}';
    final uri = Uri.parse(
      'https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions',
    );
    final payload = <String, dynamic>{
      'model': 'qwen3-asr-flash',
      'messages': [
        {
          'role': 'user',
          'content': [
            {
              'type': 'input_audio',
              'input_audio': {'data': dataUri},
            },
          ],
        },
      ],
      if (forceEnglish)
        'extra_body': {
          'asr_options': {'language': 'en'},
        },
    };
    final resp = await http
        .post(
          uri,
          headers: {
            'Authorization': 'Bearer $apiKey',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 18));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception('阿里百炼识别失败 (${resp.statusCode}): ${resp.body}');
    }
    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    final choices = decoded['choices'] as List<dynamic>?;
    if (choices == null || choices.isEmpty) return '';
    final msg = choices.first['message'] as Map<String, dynamic>?;
    return (msg?['content'] as String? ?? '').trim();
  }

  Future<String> _transcribeOpenAiMultipart({
    required String url,
    required String apiKey,
    required String model,
    required String filePath,
    bool forceEnglish = true,
    String? contextHint,
  }) async {
    final uri = Uri.parse(url);
    final request = http.MultipartRequest('POST', uri)
      ..headers['Authorization'] = 'Bearer $apiKey'
      ..fields['model'] = model
      ..fields['temperature'] = '0'
      ..files.add(await http.MultipartFile.fromPath('file', filePath));

    if (forceEnglish) {
      request.fields['language'] = 'en';
      request.fields['prompt'] = contextHint ??
          'Everyday conversational spoken English learner practice. Short clear words and simple daily phrases.';
    }

    final streamed = await request.send().timeout(const Duration(seconds: 20));
    final body = await streamed.stream.bytesToString();

    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      throw Exception('语音识别失败 (${streamed.statusCode}): $body');
    }

    final decoded = jsonDecode(body) as Map<String, dynamic>;
    return (decoded['text'] as String? ?? '').trim();
  }

  /// V6.2 Unified 4-Engine Speech Recognition Router:
  /// 1) 'local_sherpa' -> Local 0.3s offline Sherpa-ONNX Whisper-tiny.en (auto-falls back to any saved cloud key if pack not downloaded yet!)
  /// 2) 'aliyun'       -> Alibaba Cloud DashScope (qwen3-asr-flash, mainland China 1~2s)
  /// 3) 'groq'         -> Groq Whisper-large-v3-turbo
  /// 4) 'siliconflow'  -> SiliconFlow SenseVoiceSmall
  Future<String> transcribeAudioCloud(
    String filePath,
    AppSettings settings, {
    bool forceEnglish = true,
    String? contextHint,
  }) async {
    // Dead-silence guard: if raw mic peak was pure silence (< 2%), avoid hallucinating
    if (lastRawPeakPercent > 0 && lastRawPeakPercent < 2) {
      return '';
    }

    final provider = settings.sttProvider;

    // 1. Primary: Local Offline 0.3s Sherpa-ONNX (when selected & pure English follow-up)
    if (provider == 'local_sherpa' && forceEnglish) {
      final localText = await _transcribeLocalSherpa(filePath);
      if (localText != null) return localText;
      // Graceful fallback if user hasn't downloaded the offline ASR pack yet:
      if (settings.aliyunSttApiKey.trim().isNotEmpty) {
        return _transcribeAliyunDashScope(
          filePath,
          settings.aliyunSttApiKey.trim(),
          forceEnglish: forceEnglish,
        );
      }
      if (settings.groqSttApiKey.trim().isNotEmpty) {
        return _transcribeOpenAiMultipart(
          url: 'https://api.groq.com/openai/v1/audio/transcriptions',
          apiKey: settings.groqSttApiKey.trim(),
          model: 'whisper-large-v3-turbo',
          filePath: filePath,
          forceEnglish: forceEnglish,
          contextHint: contextHint,
        );
      }
      if (settings.siliconflowSttApiKey.trim().isNotEmpty) {
        return _transcribeOpenAiMultipart(
          url: 'https://api.siliconflow.cn/v1/audio/transcriptions',
          apiKey: settings.siliconflowSttApiKey.trim(),
          model: 'FunAudioLLM/SenseVoiceSmall',
          filePath: filePath,
          forceEnglish: forceEnglish,
          contextHint: contextHint,
        );
      }
      throw Exception('请先在「设置 → AI 与语音识别」一键下载本地离线识别包，或切换并填入云端语音 API Key');
    }

    // 2. Alibaba Cloud DashScope (qwen3-asr-flash)
    if (provider == 'aliyun') {
      final key = settings.aliyunSttApiKey.trim();
      if (key.isEmpty) throw Exception('请先在设置页填入「阿里云百炼」API Key');
      return _transcribeAliyunDashScope(
        filePath,
        key,
        forceEnglish: forceEnglish,
      );
    }

    // 3. Groq Whisper
    if (provider == 'groq') {
      final key = settings.groqSttApiKey.trim().isNotEmpty
          ? settings.groqSttApiKey.trim()
          : settings.sttApiKey.trim();
      if (key.isEmpty) throw Exception('请先在设置页填入「Groq」API Key');
      return _transcribeOpenAiMultipart(
        url: 'https://api.groq.com/openai/v1/audio/transcriptions',
        apiKey: key,
        model: 'whisper-large-v3-turbo',
        filePath: filePath,
        forceEnglish: forceEnglish,
        contextHint: contextHint,
      );
    }

    // 4. SiliconFlow SenseVoice
    if (provider == 'siliconflow') {
      final key = settings.siliconflowSttApiKey.trim().isNotEmpty
          ? settings.siliconflowSttApiKey.trim()
          : settings.sttApiKey.trim();
      if (key.isEmpty) throw Exception('请先在设置页填入「硅基流动」API Key');
      return _transcribeOpenAiMultipart(
        url: 'https://api.siliconflow.cn/v1/audio/transcriptions',
        apiKey: key,
        model: 'FunAudioLLM/SenseVoiceSmall',
        filePath: filePath,
        forceEnglish: forceEnglish,
        contextHint: contextHint,
      );
    }

    // Fallback: legacy custom URL
    if (settings.sttApiKey.trim().isEmpty) {
      throw Exception('请先在设置页选择并配置语音识别引擎');
    }
    return _transcribeOpenAiMultipart(
      url: settings.sttApiUrl.trim(),
      apiKey: settings.sttApiKey.trim(),
      model: settings.sttModel.trim(),
      filePath: filePath,
      forceEnglish: forceEnglish,
      contextHint: contextHint,
    );
  }

  // ---- Studio-Grade Phonetic Skeleton & Accent-Tolerant Pronunciation Scoring ----

  static const Map<String, String> _contractions = {
    "i'm": 'i am',
    'im': 'i am',
    "don't": 'do not',
    'dont': 'do not',
    "can't": 'cannot',
    'cant': 'cannot',
    "won't": 'will not',
    'wont': 'will not',
    "it's": 'it is',
    "that's": 'that is',
    "what's": 'what is',
    "you're": 'you are',
    "we're": 'we are',
    "they're": 'they are',
    "he's": 'he is',
    "she's": 'she is',
    "there's": 'there is',
    "here's": 'here is',
    "i'll": 'i will',
    "i'd": 'i would',
    "i've": 'i have',
    "isn't": 'is not',
    "aren't": 'are not',
    "didn't": 'did not',
    "doesn't": 'does not',
    "haven't": 'have not',
    "let's": 'let us',
    'gonna': 'going to',
    'wanna': 'want to',
    'gotta': 'got to',
    'kinda': 'kind of',
    'lemme': 'let me',
    'gimme': 'give me',
    'cuz': 'because',
    'cause': 'because',
    'okay': 'ok',
    'alright': 'all right',
    'ya': 'you',
    '0': 'zero',
    '1': 'one',
    '2': 'two',
    '3': 'three',
    '4': 'four',
    '5': 'five',
    '6': 'six',
    '7': 'seven',
    '8': 'eight',
    '9': 'nine',
    '10': 'ten',
  };

  static const List<Set<String>> _homophoneAndNearSoundGroups = [
    {'i', 'eye', 'ay', 'ai'},
    {'am', 'um', 'em', 'm', 'hm'},
    {'a', 'uh', 'ah'},
    {'the', 'da', 'de', 'they', 'thee'},
    {'you', 'u', 'yu', 'yo'},
    {'could', 'good', 'code', 'cold', 'would', 'cud'},
    {'would', 'wood', 'good', 'could'},
    {'should', 'shoot', 'shud'},
    {'say', 'stay', 'see', 'sei', 'hey', 'day'},
    {'again', 'against', 'agen', 'a gain'},
    {'sorry', 'sari', 'starry', 'story'},
    {'speak', 'peak', 'speech', 'spik'},
    {'slower', 'slow', 'lower', 'flower'},
    {'that', 'dat', 'zat', 'hat', 'bat'},
    {'this', 'dis', 'zis', 'these'},
    {'thank', 'thanks', 'sank', 'tank'},
    {'please', 'peas', 'pleas', 'police'},
    {'meet', 'meat', 'mit'},
    {'nice', 'knights', 'niece', 'nights', 'rice'},
    {'right', 'write', 'rite', 'light'},
    {'for', 'four', 'far'},
    {'to', 'too', 'two', 'tu'},
    {'see', 'sea', 'c'},
    {'buy', 'by', 'bye'},
    {'hi', 'high', 'hey'},
    {'no', 'know', 'now'},
    {'here', 'hear', 'hair'},
    {'wait', 'weight', 'wet'},
    {'week', 'weak', 'wake'},
    {'sun', 'son'},
    {'one', 'won', 'want'},
    {'hour', 'our', 'are'},
    {'there', 'their', "they're", 'dare'},
    {'wear', 'where', 'were'},
    {'new', 'knew'},
    {'piece', 'peace'},
    {'red', 'read'},
    {'pair', 'pear'},
    {'tea', 'tee', 't'},
    {'ice', 'eyes'},
    {'check', 'cheque'},
    {'mail', 'male'},
    {'sale', 'sail'},
    {'name', 'main'},
    {'from', 'front'},
  ];

  String _expandContractions(String text) {
    var s = text.toLowerCase().replaceAll('’', "'");
    for (final entry in _contractions.entries) {
      s = s.replaceAll(
        RegExp('(?<![a-z])${RegExp.escape(entry.key)}(?![a-z])'),
        entry.value,
      );
    }
    return s;
  }

  /// Converts English orthography into a compact spoken-sound phonetic skeleton
  /// so non-native accents and Whisper near-homophones match by SOUND rather than spelling.
  String _phoneticSkeleton(String raw, {bool coarse = false}) {
    var s = raw.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    if (s.isEmpty) return '';

    s = s
        .replaceFirst(RegExp(r'^(kn|gn|pn)'), 'n')
        .replaceFirst(RegExp(r'^wr'), 'r')
        .replaceFirst(RegExp(r'^wh'), 'w')
        .replaceAll('ould', 'ud')
        .replaceAll('ough', 'o')
        .replaceAll('augh', 'af')
        .replaceAll('tion', 'shn')
        .replaceAll('sion', 'shn')
        .replaceAll('ght', 't')
        .replaceAll('ph', 'f')
        .replaceAll('ck', 'k')
        .replaceAll('qu', 'kw')
        .replaceAll('dg', 'j')
        .replaceAll('tch', 'ch')
        .replaceAll('sh', 'x')
        .replaceAll('ch', 'c')
        .replaceAll('th', 's') // Learner th -> s/z/d tolerance
        .replaceAll(RegExp(r'c(?=[eiy])'), 's')
        .replaceAll('c', 'k')
        .replaceAll(RegExp(r'(ee|ea|ie)'), 'i')
        .replaceAll(RegExp(r'(oo|ou|ow)'), 'u')
        .replaceAll(RegExp(r'(ai|ay|ei|ey)'), 'e')
        .replaceAll(RegExp(r'(au|aw|oa)'), 'o')
        .replaceAll(RegExp(r'e$'), ''); // silent trailing -e

    if (coarse) {
      // Unify voiced/voiceless articulatory pairs & liquids (l/r, m/n, v/w)
      s = s
          .replaceAll('g', 'k')
          .replaceAll('b', 'p')
          .replaceAll('d', 't')
          .replaceAll('z', 's')
          .replaceAll('v', 'f')
          .replaceAll('w', 'f')
          .replaceAll('l', 'r')
          .replaceAll('m', 'n')
          .replaceAll(RegExp(r'[aeiouy]+'), 'a');
    }

    // Collapse consecutive identical characters
    final buf = StringBuffer();
    String? prev;
    for (int i = 0; i < s.length; i++) {
      final ch = s[i];
      if (ch != prev) {
        buf.write(ch);
        prev = ch;
      }
    }
    return buf.toString();
  }

  bool _wordsSoundEquivalent(
    String target,
    String recognized, {
    required String tolerance,
  }) {
    if (target == recognized) return true;
    if (target.isEmpty || recognized.isEmpty) return false;

    for (final group in _homophoneAndNearSoundGroups) {
      if (group.contains(target) && group.contains(recognized)) return true;
    }

    if (tolerance == 'strict') {
      if (target.length >= 4 && recognized.length >= 4) {
        return _editDistance(target, recognized) <= 1;
      }
      return false;
    }

    // Prefix / stem / clipped-edge tolerance (e.g. slower <-> slow, speak <-> peak)
    if (target.length >= 4 && recognized.length >= 3) {
      if (target.startsWith(recognized) ||
          recognized.startsWith(target) ||
          target.endsWith(recognized) ||
          recognized.endsWith(target)) {
        return true;
      }
      if (_editDistance(target, recognized) <= (target.length >= 6 ? 2 : 1)) {
        return true;
      }
    } else if (target.length == 3 && recognized.length == 3) {
      if (_editDistance(target, recognized) <= 1 &&
          (target[0] == recognized[0] || target[2] == recognized[2])) {
        return true;
      }
    }

    // Fine phonetic skeleton match
    final pTarget = _phoneticSkeleton(target);
    final pRec = _phoneticSkeleton(recognized);
    if (pTarget.isNotEmpty && pTarget == pRec) return true;
    if (pTarget.length >= 3 &&
        pRec.length >= 3 &&
        _editDistance(pTarget, pRec) <= 1) {
      return true;
    }

    // Friendly relaxed mode: coarse articulatory skeleton match (accent-friendly!)
    if (tolerance == 'Friendly') {
      final cTarget = _phoneticSkeleton(target, coarse: true);
      final cRec = _phoneticSkeleton(recognized, coarse: true);
      if (cTarget.length >= 2 && cTarget == cRec) return true;
      if (cTarget.length >= 4 &&
          cRec.length >= 3 &&
          _editDistance(cTarget, cRec) <= 1) {
        return true;
      }
    }

    return false;
  }

  int _editDistance(String a, String b) {
    final m = a.length, n = b.length;
    if ((m - n).abs() > 3) return 4;
    final dp = List.generate(m + 1, (_) => List<int>.filled(n + 1, 0));
    for (int i = 0; i <= m; i++) {
      dp[i][0] = i;
    }
    for (int j = 0; j <= n; j++) {
      dp[0][j] = j;
    }
    for (int i = 1; i <= m; i++) {
      for (int j = 1; j <= n; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        dp[i][j] = [
          dp[i - 1][j] + 1,
          dp[i][j - 1] + 1,
          dp[i - 1][j - 1] + cost,
        ].reduce((x, y) => x < y ? x : y);
      }
    }
    return dp[m][n];
  }

  /// Computes a smooth continuous 0.0 .. 1.0 pronunciation similarity score
  /// between a target word and a recognized word, eliminating harsh 0-or-100 extremes!
  double _wordSimilarityScore(
    String target,
    String recognized, {
    required String tolerance,
  }) {
    if (target.isEmpty || recognized.isEmpty) return 0.0;
    if (target == recognized) return 1.0;

    for (final group in _homophoneAndNearSoundGroups) {
      if (group.contains(target) && group.contains(recognized)) return 0.96;
    }

    final maxLen = max(target.length, recognized.length);
    final rawDist = _editDistance(target, recognized);
    final rawSim = (1.0 - (rawDist / maxLen)).clamp(0.0, 1.0);

    final pTarget = _phoneticSkeleton(target);
    final pRec = _phoneticSkeleton(recognized);
    double fineSim = rawSim;
    if (pTarget.isNotEmpty && pRec.isNotEmpty) {
      final pMax = max(pTarget.length, pRec.length);
      final pDist = _editDistance(pTarget, pRec);
      fineSim = (1.0 - (pDist / pMax)).clamp(0.0, 1.0);
    }

    final cTarget = _phoneticSkeleton(target, coarse: true);
    final cRec = _phoneticSkeleton(recognized, coarse: true);
    double coarseSim = fineSim;
    if (cTarget.isNotEmpty && cRec.isNotEmpty) {
      final cMax = max(cTarget.length, cRec.length);
      final cDist = _editDistance(cTarget, cRec);
      coarseSim = (1.0 - (cDist / cMax)).clamp(0.0, 1.0);
    }

    if (_wordsSoundEquivalent(target, recognized, tolerance: tolerance)) {
      return (0.86 + rawSim * 0.12).clamp(0.86, 0.98);
    }

    // Smooth partial credit based on phonetic + coarse articulatory closeness
    final blended = tolerance == 'strict'
        ? (rawSim * 0.6 + fineSim * 0.4)
        : (fineSim * 0.55 + coarseSim * 0.30 + rawSim * 0.15);

    // Prevent completely unrelated words from getting artificially high scores
    if (blended < 0.25) return blended * 0.6;
    return (blended * 0.84).clamp(0.0, 0.84);
  }

  PronunciationResult scorePronunciation({
    required String target,
    required String recognized,
    String? audioPath,
    AppSettings? settings,
  }) {
    final activeSettings = settings ?? _latestSettings;
    final tolerance = activeSettings.speakingTolerance;

    final expandedRec = _expandContractions(recognized)
        .replaceAll(RegExp(r"[^a-z0-9'\s]"), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();

    final targetWords = target
        .split(RegExp(r'\s+'))
        .where((w) => w.trim().isNotEmpty)
        .toList();

    final isMultiWordSentence = targetWords.length >= 3;
    double coreScoreSum = 0.0;
    int coreTotal = 0;
    double allScoreSum = 0.0;
    int allTotal = 0;
    final matches = <WordMatch>[];

    for (final rawWord in targetWords) {
      final clean = rawWord
          .toLowerCase()
          .replaceAll('’', "'")
          .replaceAll(RegExp(r"[^a-z0-9']"), '');
      if (clean.isEmpty) {
        matches.add(WordMatch(rawWord, true));
        continue;
      }
      allTotal++;

      final expandedParts = _expandContractions(clean)
          .split(RegExp(r'\s+'))
          .where((e) => e.isNotEmpty)
          .toList();

      double bestSim = 0.0;
      for (final r in expandedRec) {
        final s = _wordSimilarityScore(clean, r, tolerance: tolerance);
        if (s > bestSim) bestSim = s;
      }

      if (expandedParts.length > 1 && expandedRec.isNotEmpty) {
        double partsSum = 0.0;
        for (final p in expandedParts) {
          double pBest = 0.0;
          for (final r in expandedRec) {
            final s = _wordSimilarityScore(p, r, tolerance: tolerance);
            if (s > pBest) pBest = s;
          }
          partsSum += pBest;
        }
        final partsAvg = partsSum / expandedParts.length;
        if (partsAvg > bestSim) bestSim = partsAvg;
      }

      final matched = bestSim >= (tolerance == 'strict' ? 0.84 : 0.72);
      allScoreSum += bestSim;

      // In sentences, weak unstressed function words (a/an/the/to/of) are often elided in natural connected speech
      final isWeakFiller = isMultiWordSentence &&
          tolerance != 'strict' &&
          const {'a', 'an', 'the', 'to', 'of'}.contains(clean);
      if (!isWeakFiller) {
        coreTotal++;
        coreScoreSum += bestSim;
      }

      matches.add(WordMatch(rawWord, matched));
    }

    int score;
    if (allTotal == 0) {
      score = 100;
    } else if (expandedRec.isEmpty) {
      score = 0;
    } else if (coreTotal > 0 && tolerance != 'strict') {
      final coreScore = ((coreScoreSum / coreTotal) * 100).round();
      final fullScore = ((allScoreSum / allTotal) * 100).round();
      score = max(coreScore, fullScore).clamp(0, 100);
    } else {
      score = ((allScoreSum / allTotal) * 100).round().clamp(0, 100);
    }

    return PronunciationResult(
      scorePercent: score,
      recognizedText: recognized,
      wordMatches: matches,
      audioPath: audioPath,
    );
  }
}
