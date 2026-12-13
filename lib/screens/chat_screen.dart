import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../models/chat_message.dart';
import '../models/lesson.dart';
import '../models/stage_models.dart';
import '../services/ai_chat_service.dart';
import '../services/storage_service.dart';
import '../services/voice_service.dart';

/// V3.0 Voice-First AI Practical Chat:
/// - Giant "按住说话，松手直发" button with real-time offline English subtitles (0.2s!)
/// - Optional 1-tap toggle to "中英混说" (SiliconFlow) or Keyboard typing
/// - Visual 3-Step Mission Progress Strip at top
/// - Always-visible 2 Rescue Hint Capsules above mic (never run out of things to say!)
/// - Human neural voice replies + never auto-plays on cold app startup!
class ChatTab extends StatefulWidget {
  final List<Lesson> lessons;
  final Lesson? activeLesson;
  final bool isTabVisible;
  final AppSettings settings;
  final StorageService storage;
  final VoiceService voice;
  final VoidCallback onDataChanged;
  final void Function(Lesson? lesson) onSelectLesson;

  const ChatTab({
    super.key,
    required this.lessons,
    required this.activeLesson,
    required this.isTabVisible,
    required this.settings,
    required this.storage,
    required this.voice,
    required this.onDataChanged,
    required this.onSelectLesson,
  });

  @override
  State<ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends State<ChatTab> {
  final AiChatService _ai = AiChatService();
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  final List<ChatMessage> _messages = [];
  final Set<String> _revealedZhIds = {};
  final Set<String> _revealedEnIds = {};

  List<ChatHint> _hints = [];
  bool _isSending = false;
  bool _isHoldingMic = false;
  bool _isCloudTranscribing = false;
  bool _mixedCnEnMode = false; // false = Local pure-English instant streaming, true = SiliconFlow mixed
  bool _keyboardMode = false;
  String _livePartialText = '';
  bool _goalAchieved = false;
  int? _loadedLessonDay;

  @override
  void initState() {
    super.initState();
    _resetConversation(allowAutoSpeak: false);
  }

  @override
  void didUpdateWidget(covariant ChatTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.activeLesson?.day != _loadedLessonDay) {
      _resetConversation(allowAutoSpeak: widget.isTabVisible);
    }
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    widget.voice.stopSpeaking();
    widget.voice.stopRecording();
    super.dispose();
  }

  String get _sessionKey =>
      widget.activeLesson != null ? 'day_${widget.activeLesson!.day}' : 'free';

  void _resetConversation({bool allowAutoSpeak = false, bool forceClear = false}) {
    _loadedLessonDay = widget.activeLesson?.day;
    _messages.clear();
    _revealedZhIds.clear();
    _revealedEnIds.clear();
    _goalAchieved = false;
    _livePartialText = '';

    final lesson = widget.activeLesson;
    if (forceClear) {
      widget.storage.clearChatHistory(_sessionKey);
    }

    // Load saved chat history if present!
    final saved = forceClear
        ? const <ChatMessage>[]
        : widget.storage.getChatHistory(_sessionKey);

    if (saved.isNotEmpty) {
      _messages.addAll(saved);
      if (lesson != null) {
        _hints = lesson.chunks
            .take(2)
            .map((c) => ChatHint(en: c.exampleEn, zh: c.exampleZh))
            .toList();
      } else {
        _hints = const [
          ChatHint(en: "Pretty good! I'm just chilling today.", zh: '挺好的！今天在家放松。'),
          ChatHint(en: "A bit tired, today was rough.", zh: '有点累，今天太难熬了。'),
        ];
      }
      setState(() {});
      _scrollToBottom();
      return;
    }

    if (lesson != null) {
      final firstMsg = ChatMessage(
        id: 'init_${lesson.day}',
        isUser: false,
        textEn: lesson.openingLineEn,
        textZh: lesson.openingLineZh,
      );
      _messages.add(firstMsg);
      _hints = lesson.chunks
          .take(2)
          .map((c) => ChatHint(en: c.exampleEn, zh: c.exampleZh))
          .toList();
      if (allowAutoSpeak && widget.settings.autoPlayAiVoice) {
        widget.voice.speak(lesson.openingLineEn, slow: !widget.settings.isHardMode);
      }
    } else {
      final firstMsg = ChatMessage(
        id: 'init_free',
        isUser: false,
        textEn:
            "Hey! How's your day going? We can chat about anything—coffee, movies, work, or travel!",
        textZh: '嗨！今天过得怎么样？咱们可以随便聊——咖啡、电影、工作或者旅行都行！',
      );
      _messages.add(firstMsg);
      _hints = const [
        ChatHint(en: "Pretty good! I'm just chilling today.", zh: '挺好的！今天在家放松。'),
        ChatHint(en: "A bit tired, today was rough.", zh: '有点累，今天太难熬了。'),
      ];
    }
    setState(() {});
  }

