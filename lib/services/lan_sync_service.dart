import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'storage_service.dart';

class DiscoveredLanPeer {
  final String deviceName;
  final String ip;
  final int port;

  const DiscoveredLanPeer({
    required this.deviceName,
    required this.ip,
    required this.port,
  });
}

/// Same-Wi-Fi LAN Bidirectional Progress & API-Key Sync (Android Tablet <-> iPhone):
/// 1) Starts a lightweight local HTTP server on port 45888
/// 2) Broadcasts & listens via UDP port 45889 for 1-second automatic peer discovery
/// 3) Also displays local IP address for instant direct connection even on AP-isolated routers
/// 4) Performs a smart bidirectional UNION merge so BOTH devices get the complete latest progress!
class LanSyncService {
  LanSyncService._();
  static final LanSyncService instance = LanSyncService._();
  factory LanSyncService() => instance;

  static const int syncHttpPort = 45888;
  static const int discoveryUdpPort = 45889;

  HttpServer? _server;
  RawDatagramSocket? _udp;
  Timer? _beaconTimer;
  String? localIp;
  bool _autoSyncBusy = false;
  DateTime? _lastAutoSyncAt;

  bool get isHosting => _server != null;

  String get _deviceLabel {
    if (Platform.isIOS) return 'iPhone / iPad (iOS)';
    if (Platform.isAndroid) return '安卓平板 / 手机';
    return Platform.operatingSystem;
  }

