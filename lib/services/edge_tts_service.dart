import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

/// Free Cloud Expressive Neural TTS Client (Microsoft Edge Read-Aloud Neural Voices)
/// with local MP3 disk caching (~5KB/word, ~18KB/sentence) & 50MB auto-eviction.
/// Automatically falls back to local Kokoro / system TTS whenever offline or timed out.
class EdgeTtsService {
  EdgeTtsService._();
  static final EdgeTtsService instance = EdgeTtsService._();

  static const String _trustedClientToken =
      '6A5AA1D4EAFF4E9FB37E23D68491D6F4';
  static const String _secMsGecVersion = '1-130.0.2849.68';
  static const int _maxCacheBytes = 50 * 1024 * 1024; // 50 MB cap

  final Map<String, Future<File?>> _inflight = {};
  final Random _rng = Random();

  Future<Directory> _cacheDir() async {
    final doc = await getApplicationSupportDirectory();
    final dir = Directory('${doc.path}/edge_neural_cache_v1');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir;
  }

  String _randomHex(int len) {
    const chars = '0123456789abcdef';
    return List.generate(len, (_) => chars[_rng.nextInt(16)]).join();
  }

  /// Generates Microsoft Edge Read-Aloud Sec-MS-GEC token (5-minute rounded Windows FILETIME SHA-256).
  String _generateSecMsGec() {
    final unixSec = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
    final winSec = unixSec + 11644473600;
    final rounded = (winSec ~/ 300) * 300;
    final ticks = rounded * 10000000;
    final raw = '$ticks$_trustedClientToken';
    return sha256.convert(utf8.encode(raw)).toString().toUpperCase();
  }

  String _escapeXml(String s) {
    return s
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  /// Synthesizes or returns cached MP3 file for (voiceName, text, slow).
  /// Returns null immediately on network error or timeout so caller falls back to Kokoro!
  Future<File?> getOrSynthesize({
    required String text,
    required String voiceName,
    bool slow = false,
    Duration timeout = const Duration(milliseconds: 3500),
  }) async {
    final clean = text.trim();
    if (clean.isEmpty) return null;

    final dir = await _cacheDir();
    final rateStr = slow ? '-32%' : '-4%';
    final cacheKey = '${voiceName}_${rateStr}_${clean.toLowerCase()}';
    final hash = sha256.convert(utf8.encode(cacheKey)).toString();
    final outFile = File('${dir.path}/$hash.mp3');

    if (outFile.existsSync() && outFile.lengthSync() > 400) {
      return outFile;
    }

    final existing = _inflight[outFile.path];
    if (existing != null) return existing;

    final fut = _fetchAndSave(
      clean: clean,
      voiceName: voiceName,
      rateStr: rateStr,
      outFile: outFile,
      timeout: timeout,
    ).whenComplete(() => _inflight.remove(outFile.path));

    _inflight[outFile.path] = fut;
    return fut;
  }

  Future<File?> _fetchAndSave({
    required String clean,
    required String voiceName,
    required String rateStr,
    required File outFile,
    required Duration timeout,
  }) async {
    WebSocket? ws;
    try {
      final connId = _randomHex(32);
      final reqId = _randomHex(32);
      final gec = _generateSecMsGec();
      final url =
          'wss://speech.platform.bing.com/consumer/speech/synthesize/readaloud/edge/v1'
          '?TrustedClientToken=$_trustedClientToken'
          '&Sec-MS-GEC=$gec'
          '&Sec-MS-GEC-Version=$_secMsGecVersion'
          '&ConnectionId=$connId';

      ws = await WebSocket.connect(
        url,
        headers: {
          'Pragma': 'no-cache',
          'Cache-Control': 'no-cache',
          'Origin': 'chrome-extension://jdiccldimpdaibmpdkjnbmckianbfold',
          'User-Agent':
              'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36 Edg/130.0.0.0',
        },
      ).timeout(timeout);

      final ts = DateTime.now().toUtc().toIso8601String();
      ws.add(
        'X-Timestamp:$ts\r\n'
        'Content-Type:application/json; charset=utf-8\r\n'
        'Path:speech.config\r\n\r\n'
        '{"context":{"synthesis":{"audio":{"metadataoptions":{"sentenceBoundaryEnabled":"false","wordBoundaryEnabled":"false"},"outputFormat":"audio-24khz-48kbitrate-mono-mp3"}}}}',
      );

      final escaped = _escapeXml(clean);
      ws.add(
        'X-RequestId:$reqId\r\n'
        'Content-Type:application/ssml+xml\r\n'
        'X-Timestamp:$ts\r\n'
        'Path:ssml\r\n\r\n'
        "<speak version='1.0' xmlns='http://www.w3.org/2001/10/synthesis' xml:lang='en-US'>"
        "<voice name='$voiceName'>"
        "<prosody pitch='+0Hz' rate='$rateStr' volume='+0%'>$escaped</prosody>"
        '</voice></speak>',
      );

      final audioBytes = <int>[];
      final done = Completer<bool>();

      ws.listen(
        (dynamic data) {
          if (data is String) {
            if (data.contains('Path:turn.end')) {
              if (!done.isCompleted) done.complete(true);
            }
          } else if (data is List<int> && data.length > 2) {
            final headerLen = (data[0] << 8) | data[1];
            final bodyStart = 2 + headerLen;
            if (bodyStart <= data.length) {
              final headerStr =
                  utf8.decode(data.sublist(2, bodyStart), allowMalformed: true);
              if (headerStr.contains('Path:audio')) {
                audioBytes.addAll(data.sublist(bodyStart));
              }
            }
          }
        },
        onError: (_) {
          if (!done.isCompleted) done.complete(false);
        },
        onDone: () {
          if (!done.isCompleted) done.complete(audioBytes.length > 400);
        },
        cancelOnError: true,
      );

      final ok = await done.future.timeout(timeout, onTimeout: () => false);
      if (!ok || audioBytes.length <= 400) return null;

      final tmp = File('${outFile.path}.tmp');
      await tmp.writeAsBytes(audioBytes, flush: true);
      await tmp.rename(outFile.path);

      // Background eviction if cache ever exceeds 50MB
      unawaited(_evictIfNeeded());
      return outFile;
    } catch (_) {
      return null;
    } finally {
      try {
        await ws?.close();
      } catch (_) {}
    }
  }

  Future<void> _evictIfNeeded() async {
    try {
      final dir = await _cacheDir();
      final files = dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.mp3'))
          .toList();
      int total = 0;
      for (final f in files) {
        total += f.lengthSync();
      }
      if (total <= _maxCacheBytes) return;
      files.sort((a, b) => a.lastModifiedSync().compareTo(b.lastModifiedSync()));
      for (final f in files) {
        if (total <= (_maxCacheBytes * 0.75).round()) break;
        final sz = f.lengthSync();
        try {
          await f.delete();
          total -= sz;
        } catch (_) {}
      }
    } catch (_) {}
  }

  Future<int> getCacheSizeBytes() async {
    try {
      final dir = await _cacheDir();
      if (!dir.existsSync()) return 0;
      int total = 0;
      for (final f in dir.listSync().whereType<File>()) {
        total += f.lengthSync();
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  Future<void> clearCache() async {
    try {
      final dir = await _cacheDir();
      if (dir.existsSync()) {
        for (final f in dir.listSync().whereType<File>()) {
          try {
            await f.delete();
          } catch (_) {}
        }
      }
    } catch (_) {}
  }
}