  void _showScenarioPicker() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: 440,
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  '切换实战对话场景（每段聊天记录自动保存）',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
              ListTile(
                leading: const CircleAvatar(child: Text('💬')),
                title: const Text('自由日常闲聊'),
                subtitle: const Text('不限主题，随便聊工作、生活、吐槽'),
                selected: widget.activeLesson == null,
                onTap: () {
                  Navigator.pop(ctx);
                  widget.onSelectLesson(null);
                },
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView.builder(
                  itemCount: widget.lessons.length,
                  itemBuilder: (_, i) {
                    final l = widget.lessons[i];
                    final hasHistory =
                        widget.storage.getChatHistory('day_${l.day}').length > 1;
                    return ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        radius: 15,
                        child: Text('${l.day}', style: const TextStyle(fontSize: 12)),
                      ),
                      title: Text('Day ${l.day} · ${l.title}'),
                      subtitle: Text(l.scenarioTitle),
                      trailing: hasHistory
                          ? const Text('📜有记录', style: TextStyle(fontSize: 11))
                          : null,
                      selected: widget.activeLesson?.day == l.day,
                      onTap: () {
                        Navigator.pop(ctx);
                        widget.onSelectLesson(l);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  int get _userTurns => _messages.where((m) => m.isUser).length;

  Future<void> _sendMessage([String? overrideText]) async {
    final text = (overrideText ?? _inputCtrl.text).trim();
    if (text.isEmpty || _isSending) return;

    _inputCtrl.clear();
    final userMsg = ChatMessage(
      id: 'u_${DateTime.now().microsecondsSinceEpoch}',
      isUser: true,
      textEn: text,
    );

    setState(() {
      _messages.add(userMsg);
      _isSending = true;
      _livePartialText = '';
    });
    _scrollToBottom();

    try {
      final todayStages = widget.activeLesson != null
          ? widget.storage.getStagesForLesson(widget.activeLesson!)
          : const <LessonStage>[];
      final reply = await _ai.sendTurn(
        settings: widget.settings,
        lesson: widget.activeLesson,
        todayStages: todayStages,
        history: _messages.sublist(0, _messages.length - 1),
        userInput: text,
      );

      if (!mounted) return;
      setState(() {
        final idx = _messages.indexWhere((m) => m.id == userMsg.id);
        if (idx != -1 && reply.userFeedback != null) {
          _messages[idx] = _messages[idx].copyWith(feedback: reply.userFeedback);
        }

        _messages.add(
          ChatMessage(
            id: 'a_${DateTime.now().microsecondsSinceEpoch}',
            isUser: false,
            textEn: reply.aiReplyEn,
            textZh: reply.aiReplyZh,
          ),
        );
        if (reply.hints.isNotEmpty) _hints = reply.hints;
        _isSending = false;
        if ((reply.goalAchieved || _userTurns >= 4) && !_goalAchieved) {
          _goalAchieved = true;
          if (widget.activeLesson != null) {
            widget.storage.markDayCompleted(widget.activeLesson!.day);
            widget.storage.recordStudyToday();
            widget.onDataChanged();
          }
        }
      });

      _scrollToBottom();
      await widget.storage.saveChatHistory(_sessionKey, _messages);
      if (widget.settings.autoPlayAiVoice) {
        widget.voice.speak(reply.aiReplyEn, slow: !widget.settings.isHardMode);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('AI 回复出错：$e')),
      );
    }
  }

  // ---- Hold-to-Speak & Release-to-Auto-Send via Groq Whisper ----

  Future<void> _onHoldStart() async {
    if (_isSending || _isCloudTranscribing || _isHoldingMic) return;
    setState(() {
      _livePartialText = '';
      _isHoldingMic = true;
    });

    final ok = await widget.voice.startRecording(tag: 'chat_groq');
    if (!ok && mounted) {
      setState(() => _isHoldingMic = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先授予麦克风权限')),
      );
    }
  }

  Future<void> _onHoldEnd() async {
    if (!_isHoldingMic) return;
    setState(() => _isHoldingMic = false);

    final path = await widget.voice.stopRecording();
    if (path == null || !mounted) return;
    if (!widget.settings.hasSttKey) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('请先点右上角 ⚙️ 设置 → 点击「⚡ Groq 免费满血 Whisper」并填入你的 Groq API Key'),
        ),
      );
      return;
    }