  Future<String?> detectLocalWifiIp() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final iface in interfaces) {
        final name = iface.name.toLowerCase();
        if (name.contains('tun') || name.contains('vpn')) continue;
        for (final addr in iface.addresses) {
          final ip = addr.address;
          if (ip.startsWith('192.168.') ||
              ip.startsWith('10.') ||
              ip.startsWith('172.')) {
            localIp = ip;
            return ip;
          }
        }
      }
      if (interfaces.isNotEmpty && interfaces.first.addresses.isNotEmpty) {
        localIp = interfaces.first.addresses.first.address;
        return localIp;
      }
    } catch (_) {}
    return null;
  }

  /// Automatic background Wi-Fi sync: starts hosting + scans same Wi-Fi for another EchoPop device
  /// and silently performs 2-way union merge with a 12s cooldown to avoid ping-pong loops.
  Future<DiscoveredLanPeer?> autoSyncOnSameWifi({
    required StorageService storage,
    required Future<void> Function() onSyncedCallback,
    bool force = false,
  }) async {
    if (_autoSyncBusy) return null;
    if (!force &&
        _lastAutoSyncAt != null &&
        DateTime.now().difference(_lastAutoSyncAt!).inSeconds < 12) {
      return null;
    }
    _autoSyncBusy = true;
    try {
      if (!isHosting) {
        try {
          await startHosting(
            storage: storage,
            onSyncedCallback: () async {
              _lastAutoSyncAt = DateTime.now();
              await onSyncedCallback();
            },
          );
        } catch (_) {
          return null;
        }
      }
      final peers = await scanPeers();
      if (peers.isEmpty) return null;
      final peer = peers.first;
      await syncBidirectionalWithIp(targetIp: peer.ip, storage: storage);
      _lastAutoSyncAt = DateTime.now();
      await onSyncedCallback();
      return peer;
    } catch (_) {
      return null;
    } finally {
      _autoSyncBusy = false;
    }
  }

  /// Starts hosting on the local Wi-Fi network so the other device can discover & 2-way sync in 1 tap.
  Future<String> startHosting({
    required StorageService storage,
    required Future<void> Function() onSyncedCallback,
  }) async {
    await stopHosting();
    final ip = await detectLocalWifiIp();
    if (ip == null) {
      throw Exception('未检测到局域网 Wi-Fi 连接，请确认已连接家里或同一路由器 Wi-Fi');
    }

    _server = await HttpServer.bind(InternetAddress.anyIPv4, syncHttpPort,
        shared: true);
    _server!.listen((HttpRequest req) async {
      try {
        if (req.method == 'GET' && req.uri.path == '/ping') {
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode({
            'app': 'echopop_v4',
            'device': _deviceLabel,
            'ip': ip,
          }));
          await req.response.close();
          return;
        }
        if (req.method == 'POST' && req.uri.path == '/sync') {
          final bodyStr = await utf8.decoder.bind(req).join();
          final remoteMap = jsonDecode(bodyStr) as Map<String, dynamic>;

          // Merge remote device's progress & keys into local storage
          await storage.importSmartMergedData(remoteMap);

          // Export the newly unified data back to the caller so BOTH devices match 100%!
          final unified = storage.exportAllData(includeApiKeys: true);
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode(unified));
          await req.response.close();

          await onSyncedCallback();
          return;
        }
        req.response.statusCode = HttpStatus.notFound;
        await req.response.close();
      } catch (e) {
        try {
          req.response.statusCode = HttpStatus.internalServerError;
          req.response.write('$e');
          await req.response.close();
        } catch (_) {}
      }
    });

    // Start UDP broadcast beacon every 1.2s so the peer finds us automatically!
    try {
      _udp = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        discoveryUdpPort,
        reuseAddress: true,
      );
      _udp!.broadcastEnabled = true;
      final subnetPrefix = ip.substring(0, ip.lastIndexOf('.'));
      final subnetBroadcast = InternetAddress('$subnetPrefix.255');
      final globalBroadcast = InternetAddress('255.255.255.255');

      _beaconTimer = Timer.periodic(const Duration(milliseconds: 1200), (_) {
        final payload = utf8.encode(jsonEncode({
          'magic': 'ECHOPOP_SYNC_V4',
          'device': _deviceLabel,
          'ip': ip,
          'port': syncHttpPort,
        }));
        try {
          _udp?.send(payload, subnetBroadcast, discoveryUdpPort);
          _udp?.send(payload, globalBroadcast, discoveryUdpPort);
        } catch (_) {}
      });
    } catch (_) {
      // Even if UDP port is busy, direct IP HTTP sync still works 100%
    }

    return ip;
  }

  Future<void> stopHosting() async {
    _beaconTimer?.cancel();
    _beaconTimer = null;
    _udp?.close();
    _udp = null;
    await _server?.close(force: true);
    _server = null;
  }

  /// Scans the current Wi-Fi for 2.6 seconds (via UDP beacon + fast local subnet ping fallback!).
  Future<List<DiscoveredLanPeer>> scanPeers() async {
    final myIp = await detectLocalWifiIp();
    final found = <String, DiscoveredLanPeer>{};

    RawDatagramSocket? listener;
    try {
      listener = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        discoveryUdpPort,
        reuseAddress: true,
      );
      listener.listen((event) {
        if (event == RawSocketEvent.read) {
          final dg = listener?.receive();
          if (dg == null) return;
          try {
            final map =
                jsonDecode(utf8.decode(dg.data)) as Map<String, dynamic>;
            if (map['magic'] == 'ECHOPOP_SYNC_V4') {
              final peerIp = (map['ip'] as String?) ?? dg.address.address;
              if (peerIp != myIp) {
                found[peerIp] = DiscoveredLanPeer(
                  deviceName: map['device'] as String? ?? '局域网设备',
                  ip: peerIp,
                  port: map['port'] as int? ?? syncHttpPort,
                );
              }
            }
          } catch (_) {}
        }
      });
    } catch (_) {}

    // Also run a fast parallel HTTP /ping sweep on the local /24 subnet in case router drops UDP broadcast!
    if (myIp != null && myIp.contains('.')) {
      final prefix = myIp.substring(0, myIp.lastIndexOf('.'));
      const batchSize = 32;
      for (int start = 1; start <= 254; start += batchSize) {
        if (found.isNotEmpty) break;
        final futures = <Future<void>>[];
        for (int host = start;
            host < start + batchSize && host <= 254;
            host++) {
          final candidate = '$prefix.$host';
          if (candidate == myIp) continue;
          futures.add(() async {
            try {
              final resp = await http
                  .get(Uri.parse('http://$candidate:$syncHttpPort/ping'))
                  .timeout(const Duration(milliseconds: 260));
              if (resp.statusCode == 200) {
                final map = jsonDecode(resp.body) as Map<String, dynamic>;
                if (map['app'] == 'echopop_v4') {
                  found[candidate] = DiscoveredLanPeer(
                    deviceName: map['device'] as String? ?? '开口说设备',
                    ip: candidate,
                    port: syncHttpPort,
                  );
                }
              }
            } catch (_) {}
          }());
        }
        await Future.wait(futures);
      }
    } else {
      await Future.delayed(const Duration(milliseconds: 2000));
    }

    listener?.close();
    return found.values.toList();
  }

  /// Connects to `targetIp`, uploads local data, receives the unified bidirectional merged data, and saves it!
  Future<void> syncBidirectionalWithIp({
    required String targetIp,
    required StorageService storage,
  }) async {
    final cleanIp = targetIp.trim();
    if (cleanIp.isEmpty) throw Exception('请输入对方设备的局域网 IP');

    final localExport = storage.exportAllData(includeApiKeys: true);
    final uri = Uri.parse('http://$cleanIp:$syncHttpPort/sync');
    final resp = await http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(localExport),
        )
        .timeout(const Duration(seconds: 12));

    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception('同步连接失败 (${resp.statusCode}): ${resp.body}');
    }

    final unified =
        jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
    await storage.importSmartMergedData(unified);
  }
}
