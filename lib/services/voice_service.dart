import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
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

/// V3.4 Duolingo-Grade Voice & Tablet Microphone Engine:
/// 1) Tablet Far-Field Mic Pipeline:
///    - Android dedicated `voiceRecognition` audio source (no consonant-eating call noise gate)
///    - Lossless 16kHz 16-bit mono WAV recording + 240ms tail buffer so endings are never clipped
///    - Software PCM Peak Normalizer (auto-boosts quiet tablet desk recordings up to 7.5x cleanly)
///    - 300ms leading & trailing digital silence padding (eliminates Whisper edge word drops)
/// 2) Whisper Context Guidance + Dead-Silence Guard (no phantom hallucinations on silence)
/// 3) Phonetic Skeleton & Accent-Tolerant Scoring (evaluates spoken sound similarity, not strict spelling!)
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

  Future<void> init() async {
    if (!_ttsReady) {
      await _tts.setLanguage('en-US');
      await _tts.setPitch(1.0);
      await _tts.setVolume(1.0);
      await _tts.setSpeechRate(0.46);
      try {
        // iOS requires explicit shared audio category so TTS plays loudly even with hardware mute switch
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
      await _discoverNativeVoices();
      _ttsReady = true;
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
  }) async {
    final clean = text.trim();
    if (clean.isEmpty) return;

    await init();
    await _player.stop();
    await _tts.stop();

    final activeTutor =
        tutor ?? AiTutorProfile.byId(_latestSettings.activeTutorId);

    if (_latestSettings.ttsMode == 'youdao_us' && tutor == null) {
      try {
        final cacheFile = await _getOrFetchYoudaoUsAudio(clean);
        if (cacheFile != null && cacheFile.existsSync()) {
          await _player.setVolume(1.0);
          await _player.setPlaybackRate(slow ? 0.82 : 1.0);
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
    final baseRate = slow ? 0.36 : 0.48;
    await _tts.setSpeechRate((baseRate * activeTutor.rateMultiplier).clamp(0.28, 0.62));
    await _tts.speak(clean);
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
    await _tts.stop();
    await _player.stop();
    await _player.setVolume(1.0);
    await _player.setPlaybackRate(1.0);
    await _player.play(DeviceFileSource(path));
  }

  /// Calls Groq / OpenAI / SiliconFlow Whisper-compatible /audio/transcriptions.
  Future<String> transcribeAudioCloud(
    String filePath,
    AppSettings settings, {
    bool forceEnglish = true,
    String? contextHint,
  }) async {
    if (!settings.hasSttKey) {
      throw Exception('请先在设置页填入 Groq 语音识别 API Key');
    }

    // Dead-silence guard: if raw mic peak was pure silence (< 2%), avoid Whisper hallucinating "Thank you."
    if (lastRawPeakPercent > 0 && lastRawPeakPercent < 2) {
      return '';
    }

    final uri = Uri.parse(settings.sttApiUrl.trim());
    final request = http.MultipartRequest('POST', uri)
      ..headers['Authorization'] = 'Bearer ${settings.sttApiKey.trim()}'
      ..fields['model'] = settings.sttModel.trim()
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

  // ---- Duolingo-Grade Phonetic Skeleton & Accent-Tolerant Pronunciation Scoring ----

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

    // Duolingo relaxed mode: coarse articulatory skeleton match (accent-friendly!)
    if (tolerance == 'duolingo') {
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
    int coreMatched = 0;
    int coreTotal = 0;
    int allMatched = 0;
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

      final ok = expandedRec.any(
            (r) => _wordsSoundEquivalent(clean, r, tolerance: tolerance),
          ) ||
          (expandedParts.length > 1 &&
              expandedParts.every(
                (p) => expandedRec.any(
                  (r) => _wordsSoundEquivalent(p, r, tolerance: tolerance),
                ),
              ));

      if (ok) allMatched++;

      // In sentences, weak unstressed function words (a/an/the/to/of) are often elided in natural connected speech
      final isWeakFiller = isMultiWordSentence &&
          tolerance != 'strict' &&
          const {'a', 'an', 'the', 'to', 'of'}.contains(clean);
      if (!isWeakFiller) {
        coreTotal++;
        if (ok) coreMatched++;
      }

      matches.add(WordMatch(rawWord, ok));
    }

    int score;
    if (allTotal == 0) {
      score = 100;
    } else if (coreTotal > 0 && tolerance != 'strict') {
      final coreScore = ((coreMatched / coreTotal) * 100).round();
      final fullScore = ((allMatched / allTotal) * 100).round();
      score = max(coreScore, fullScore).clamp(0, 100);
    } else {
      score = ((allMatched / allTotal) * 100).round().clamp(0, 100);
    }

    return PronunciationResult(
      scorePercent: score,
      recognizedText: recognized,
      wordMatches: matches,
      audioPath: audioPath,
    );
  }
}
