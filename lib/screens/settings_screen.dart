import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/app_settings.dart';
import '../models/course_models.dart';
import '../services/backup_service.dart';
import '../services/edge_tts_service.dart';
import '../services/feedback_service.dart';
import '../services/lan_sync_service.dart';
import '../services/reminder_service.dart';
import '../services/storage_service.dart';
import '../services/voice_service.dart';
import '../theme/app_themes.dart';
import '../widgets/patterned_background.dart';

class SettingsScreen extends StatefulWidget {
  final AppSettings settings;
  final StorageService storage;
  final VoiceService voice;
  final Future<void> Function(AppSettings updated) onSave;
  final Future<void> Function() onBackupRestored;

  const SettingsScreen({
    super.key,
    required this.settings,
    required this.storage,
    required this.voice,
    required this.onSave,
    required this.onBackupRestored,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final BackupService _backup = BackupService();
  final LanSyncService _lanSync = LanSyncService();
  final TextEditingController _lanIpCtrl = TextEditingController();

  bool _lanHosting = false;
  bool _lanScanning = false;
  bool _lanSyncing = false;
  String? _myWifiIp;
  String? _lanStatusMsg;
  List<DiscoveredLanPeer> _peers = [];

  late TextEditingController _baseUrlCtrl;
  late TextEditingController _apiKeyCtrl;
  late TextEditingController _modelCtrl;
  late TextEditingController _sttUrlCtrl;
  late TextEditingController _sttKeyCtrl;
  late TextEditingController _sttModelCtrl;

  late String _level;
  late String _themeId;
  late String _backgroundPattern;
  late String _speakingTolerance;
  late String _ttsMode;
  late bool _bilingualWordAudio;
  late bool _blindListening;
  late bool _autoPlay;
  late bool _enableHaptics;
  late bool _enableInternalHaptics;
  late bool _enableUiClickSound;
  late bool _enableSoundEffects;
  late bool _reminderEnabled;
  late int _reminderStartHour;
  late int _reminderEndHour;
  late int _reminderCount;
  late bool _reminderSmartStop;

  bool _obscureLlmKey = true;
  bool _obscureSttKey = true;
  bool _exportIncludeKeys = false;
  bool _busyBackup = false;

  // Tablet microphone self-test state
  bool _testingMic = false;
  bool _testingTranscribe = false;
  String? _testMicPath;
  String? _testMicStatus;

  // Kokoro Neural Multi-Speaker Human Voice Pack state
  double _kokoroProgress = 0.0;
  String? _kokoroStatusMsg;
  double _edgeCacheMb = 0.0;

  @override
  void initState() {
    super.initState();
    final s = widget.settings;
    _baseUrlCtrl = TextEditingController(text: s.apiBaseUrl);
    _apiKeyCtrl = TextEditingController(text: s.apiKey);
    _modelCtrl = TextEditingController(text: s.modelName);
    _sttUrlCtrl = TextEditingController(text: s.sttApiUrl);
    _sttKeyCtrl = TextEditingController(text: s.sttApiKey);
    _sttModelCtrl = TextEditingController(text: s.sttModel);
    _level = s.level;
    _themeId = s.themeId;
    _backgroundPattern = s.backgroundPattern;
    _speakingTolerance = s.speakingTolerance;
    _ttsMode = s.ttsMode == 'local_kokoro' ? 'local_kokoro' : 'edge_neural';
    _bilingualWordAudio = s.bilingualWordAudio;
    _blindListening = s.blindListening;
    _autoPlay = s.autoPlayAiVoice;
    _enableHaptics = s.enableHaptics;
    _enableInternalHaptics = s.enableInternalHaptics;
    _enableUiClickSound = s.enableUiClickSound;
    _enableSoundEffects = s.enableSoundEffects;
    _reminderEnabled = s.reminderEnabled;
    _reminderStartHour = s.reminderStartHour;
    _reminderEndHour = s.reminderEndHour;
    _reminderCount = s.reminderCount;
    _reminderSmartStop = s.reminderSmartStop;
    _lanHosting = _lanSync.isHosting;
    _myWifiIp = _lanSync.localIp;
    if (_lanHosting && _myWifiIp != null) {
      _lanStatusMsg = '✅ 同一 Wi-Fi 自动同步已开启（本机 IP: $_myWifiIp），两台设备同时打开 App 即自动合并！';
    }
    _refreshEdgeCacheSize();
  }

  Future<void> _refreshEdgeCacheSize() async {
    final bytes = await EdgeTtsService.instance.getCacheSizeBytes();
    if (!mounted) return;
    setState(() => _edgeCacheMb = bytes / (1024 * 1024));
  }

  @override
  void dispose() {
    _baseUrlCtrl.dispose();
    _apiKeyCtrl.dispose();
    _modelCtrl.dispose();
    _sttUrlCtrl.dispose();
    _sttKeyCtrl.dispose();
    _sttModelCtrl.dispose();
    _lanIpCtrl.dispose();
    if (_testingMic) {
      widget.voice.stopRecording(tailDelayMs: 0);
    }
    super.dispose();
  }

  Future<void> _toggleLanHost() async {
    if (_lanHosting) {
      await _lanSync.stopHosting();
      setState(() {
        _lanHosting = false;
        _lanStatusMsg = '已关闭局域网等待连接';
      });
      return;
    }
    try {
      final ip = await _lanSync.startHosting(
        storage: widget.storage,
        onSyncedCallback: () async {
          await widget.onBackupRestored();
          if (!mounted) return;
          FeedbackService.instance.complete();
          setState(() {
            _lanStatusMsg = '🎉 另一台设备已完成双向合并同步！两台设备进度现已完全一致！';
          });
        },
      );
      setState(() {
        _lanHosting = true;
        _myWifiIp = ip;
        _lanStatusMsg =
            '📡 已开启同步广播（本机 IP: $ip）。请在另一台手机/平板上点「扫描并同步」！';
      });
    } catch (e) {
      setState(() => _lanStatusMsg = '⚠️ $e');
    }
  }

  Future<void> _scanAndSyncPeers() async {
    setState(() {
      _lanScanning = true;
      _lanStatusMsg = '🔍 正在同一 Wi-Fi 下搜索你的平板/手机...';
    });
    final found = await _lanSync.scanPeers();
    if (!mounted) return;
    setState(() {
      _lanScanning = false;
      _peers = found;
      if (found.isEmpty) {
        _lanStatusMsg =
            '未自动搜到设备。请确保另一台设备已点「开启本机等待同步」，或在下方直接输入它的 IP 直连。';
      } else {
        _lanIpCtrl.text = found.first.ip;
        _lanStatusMsg = '✅ 发现 ${found.length} 台设备，点击即可一键双向合并同步！';
      }
    });
  }

  Future<void> _syncWithIp(String ip) async {
    setState(() {
      _lanSyncing = true;
      _lanStatusMsg = '🔄 正在与 $ip 智能合并进度与 API Key...';
    });
    try {
      await _lanSync.syncBidirectionalWithIp(
        targetIp: ip,
        storage: widget.storage,
      );
      await widget.onBackupRestored();
      if (!mounted) return;
      FeedbackService.instance.complete();
      setState(() {
        _lanSyncing = false;
        _lanStatusMsg = '🎉 双向同步成功！平板与手机的进度、词库、错题与 Key 已完全一致！';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _lanSyncing = false;
        _lanStatusMsg = '⚠️ $e';
      });
    }
  }

  Future<void> _toggleMicSelfTest() async {
    if (_testingTranscribe) return;
    if (_testingMic) {
      final path = await widget.voice.stopRecording();
      if (!mounted) return;
      setState(() {
        _testingMic = false;
        _testMicPath = path;
      });
      if (path == null) return;

      final rawP = widget.voice.lastRawPeakPercent;
      final boostP = widget.voice.lastBoostedPeakPercent;
      final gain = widget.voice.lastAppliedGain;
      final tempSettings = widget.settings.copyWith(
        sttApiUrl: _sttUrlCtrl.text.trim(),
        sttApiKey: _sttKeyCtrl.text.trim(),
        sttModel: _sttModelCtrl.text.trim(),
        speakingTolerance: _speakingTolerance,
      );

      if (!tempSettings.hasSttKey) {
        setState(() {
          _testMicStatus =
              '平板原始音量 $rawP% → 自动放大 ${gain}x 后达 $boostP%（可点回放试听；填入下方 Groq Key 可同时测识别）';
        });
        return;
      }

      setState(() {
        _testingTranscribe = true;
        _testMicStatus = '平板原始音量 $rawP% → 已放大 ${gain}x 至 $boostP%，正在测试 Whisper 识别...';
      });
      try {
        final text = await widget.voice.transcribeAudioCloud(
          path,
          tempSettings,
          forceEnglish: true,
        );
        if (!mounted) return;
        setState(() {
          _testingTranscribe = false;
          _testMicStatus =
              '原始收音 $rawP% → 自动放大 ${gain}x 至 $boostP%\n识别结果：${text.isEmpty ? "（未检测到清晰语音，请靠近麦克风重试）" : text}';
        });
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _testingTranscribe = false;
          _testMicStatus = '收音已放大至 $boostP%，但识别接口报错：$e';
        });
      }
      return;
    }

    final ok = await widget.voice.startRecording(tag: 'mic_selftest');
    if (!mounted) return;
    if (ok) {
      setState(() {
        _testingMic = true;
        _testMicStatus = '🎙️ 正在收音…请对着平板说一句英文（如：Could you say that again?）';
      });
    } else {
      setState(() => _testMicStatus = '⚠️ 未授予麦克风权限，请在系统设置中允许录音');
    }
  }

