import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/app_settings.dart';
import '../models/course_models.dart';
import '../services/backup_service.dart';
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
  late int _preferredKokoroSid;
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
  late int _dailyGoalMinutes;
  late bool _enableBilingualWordAudio;
  late TextEditingController _customGoalCtrl;
  String? _activeSection; // null = main grouped hub, or 'goal'|'voice'|'appearance'|'sync'|'api'|'changelog'
  late String _sttProvider;
  late TextEditingController _aliyunKeyCtrl;
  late TextEditingController _groqKeyCtrl;
  late TextEditingController _sfKeyCtrl;
  double _localAsrProgress = 0.0;
  String? _localAsrStatusMsg;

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
    _ttsMode = s.ttsMode;
    _preferredKokoroSid = s.preferredKokoroSid;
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
    _dailyGoalMinutes = s.dailyGoalMinutes;
    _enableBilingualWordAudio = s.enableBilingualWordAudio;
    _customGoalCtrl = TextEditingController(text: '${s.dailyGoalMinutes}');
    _sttProvider = s.sttProvider;
    _aliyunKeyCtrl = TextEditingController(text: s.aliyunSttApiKey);
    _groqKeyCtrl = TextEditingController(text: s.groqSttApiKey);
    _sfKeyCtrl = TextEditingController(text: s.siliconflowSttApiKey);
    _lanHosting = _lanSync.isHosting;
    _myWifiIp = _lanSync.localIp;
    if (_lanHosting && _myWifiIp != null) {
      _lanStatusMsg = '✅ 同一 Wi-Fi 自动同步已开启（本机 IP: $_myWifiIp），两台设备同时打开 App 即自动合并！';
    }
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
    _customGoalCtrl.dispose();
    _aliyunKeyCtrl.dispose();
    _groqKeyCtrl.dispose();
    _sfKeyCtrl.dispose();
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
      preferredKokoroSid: _preferredKokoroSid,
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
      dailyGoalMinutes: _dailyGoalMinutes.clamp(1, 300),
      enableBilingualWordAudio: _enableBilingualWordAudio,
      sttProvider: _sttProvider,
      aliyunSttApiKey: _aliyunKeyCtrl.text.trim(),
      groqSttApiKey: _groqKeyCtrl.text.trim(),
      siliconflowSttApiKey: _sfKeyCtrl.text.trim(),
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

  String get _sectionTitle {
    switch (_activeSection) {
      case 'goal':
        return '学习目标与每日提醒';
      case 'voice':
        return '语音、音色与双语朗读';
      case 'appearance':
        return '外观主题与触感音效';
      case 'sync':
        return '多设备同步与数据备份';
      case 'api':
        return 'AI 大模型与语音识别接口';
      case 'changelog':
        return '版本更新记录';
      default:
        return '设置';
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return PopScope(
      canPop: _activeSection == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _activeSection != null) {
          setState(() => _activeSection = null);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: _activeSection != null
              ? IconButton(
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: () {
                    FeedbackService.instance.tap();
                    setState(() => _activeSection = null);
                  },
                )
              : null,
          title: Text(_sectionTitle),
          actions: [
            if (_activeSection != 'changelog')
              TextButton(
                onPressed: _save,
                child: const Text(
                  '保存',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: _activeSection == null
                ? _buildGroupedHub(cs)
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: _buildSectionChildren(cs),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildGroupedHub(ColorScheme cs) {
    final items = [
      (
        'goal',
        Icons.flag_circle_rounded,
        const Color(0xFF28C76F),
        '学习目标与每日提醒',
        '每日 $_dailyGoalMinutes 分钟目标 · ${_reminderEnabled ? "提醒已开启（防打扰）" : "提醒已关闭"}',
      ),
      (
        'voice',
        Icons.record_voice_over_rounded,
        const Color(0xFF0EA5E9),
        '语音、音色与双语朗读',
        '11位真人音色 · ${_enableBilingualWordAudio ? "新词英汉双语已开" : "纯英文朗读"} · 麦克风自检',
      ),
      (
        'appearance',
        Icons.palette_rounded,
        const Color(0xFF8B5CF6),
        '外观主题与触感音效',
        '主题色 · 背景底纹 · 内外部触感与提示音独立开关',
      ),
      (
        'sync',
        Icons.sync_rounded,
        const Color(0xFFF59E0B),
        '多设备同步与数据备份',
        '同一 Wi-Fi 平板 ↔ iPhone 自动双向同步 · ZIP 离线备份',
      ),
      (
        'api',
        Icons.hub_rounded,
        const Color(0xFFEC4899),
        'AI 大模型与语音识别接口',
        'DeepSeek / Groq / 硅基流动接口与 API Key 配置',
      ),
      (
        'changelog',
        Icons.history_edu_rounded,
        const Color(0xFF64748B),
        '版本更新记录',
        '当前版本 V6.2.0 · 查看每次功能升级与修复明细',
      ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        for (final it in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: cs.surfaceContainerLow,
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () {
                  FeedbackService.instance.select();
                  setState(() => _activeSection = it.$1);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: cs.outlineVariant.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: it.$3.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(it.$2, color: it.$3, size: 24),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              it.$4,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              it.$5,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: cs.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 12),
        SizedBox(
          height: 48,
          child: FilledButton(
            onPressed: _save,
            child: const Text('保存全部设置', style: TextStyle(fontSize: 15.5)),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildSectionChildren(ColorScheme cs) {
    switch (_activeSection) {
      case 'goal':
        return _buildGoalAndReminderSection(cs);
      case 'voice':
        return _buildVoiceSection(cs);
      case 'appearance':
        return _buildAppearanceSection(cs);
      case 'sync':
        return _buildSyncBackupSection(cs);
      case 'api':
        return _buildApiSection(cs);
      case 'changelog':
        return _buildChangelogSection(cs);
      default:
        return [];
    }
  }

  List<Widget> _buildGoalAndReminderSection(ColorScheme cs) {
    return [
      const Text(
        '⏱️ 每日学习目标时长（可快捷点选或任意自定义）',
        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [10, 15, 20, 30, 45, 60].map((m) {
          return ChoiceChip(
            selected: _dailyGoalMinutes == m,
            label: Text('$m 分钟'),
            onSelected: (_) {
              FeedbackService.instance.select();
              setState(() {
                _dailyGoalMinutes = m;
                _customGoalCtrl.text = '$m';
              });
            },
          );
        }).toList(),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _customGoalCtrl,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: '自定义任意分钟数（1~300）',
          suffixText: '分钟 / 天',
          border: OutlineInputBorder(),
          isDense: true,
        ),
        onChanged: (v) {
          final parsed = int.tryParse(v.trim());
          if (parsed != null && parsed >= 1 && parsed <= 300) {
            setState(() => _dailyGoalMinutes = parsed);
          }
        },
      ),
      const Divider(height: 28),
      const Text(
        '🔔 每日学习提醒',
        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('开启每日打卡提醒'),
        subtitle: const Text('到点还没达标时发送系统通知；正在 App 内学习或今日已打卡时绝不误报'),
        value: _reminderEnabled,
        onChanged: (v) => setState(() => _reminderEnabled = v),
      ),
      if (_reminderEnabled) ...[
        const SizedBox(height: 6),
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
          title: const Text('今天学习后自动免打扰'),
          subtitle: const Text('只要今天已学习或时长达标，自动跳过当天剩余提醒'),
          value: _reminderSmartStop,
          onChanged: (v) => setState(() => _reminderSmartStop = v),
        ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: () async {
            FeedbackService.instance.select();
            final msg =
                await ReminderService().scheduleTestReminderIn5Seconds();
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(msg), duration: const Duration(seconds: 5)),
            );
          },
          icon: const Icon(Icons.notifications_active_rounded, size: 18),
          label: const Text('🔔 发送测试提醒（5 秒后弹窗验证）'),
        ),
      ],
    ];
  }

  List<Widget> _buildVoiceSection(ColorScheme cs) {
    return [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('🌐 新词离线英汉双语朗读'),
        subtitle: const Text('学习新单词时，先用本地真人音色读英文，再无缝播报离线中文释义（零流量）'),
        value: _enableBilingualWordAudio,
        onChanged: (v) {
          FeedbackService.instance.select();
          setState(() => _enableBilingualWordAudio = v);
        },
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
      const Divider(height: 24),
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
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              widget.voice.isKokoroReady
                  ? '✅ 已激活！全部 11 位男女/英美真人神经网络嗓音永久离线可用。'
                  : '💡 下载语音包 (~98MB) 后，男女外教将全部切换为饱满自然的真人嗓音，下载一次永久离线可用！',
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
              '🔊 全部 11 位本地真人音色（点击即试听并选为常用音色）：',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  selected: _preferredKokoroSid == -1,
                  label: const Text(
                    '🎭 跟随各外教默认',
                    style: TextStyle(fontSize: 12),
                  ),
                  onSelected: (_) {
                    FeedbackService.instance.select();
                    setState(() => _preferredKokoroSid = -1);
                    widget.voice.updateSettings(
                      widget.settings.copyWith(preferredKokoroSid: -1),
                    );
                    widget.voice.speak(
                      "Hi there! Let's practice English together today.",
                    );
                  },
                ),
                ...KokoroVoiceOption.all.map((opt) {
                  final selected = _preferredKokoroSid == opt.sid;
                  return ChoiceChip(
                    selected: selected,
                    label: Text(
                      '${opt.labelZh}（${opt.styleZh}）',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    onSelected: (_) {
                      FeedbackService.instance.select();
                      setState(() => _preferredKokoroSid = opt.sid);
                      widget.voice.updateSettings(
                        widget.settings.copyWith(preferredKokoroSid: opt.sid),
                      );
                      widget.voice.speak(
                        "Hello! Nice to meet you. Let's take it step by step today.",
                        overrideKokoroSid: opt.sid,
                      );
                    },
                  );
                }),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      const Text(
        '🎤 口语跟读宽松度',
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 8),
      SegmentedButton<String>(
        segments: const [
          ButtonSegment(value: 'Friendly', label: Text('🌱 宽松友好')),
          ButtonSegment(value: 'standard', label: Text('⚖️ 标准')),
          ButtonSegment(value: 'strict', label: Text('🔥 严苛纠音')),
        ],
        selected: {_speakingTolerance},
        onSelectionChanged: (s) =>
            setState(() => _speakingTolerance = s.first),
      ),
      const SizedBox(height: 12),
      const Text(
        '📊 AI 对话难度档位',
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 8),
      SegmentedButton<String>(
        segments: const [
          ButtonSegment(value: 'A0', label: Text('A0 零基础')),
          ButtonSegment(value: 'A2', label: Text('A2 日常聊')),
          ButtonSegment(value: 'B1', label: Text('B1+ 深聊')),
        ],
        selected: {_level},
        onSelectionChanged: (s) => setState(() => _level = s.first),
      ),
      const SizedBox(height: 14),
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
              '🎙️ 麦克风收音 & 自动放大自检',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
            ),
            const SizedBox(height: 8),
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
                    onPressed: () => widget.voice.playRecording(_testMicPath!),
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: const Text('回放放大后人声'),
                  ),
              ],
            ),
            if (_testMicStatus != null) ...[
              const SizedBox(height: 8),
              Text(_testMicStatus!, style: const TextStyle(fontSize: 12.5)),
            ],
          ],
        ),
      ),
    ];
  }

  List<Widget> _buildAppearanceSection(ColorScheme cs) {
    return [
      const Text(
        '🎨 外观主题（首页顶栏点 🎨 也可一键切换）',
        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
      ),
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
      const SizedBox(height: 16),
      const Text(
        '✨ 背景底纹图案',
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
      ),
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
      const Text(
        '📳 触感与音效独立开关',
        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('📳 外部界面震动触感'),
        subtitle: const Text('控制主线课程、底部栏、教材与设置等外部点击震动'),
        value: _enableHaptics,
        onChanged: (v) {
          setState(() => _enableHaptics = v);
          if (v) FeedbackService.instance.tap(forceHaptic: true);
        },
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('📳 学习内操作震动触感'),
        subtitle: const Text('控制点卡片慢读、单点单词、下一题/跳过、拼写与录音答题震动'),
        value: _enableInternalHaptics,
        onChanged: (v) {
          setState(() => _enableInternalHaptics = v);
          if (v) FeedbackService.instance.innerTap(forceHaptic: true);
        },
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('👆 外部界面点击提示音'),
        subtitle: const Text('控制主线卡片、标签栏与普通按钮的自研极轻点击声'),
        value: _enableUiClickSound,
        onChanged: (v) {
          setState(() => _enableUiClickSound = v);
          if (v) FeedbackService.instance.tap(forceSound: true);
        },
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('🔔 学习内录音、过关与游戏语音音效'),
        subtitle: const Text('控制录音叮、过关音效及闯关游戏离线卡通嘲讽配音'),
        value: _enableSoundEffects,
        onChanged: (v) {
          setState(() => _enableSoundEffects = v);
          if (v) FeedbackService.instance.correct(forceSound: true);
        },
      ),
    ];
  }

  List<Widget> _buildSyncBackupSection(ColorScheme cs) {
    return [
      const Text(
        '📡 同一 Wi-Fi 平板 ↔ iPhone 一键双向同步',
        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 8),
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
              '两台设备连同一 Wi-Fi：同时打开 App 即自动同步；也可手动扫描或输入对方 IP 直连合并！',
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
                    _lanHosting ? '停止等待 (${_myWifiIp ?? ""})' : '1. 开启本机等待同步',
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
                    leading: const Icon(
                      Icons.devices_rounded,
                      color: Color(0xFF1E9E54),
                    ),
                    title: Text(
                      p.deviceName,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text('IP: ${p.ip}'),
                    trailing: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF28C76F),
                      ),
                      onPressed: _lanSyncing ? null : () => _syncWithIp(p.ip),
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
                  onPressed:
                      _lanSyncing ? null : () => _syncWithIp(_lanIpCtrl.text),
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
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('📋 已复制同步口令（含双Key与进度），可发到另一台设备粘贴导入！'),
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
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      ok ? '🎉 已从剪贴板口令秒速同步配置与进度！' : '剪贴板中未检测到有效的开口说同步口令',
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.content_paste_go_rounded, size: 18),
              label: const Text('粘贴导入口令'),
            ),
          ),
        ],
      ),
      const Divider(height: 28),
      const Text(
        '📦 离线文件备份迁移（ZIP 单文件）',
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 6),
      Text(
        '打包全部打卡日历、180 天进度、遗忘曲线卡片、错题本和语料本为 1 个 .zip 文件。',
        style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
      ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text(
          '导出时同时包含我的 API Key（仅限自己换机时勾选）',
          style: TextStyle(fontSize: 13),
        ),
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
    ];
  }

  List<Widget> _buildApiSection(ColorScheme cs) {
    return [
      const Text(
        '🤖 DeepSeek 大模型配置',
        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
      ),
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
      const Text(
        '🎙️ 语音识别引擎（点选左侧圆点即切换，各家 Key 独立保存互不覆盖）',
        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 10),
      _buildSttEngineCard(
        cs: cs,
        id: 'local_sherpa',
        title: '⚡ 本地离线极速识别（强烈推荐 · 0.3 秒出分）',
        subtitle: widget.voice.isLocalAsrReady
            ? '✅ 离线模型已就绪！永久免费、零排队、断网也能秒速判分'
            : '下载一次轻量英语模型（~115MB），以后跟读说完不到半秒直接出分',
        extra: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!widget.voice.isLocalAsrReady) ...[
              if (widget.voice.isDownloadingLocalAsr) ...[
                LinearProgressIndicator(
                  value: _localAsrProgress.clamp(0.02, 1.0),
                  minHeight: 7,
                  borderRadius: BorderRadius.circular(6),
                ),
                const SizedBox(height: 6),
              ] else
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF28C76F),
                  ),
                  onPressed: _downloadLocalAsrInSettings,
                  icon: const Icon(Icons.download_rounded, size: 18),
                  label: const Text('一键免费下载本地离线识别包'),
                ),
            ],
            if (_localAsrStatusMsg != null) ...[
              const SizedBox(height: 6),
              Text(
                _localAsrStatusMsg!,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1E9E54),
                ),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 10),
      _buildSttEngineCard(
        cs: cs,
        id: 'aliyun',
        title: '🇨🇳 阿里云百炼（通义千问 ASR · 国内 1~2 秒）',
        subtitle: '北京直连不卡顿 · 模型：qwen3-asr-flash',
        keyController: _aliyunKeyCtrl,
        keyHint: '粘贴你的阿里云百炼 DashScope API Key (sk-...)',
      ),
      const SizedBox(height: 10),
      _buildSttEngineCard(
        cs: cs,
        id: 'groq',
        title: '⚡ Groq 满血 Whisper',
        subtitle: '海外高速节点 · 模型：whisper-large-v3-turbo',
        keyController: _groqKeyCtrl,
        keyHint: '粘贴你的 Groq API Key (gsk_...)',
      ),
      const SizedBox(height: 10),
      _buildSttEngineCard(
        cs: cs,
        id: 'siliconflow',
        title: '🌊 硅基流动 SenseVoice',
        subtitle: '国内云端备选 · 模型：FunAudioLLM/SenseVoiceSmall',
        keyController: _sfKeyCtrl,
        keyHint: '粘贴你的硅基流动 API Key (sk-...)',
      ),
    ];
  }

  Future<void> _downloadLocalAsrInSettings() async {
    setState(() {
      _localAsrProgress = 0.02;
      _localAsrStatusMsg = '准备连接高速节点下载本地离线英语识别包...';
    });
    try {
      await widget.voice.downloadLocalAsrModel(
        onProgress: (p, msg) {
          if (!mounted) return;
          setState(() {
            _localAsrProgress = p;
            _localAsrStatusMsg = msg;
          });
        },
      );
      if (mounted) {
        setState(() {
          _sttProvider = 'local_sherpa';
          _localAsrStatusMsg = '✅ 已就绪并切换为本地 0.3 秒极速识别！记得点右上角「保存」';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _localAsrStatusMsg = '⚠️ 下载失败：$e');
      }
    }
  }

  Widget _buildSttEngineCard({
    required ColorScheme cs,
    required String id,
    required String title,
    required String subtitle,
    TextEditingController? keyController,
    String? keyHint,
    Widget? extra,
  }) {
    final selected = _sttProvider == id;
    return GestureDetector(
      onTap: () {
        FeedbackService.instance.select();
        setState(() => _sttProvider = id);
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFFEAFBF0)
              : cs.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? const Color(0xFF28C76F)
                : cs.outlineVariant.withValues(alpha: 0.55),
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: selected
                      ? const Color(0xFF1E9E54)
                      : cs.onSurfaceVariant,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (extra != null) ...[
              const SizedBox(height: 10),
              extra,
            ],
            if (keyController != null) ...[
              const SizedBox(height: 10),
              TextField(
                controller: keyController,
                obscureText: _obscureSttKey,
                decoration: InputDecoration(
                  hintText: keyHint,
                  isDense: true,
                  filled: true,
                  fillColor: Colors.white,
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureSttKey ? Icons.visibility_off : Icons.visibility,
                      size: 18,
                    ),
                    onPressed: () =>
                        setState(() => _obscureSttKey = !_obscureSttKey),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _buildChangelogSection(ColorScheme cs) {
    const logs = [
      (
        'V6.2.0',
        '2027-01-01',
        '4 选 1 极速语音识别引擎、纯净双语朗读与切水果 120Hz 慢速修复',
        [
          '新增「4 选 1 语音识别引擎」：支持本地离线 0.3 秒极速识别（永久免费）、阿里云百炼通义千问 ASR（国内 1~2 秒）、Groq 与硅基流动，点选单选框即切且各家 API Key 独立保存互不覆盖',
          '彻底修复新词英汉双语朗读念出 pron./excl./n./v. 等英文词性前缀的问题，并默认开启纯净双语朗读',
          '重构词汇果切物理引擎为真实时间差驱动，彻底解决 120Hz 高刷屏水果飞太快的问题，单波优雅滞空约 5.5 秒从容切词',
        ],
      ),
      (
        'V6.1.0',
        '2026-12-28',
        '独立 3D 游戏大厅、4 款物理新游戏、实时计时与自由复习中心',
        [
          '底部导航升级为 4 栏，新增独立「🎮 游戏大厅」与全部 7 款游戏 3D 实景海报封面',
          '上线 4 款全新 3D 物理复习游戏：「词塔弹弓」（真拉弓抛物线、每题1次机会错3次重来）、「词汇果切」（12种水果慢速抛飞、划屏一刀两半只切对的）、「词箱归位」（无按键点/滑推3D木箱、每关3~4词）、「天降接词」（3D举篮熊猫敏捷接词）',
          '中英配对消消乐升级为 3D 阳光桌布与立体浮雕词牌 UI',
          '学习时长改为前台每 15 秒实时刷新，无需切后台即可看到首页进度环增长',
          '合并重复火苗，全界面只保留最顶栏唯一 🔥（点开可看连续天数、累计总打卡天数及每日学习明细）',
          '重学旧课、自由复习、实战与玩游戏全部自动计入今日打卡',
          '新增独立「🔄 自由复习中心」：支持只复习昨天、自选之前课程、全部已学词打乱随机抽查、遗忘曲线到期词优先',
        ],
      ),
      (
        'V6.0.0',
        '2026-12-27',
        '3D 趣味闯关游戏、今日任务打卡日历与设置分组重构',
        [
          '上线两款 3D 高清精绘复习游戏：「警匪极速追击」与「词汇打地鼠」',
          '内置 10 条原创离线卡通人声嘲讽与通关配音包；游戏选对即时朗读英文原声',
          '首页新增「今日任务」动态卡片与任意自定义学习时长目标',
          '彻底修复每日提醒在正在学习或今日已打卡时仍误弹的 Bug',
          '设置页重构为 6 大分组子菜单，新增本地新词英汉双语朗读开关与版本更新记录',
        ],
      ),
      (
        'V5.0.0',
        '2026-12-26',
        '180 天全量扩容、遗忘曲线记忆唤醒与双端云构建',
        [
          '修复第 11 天后对话重复问题，全量扩充 180 天课程至每日 8 词 + 2 段独立情景对话',
          '上线艾宾浩斯遗忘曲线（Lv.0~Lv.5），支持课前旧词热身、AI 双模式加练与记忆唤醒专场',
          '搭建 Android APK + iOS IPA 双平台自动化构建与发布通道',
        ],
      ),
      (
        'V4.8.1',
        '2026-12-25',
        '本地 11 位真人音色全开放 & 实战多角度问答升级',
        [
          '开放本地神经网络语音引擎全部 11 位男女/英美真人音色，支持设置内一键试听切换',
          '实战中心升级为 6 步造句拓展 + 多角度情景问答，支持 AI 一键换新题',
        ],
      ),
      (
        'V4.5 - V4.7',
        '2026-12-24',
        '自研极轻音效、同 Wi-Fi 自动双向同步与零卡顿优化',
        [
          '自研现代极轻点击音与轻柔录音提示音，内外部触感与音效全面独立开关',
          '支持同一 Wi-Fi 下手机与平板打开即自动双向合并学习进度',
          '新增拼写提示巩固、单点任意单词朗读，语音合成移入后台线程彻底消除翻页卡顿',
        ],
      ),
      (
        'V4.0 - V4.3',
        '2026-12-20',
        '沉浸式一页一题盲盒学习流与多教材体系',
        [
          '重构主线学习为「一页一题」无剧透盲盒闯关，新词、拼写、听选与对话无缝衔接',
          '上线多套系统教材与 AI 定制专属课程，支持待巩固、词汇本、错题本与闪卡手册',
        ],
      ),
      (
        'V3.0',
        '2026-12-12',
        '平板远场收音增强与离线神经网络发音',
        [
          '针对平板桌面录音优化 PCM 自动增益放大与静音保护，口语跟读识别更准确',
          '引入本地离线神经网络英语发音引擎，告别机械合成音',
        ],
      ),
      (
        'V1.0 - V2.0',
        '2026-11-24',
        '开口说 EchoPop 初始版本发布',
        [
          '完成 180 天零基础英语开口路线图、AI 外教情景对话、离线词典与 ZIP 离线备份迁移',
        ],
      ),
    ];

    return [
      for (final log in logs)
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: cs.surfaceContainerLow,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: log.$1 == 'V6.2.0'
                  ? const Color(0xFF28C76F).withValues(alpha: 0.65)
                  : cs.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: log.$1 == 'V6.2.0'
                          ? const Color(0xFF28C76F)
                          : cs.primaryContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      log.$1,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 12,
                        color: log.$1 == 'V6.2.0'
                            ? Colors.white
                            : cs.onPrimaryContainer,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    log.$2,
                    style: TextStyle(
                      fontSize: 12,
                      color: cs.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                log.$3,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                ),
              ),
              const SizedBox(height: 8),
              for (final b in log.$4)
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '• ',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF28C76F),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          b,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
    ];
  }
}
