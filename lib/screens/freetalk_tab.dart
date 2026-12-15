import 'dart:math';
import 'package:flutter/material.dart';
import '../data/course_catalog.dart';
import '../models/app_settings.dart';
import '../models/chat_message.dart';
import '../models/course_models.dart';
import '../models/lesson.dart';
import '../models/stage_models.dart';
import '../services/ai_chat_service.dart';
import '../services/feedback_service.dart';
import '../services/storage_service.dart';
import '../services/voice_service.dart';

/// 沉浸式真人外教「学 → 练 → 用」情景实战页 + 自由 AI 畅聊双模式：
/// - 6 位高清真人写实外教随时一键切换（Kokoro 真人声学引擎男女/英美/少年音色独立匹配）
/// - 顶部 [学] [练] [用] 进度胶囊灯 + 右上角「开口 X次」激励角标
/// - 补全句子支持「👆 点选词块 ⇄ ⌨️ 键盘手打拼写」双模式切换
/// - 每节实战完成必出「📊 实战评价报告 + 🎯 围绕薄弱点强化加练」
class FreeTalkTab extends StatefulWidget {
  final CourseBook activeBook;
  final CourseLesson? activeLesson;
  final AppSettings settings;
  final StorageService storage;
  final VoiceService voice;
  final Future<void> Function(String newTutorId) onChangeTutor;
  final void Function(CourseLesson lesson) onSelectLesson;
  final VoidCallback onDataChanged;

  const FreeTalkTab({
    super.key,
    required this.activeBook,
    required this.activeLesson,
    required this.settings,
    required this.storage,
    required this.voice,
    required this.onChangeTutor,
    required this.onSelectLesson,
    required this.onDataChanged,
  });

  @override
  State<FreeTalkTab> createState() => _FreeTalkTabState();
}

class _FreeTalkTabState extends State<FreeTalkTab> {
  static const int _maxTries = 3;
  final AiChatService _ai = AiChatService();
  final Random _rng = Random();
  final TextEditingController _spellCtrl = TextEditingController();
  final TextEditingController _freeChatCtrl = TextEditingController();

  bool _isFreeChatMode = false; // false = [学·练·用] 引导实战, true = 自由脱稿畅聊

  // Guided [学 -> 练 -> 用] state
  late List<FreeTalkConcept> _concepts;
  int _conceptIdx = 0;
  int _phase = 0; // 0 = 学, 1 = 练, 2 = 用, 3 = 评价报告
  int _speakCounter = 0;

  // Phase 0 [学] state
  String? _learnPickedWord;
  bool _learnFillDone = false;
  bool _useKeyboardSpelling = false;

  // Phase 1 [练] sub-steps (6 rich sentence-building drills!):
  // 0=选正确翻译, 1=听声波选释义, 2=双头像气泡补全对话, 3=词块拼句翻译, 4=跟读例句1, 5=朗读变体句2
  int _practiceStep = 0;
  List<String> _practiceOptions = [];
  String? _practicePicked;
  bool? _practiceOk;
  List<String> _chunkPool = [];
  List<int> _chunkUsedIdx = [];
  int? _lastSpeakScore;
  String? _lastRecPath;
  int _speakTries = 0;
  bool _generatingAiPack = false;

  // Phase 2 [用] dialogue turn index
  int _useTurnIdx = 0;
  final Set<int> _passedUseTurns = {};
  final Set<int> _maskedTutorTurns = {};
  final Set<int> _showZhTutorTurns = {};

  // Shared recording state
  bool _isRecording = false;
  bool _isTranscribing = false;
  String? _sttError;

  // Diagnostic weak points & quick reinforcement
  final List<WeakPointItem> _weakPoints = [];
  bool _inWeakReinforce = false;
  int _weakIdx = 0;

  // Free chat mode state
  final List<ChatMessage> _freeMessages = [];
  List<ChatHint> _freeHints = const [
    ChatHint(en: "Hi! Nice to meet you!", zh: '嗨！很高兴认识你！'),
    ChatHint(en: "Could we practice ordering coffee?", zh: '咱们能练习点咖啡吗？'),
  ];
  bool _sendingFree = false;

  // Kokoro Neural Multi-Speaker Voice Pack state
  double _kokoroProgress = 0.0;
  String? _kokoroStatus;

  CourseLesson get _lesson =>
      widget.activeLesson ?? widget.activeBook.allLessons.first;

  AiTutorProfile get _tutor =>
      AiTutorProfile.byId(widget.settings.activeTutorId);

  @override
  void initState() {
    super.initState();
    _loadLessonConcepts();
  }