  Future<void> _downloadKokoroInSettings() async {
    if (widget.voice.isDownloadingKokoro) return;
    FeedbackService.instance.select();
    setState(() {
      _kokoroProgress = 0.02;
      _kokoroStatusMsg = '正在连接高速语音源...';
    });
    try {
      await widget.voice.downloadAndInstallKokoroVoicePack(
        onProgress: (p, msg) {
          if (!mounted) return;
          setState(() {
            _kokoroProgress = p;
            _kokoroStatusMsg = msg;
          });
        },
      );
      if (!mounted) return;
      FeedbackService.instance.complete();
      setState(() {
        _kokoroStatusMsg = '🎉 11 位英美真人音色引擎已激活！点下方任意外教即可试听真嗓音！';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _kokoroStatusMsg = '⚠️ 下载或解压失败：$e';
      });
    }
  }

  Future<void> _save() async {
    final updated = widget.settings.copyWith(
      apiBaseUrl: _baseUrlCtrl.text.trim(),
      apiKey: _apiKeyCtrl.text.trim(),
      modelName: _modelCtrl.text.trim(),
      sttApiUrl: _sttUrlCtrl.text.trim(),
      sttApiKey: _sttKeyCtrl.text.trim(),
      sttModel: _sttModelCtrl.text.trim(),
      level: _level,
      themeId: _themeId,
      backgroundPattern: _backgroundPattern,
      speakingTolerance: _speakingTolerance,
      ttsMode: _ttsMode,
      bilingualWordAudio: _bilingualWordAudio,
      blindListening: _blindListening,
      autoPlayAiVoice: _autoPlay,
      enableHaptics: _enableHaptics,
      enableInternalHaptics: _enableInternalHaptics,
      enableUiClickSound: _enableUiClickSound,
      enableSoundEffects: _enableSoundEffects,
      reminderEnabled: _reminderEnabled,
      reminderStartHour: _reminderStartHour,
      reminderEndHour: _reminderEndHour,
      reminderCount: _reminderCount,
      reminderSmartStop: _reminderSmartStop,
    );
    await widget.onSave(updated);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('全部设置与提醒已保存')),
    );
    Navigator.of(context).pop();
  }

  Future<void> _exportZip() async {
    setState(() => _busyBackup = true);
    try {
      final path = await _backup.exportZip(
        widget.storage,
        includeApiKeys: _exportIncludeKeys,
      );
      if (!mounted) return;
      setState(() => _busyBackup = false);
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('✅ ZIP 备份导出成功'),
          content: Text('已保存到：\n$path\n\n换设备时把这个 .zip 文件传到新手机，点「导入恢复」即可 1 秒恢复全部记录！'),
          actions: [
            FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('知道了')),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busyBackup = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('导出失败：$e')));
    }
  }

  Future<void> _importZip() async {
    setState(() => _busyBackup = true);
    try {
      final ok = await _backup.importZip(widget.storage);
      if (!mounted) return;
      setState(() => _busyBackup = false);
      if (ok) {
        await widget.onBackupRestored();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('🎉 已从 ZIP 备份完整恢复所有学习进度！')),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _busyBackup = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('导入失败：$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('个人、提醒与备份设置'),
        actions: [
          TextButton(
            onPressed: _save,
            child: const Text('保存', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // 1. Themes
              const Text('🎨 外观主题（首页顶栏点 🎨 也可一键循环切换）',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: AppThemes.all.map((th) {
                  final selected = th.id == _themeId;
                  return ChoiceChip(
                    selected: selected,
                    avatar: CircleAvatar(backgroundColor: th.dotColor, radius: 7),
                    label: Text(th.name),
                    onSelected: (_) {
                      FeedbackService.instance.select();
                      setState(() => _themeId = th.id);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              const Text('✨ 背景底纹图案',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: PatternedBackground.options.map((opt) {
                  return ChoiceChip(
                    selected: _backgroundPattern == opt.id,
                    label: Text(opt.label),
                    onSelected: (_) {
                      FeedbackService.instance.select();
                      setState(() => _backgroundPattern = opt.id);
                    },
                  );
                }).toList(),
              ),

              const Divider(height: 28),

              // 2. Daily Reminders
              const Text('🔔 每日学习提醒',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('开启每日打卡提醒'),
                subtitle: const Text('到点还没学习时发送系统通知提醒保住连胜'),
                value: _reminderEnabled,
                onChanged: (v) => setState(() => _reminderEnabled = v),
              ),
              if (_reminderEnabled) ...[
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        value: _reminderStartHour,
                        decoration: const InputDecoration(
                          labelText: '最早几点',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: List.generate(
                          15,
                          (i) => DropdownMenuItem(
                            value: i + 7,
                            child: Text('${(i + 7).toString().padLeft(2, '0')}:00'),
                          ),
                        ),
                        onChanged: (v) {
                          if (v != null) {
                            setState(() {
                              _reminderStartHour = v;
                              if (_reminderEndHour <= v) _reminderEndHour = v + 1;
                            });
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        value: _reminderEndHour,
                        decoration: const InputDecoration(
                          labelText: '最晚几点',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: List.generate(
                          16,
                          (i) => DropdownMenuItem(
                            value: i + 8,
                            child: Text('${(i + 8).toString().padLeft(2, '0')}:00'),
                          ),
                        ),
                        onChanged: (v) {
                          if (v != null && v > _reminderStartHour) {
                            setState(() => _reminderEndHour = v);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        value: _reminderCount,
                        decoration: const InputDecoration(
                          labelText: '每天几次',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: const [
                          DropdownMenuItem(value: 1, child: Text('1 次')),
                          DropdownMenuItem(value: 2, child: Text('2 次')),
                          DropdownMenuItem(value: 3, child: Text('3 次')),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _reminderCount = v);
                        },
                      ),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('今天打卡后自动免打扰'),
                  subtitle: const Text('只要今天完成任意 1 课学习，自动取消当天剩余提醒'),
                  value: _reminderSmartStop,
                  onChanged: (v) => setState(() => _reminderSmartStop = v),
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: () async {
                    FeedbackService.instance.select();
                    final msg = await ReminderService()
                        .scheduleTestReminderIn5Seconds();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(msg),
                        duration: const Duration(seconds: 5),
                      ),
                    );
                  },
                  icon: const Icon(Icons.notifications_active_rounded, size: 18),
                  label: const Text('🔔 发送测试提醒（5 秒后弹窗验证）'),
                ),
              ],

              const Divider(height: 28),

              // 3. Same-Wi-Fi LAN Sync (Tablet <-> iPhone) + Quick Token + ZIP Backup
              const Text('📡 同一 Wi-Fi 平板 ↔ iPhone 一键双向同步',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAFBF0),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFF28C76F).withValues(alpha: 0.5),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '两台设备连同一 Wi-Fi：一台点「1. 开启本机等待同步」，另一台点「2. 扫描并同步」，自动将两边进度、错题与 API Key 智能合并！',
                      style: TextStyle(fontSize: 12.5, color: Colors.black87),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: _lanHosting
                                ? Colors.redAccent
                                : const Color(0xFF28C76F),
                          ),
                          onPressed: _toggleLanHost,
                          icon: Icon(
                            _lanHosting ? Icons.stop_rounded : Icons.wifi_tethering_rounded,
                            size: 18,
                          ),
                          label: Text(
                            _lanHosting
                                ? '停止等待 (${_myWifiIp ?? ""})'
                                : '1. 开启本机等待同步',
                          ),
                        ),
                        FilledButton.tonalIcon(
                          onPressed:
                              (_lanScanning || _lanSyncing) ? null : _scanAndSyncPeers,
                          icon: const Icon(Icons.radar_rounded, size: 18),
                          label: Text(_lanScanning ? '搜索中...' : '2. 扫描附近设备'),
                        ),
                      ],
                    ),
                    if (_peers.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      for (final p in _peers)
                        Card(
                          margin: const EdgeInsets.only(bottom: 6),
                          child: ListTile(
                            dense: true,
                            leading: const Icon(Icons.devices_rounded,
                                color: Color(0xFF1E9E54)),
                            title: Text(p.deviceName,
                                style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text('IP: ${p.ip}'),
                            trailing: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF28C76F),
                              ),
                              onPressed:
                                  _lanSyncing ? null : () => _syncWithIp(p.ip),
                              child: const Text('立即同步'),
                            ),
                          ),
                        ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _lanIpCtrl,
                            decoration: const InputDecoration(
                              hintText: '也可直接输入对方 IP（如 192.168.1.8）',
                              isDense: true,
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: _lanSyncing
                              ? null
                              : () => _syncWithIp(_lanIpCtrl.text),
                          child: const Text('IP直连同步'),
                        ),
                      ],
                    ),
                    if (_lanStatusMsg != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _lanStatusMsg!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1E9E54),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final token = widget.storage.exportQuickSyncToken();
                        await Clipboard.setData(ClipboardData(text: token));
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('📋 已复制同步口令（含双Key与进度），可微信发到另一台手机粘贴导入！'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy_all_rounded, size: 18),
                      label: const Text('复制同步口令'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final clip = await Clipboard.getData('text/plain');
                        final ok = await widget.storage
                            .importQuickSyncToken(clip?.text ?? '');
                        if (ok) await widget.onBackupRestored();
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(ok
                                ? '🎉 已从剪贴板口令秒速同步配置与进度！'
                                : '剪贴板中未检测到有效的开口说同步口令'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.content_paste_go_rounded, size: 18),
                      label: const Text('粘贴导入口令'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text('📦 离线文件备份迁移（ZIP 单文件）',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text(
                '打包全部打卡日历、180 天进度、追加小节、错题本和语料本为 1 个 .zip 文件。',
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('导出时同时包含我的 API Key（仅限自己换机时勾选）',
                    style: TextStyle(fontSize: 13)),
                value: _exportIncludeKeys,
                onChanged: (v) => setState(() => _exportIncludeKeys = v ?? false),
              ),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: _busyBackup ? null : _exportZip,
                      icon: const Icon(Icons.upload_file_rounded),
                      label: const Text('导出备份 (.zip)'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busyBackup ? null : _importZip,
                      icon: const Icon(Icons.download_rounded),
                      label: const Text('导入恢复 (.zip)'),
                    ),
                  ),
                ],
              ),

              const Divider(height: 28),

              // 4. Speaking Tolerance & AI Level
              const Text('🎯 口语判分与 AI 英语档位',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              const Text('🎤 口语跟读宽松度（多邻国模式）',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'duolingo', label: Text('🌱 多邻国宽松')),
                  ButtonSegment(value: 'standard', label: Text('⚖️ 标准')),
                  ButtonSegment(value: 'strict', label: Text('🔥 严苛纠音')),
                ],
                selected: {_speakingTolerance},
                onSelectionChanged: (s) =>
                    setState(() => _speakingTolerance = s.first),
              ),
              const SizedBox(height: 6),
              Text(
                '💡 默认「多邻国宽松」按英语发音骨架判分，包容口音，每题给 3 次机会不卡关。',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: cs.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '🎙️ 平板麦克风收音 & 自动放大自检',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '点下方按钮随便说句英文，立刻查看平板收音自动放大倍数、回放清晰度与识别结果。',
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        FilledButton.tonalIcon(
                          style: _testingMic
                              ? FilledButton.styleFrom(
                                  backgroundColor: cs.errorContainer,
                                  foregroundColor: cs.onErrorContainer,
                                )
                              : null,
                          onPressed: _testingTranscribe ? null : _toggleMicSelfTest,
                          icon: Icon(
                            _testingMic ? Icons.stop_rounded : Icons.mic_rounded,
                            size: 18,
                          ),
                          label: Text(_testingMic ? '说完点此停止' : '试录一句测收音'),
                        ),
                        if (_testMicPath != null && !_testingMic)
                          OutlinedButton.icon(
                            onPressed: () =>
                                widget.voice.playRecording(_testMicPath!),
                            icon: const Icon(Icons.play_arrow_rounded, size: 18),
                            label: const Text('回放放大后人声'),
                          ),
                      ],
                    ),
                    if (_testMicStatus != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _testMicStatus!,
                        style: const TextStyle(fontSize: 12.5, height: 1.4),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'A0', label: Text('A0 零基础')),
                  ButtonSegment(value: 'A2', label: Text('A2 日常聊')),
                  ButtonSegment(value: 'B1', label: Text('B1+ 深聊')),
                ],
                selected: {_level},
                onSelectionChanged: (s) => setState(() => _level = s.first),
              ),
              const SizedBox(height: 6),
              Text(
                '💡 三个档位共用下面同一个 DeepSeek API Key，只需填一次。',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'edge_neural',
                    label: Text('☁️ 云端温柔人声（推荐）'),
                  ),
                  ButtonSegment(
                    value: 'local_kokoro',
                    label: Text('📦 纯本地离线语音'),
                  ),
                ],
                selected: {_ttsMode},
                onSelectionChanged: (s) {
                  setState(() => _ttsMode = s.first);
                  widget.voice.updateSettings(
                    widget.settings.copyWith(ttsMode: _ttsMode),
                  );
                },
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _ttsMode == 'edge_neural'
                          ? '💡 微软 Edge 温柔情感神经人声，听过自动小体积缓存（当前 ${_edgeCacheMb.toStringAsFixed(1)} MB），断网自动回退本地 Kokoro。'
                          : '💡 纯本地离线发声，零流量消耗，适合外出无网环境。',
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                    ),
                  ),
                  if (_edgeCacheMb >= 0.05)
                    TextButton(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () async {
                        await EdgeTtsService.instance.clearCache();
                        await _refreshEdgeCacheSize();
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('已清理云端语音缓存')),
                        );
                      },
                      child: const Text('清缓存'),
                    ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('🔊 新词英汉双语连播'),
                subtitle: const Text('学新词时先读英文原声，停顿片刻后再念一遍中文释义（可随时开关）'),
                value: _bilingualWordAudio,
                onChanged: (v) {
                  setState(() => _bilingualWordAudio = v);
                  widget.voice.updateSettings(
                    widget.settings.copyWith(bilingualWordAudio: v),
                  );
                },
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: widget.voice.isKokoroReady
                      ? const Color(0xFFEAFBF0)
                      : cs.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: widget.voice.isKokoroReady
                        ? const Color(0xFF28C76F).withValues(alpha: 0.6)
                        : cs.outlineVariant,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.record_voice_over_rounded,
                          color: widget.voice.isKokoroReady
                              ? const Color(0xFF1E9E54)
                              : cs.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            '🎙️ Kokoro 多角色真人离线语音包（永久免费）',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.voice.isKokoroReady
                          ? '✅ 已激活！6 位男女/英美/少年外教均已匹配独立真人神经网络嗓音，永久离线免流量、不限次数。'
                          : '💡 安卓平板默认仅自带 1 个机械女声。下载此语音包 (~98MB) 后，男女外教与少年角色将全部切换为饱满自然的真人嗓音，下载一次永久离线可用！',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Colors.black87,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (!widget.voice.isKokoroReady) ...[
                      if (widget.voice.isDownloadingKokoro) ...[
                        LinearProgressIndicator(
                          value: _kokoroProgress.clamp(0.02, 1.0),
                          minHeight: 7,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        const SizedBox(height: 6),
                      ] else
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF28C76F),
                          ),
                          onPressed: _downloadKokoroInSettings,
                          icon: const Icon(Icons.download_rounded, size: 18),
                          label: const Text('一键免费下载多角色真人语音包 (~98MB)'),
                        ),
                    ],
                    if (_kokoroStatusMsg != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _kokoroStatusMsg!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1E9E54),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    const Text(
                      '🔊 点击试听 6 位外教音色：',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: AiTutorProfile.all.map((t) {
                        return ActionChip(
                          avatar: CircleAvatar(
                            backgroundImage: AssetImage(t.assetPath),
                          ),
                          label: Text(
                            '${t.name} · ${t.badgeZh}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          onPressed: () {
                            FeedbackService.instance.select();
                            widget.voice.speak(t.greetingEn, tutor: t);
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('AI 回复自动朗读'),
                value: _autoPlay,
                onChanged: (v) => setState(() => _autoPlay = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('AI 对话盲听模式'),
                value: _blindListening,
                onChanged: (v) => setState(() => _blindListening = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('📳 外部界面震动触感'),
                subtitle: const Text('控制主线课程、底部栏、教材与设置等外部点击震动（可单独关闭）'),
                value: _enableHaptics,
                onChanged: (v) {
                  setState(() => _enableHaptics = v);
                  if (v) FeedbackService.instance.tap(forceHaptic: true);
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('📳 学习内操作震动触感'),
                subtitle: const Text('控制点卡片慢读、单点单词、下一题/跳过、拼写与录音答题震动（独立开关）'),
                value: _enableInternalHaptics,
                onChanged: (v) {
                  setState(() => _enableInternalHaptics = v);
                  if (v) FeedbackService.instance.innerTap(forceHaptic: true);
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('👆 外部界面点击提示音'),
                subtitle: const Text('控制主线卡片、标签栏与普通按钮的自研极轻点击声（可单独关闭）'),
                value: _enableUiClickSound,
                onChanged: (v) {
                  setState(() => _enableUiClickSound = v);
                  if (v) FeedbackService.instance.tap(forceSound: true);
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('🔔 学习内录音与答题过关音效'),
                subtitle: const Text('控制轻柔录音叮、拇指琴/竖琴交替过关、错题与通关音效（独立开关）'),
                value: _enableSoundEffects,
                onChanged: (v) {
                  setState(() => _enableSoundEffects = v);
                  if (v) FeedbackService.instance.correct(forceSound: true);
                },
              ),

              const Divider(height: 28),

              // 5. DeepSeek & SiliconFlow APIs
              const Text('🤖 DeepSeek 大模型配置',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              TextField(
                controller: _baseUrlCtrl,
                decoration: const InputDecoration(
                  labelText: 'AI 接口地址',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _modelCtrl,
                decoration: const InputDecoration(
                  labelText: '模型名称',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _apiKeyCtrl,
                obscureText: _obscureLlmKey,
                decoration: InputDecoration(
                  labelText: 'DeepSeek API Key',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(_obscureLlmKey ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setState(() => _obscureLlmKey = !_obscureLlmKey),
                  ),
                ),
              ),

              const SizedBox(height: 20),
              const Text('🎙️ 语音识别配置（强烈推荐 Groq 满血 Whisper）',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(
                    label: const Text('⚡ Groq 免费满血 Whisper（推荐）'),
                    onPressed: () => setState(() {
                      _sttUrlCtrl.text =
                          'https://api.groq.com/openai/v1/audio/transcriptions';
                      _sttModelCtrl.text = 'whisper-large-v3-turbo';
                    }),
                  ),
                  ActionChip(
                    label: const Text('硅基流动 SenseVoice'),
                    onPressed: () => setState(() {
                      _sttUrlCtrl.text =
                          'https://api.siliconflow.cn/v1/audio/transcriptions';
                      _sttModelCtrl.text = 'FunAudioLLM/SenseVoiceSmall';
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _sttUrlCtrl,
                decoration: const InputDecoration(
                  labelText: '语音识别接口地址',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _sttModelCtrl,
                decoration: const InputDecoration(
                  labelText: '语音识别模型',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _sttKeyCtrl,
                obscureText: _obscureSttKey,
                decoration: InputDecoration(
                  labelText: '语音识别 API Key（粘贴你的 Groq Key）',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(_obscureSttKey ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setState(() => _obscureSttKey = !_obscureSttKey),
                  ),
                ),
              ),

              const SizedBox(height: 24),
              SizedBox(
                height: 50,
                child: FilledButton(
                  onPressed: _save,
                  child: const Text('保存全部设置', style: TextStyle(fontSize: 16)),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