    setState(() => _isCloudTranscribing = true);
    try {
      final text = await widget.voice.transcribeAudioCloud(
        path,
        widget.settings,
        forceEnglish: !_mixedCnEnMode,
      );
      if (!mounted) return;
      setState(() => _isCloudTranscribing = false);
      if (text.isNotEmpty) {
        await _sendMessage(text);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('没听清声音，请按住按钮大声说完再松手哦')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isCloudTranscribing = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _savePhrase(String en, String zh, String note) async {
    final tag = widget.activeLesson != null
        ? 'Day ${widget.activeLesson!.day} · ${widget.activeLesson!.title}'
        : '自由闲聊';
    final added = await widget.storage.addPhraseCard(
      enText: en,
      zhText: zh,
      tag: tag,
      note: note,
    );
    widget.onDataChanged();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(added ? '已收藏到「收藏语料」' : '这句已经收藏过啦'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent + 140,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final lesson = widget.activeLesson;
    final turns = _userTurns;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: Column(
          children: [
            // Top Mission Progress Strip
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
              color: cs.surfaceContainerLow,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          lesson != null
                              ? 'Day ${lesson.day} · ${lesson.scenarioTitle}'
                              : '自由日常闲聊（难度 ${widget.settings.level}）',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                        onPressed: _showScenarioPicker,
                        icon: const Icon(Icons.swap_horiz_rounded, size: 17),
                        label: const Text('切场景'),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: '清空并重开本轮对话',
                        onPressed: () =>
                            _resetConversation(allowAutoSpeak: false, forceClear: true),
                        icon: const Icon(Icons.refresh_rounded, size: 20),
                      ),
                    ],
                  ),
                  if (lesson != null) ...[
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        _missionPill(cs, '1. 开口破冰', turns >= 1),
                        _missionPill(cs, '2. 互动交流', turns >= 2),
                        _missionPill(cs, '3. 达成场景目标', _goalAchieved),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            // Chat Messages
            Expanded(
              child: ListView.builder(
                controller: _scrollCtrl,
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                itemCount: _messages.length + (_isSending ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index == _messages.length) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 10),
                          Text('AI 正在组织回复与地道润色...'),
                        ],
                      ),
                    );
                  }
                  final msg = _messages[index];
                  return msg.isUser
                      ? _buildUserBubble(context, msg)
                      : _buildAiBubble(context, msg);
                },
              ),
            ),

            // Live Streaming Subtitle Preview while holding mic!
            if (_isHoldingMic || _isCloudTranscribing)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                color: cs.primaryContainer.withValues(alpha: 0.65),
                child: Text(
                  _isCloudTranscribing
                      ? '☁️ 正在识别中英混说语音...'
                      : (_mixedCnEnMode
                          ? '🎙️ 正在录音（中英混说），松手自动发送...'
                          : (_livePartialText.isEmpty
                              ? '⚡ 正在听你说英文，松手直接发送...'
                              : '⚡ $_livePartialText')),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: cs.onPrimaryContainer,
                  ),
                ),
              ),

            // Always-Visible 2 Rescue Hint Capsules (Zero cold-silence!)
            if (_hints.isNotEmpty && !_isHoldingMic)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerLow,
                  border: Border(
                    top: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.4)),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '💡 不知道怎么接？点喇叭听完照着念，或直接点胶囊发送：',
                      style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 6),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _hints.take(2).map((h) {
                          return Container(
                            margin: const EdgeInsets.only(right: 8),
                            decoration: BoxDecoration(
                              color: cs.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: cs.outlineVariant.withValues(alpha: 0.7),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(Icons.volume_up_rounded,
                                      size: 18, color: cs.primary),
                                  onPressed: () =>
                                      widget.voice.speak(h.en, slow: true),
                                ),
                                InkWell(
                                  onTap: _isSending ? null : () => _sendMessage(h.en),
                                  borderRadius: BorderRadius.circular(14),
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(0, 6, 12, 6),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          h.en,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          h.zh,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: cs.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),

            // Bottom Voice-First Control Bar (Giant Hold-to-Speak + Mode Pill + Keyboard)
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                decoration: BoxDecoration(
                  color: cs.surface,
                  border: Border(
                    top: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.45)),
                  ),
                ),
                child: _keyboardMode
                    ? Row(
                        children: [
                          IconButton(
                            tooltip: '切回按住说话',
                            onPressed: () => setState(() => _keyboardMode = false),
                            icon: const Icon(Icons.mic_rounded),
                          ),
                          Expanded(
                            child: TextField(
                              controller: _inputCtrl,
                              autofocus: true,
                              textInputAction: TextInputAction.send,
                              onSubmitted: (_) => _sendMessage(),
                              decoration: InputDecoration(
                                hintText: '打字聊天（中英混说也可以）',
                                isDense: true,
                                filled: true,
                                fillColor:
                                    cs.surfaceContainerHighest.withValues(alpha: 0.5),
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 10),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(22),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton.filled(
                            onPressed: _isSending ? null : () => _sendMessage(),
                            icon: const Icon(Icons.send_rounded, size: 18),
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          // 1-tap toggle: Pure English Instant vs Mixed CN/EN
                          InkWell(
                            onTap: () =>
                                setState(() => _mixedCnEnMode = !_mixedCnEnMode),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 10),
                              decoration: BoxDecoration(
                                color: cs.surfaceContainerHighest
                                    .withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                _mixedCnEnMode ? '🌏 混说' : '⚡ 英文',
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          // Giant Hold-to-Speak & Release-to-Send Button!
                          Expanded(
                            child: Listener(
                              onPointerDown: (_) => _onHoldStart(),
                              onPointerUp: (_) => _onHoldEnd(),
                              onPointerCancel: (_) => _onHoldEnd(),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 120),
                                height: 48,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: _isHoldingMic ? cs.error : cs.primary,
                                  borderRadius: BorderRadius.circular(24),
                                  boxShadow: [
                                    BoxShadow(
                                      color: (_isHoldingMic ? cs.error : cs.primary)
                                          .withValues(alpha: 0.3),
                                      blurRadius: _isHoldingMic ? 12 : 4,
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      _isHoldingMic
                                          ? Icons.graphic_eq_rounded
                                          : Icons.mic_rounded,
                                      color: _isHoldingMic
                                          ? cs.onError
                                          : cs.onPrimary,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      _isHoldingMic
                                          ? '松开手指，立即发送给 AI'
                                          : '按住说话 · 松手直发',
                                      style: TextStyle(
                                        color: _isHoldingMic
                                            ? cs.onError
                                            : cs.onPrimary,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            tooltip: '切换打字',
                            onPressed: () => setState(() => _keyboardMode = true),
                            icon: const Icon(Icons.keyboard_alt_outlined),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _missionPill(ColorScheme cs, String label, bool done) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: done
            ? Colors.green.withValues(alpha: 0.16)
            : cs.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '${done ? "✅" : "☐"} $label',
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: done ? Colors.green.shade800 : cs.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _buildAiBubble(BuildContext context, ChatMessage msg) {
    final cs = Theme.of(context).colorScheme;
    final hideEn =
        widget.settings.blindListening && !_revealedEnIds.contains(msg.id);
    final showZh = _revealedZhIds.contains(msg.id);

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14, right: 42),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHigh,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(6),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(18),
            bottomRight: Radius.circular(18),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hideEn)
              InkWell(
                onTap: () => setState(() => _revealedEnIds.add(msg.id)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.headphones_rounded, size: 18, color: cs.primary),
                    const SizedBox(width: 6),
                    Text(
                      '盲听模式：点此显示英文',
                      style: TextStyle(color: cs.primary, fontSize: 13.5),
                    ),
                  ],
                ),
              )
            else
              Text(msg.textEn, style: const TextStyle(fontSize: 15.5, height: 1.4)),
            if (showZh && msg.textZh.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                msg.textZh,
                style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 4,
              children: [
                _miniChip(
                  icon: Icons.volume_up_rounded,
                  label: '真人朗读',
                  onTap: () => widget.voice.speak(msg.textEn, slow: false),
                ),
                _miniChip(
                  icon: Icons.slow_motion_video_rounded,
                  label: '慢速',
                  onTap: () => widget.voice.speak(msg.textEn, slow: true),
                ),
                if (msg.textZh.isNotEmpty)
                  _miniChip(
                    icon: Icons.translate_rounded,
                    label: showZh ? '隐藏翻译' : '翻译',
                    onTap: () => setState(() {
                      if (showZh) {
                        _revealedZhIds.remove(msg.id);
                      } else {
                        _revealedZhIds.add(msg.id);
                      }
                    }),
                  ),
                _miniChip(
                  icon: Icons.star_border_rounded,
                  label: '收藏',
                  onTap: () => _savePhrase(msg.textEn, msg.textZh, 'AI 实战例句'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUserBubble(BuildContext context, ChatMessage msg) {
    final cs = Theme.of(context).colorScheme;
    final fb = msg.feedback;

    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14, left: 42),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: cs.primary,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(6),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(18),
                ),
              ),
              child: Text(
                msg.textEn,
                style: TextStyle(color: cs.onPrimary, fontSize: 15),
              ),
            ),
            if (fb != null && fb.betterExpression.isNotEmpty) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: cs.tertiaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          fb.isNatural
                              ? Icons.thumb_up_alt_rounded
                              : Icons.auto_awesome_rounded,
                          size: 14,
                          color: cs.tertiary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          fb.isNatural ? '表达很自然！' : '更地道说法：',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: cs.tertiary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      fb.betterExpression,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                    if (fb.tip.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        fb.tip,
                        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _miniChip(
                          icon: Icons.volume_up_rounded,
                          label: '听地道读音',
                          onTap: () =>
                              widget.voice.speak(fb.betterExpression, slow: false),
                        ),
                        const SizedBox(width: 6),
                        _miniChip(
                          icon: Icons.star_border_rounded,
                          label: '收藏',
                          onTap: () =>
                              _savePhrase(fb.betterExpression, msg.textEn, fb.tip),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _miniChip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: cs.onSurfaceVariant),
            const SizedBox(width: 3),
            Text(label, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}