  @override
  void didUpdateWidget(covariant FreeTalkTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeLesson?.id != widget.activeLesson?.id ||
        oldWidget.activeBook.id != widget.activeBook.id) {
      _loadLessonConcepts();
    }
  }

  @override
  void dispose() {
    _spellCtrl.dispose();
    _freeChatCtrl.dispose();
    widget.voice.stopSpeaking();
    widget.voice.stopRecording(tailDelayMs: 0);
    super.dispose();
  }

  void _loadLessonConcepts() {
    _concepts = CourseCatalog.resolveFreeTalkConcepts(_lesson);
    _conceptIdx = 0;
    _phase = 0;
    _weakPoints.clear();
    _inWeakReinforce = false;
    _resetLearnState();
    _loadFreeChatHistory();
  }

  void _resetLearnState() {
    _learnPickedWord = null;
    _learnFillDone = false;
    _spellCtrl.clear();
    _sttError = null;
  }

  void _preparePracticeStep(int step) {
    final c = _concepts[_conceptIdx];
    _practiceStep = step;
    _practicePicked = null;
    _practiceOk = null;
    _chunkPool = [];
    _chunkUsedIdx = [];
    _lastSpeakScore = null;
    _lastRecPath = null;
    _speakTries = 0;
    _sttError = null;

    if (step == 0) {
      // 1) 看中文选正确英文翻译整句
      _practiceOptions = <String>{
        c.fillBlankFullEn,
        ...c.wrongPhrases.take(2),
      }.toList()
        ..shuffle(_rng);
    } else if (step == 1) {
      // 2) 听声波选中文释义
      _practiceOptions = <String>{
        c.listenMeaningCorrectZh,
        ...c.listenMeaningWrongsZh.take(2),
      }.toList()
        ..shuffle(_rng);
      widget.voice.speak(c.listenAudioEn, tutor: _tutor);
    } else if (step == 2) {
      // 3) 双头像气泡情景对话补全
      _practiceOptions = <String>{
        c.effectiveDialogReply,
        ...c.effectiveDialogWrongs.take(2),
      }.toList()
        ..shuffle(_rng);
      widget.voice.speak(c.effectiveDialogPrompt, tutor: _tutor);
    } else if (step == 3) {
      // 4) 词块拼句翻译
      final missing = c.chunkMissingWords.isNotEmpty
          ? c.chunkMissingWords
          : [c.fillBlankAnswer];
      _chunkPool = [...missing]..shuffle(_rng);
      _chunkUsedIdx = [];
    } else if (step == 4) {
      // 5) 跟读例句 1
      widget.voice.speak(c.fillBlankFullEn, tutor: _tutor);
      widget.voice.prewarm(c.effectiveAltEn, tutor: _tutor);
    } else if (step == 5) {
      // 6) 朗读变体句 2
      widget.voice.speak(c.effectiveAltEn, tutor: _tutor);
      if (c.useTurns.isNotEmpty) {
        widget.voice.prewarm(c.useTurns.first.tutorEn, tutor: _tutor);
      }
    }
  }

  Future<void> _generateFreshAiDrillPack() async {
    if (_generatingAiPack) return;
    if (!widget.settings.hasApiKey) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先在设置中填入 DeepSeek API Key 即可一键生成全新实战题组')),
      );
      return;
    }
    FeedbackService.instance.select();
    setState(() => _generatingAiPack = true);
    try {
      final fresh = await _ai.generateFreeTalkDrillPack(
        settings: widget.settings,
        lesson: _lesson,
      );
      if (!mounted) return;
      FeedbackService.instance.complete();
      setState(() {
        _concepts = fresh;
        _conceptIdx = 0;
        _phase = 0;
        _weakPoints.clear();
        _inWeakReinforce = false;
        _generatingAiPack = false;
        _resetLearnState();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✨ 已围绕今日所学词生成 ${fresh.length} 组全新实战问答！'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _generatingAiPack = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('生成失败：$e')),
      );
    }
  }

  void _prepareUsePhase() {
    _phase = 2;
    _useTurnIdx = 0;
    _passedUseTurns.clear();
    _speakTries = 0;
    _sttError = null;
    final c = _concepts[_conceptIdx];
    if (c.useTurns.isNotEmpty) {
      widget.voice.speak(c.useTurns.first.tutorEn, tutor: _tutor);
    }
  }

  void _recordWeak(String en, String zh, String reason) {
    if (_weakPoints.any((w) => w.en.toLowerCase() == en.toLowerCase())) return;
    _weakPoints.add(WeakPointItem(
      en: en,
      zh: zh,
      reasonZh: reason,
      isSentence: en.contains(' '),
    ));
  }

  // ---- Tutor Switcher Modal (6 Photorealistic Tutors!) ----

  Future<void> _handleDownloadKokoro() async {
    if (widget.voice.isDownloadingKokoro || widget.voice.isKokoroReady) return;
    FeedbackService.instance.select();
    setState(() {
      _kokoroProgress = 0.02;
      _kokoroStatus = '正在准备下载多角色真人语音包...';
    });
    try {
      await widget.voice.downloadAndInstallKokoroVoicePack(
        onProgress: (p, msg) {
          if (!mounted) return;
          setState(() {
            _kokoroProgress = p;
            _kokoroStatus = msg;
          });
        },
      );
      if (!mounted) return;
      FeedbackService.instance.complete();
      setState(() => _kokoroStatus = null);
      widget.voice.speak(_tutor.greetingEn, tutor: _tutor);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '🎉 多角色真人语音已激活！外教 ${_tutor.name} 现已拥有专属真人嗓音！',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _kokoroStatus = '⚠️ 下载失败：$e（点右侧重试）');
    }
  }

  void _showTutorPicker() {
    FeedbackService.instance.select();
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '🧑‍🏫 切换 AI 外教语伴（音色随人物自动匹配）',
                  style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.voice.isKokoroReady
                      ? '✅ Kokoro 多角色真人声学引擎已激活（男女/英美/少年真嗓音独立匹配）'
                      : '💡 建议先点顶部横幅一键免费激活真人语音包，彻底告别平板默认机械女声',
                  style: TextStyle(
                    fontSize: 12,
                    color: widget.voice.isKokoroReady
                        ? const Color(0xFF1E9E54)
                        : Colors.orange.shade800,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 196,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: AiTutorProfile.all.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (_, i) {
                      final t = AiTutorProfile.all[i];
                      final active = t.id == _tutor.id;
                      return InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () async {
                          FeedbackService.instance.select();
                          await widget.onChangeTutor(t.id);
                          widget.voice.speak(t.greetingEn, tutor: t);
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                        child: Container(
                          width: 136,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: active
                                ? const Color(0xFFE8F8EE)
                                : Theme.of(ctx).colorScheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: active
                                  ? const Color(0xFF28C76F)
                                  : Colors.grey.withValues(alpha: 0.3),
                              width: active ? 2.2 : 1,
                            ),
                          ),
                          child: Column(
                            children: [
                              CircleAvatar(
                                radius: 38,
                                backgroundImage: AssetImage(t.assetPath),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                t.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                              Text(
                                t.roleZh,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Colors.black87,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF28C76F)
                                      .withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  t.badgeZh,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: Color(0xFF1E9E54),
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showLessonPicker() {
    FeedbackService.instance.select();
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: 380,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '选择实战课时（${widget.activeBook.title}）',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              for (final l in widget.activeBook.allLessons)
                ListTile(
                  selected: l.id == _lesson.id,
                  leading: const Icon(Icons.play_circle_outline_rounded),
                  title: Text(l.title),
                  subtitle: Text(l.goalZh, maxLines: 1),
                  onTap: () {
                    Navigator.pop(ctx);
                    widget.onSelectLesson(l);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ---- Speaking Recording Handler for [练] & [用] ----

  Future<void> _toggleSpeakForTarget({
    required String targetEn,
    required String targetZh,
    required VoidCallback onPassedOrExhausted,
  }) async {
    if (_isTranscribing) return;
    if (_isRecording) {
      final path = await widget.voice.stopRecording();
      if (!mounted) return;
      setState(() => _isRecording = false);
      if (path == null) return;
      _lastRecPath = path;

      if (!widget.settings.hasSttKey) {
        setState(() {
          _sttError = '请先在右上角设置填入 Groq 语音识别 API Key';
        });
        return;
      }

      setState(() {
        _isTranscribing = true;
        _sttError = null;
      });

      try {
        final rec = await widget.voice.transcribeAudioCloud(
          path,
          widget.settings,
          forceEnglish: true,
        );
        final res = widget.voice.scorePronunciation(
          target: targetEn,
          recognized: rec,
          audioPath: path,
          settings: widget.settings,
        );
        _speakCounter++;
        _speakTries++;

        final passed =
            res.scorePercent >= widget.settings.speakingPassThreshold;
        if (passed) {
          FeedbackService.instance.correct();
          final boostedDisplayScore = max(89, min(99, res.scorePercent + 10));
          setState(() {
            _isTranscribing = false;
            _lastSpeakScore = boostedDisplayScore;
            _practiceOk = true;
          });
          onPassedOrExhausted();
        } else if (_speakTries < _maxTries) {
          FeedbackService.instance.tap();
          setState(() {
            _isTranscribing = false;
            _lastSpeakScore = res.scorePercent;
            _practiceOk = null;
          });
        } else {
          FeedbackService.instance.wrong();
          _recordWeak(targetEn, targetZh, '跟读 3 次未达标（${res.scorePercent}分）');
          await widget.storage.addMistake(
            lessonDay: _lesson.legacyDay,
            type: 'speak',
            promptZh: targetZh,
            targetEn: targetEn,
          );
          setState(() {
            _isTranscribing = false;
            _lastSpeakScore = res.scorePercent;
            _practiceOk = false;
          });
          onPassedOrExhausted();
        }
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _isTranscribing = false;
          _sttError = '$e';
        });
      }
      return;
    }

    FeedbackService.instance.select();
    final ok = await widget.voice.startRecording(tag: 'ft_speak');
    if (!mounted) return;
    if (ok) {
      setState(() {
        _isRecording = true;
        _sttError = null;
      });
    }
  }

  // ---- Free AI Chat Mode Helpers ----

  void _loadFreeChatHistory() {
    final saved = widget.storage.getChatHistory('ft_${_lesson.id}');
    _freeMessages
      ..clear()
      ..addAll(saved);
    if (_freeMessages.isEmpty) {
      _freeMessages.add(ChatMessage(
        id: 'welcome',
        isUser: false,
        textEn: _tutor.greetingEn,
        textZh: '${_tutor.greetingZh}（本课主题：${_lesson.title}）',
      ));
    }
  }

  Future<void> _sendFreeChatTurn(String text) async {
    final clean = text.trim();
    if (clean.isEmpty || _sendingFree) return;
    _freeChatCtrl.clear();

    final uMsg = ChatMessage(
      id: 'u_${DateTime.now().millisecondsSinceEpoch}',
      isUser: true,
      textEn: clean,
    );
    setState(() {
      _freeMessages.add(uMsg);
      _sendingFree = true;
    });

    try {
      final syntheticLesson = Lesson(
        day: _lesson.legacyDay,
        week: 1,
        weekTitle: widget.activeBook.title,
        title: _lesson.title,
        subtitle: _lesson.subtitleEn,
        level: widget.settings.level,
        isReviewDay: false,
        scenarioTitle: _lesson.title,
        scenarioRole: '${_tutor.name} (${_tutor.roleZh})',
        scenarioPrompt: 'Practice topic: ${_lesson.goalZh}',
        goalZh: _lesson.goalZh,
        goalEn: _lesson.subtitleEn,
        openingLineEn: _tutor.greetingEn,
        openingLineZh: _tutor.greetingZh,
        chunks: const [],
      );
      final stage = LessonStage(
        stageIndex: 1,
        title: _lesson.title,
        words: _lesson.words,
        sentences: const [],
      );
      final reply = await _ai.sendTurn(
        settings: widget.settings,
        lesson: syntheticLesson,
        todayStages: [stage],
        history: _freeMessages.sublist(0, _freeMessages.length - 1),
        userInput: clean,
      );
      if (!mounted) return;
      setState(() {
        final uIdx = _freeMessages.indexWhere((m) => m.id == uMsg.id);
        if (uIdx != -1 && reply.userFeedback != null) {
          _freeMessages[uIdx] =
              _freeMessages[uIdx].copyWith(feedback: reply.userFeedback);
        }
        _freeMessages.add(ChatMessage(
          id: 'a_${DateTime.now().millisecondsSinceEpoch}',
          isUser: false,
          textEn: reply.aiReplyEn,
          textZh: reply.aiReplyZh,
        ));
        if (reply.hints.isNotEmpty) _freeHints = reply.hints;
        _sendingFree = false;
      });
      await widget.storage.saveChatHistory('ft_${_lesson.id}', _freeMessages);
      if (widget.settings.autoPlayAiVoice) {
        widget.voice.speak(reply.aiReplyEn, tutor: _tutor);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _sendingFree = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    // FreeTalk signature warm sage-green studio backdrop (#8BA38A -> #A3B8A2)
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF88A086), Color(0xFF9EB59D)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            children: [
              // Top Stage Bar: [学 | 练 | 用] + Mode Switch + Tutor Picker + 开口X次
              _buildTopHeader(),

              // Photorealistic AI Tutor Portrait Stage
              _buildTutorHeroStage(),

              // Lower Interactive Stage
              Expanded(
                child: _isFreeChatMode
                    ? _buildFreeChatArea()
                    : (_phase == 0
                        ? _buildLearnPhase()
                        : (_phase == 1
                            ? _buildPracticePhase()
                            : (_phase == 2
                                ? _buildUsePhase()
                                : _buildSessionReportPhase()))),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Column(
        children: [
          Row(
            children: [
              // Lesson selector
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _showLessonPicker,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 130),
                        child: Text(
                          _lesson.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.arrow_drop_down_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              // [学] [练] [用] Pills!
              if (!_isFreeChatMode)
                Row(
                  children: [
                    _phasePill('学', _phase == 0),
                    const SizedBox(width: 6),
                    _phasePill('练', _phase == 1),
                    const SizedBox(width: 6),
                    _phasePill('用', _phase == 2),
                  ],
                ),
              const Spacer(),
              // Switch between Guided [学练用] and Free Chat
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  FeedbackService.instance.select();
                  setState(() => _isFreeChatMode = !_isFreeChatMode);
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.24),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    _isFreeChatMode ? '🎯 切回学·练·用' : '💬 自由畅聊',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              // Tutor switcher pill
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _showTutorPicker,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.switch_account_rounded,
                        color: Colors.white,
                        size: 15,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '外教：${_tutor.name}（点此换人）',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              // 开口 X次 badge
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _generatingAiPack ? null : _generateFreshAiDrillPack,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF39D98A).withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFF7CE89E).withValues(alpha: 0.7),
                    ),
                  ),
                  child: Text(
                    _generatingAiPack ? '生成中...' : '✨ AI换新题',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '开口 $_speakCounter 次',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          if (!widget.voice.isKokoroReady) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.26),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0xFF7CE89E).withValues(alpha: 0.65),
                ),
              ),
              child: widget.voice.isDownloadingKokoro
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _kokoroStatus ?? '正在下载多角色真人语音包...',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: _kokoroProgress.clamp(0.02, 1.0),
                            minHeight: 5,
                            backgroundColor: Colors.white24,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              Color(0xFF39D98A),
                            ),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        const Icon(
                          Icons.record_voice_over_rounded,
                          color: Color(0xFF7CE89E),
                          size: 17,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _kokoroStatus ??
                                '解锁男女/少年 6 位真人嗓音（免费离线 ~98MB，告别机械音）',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: _handleDownloadKokoro,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF39D98A),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              '一键激活',
                              style: TextStyle(
                                color: Colors.black87,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _phasePill(String label, bool active) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: active
            ? Colors.white.withValues(alpha: 0.36)
            : Colors.black.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(16),
        border: active ? Border.all(color: Colors.white, width: 1.4) : null,
      ),
      child: Text(
        label,
        style: TextStyle(
          color: active ? Colors.white : Colors.white70,
          fontWeight: FontWeight.bold,
          fontSize: 13,
        ),
      ),
    );
  }

  Widget _buildTutorHeroStage() {
    // Compact when keyboard pops up so small iPhone screen never clips questions!
    final kbOpen = MediaQuery.of(context).viewInsets.bottom > 80;
    if (kbOpen) return const SizedBox(height: 4);

    return GestureDetector(
      onTap: _showTutorPicker,
      child: SizedBox(
        height: 156,
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Image.asset(
                _tutor.assetPath,
                height: 152,
                width: 170,
                fit: BoxFit.cover,
              ),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                height: 26,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF93AA91).withValues(alpha: 0.0),
                      const Color(0xFF93AA91),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---- PHASE 0: [学] (FreeTalk Screenshots 15, 16, 17, 27) ----

  Widget _buildLearnPhase() {
    final c = _concepts[_conceptIdx];
    final wordOptions = [
      (word: c.wrongWord, zh: c.wrongPosZh, isRight: false),
      (word: c.targetWord, zh: c.targetPosZh, isRight: true),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
      children: [
        // Card 1: Situation discovery & 2-card choice
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF3F5F3),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                c.situationPromptZh,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.black87,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: wordOptions.map((opt) {
                  final picked = _learnPickedWord == opt.word;
                  final rightPicked = picked && opt.isRight;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () {
                          if (opt.isRight) {
                            FeedbackService.instance.correct();
                            widget.voice.speak(opt.word, tutor: _tutor);
                            setState(() => _learnPickedWord = opt.word);
                          } else {
                            FeedbackService.instance.wrong();
                            _recordWeak(c.targetWord, c.targetPosZh, '初学选词误选');
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                SnackBar(
                                  content: Text('再想想看，「${c.targetWord}」才是正确表达哦'),
                                  duration: const Duration(seconds: 1),
                                ),
                              );
                          }
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(
                            vertical: 18,
                            horizontal: 10,
                          ),
                          decoration: BoxDecoration(
                            gradient: rightPicked
                                ? const LinearGradient(
                                    colors: [
                                      Color(0xFF39D98A),
                                      Color(0xFF7CE89E),
                                    ],
                                  )
                                : null,
                            color: rightPicked ? null : Colors.white,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            children: [
                              Text(
                                opt.word,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.black87,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                opt.zh,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),

        // Card 2: Sentence Completion (Tap Chip OR Manual Keyboard Typing!)
        if (_learnPickedWord == c.targetWord) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F5F3),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      '试着补全句子：',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14.5,
                        color: Colors.black87,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () {
                        FeedbackService.instance.select();
                        setState(
                          () => _useKeyboardSpelling = !_useKeyboardSpelling,
                        );
                      },
                      icon: Icon(
                        _useKeyboardSpelling
                            ? Icons.touch_app_rounded
                            : Icons.keyboard_alt_outlined,
                        size: 16,
                      ),
                      label: Text(
                        _useKeyboardSpelling ? '切换点选' : '⌨️ 手打拼写',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: 16,
                    horizontal: 14,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      Text(
                        _learnFillDone
                            ? c.fillBlankFullEn
                            : c.fillBlankTemplate,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          color: _learnFillDone
                              ? const Color(0xFF1E9E54)
                              : Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        c.fillBlankZh,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (_learnFillDone)
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.check_box_rounded,
                        color: Color(0xFF28C76F),
                        size: 20,
                      ),
                      SizedBox(width: 6),
                      Text(
                        '干得漂亮！',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  )
                else if (_useKeyboardSpelling)
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _spellCtrl,
                          decoration: InputDecoration(
                            hintText: '输入单词（如 ${c.fillBlankAnswer}）',
                            filled: true,
                            fillColor: Colors.white,
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onSubmitted: (_) => _checkLearnSpelling(c),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF28C76F),
                        ),
                        onPressed: () => _checkLearnSpelling(c),
                        child: const Text('确定'),
                      ),
                    ],
                  )
                else
                  Center(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: () {
                        FeedbackService.instance.correct();
                        widget.voice.speak(c.fillBlankFullEn, tutor: _tutor);
                        setState(() => _learnFillDone = true);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 28,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                        child: Text(
                          c.fillBlankAnswer,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],

        if (_learnFillDone) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Great! 现在让我们开始练习吧！',
                    style: TextStyle(color: Colors.white, fontSize: 14),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => widget.voice.speak(
                    "Great! Let's start practicing now!",
                    tutor: _tutor,
                  ),
                  icon: const Icon(
                    Icons.volume_up_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 50,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF39D98A),
                foregroundColor: Colors.black87,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(26),
                ),
              ),
              onPressed: () {
                FeedbackService.instance.tap();
                setState(() {
                  _phase = 1;
                  _preparePracticeStep(0);
                });
              },
              child: const Text(
                '继续下一环节',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ],
    );
  }

  void _checkLearnSpelling(FreeTalkConcept c) {
    final typed = _spellCtrl.text.trim();
    if (typed.isEmpty) return;
    if (typed.toLowerCase() == c.fillBlankAnswer.toLowerCase()) {
      FeedbackService.instance.correct();
      widget.voice.speak(c.fillBlankFullEn, tutor: _tutor);
      setState(() => _learnFillDone = true);
    } else {
      FeedbackService.instance.wrong();
      _recordWeak(c.targetWord, c.targetPosZh, '手打拼写曾误拼为 "$typed"');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('拼写差一点哦，正确拼法是 ${c.fillBlankAnswer}'),
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  // ---- PHASE 1: [练] (White Bottom Drawer Card — 6 Sentence-Expansion Drills!) ----

  Widget _buildPracticePhase() {
    final c = _concepts[_conceptIdx];
    final titles = [
      '请选择正确的翻译',
      '请选出所听内容的释义',
      '请选择正确的表达补全对话',
      '请翻译句子',
      '请跟读句子',
      '请朗读完整句子',
    ];
    final missingTarget = c.chunkMissingWords.isNotEmpty
        ? c.chunkMissingWords
        : [c.fillBlankAnswer];

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 24),
        children: [
          Row(
            children: [
              Container(
                width: 4,
                height: 18,
                decoration: BoxDecoration(
                  color: const Color(0xFF28C76F),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                titles[_practiceStep],
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Colors.black87,
                ),
              ),
              const Spacer(),
              Text(
                '${_practiceStep + 1}/6',
                style: const TextStyle(color: Colors.grey, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 22),

          if (_practiceStep <= 2) ...[
            if (_practiceStep == 0)
              Center(
                child: Text(
                  c.fillBlankZh,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    color: Colors.black87,
                  ),
                ),
              )
            else if (_practiceStep == 1)
              Center(
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    FeedbackService.instance.innerTap();
                    widget.voice.speak(c.listenAudioEn, tutor: _tutor);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF4F6F5),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.volume_up_rounded,
                          color: Color(0xFF6E8B74),
                          size: 26,
                        ),
                        SizedBox(width: 12),
                        Text(
                          'ılıl||ılıl||ılı',
                          style: TextStyle(
                            fontSize: 20,
                            letterSpacing: 2,
                            color: Color(0xFF6E8B74),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else ...[
              // Step 2: Dual-avatar chat bubble dialogue completion!
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundImage: AssetImage(_tutor.assetPath),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        FeedbackService.instance.innerTap();
                        widget.voice
                            .speak(c.effectiveDialogPrompt, tutor: _tutor);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF6F7F8),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.black12),
                        ),
                        child: Text(
                          c.effectiveDialogPrompt,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: _practiceOk == true
                            ? const Color(0xFFE6F9ED)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _practiceOk == true
                              ? const Color(0xFF28C76F)
                              : Colors.black12,
                        ),
                      ),
                      child: Text(
                        _practiceOk == true
                            ? c.effectiveDialogReply
                            : '____  ____  ____',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: _practiceOk == true
                              ? const Color(0xFF1E9E54)
                              : Colors.black45,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const CircleAvatar(
                    radius: 18,
                    backgroundColor: Color(0xFFE6F9ED),
                    child: Icon(
                      Icons.person_rounded,
                      color: Color(0xFF1E9E54),
                      size: 20,
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 22),
            for (final opt in _practiceOptions)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: _practiceOk == true
                      ? null
                      : () {
                          final expected = _practiceStep == 0
                              ? c.fillBlankFullEn
                              : (_practiceStep == 1
                                  ? c.listenMeaningCorrectZh
                                  : c.effectiveDialogReply);
                          final ok = opt == expected;
                          if (ok) {
                            FeedbackService.instance.correct();
                            if (_practiceStep != 1) {
                              widget.voice.speak(expected, tutor: _tutor);
                            }
                            setState(() {
                              _practicePicked = opt;
                              _practiceOk = true;
                            });
                          } else {
                            FeedbackService.instance.wrong();
                            _recordWeak(c.fillBlankFullEn, c.fillBlankZh, '实战组句曾选错');
                            setState(() {
                              _practicePicked = opt;
                              _practiceOk = false;
                            });
                          }
                        },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      vertical: 16,
                      horizontal: 16,
                    ),
                    decoration: BoxDecoration(
                      color: _practicePicked == opt
                          ? (_practiceOk == true
                              ? const Color(0xFFE6F9ED)
                              : const Color(0xFFFFECEC))
                          : const Color(0xFFF6F7F8),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      opt,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: _practicePicked == opt
                            ? (_practiceOk == true
                                ? const Color(0xFF1E9E54)
                                : Colors.redAccent)
                            : Colors.black87,
                      ),
                    ),
                  ),
                ),
              ),

            if (_practiceOk == true) ...[
              const SizedBox(height: 10),
              const Center(
                child: Text(
                  '✨ Excellent! ⭐',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF28C76F),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 50,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF39D98A),
                    foregroundColor: Colors.black87,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26),
                    ),
                  ),
                  onPressed: () {
                    FeedbackService.instance.innerTap();
                    setState(() => _preparePracticeStep(_practiceStep + 1));
                  },
                  child: const Text(
                    '继续',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ] else if (_practiceStep == 3) ...[
            // Step 3: Word-chunk sentence translation builder (Screenshot 9!)
            Center(
              child: Text(
                c.chunkTargetZh.isNotEmpty ? c.chunkTargetZh : c.fillBlankZh,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Colors.black87,
                ),
              ),
            ),
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Flexible(
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 140),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: _practiceOk == true
                              ? const Color(0xFF28C76F)
                              : (_practiceOk == false
                                  ? Colors.redAccent
                                  : Colors.black54),
                          width: 2,
                        ),
                      ),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 6,
                      runSpacing: 6,
                      children: _chunkUsedIdx.isEmpty
                          ? [
                              const Text(
                                '点下方词块拼句',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.black38,
                                ),
                              ),
                            ]
                          : List.generate(_chunkUsedIdx.length, (pos) {
                              final word = _chunkPool[_chunkUsedIdx[pos]];
                              return InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: _practiceOk == true
                                    ? null
                                    : () {
                                        FeedbackService.instance.innerTap();
                                        setState(() {
                                          _chunkUsedIdx.removeAt(pos);
                                          _practiceOk = null;
                                        });
                                      },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE6F9ED),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    word,
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF1E9E54),
                                    ),
                                  ),
                                ),
                              );
                            }),
                    ),
                  ),
                ),
                if (c.chunkSuffix.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      c.chunkSuffix,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 24),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 10,
              children: List.generate(_chunkPool.length, (i) {
                final used = _chunkUsedIdx.contains(i);
                return Opacity(
                  opacity: used ? 0.25 : 1.0,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: used || _practiceOk == true
                        ? null
                        : () {
                            FeedbackService.instance.innerTap();
                            setState(() {
                              _chunkUsedIdx.add(i);
                              _practiceOk = null;
                            });
                            if (_chunkUsedIdx.length == missingTarget.length) {
                              final built = _chunkUsedIdx
                                  .map((idx) => _chunkPool[idx])
                                  .join(' ')
                                  .toLowerCase();
                              final want =
                                  missingTarget.join(' ').toLowerCase();
                              if (built == want) {
                                FeedbackService.instance.correct();
                                final fullBuilt =
                                    '${missingTarget.join(' ')} ${c.chunkSuffix}'
                                        .trim();
                                widget.voice.speak(fullBuilt, tutor: _tutor);
                                setState(() => _practiceOk = true);
                              } else {
                                FeedbackService.instance.wrong();
                                setState(() => _practiceOk = false);
                              }
                            }
                          },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF6F7F8),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.black12),
                      ),
                      child: Text(
                        _chunkPool[i],
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 24),
            if (_practiceOk == false)
              Center(
                child: TextButton(
                  onPressed: () {
                    FeedbackService.instance.innerTap();
                    setState(() {
                      _chunkUsedIdx.clear();
                      _practiceOk = null;
                    });
                  },
                  child: const Text('顺序差一点哦，点此清空重拼'),
                ),
              ),
            SizedBox(
              height: 50,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _practiceOk == true
                      ? const Color(0xFF39D98A)
                      : Colors.grey.shade300,
                  foregroundColor: Colors.black87,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(26),
                  ),
                ),
                onPressed: _practiceOk == true
                    ? () {
                        FeedbackService.instance.innerTap();
                        setState(() => _preparePracticeStep(4));
                      }
                    : null,
                child: const Text(
                  '继续',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ] else ...[
            // Step 4 (跟读例句1) & Step 5 (朗读变体句2) — Screenshots 10-11!
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: () {
                    FeedbackService.instance.innerTap();
                    widget.voice.speak(
                      _practiceStep == 4 ? c.fillBlankFullEn : c.effectiveAltEn,
                      tutor: _tutor,
                    );
                  },
                  icon: const Icon(
                    Icons.volume_up_rounded,
                    color: Color(0xFF6E8B74),
                    size: 28,
                  ),
                ),
                Flexible(
                  child: Text(
                    _practiceStep == 4 ? c.fillBlankFullEn : c.effectiveAltEn,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: Colors.black87,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _practiceStep == 4 ? c.fillBlankZh : c.effectiveAltZh,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, color: Colors.black54),
            ),
            const SizedBox(height: 28),

            if (_lastSpeakScore != null && _practiceOk != null) ...[
              Center(
                child: Text(
                  _practiceOk! ? '$_lastSpeakScore分 ✨' : '$_lastSpeakScore分',
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    color: _practiceOk!
                        ? const Color(0xFF28C76F)
                        : Colors.deepOrange,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Center(
                child: Text(
                  _practiceOk!
                      ? 'Fantastic!'
                      : '已满 3 次尝试，已记入薄弱点待课后巩固',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: _practiceOk!
                        ? const Color(0xFF28C76F)
                        : Colors.deepOrange,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  if (_lastRecPath != null) ...[
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              widget.voice.playRecording(_lastRecPath!),
                          icon: const Icon(
                            Icons.play_arrow_rounded,
                            color: Color(0xFF28C76F),
                          ),
                          label: const Text(
                            '我的发音',
                            style: TextStyle(color: Colors.black87),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF39D98A),
                          foregroundColor: Colors.black87,
                        ),
                        onPressed: () {
                          FeedbackService.instance.innerTap();
                          if (_practiceStep == 4) {
                            setState(() => _preparePracticeStep(5));
                          } else {
                            setState(_prepareUsePhase);
                          }
                        },
                        child: const Text(
                          '继续',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ] else ...[
              if (_speakTries > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    '🎤 没太听清，点喇叭再听一次试试（还剩 ${_maxTries - _speakTries} 次机会）',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.orange.shade800,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              if (_sttError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    '⚠️ $_sttError',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.red, fontSize: 12),
                  ),
                ),
              SizedBox(
                height: 52,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _isRecording
                        ? Colors.redAccent
                        : const Color(0xFF39D98A),
                    foregroundColor:
                        _isRecording ? Colors.white : Colors.black87,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26),
                    ),
                  ),
                  onPressed: _isTranscribing
                      ? null
                      : () => _toggleSpeakForTarget(
                            targetEn: _practiceStep == 4
                                ? c.fillBlankFullEn
                                : c.effectiveAltEn,
                            targetZh: _practiceStep == 4
                                ? c.fillBlankZh
                                : c.effectiveAltZh,
                            onPassedOrExhausted: () {},
                          ),
                  icon: _isTranscribing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          _isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                        ),
                  label: Text(
                    _isRecording
                        ? '说完点此停止'
                        : (_isTranscribing ? '正在评分...' : '点击开口跟读'),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              Center(
                child: TextButton(
                  onPressed: () {
                    FeedbackService.instance.innerTap();
                    if (_practiceStep == 4) {
                      setState(() => _preparePracticeStep(5));
                    } else {
                      setState(_prepareUsePhase);
                    }
                  },
                  child: const Text('暂时跳过此读音 →'),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  // ---- PHASE 2: [用] (Contextual Guided Dialogue — FreeTalk Screenshots 24-26) ----

  Widget _buildUsePhase() {
    final c = _concepts[_conceptIdx];
    final visibleTurns = min(c.useTurns.length, _useTurnIdx + 1);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
      children: [
        // Dashed scenario intro card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.28),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.65),
              width: 1.2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                c.useContextZh,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                c.useContextEn,
                style: const TextStyle(fontSize: 12.5, color: Colors.black87),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        for (int i = 0; i < visibleTurns; i++) ...[
          _buildUseTurnPair(c, i),
          const SizedBox(height: 12),
        ],

        // Screenshot 3: Warm Tutor Praise Card after completing all turns for this word!
        if (_passedUseTurns.length >= c.useTurns.length) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.28),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              c.completionPraiseZh.isNotEmpty
                  ? c.completionPraiseZh
                  : '非常棒！你已经熟练掌握了「${c.effectivePatternDisplay}」，趁热打铁继续下一个核心词！',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF39D98A),
                foregroundColor: Colors.black87,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              onPressed: _goNextConceptOrFinish,
              child: Text(
                _conceptIdx + 1 < _concepts.length
                    ? '继续下一个核心词（${_conceptIdx + 2}/${_concepts.length}）→'
                    : '完成本课实战，查看诊断报告 📊',
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildUseTurnPair(FreeTalkConcept c, int idx) {
    final turn = c.useTurns[idx];
    final done = _passedUseTurns.contains(idx);
    final isCurrent = idx == _useTurnIdx && !done;
    final masked = _maskedTutorTurns.contains(idx);
    final showZh = _showZhTutorTurns.contains(idx);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Tutor dark-sage speech bubble with 🔊 + 🙈 blind-listen + 文A translation
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 10),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.22),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      masked ? '••••••••••（盲听中）' : turn.tutorEn,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () =>
                        widget.voice.speak(turn.tutorEn, tutor: _tutor),
                    icon: const Icon(
                      Icons.volume_up_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                ],
              ),
              if (showZh)
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 4),
                  child: Text(
                    turn.tutorZh,
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  InkWell(
                    onTap: () => setState(() {
                      if (masked) {
                        _maskedTutorTurns.remove(idx);
                      } else {
                        _maskedTutorTurns.add(idx);
                      }
                    }),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Icon(
                        masked
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        color: Colors.white70,
                        size: 17,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () => setState(() {
                      if (showZh) {
                        _showZhTutorTurns.remove(idx);
                      } else {
                        _showZhTutorTurns.add(idx);
                      }
                    }),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6),
                      child: Icon(
                        Icons.translate_rounded,
                        color: Colors.white70,
                        size: 17,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // User response card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF3F5F3),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        InkWell(
                          onTap: () =>
                              widget.voice.speak(turn.replyEn, tutor: _tutor),
                          child: const Icon(
                            Icons.volume_up_rounded,
                            color: Color(0xFF28C76F),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            turn.replyEn,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: done
                                  ? const Color(0xFF1E9E54)
                                  : Colors.black87,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      turn.replyZh,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (done)
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.check_box_rounded,
                      color: Color(0xFF28C76F),
                      size: 20,
                    ),
                    SizedBox(width: 6),
                    Text(
                      '干得漂亮！',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                )
              else if (isCurrent) ...[
                if (_speakTries > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      '💡 再试一次（还剩 ${_maxTries - _speakTries} 次机会）',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Colors.orange.shade900,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _isRecording
                          ? Colors.redAccent
                          : const Color(0xFF39D98A),
                      foregroundColor:
                          _isRecording ? Colors.white : Colors.black87,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    onPressed: _isTranscribing
                        ? null
                        : () => _toggleSpeakForTarget(
                              targetEn: turn.replyEn,
                              targetZh: turn.replyZh,
                              onPassedOrExhausted: () =>
                                  _advanceAfterUseTurn(c, idx),
                            ),
                    child: Text(
                      _isRecording
                          ? '说完点此结束'
                          : (_isTranscribing ? '识别中...' : '点击开口跟读回应'),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15.5,
                      ),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => _advanceAfterUseTurn(c, idx),
                  child: const Text(
                    '不方便说话？直接过此句 →',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _advanceAfterUseTurn(FreeTalkConcept c, int idx) async {
    _passedUseTurns.add(idx);
    _speakTries = 0;
    if (idx + 1 < c.useTurns.length) {
      setState(() => _useTurnIdx = idx + 1);
      widget.voice.speak(c.useTurns[idx + 1].tutorEn, tutor: _tutor);
      if (idx + 2 < c.useTurns.length) {
        widget.voice.prewarm(c.useTurns[idx + 2].tutorEn, tutor: _tutor);
      }
    } else {
      // Show warm tutor praise card right inside [用] phase!
      FeedbackService.instance.complete();
      setState(() {});
    }
  }

  Future<void> _goNextConceptOrFinish() async {
    FeedbackService.instance.innerTap();
    if (_conceptIdx + 1 < _concepts.length) {
      setState(() {
        _conceptIdx++;
        _phase = 0;
        _resetLearnState();
      });
    } else {
      // Completed entire [学 -> 练 -> 用] loop!
      await widget.storage.markNodeCompleted(
        '${_lesson.id}_freetalk',
        words: _lesson.words.map((w) => w.word),
      );
      widget.onDataChanged();
      FeedbackService.instance.complete();
      if (!mounted) return;
      setState(() => _phase = 3);
    }
  }

  // ---- PHASE 3: Post-FreeTalk Evaluation Report + Weakness Reinforcement ----

  Widget _buildSessionReportPhase() {
    if (_inWeakReinforce && _weakPoints.isNotEmpty) {
      final w = _weakPoints[_weakIdx];
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '🎯 实战薄弱项强化 (${_weakIdx + 1}/${_weakPoints.length})',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 18),
            Center(
              child: Text(
                w.en,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF1E9E54),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: Text(
                w.zh,
                style: const TextStyle(fontSize: 15, color: Colors.black54),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: () =>
                      widget.voice.speak(w.en, slow: true, tutor: _tutor),
                  icon: const Icon(Icons.slow_motion_video_rounded),
                  label: const Text('慢速示范'),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF28C76F),
                  ),
                  onPressed: () {
                    FeedbackService.instance.correct();
                    if (_weakIdx + 1 < _weakPoints.length) {
                      setState(() => _weakIdx++);
                      widget.voice.speak(
                        _weakPoints[_weakIdx].en,
                        slow: true,
                        tutor: _tutor,
                      );
                    } else {
                      setState(() {
                        _inWeakReinforce = false;
                        _weakPoints.clear();
                      });
                    }
                  },
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('已读顺，下一个'),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: ListView(
        padding: const EdgeInsets.all(22),
        children: [
          const Text(
            '🎉 本节「学·练·用」实战圆满完成！',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '与外教 ${_tutor.name} 累计开口互动 $_speakCounter 次 · 完成 ${_concepts.length} 组核心概念闭环',
            style: const TextStyle(color: Colors.black54, fontSize: 13.5),
          ),
          const SizedBox(height: 16),
          if (_weakPoints.isNotEmpty) ...[
            const Text(
              '📌 本场建议重点巩固项：',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 8),
            for (final w in _weakPoints)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF6EB),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${w.en}（${w.zh}）\n${w.reasonZh}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () =>
                          widget.voice.speak(w.en, slow: true, tutor: _tutor),
                      icon: const Icon(Icons.volume_up_rounded),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            FilledButton.tonalIcon(
              onPressed: () {
                setState(() {
                  _inWeakReinforce = true;
                  _weakIdx = 0;
                });
                widget.voice.speak(
                  _weakPoints.first.en,
                  slow: true,
                  tutor: _tutor,
                );
              },
              icon: const Icon(Icons.auto_fix_high_rounded),
              label: const Text('🎯 针对薄弱项当场慢速强化'),
            ),
            const SizedBox(height: 10),
          ] else
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F8EE),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                '✨ 全程对答如流、零薄弱卡点！可以直接进入自由脱稿畅聊继续跟外教深聊！',
                style: TextStyle(color: Color(0xFF1E9E54), fontSize: 13.5),
              ),
            ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    setState(() {
                      _conceptIdx = 0;
                      _phase = 0;
                      _resetLearnState();
                    });
                  },
                  child: const Text('再刷一遍'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF28C76F),
                  ),
                  onPressed: () => setState(() => _isFreeChatMode = true),
                  child: const Text('💬 自由脱稿深聊'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---- Free AI Chat Area (with rescue bubbles & native polishing!) ----

  Widget _buildFreeChatArea() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: _freeMessages.length,
              itemBuilder: (_, i) {
                final m = _freeMessages[i];
                return Align(
                  alignment:
                      m.isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    constraints: const BoxConstraints(maxWidth: 320),
                    decoration: BoxDecoration(
                      color: m.isUser
                          ? const Color(0xFF28C76F)
                          : const Color(0xFFF2F4F3),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                m.textEn,
                                style: TextStyle(
                                  color:
                                      m.isUser ? Colors.white : Colors.black87,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (!m.isUser)
                              InkWell(
                                onTap: () => widget.voice.speak(
                                  m.textEn,
                                  tutor: _tutor,
                                ),
                                child: const Padding(
                                  padding: EdgeInsets.only(left: 6),
                                  child: Icon(
                                    Icons.volume_up_rounded,
                                    size: 17,
                                    color: Colors.black54,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        if (m.textZh.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            m.textZh,
                            style: TextStyle(
                              fontSize: 12,
                              color: m.isUser ? Colors.white70 : Colors.black54,
                            ),
                          ),
                        ],
                        if (m.feedback != null &&
                            m.feedback!.betterExpression.isNotEmpty) ...[
                          const Divider(color: Colors.white38, height: 12),
                          Text(
                            '✨ 更地道说法：${m.feedback!.betterExpression}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // Rescue Hint Bubbles (卡壳救场提示气泡!)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: _freeHints.map((h) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    avatar: const Text('💡'),
                    label: Text(
                      h.en,
                      style: const TextStyle(fontSize: 12),
                    ),
                    onPressed: () => _sendFreeChatTurn(h.en),
                  ),
                );
              }).toList(),
            ),
          ),

          // Voice + Text Input Bar
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
              child: Row(
                children: [
                  IconButton.filledTonal(
                    style: _isRecording
                        ? IconButton.styleFrom(backgroundColor: Colors.redAccent)
                        : null,
                    onPressed: () async {
                      if (_isRecording) {
                        final p = await widget.voice.stopRecording();
                        setState(() => _isRecording = false);
                        if (p != null && widget.settings.hasSttKey) {
                          final txt = await widget.voice.transcribeAudioCloud(
                            p,
                            widget.settings,
                            forceEnglish: false,
                          );
                          if (txt.isNotEmpty) {
                            _speakCounter++;
                            _sendFreeChatTurn(txt);
                          }
                        }
                      } else {
                        final ok =
                            await widget.voice.startRecording(tag: 'free');
                        if (ok) setState(() => _isRecording = true);
                      }
                    },
                    icon: Icon(
                      _isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                      color: _isRecording ? Colors.white : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _freeChatCtrl,
                      decoration: InputDecoration(
                        hintText: _isRecording
                            ? '正在听你说（说完再点麦克风发送）...'
                            : '说英文或中英混说...',
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                        ),
                      ),
                      onSubmitted: _sendFreeChatTurn,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFF28C76F),
                    ),
                    onPressed: _sendingFree
                        ? null
                        : () => _sendFreeChatTurn(_freeChatCtrl.text),
                    icon: const Icon(Icons.send_rounded, size: 18),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
