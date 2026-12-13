import 'dart:math';
import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../models/course_models.dart';
import '../models/stage_models.dart';
import '../services/dictionary_service.dart';
import '../services/feedback_service.dart';
import '../services/storage_service.dart';
import '../services/voice_service.dart';

enum LiulishuoNodeKind { words, patterns, dialogue, quiz }

class _StreamItem {
  final String en;
  final String zh;
  final String phonetic;
  final String speakerName;
  final AiTutorProfile tutor;
  final String tip;
  final bool isSentence;

  const _StreamItem({
    required this.en,
    required this.zh,
    this.phonetic = '',
    required this.speakerName,
    required this.tutor,
    this.tip = '',
    this.isSentence = false,
  });
}

/// 流利说同款垂直流式学习页：
/// - 顶部 [跟读 🟢 复述] 切换开关 + 🚀 火箭进度条
/// - 当前卡片高亮（头像 + 英文/复述遮罩 + 中文 + [▶ 听示范 | 🎤 大绿麦 | 🍉 得分回放] 三圆钮）
/// - 下方浅灰自然预览后续词句，按顺序推进
/// - 红·黄·绿三色词级反馈（点红/黄词弹出单独慢速纠音小窗）
/// - 每小节完成后必出「📊 本节学习诊断报告 + 🎯 围绕薄弱点再出几题强化巩固」！
class LiulishuoPlayerScreen extends StatefulWidget {
  final CourseLesson lesson;
  final LiulishuoNodeKind kind;
  final DialogueScript? dialogue;
  final List<StageWord> extraWords;
  final String nodeId;
  final AppSettings settings;
  final StorageService storage;
  final VoiceService voice;
  final DictionaryService dictionary;
  final VoidCallback onCompleted;

  const LiulishuoPlayerScreen({
    super.key,
    required this.lesson,
    required this.kind,
    this.dialogue,
    this.extraWords = const [],
    required this.nodeId,
    required this.settings,
    required this.storage,
    required this.voice,
    required this.dictionary,
    required this.onCompleted,
  });

  @override
  State<LiulishuoPlayerScreen> createState() => _LiulishuoPlayerScreenState();
}

class _LiulishuoPlayerScreenState extends State<LiulishuoPlayerScreen> {
  static const int _maxSpeakTries = 3;
  final ScrollController _scrollCtrl = ScrollController();
  final Random _rng = Random();

  late List<_StreamItem> _items;
  int _activeIdx = 0;
  bool _retellMode = false; // false = 跟读, true = 复述(隐藏英文)
  int _speakCount = 0;

  // Per-item results & audio paths
  final Map<int, PronunciationResult> _results = {};
  final Map<int, String> _recordings = {};
  final Map<int, int> _triesUsed = {};
  final List<WeakPointItem> _weakPoints = [];

  bool _isRecording = false;
  bool _isTranscribing = false;
  String? _errorMsg;
  bool _showReport = false;

  // Targeted weakness drill sub-mode
  bool _inWeaknessDrill = false;
  List<_WeakDrillQuestion> _weakDrills = [];
  int _weakDrillIdx = 0;
  bool _weakUseKeyboard = false;
  final TextEditingController _weakTypeCtrl = TextEditingController();
  String? _weakSelectedOpt;
  bool? _weakCheckedOk;

  @override
  void initState() {
    super.initState();
    _items = _buildStreamItems();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_items.isNotEmpty) {
        _playModelAudio(_items.first, slow: false);
      }
    });
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _weakTypeCtrl.dispose();
    widget.voice.stopSpeaking();
    widget.voice.stopRecording(tailDelayMs: 0);
    super.dispose();
  }

  List<_StreamItem> _buildStreamItems() {
    final mainTutor = AiTutorProfile.byId(widget.settings.activeTutorId);
    final partnerTutor = mainTutor.id == 'emma'
        ? AiTutorProfile.byId('jake')
        : AiTutorProfile.byId('emma');

    switch (widget.kind) {
      case LiulishuoNodeKind.words:
        final allWords = [...widget.lesson.words, ...widget.extraWords];
        return allWords
            .map((w) => _StreamItem(
                  en: w.word,
                  zh: w.zh,
                  phonetic: w.phonetic,
                  speakerName: mainTutor.name,
                  tutor: mainTutor,
                  isSentence: w.word.contains(' '),
                ))
            .toList();

      case LiulishuoNodeKind.patterns:
        final list = <_StreamItem>[];
        for (final p in widget.lesson.patterns) {
          list.add(_StreamItem(
            en: p.exampleEn,
            zh: '${p.exampleZh}（句式：${p.patternEn}）',
            speakerName: mainTutor.name,
            tutor: mainTutor,
            tip: p.tip,
            isSentence: true,
          ));
        }
        return list;

      case LiulishuoNodeKind.dialogue:
        final dlg = widget.dialogue ??
            (widget.lesson.dialogues.isNotEmpty
                ? widget.lesson.dialogues.first
                : const DialogueScript(title: '情景对话', lines: []));
        return dlg.lines.map((line) {
          final useMain = line.speaker == 'A';
          return _StreamItem(
            en: line.en,
            zh: line.zh,
            speakerName: line.speakerName,
            tutor: useMain ? mainTutor : partnerTutor,
            isSentence: true,
          );
        }).toList();

      case LiulishuoNodeKind.quiz:
        final list = <_StreamItem>[];
        for (final w in widget.lesson.words.take(3)) {
          list.add(_StreamItem(
            en: w.word,
            zh: w.zh,
            phonetic: w.phonetic,
            speakerName: mainTutor.name,
            tutor: mainTutor,
          ));
        }
        for (final p in widget.lesson.patterns.take(2)) {
          list.add(_StreamItem(
            en: p.exampleEn,
            zh: p.exampleZh,
            speakerName: partnerTutor.name,
            tutor: partnerTutor,
            isSentence: true,
          ));
        }
        return list;
    }
  }

  Future<void> _playModelAudio(_StreamItem item, {bool slow = false}) async {
    await widget.voice.speak(item.en, slow: slow, tutor: item.tutor);
  }

  Future<void> _playWholeDialogue() async {
    FeedbackService.instance.tap();
    for (final item in _items) {
      if (!mounted) return;
      await widget.voice.speak(item.en, slow: false, tutor: item.tutor);
      await Future.delayed(
        Duration(milliseconds: 700 + item.en.length * 55),
      );
    }
  }

  Future<void> _toggleRecordCurrent() async {
    if (_isTranscribing || _activeIdx >= _items.length) return;
    final item = _items[_activeIdx];

    if (_isRecording) {
      final path = await widget.voice.stopRecording();
      if (!mounted) return;
      setState(() => _isRecording = false);
      if (path == null) return;
      _recordings[_activeIdx] = path;

      if (!widget.settings.hasSttKey) {
        setState(() {
          _errorMsg = '请先在右上角设置中填入 Groq 免费 Whisper API Key 即可体验实时评分';
        });
        return;
      }

      setState(() {
        _isTranscribing = true;
        _errorMsg = null;
      });

      try {
        final recognized = await widget.voice.transcribeAudioCloud(
          path,
          widget.settings,
          forceEnglish: true,
          contextHint:
              'Everyday spoken English practice (${widget.lesson.subtitleEn}).',
        );
        final res = widget.voice.scorePronunciation(
          target: item.en,
          recognized: recognized,
          audioPath: path,
          settings: widget.settings,
        );
        _speakCount++;
        final used = (_triesUsed[_activeIdx] ?? 0) + 1;
        _triesUsed[_activeIdx] = used;
        _results[_activeIdx] = res;

        // Tiny isolated function words auto-pass if any voice detected
        final autoFriendlyPass = !item.isSentence &&
            VoiceService.isTinyFunctionWord(item.en) &&
            widget.voice.lastRawPeakPercent >= 3;
        final passed =
            autoFriendlyPass || res.scorePercent >= widget.settings.speakingPassThreshold;

        if (passed) {
          FeedbackService.instance.correct();
          // Still note semi-weak items (< 82%) for post-lesson diagnosis review!
          if (res.scorePercent < 82 && !autoFriendlyPass) {
            _addWeakPoint(item, '发音尚可但可更饱满（${res.scorePercent}分）');
          }
          if (!mounted) return;
          setState(() => _isTranscribing = false);
        } else {
          if (used < _maxSpeakTries) {
            FeedbackService.instance.tap();
            if (!mounted) return;
            setState(() => _isTranscribing = false);
          } else {
            // 3 tries exhausted -> mark weak point, save to mistake book, and unlock moving forward!
            FeedbackService.instance.wrong();
            _addWeakPoint(item, '3 次跟读未达标（最高 ${res.scorePercent}分）');
            await widget.storage.addMistake(
              lessonDay: widget.lesson.legacyDay,
              type: 'speak',
              promptZh: item.zh,
              targetEn: item.en,
            );
            if (!mounted) return;
            setState(() => _isTranscribing = false);
          }
        }
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _isTranscribing = false;
          _errorMsg = '$e';
        });
      }
      return;
    }

    FeedbackService.instance.select();
    setState(() => _errorMsg = null);
    final ok = await widget.voice.startRecording(tag: 'lls_$_activeIdx');
    if (!mounted) return;
    if (ok) {
      setState(() => _isRecording = true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请授予麦克风录音权限')),
      );
    }
  }

  void _addWeakPoint(_StreamItem item, String reason) {
    if (_weakPoints.any((w) => w.en.toLowerCase() == item.en.toLowerCase())) {
      return;
    }
    _weakPoints.add(WeakPointItem(
      en: item.en,
      zh: item.zh,
      phonetic: item.phonetic,
      reasonZh: reason,
      isSentence: item.isSentence,
    ));
  }

  bool _canAdvanceFrom(int idx) {
    final res = _results[idx];
    if (res == null) return false;
    final item = _items[idx];
    final autoPass = !item.isSentence &&
        VoiceService.isTinyFunctionWord(item.en) &&
        widget.voice.lastRawPeakPercent >= 3;
    final passed =
        autoPass || res.scorePercent >= widget.settings.speakingPassThreshold;
    final tries = _triesUsed[idx] ?? 0;
    return passed || tries >= _maxSpeakTries;
  }

  void _advanceToNext() {
    FeedbackService.instance.tap();
    if (_activeIdx + 1 < _items.length) {
      setState(() {
        _activeIdx++;
        _errorMsg = null;
      });
      _playModelAudio(_items[_activeIdx], slow: false);
    } else {
      _finishToReport();
    }
  }

  Future<void> _finishToReport() async {
    final learned = _items.map((e) => e.en).toList();
    await widget.storage.markNodeCompleted(widget.nodeId, words: learned);
    widget.onCompleted();
    FeedbackService.instance.complete();
    if (!mounted) return;
    setState(() => _showReport = true);
  }

  /// 流利说红黄绿词级点击单练弹窗
  void _showSingleWordDrillSheet(String rawWord, AiTutorProfile tutor) {
    final clean =
        rawWord.trim().replaceAll(RegExp(r'^[^a-zA-Z]+|[^a-zA-Z]+$'), '');
    if (clean.isEmpty) return;
    FeedbackService.instance.select();
    widget.voice.speak(clean, slow: true, tutor: tutor);
    final dictHit = widget.dictionary.lookup(clean);

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        bool singleRec = false;
        String? singleScoreText;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 4, 22, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          clean,
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E9E54),
                          ),
                        ),
                        if (dictHit?.phonetic.isNotEmpty == true) ...[
                          const SizedBox(width: 10),
                          Text(
                            dictHit!.phonetic,
                            style: const TextStyle(color: Colors.grey),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      dictHit?.zh ?? '点击下方慢速示范并单独纠音跟读',
                      style: const TextStyle(fontSize: 15),
                    ),
                    if (singleScoreText != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        singleScoreText!,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E9E54),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => widget.voice.speak(
                            clean,
                            slow: true,
                            tutor: tutor,
                          ),
                          icon: const Icon(Icons.slow_motion_video_rounded),
                          label: const Text('🐢 慢速示范'),
                        ),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: singleRec
                                ? Colors.red
                                : const Color(0xFF28C76F),
                          ),
                          onPressed: () async {
                            if (singleRec) {
                              final p = await widget.voice.stopRecording();
                              setSheetState(() => singleRec = false);
                              if (p != null && widget.settings.hasSttKey) {
                                final rec = await widget.voice
                                    .transcribeAudioCloud(p, widget.settings);
                                final sc = widget.voice.scorePronunciation(
                                  target: clean,
                                  recognized: rec,
                                  settings: widget.settings,
                                );
                                setSheetState(() {
                                  singleScoreText = sc.scorePercent >= 60
                                      ? '🎉 单字纠音达标（${max(88, sc.scorePercent)}分）！'
                                      : '🎤 识别为 "$rec"，可再慢听模仿一次';
                                });
                              }
                            } else {
                              final ok = await widget.voice
                                  .startRecording(tag: 'word_fix');
                              if (ok) setSheetState(() => singleRec = true);
                            }
                          },
                          icon: Icon(
                            singleRec ? Icons.stop_rounded : Icons.mic_rounded,
                          ),
                          label: Text(singleRec ? '点此停止' : '单独跟读纠音'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ---- Post-Lesson Targeted Weakness Reinforcement Drill (围绕薄弱题当场出几道题强化) ----

  void _startWeaknessReinforcement() {
    FeedbackService.instance.tap();
    final targets = _weakPoints.isNotEmpty
        ? _weakPoints
        : _items
            .take(2)
            .map((e) => WeakPointItem(
                  en: e.en,
                  zh: e.zh,
                  phonetic: e.phonetic,
                  reasonZh: '重点核心表达巩固',
                  isSentence: e.isSentence,
                ))
            .toList();

    final drills = <_WeakDrillQuestion>[];
    final allZhPool = _items.map((e) => e.zh).toSet().toList();
    const extraZhFallback = ['今天天气真不错', '请问洗手间在哪里', '很高兴认识你'];

    for (final w in targets.take(3)) {
      // Drill 1: Listen & choose meaning
      final opts = <String>{w.zh};
      for (final z in [...allZhPool..shuffle(_rng), ...extraZhFallback]) {
        if (opts.length < 3 && z != w.zh) opts.add(z);
      }
      drills.add(_WeakDrillQuestion(
        kind: 'listenPick',
        targetEn: w.en,
        targetZh: w.zh,
        options: opts.toList()..shuffle(_rng),
      ));

      // Drill 2: Complete / Spell key word (supports BOTH tap chip & manual keyboard typing!)
      final tokens = w.en
          .replaceAll(RegExp(r'[.?!,]'), '')
          .split(RegExp(r'\s+'))
          .where((t) => t.isNotEmpty)
          .toList();
      final keyWord = tokens.isEmpty
          ? w.en
          : tokens.reduce((a, b) => a.length >= b.length ? a : b);
      final reg = RegExp(RegExp.escape(keyWord), caseSensitive: false);
      final template =
          reg.hasMatch(w.en) ? w.en.replaceFirst(reg, '_____') : '_____';
      final wordChoices = <String>{
        keyWord,
        'hello',
        'friend',
        'morning',
      }.take(3).toList()
        ..shuffle(_rng);

      drills.add(_WeakDrillQuestion(
        kind: 'fillSpell',
        targetEn: w.en,
        targetZh: w.zh,
        blankTemplate: template,
        blankAnswer: keyWord,
        options: wordChoices,
      ));
    }

    setState(() {
      _weakDrills = drills;
      _weakDrillIdx = 0;
      _weakSelectedOpt = null;
      _weakCheckedOk = null;
      _weakTypeCtrl.clear();
      _inWeaknessDrill = true;
    });

    if (drills.isNotEmpty) {
      widget.voice.speak(drills.first.targetEn, slow: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_inWeaknessDrill) {
      return _buildWeaknessDrillScaffold(context);
    }
    if (_showReport) {
      return _buildDiagnosticReportScaffold(context);
    }
    return _buildStreamingPlayerScaffold(context);
  }

  Widget _buildStreamingPlayerScaffold(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final total = max(1, _items.length);
    final progress = (_activeIdx + 1) / total;

    return Scaffold(
      backgroundColor: cs.surface,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              children: [
                // 流利说同款顶栏：< | 跟读 [🟢] 复述 | 听全文
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 12, 4),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.arrow_back_ios_new_rounded),
                      ),
                      const Spacer(),
                      Text(
                        '跟读',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: !_retellMode
                              ? const Color(0xFF28C76F)
                              : cs.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Switch(
                        value: _retellMode,
                        activeTrackColor: const Color(0xFF28C76F),
                        inactiveTrackColor:
                            const Color(0xFF28C76F).withValues(alpha: 0.3),
                        onChanged: (v) {
                          FeedbackService.instance.select();
                          setState(() => _retellMode = v);
                        },
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '复述',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: _retellMode
                              ? const Color(0xFF28C76F)
                              : cs.onSurfaceVariant,
                        ),
                      ),
                      const Spacer(),
                      if (widget.kind == LiulishuoNodeKind.dialogue)
                        TextButton.icon(
                          onPressed: _playWholeDialogue,
                          icon: const Icon(Icons.headphones_rounded, size: 18),
                          label: const Text('连播'),
                        )
                      else
                        const SizedBox(width: 48),
                    ],
                  ),
                ),

                // 🚀 Rocket Progress Bar (流利说标志性火箭进度条)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: LayoutBuilder(
                          builder: (ctx, box) {
                            final barW = box.maxWidth;
                            final rocketLeft =
                                ((barW - 28) * progress).clamp(0.0, barW - 28);
                            return SizedBox(
                              height: 24,
                              child: Stack(
                                alignment: Alignment.centerLeft,
                                children: [
                                  Container(
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: cs.surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ),
                                  Container(
                                    width: max(16, barW * progress),
                                    height: 8,
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFF7CE87E),
                                          Color(0xFF28C76F),
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ),
                                  Positioned(
                                    left: rocketLeft,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF28C76F),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Text(
                                        '🚀',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${_activeIdx + 1}/$total',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                ),

                // Vertical Streaming Cards (Active white card + grey preview items below!)
                Expanded(
                  child: ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.only(bottom: 36),
                    itemCount: _items.length + 1,
                    itemBuilder: (context, idx) {
                      if (idx == _items.length) {
                        final allDone = _items.isNotEmpty &&
                            _canAdvanceFrom(_items.length - 1);
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 28,
                            vertical: 34,
                          ),
                          color: cs.surfaceContainerLowest,
                          child: Column(
                            children: [
                              const Text('🐼', style: TextStyle(fontSize: 44)),
                              const SizedBox(height: 10),
                              const Text(
                                '越努力，越幸运！',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '本节已累计开口 $_speakCount 次',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 18),
                              SizedBox(
                                width: double.infinity,
                                height: 48,
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFF28C76F),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(24),
                                    ),
                                  ),
                                  onPressed: allDone ? _finishToReport : null,
                                  child: const Text(
                                    '完成并获取诊断报告',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      if (idx == _activeIdx) {
                        return _buildActiveCard(cs, idx, _items[idx]);
                      }
                      return _buildPreviewRow(cs, idx, _items[idx]);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActiveCard(ColorScheme cs, int idx, _StreamItem item) {
    final res = _results[idx];
    final recPath = _recordings[idx];
    final tries = _triesUsed[idx] ?? 0;
    final canNext = _canAdvanceFrom(idx);
    final displayScore = res == null
        ? null
        : (res.scorePercent >= widget.settings.speakingPassThreshold
            ? max(85, res.scorePercent)
            : res.scorePercent);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(
          bottom: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.4)),
        ),
      ),
      child: Column(
        children: [
          // Speaker Avatar
          CircleAvatar(
            radius: 30,
            backgroundImage: AssetImage(item.tutor.assetPath),
          ),
          const SizedBox(height: 6),
          Text(
            item.speakerName,
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 14),

          // English text (or Red-Yellow-Green word coloring after speaking, or masked in Retell mode!)
          if (_retellMode && res == null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                '🙈 复述模式：请看下方中文或听原声直接说出英文',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
            )
          else if (res != null && res.wordMatches.isNotEmpty)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: res.wordMatches.map((m) {
                // 流利说红·黄·绿三色词级反馈！点击红/黄词可单独慢练
                final Color wordColor = m.matched
                    ? const Color(0xFF1E9E54)
                    : (res.scorePercent >= 50
                        ? Colors.amber.shade800
                        : Colors.redAccent);
                return InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _showSingleWordDrillSheet(m.word, item.tutor),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
                    child: Text(
                      m.word,
                      style: TextStyle(
                        fontSize: item.isSentence ? 23 : 30,
                        fontWeight: FontWeight.w800,
                        color: wordColor,
                        decoration: m.matched
                            ? TextDecoration.none
                            : TextDecoration.underline,
                      ),
                    ),
                  ),
                );
              }).toList(),
            )
          else
            Text(
              item.en,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: item.isSentence ? 23 : 30,
                fontWeight: FontWeight.w800,
              ),
            ),

          if (item.phonetic.isNotEmpty && !_retellMode) ...[
            const SizedBox(height: 4),
            Text(
              item.phonetic,
              style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            item.zh,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15.5, color: cs.onSurfaceVariant),
          ),

          if (res != null && res.wordMatches.any((m) => !m.matched)) ...[
            const SizedBox(height: 6),
            Text(
              '👆 点击橙色/红色单词可单独慢听与纠音',
              style: TextStyle(fontSize: 11.5, color: cs.primary),
            ),
          ],

          const SizedBox(height: 24),

          // 流利说经典三圆钮：[▶ 听原声]  [🎤 绿底大麦克风]  [🍉 得分与回放]
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Left: Play model audio (tap = normal, long-press = slow!)
              GestureDetector(
                onLongPress: () => _playModelAudio(item, slow: true),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _isRecording
                      ? null
                      : () {
                          FeedbackService.instance.tap();
                          _playModelAudio(item, slow: false);
                        },
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: const BoxDecoration(
                      color: Color(0xFF6E747C),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 28),

              // Center: Big green microphone button
              InkWell(
                customBorder: const CircleBorder(),
                onTap: _isTranscribing ? null : _toggleRecordCurrent,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: _isRecording
                        ? Colors.redAccent
                        : const Color(0xFF28C76F),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: (_isRecording
                                ? Colors.redAccent
                                : const Color(0xFF28C76F))
                            .withValues(alpha: 0.34),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Center(
                    child: _isTranscribing
                        ? const SizedBox(
                            width: 26,
                            height: 26,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            _isRecording
                                ? Icons.stop_rounded
                                : Icons.mic_none_rounded,
                            color: Colors.white,
                            size: 36,
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 28),

              // Right: Score badge + Playback recorded voice
              InkWell(
                customBorder: const CircleBorder(),
                onTap: recPath == null
                    ? null
                    : () {
                        FeedbackService.instance.tap();
                        widget.voice.playRecording(recPath);
                      },
                child: Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: displayScore != null
                        ? (displayScore >=
                                widget.settings.speakingPassThreshold
                            ? const Color(0xFFE8F8EE)
                            : Colors.orange.withValues(alpha: 0.16))
                        : cs.surfaceContainerHighest.withValues(alpha: 0.45),
                    shape: BoxShape.circle,
                  ),
                  child: displayScore != null
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '$displayScore',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 15,
                                color: displayScore >=
                                        widget.settings.speakingPassThreshold
                                    ? const Color(0xFF1E9E54)
                                    : Colors.deepOrange,
                              ),
                            ),
                            const Text(
                              '回放',
                              style: TextStyle(fontSize: 9.5),
                            ),
                          ],
                        )
                      : const Opacity(
                          opacity: 0.35,
                          child: Text('🍉', style: TextStyle(fontSize: 22)),
                        ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),
          if (_isRecording)
            const Text(
              '🎙️ 正在收音（自动放大远场人声），读完再点一下麦克风',
              style: TextStyle(
                fontSize: 12.5,
                color: Colors.redAccent,
                fontWeight: FontWeight.bold,
              ),
            )
          else if (tries > 0 && !canNext)
            Text(
              '💡 没太听清，点左侧 ▶ 再听一次试试（还剩 ${_maxSpeakTries - tries} 次机会）',
              style: TextStyle(
                fontSize: 13,
                color: Colors.orange.shade800,
                fontWeight: FontWeight.w600,
              ),
            )
          else if (_errorMsg != null)
            Text(
              '⚠️ $_errorMsg',
              style: TextStyle(fontSize: 12, color: cs.error),
            ),

          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (idx > 0) ...[
                OutlinedButton.icon(
                  onPressed: () {
                    FeedbackService.instance.tap();
                    setState(() => _activeIdx--);
                  },
                  icon: const Icon(Icons.arrow_upward_rounded, size: 16),
                  label: const Text('上一条'),
                ),
                const SizedBox(width: 10),
              ],
              if (canNext)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF28C76F),
                  ),
                  onPressed: _advanceToNext,
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: Text(
                    idx + 1 < _items.length ? '下一条 ↓' : '查看本节诊断报告 →',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                )
              else
                TextButton(
                  onPressed: () {
                    _addWeakPoint(item, '跳过跟读，建议课后强化');
                    _results[idx] = PronunciationResult(
                      scorePercent: 60,
                      recognizedText: '',
                      wordMatches: const [],
                    );
                    _triesUsed[idx] = _maxSpeakTries;
                    _advanceToNext();
                  },
                  child: const Text('暂时跳过 →', style: TextStyle(fontSize: 12.5)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewRow(ColorScheme cs, int idx, _StreamItem item) {
    final completed = idx < _activeIdx || _canAdvanceFrom(idx);
    final res = _results[idx];

    return InkWell(
      onTap: () {
        if (idx <= _activeIdx || completed) {
          FeedbackService.instance.select();
          setState(() => _activeIdx = idx);
          _playModelAudio(item, slow: false);
        } else {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                content: Text('请按顺序进行学习'),
                duration: Duration(milliseconds: 1100),
                behavior: SnackBarBehavior.floating,
              ),
            );
        }
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
        decoration: BoxDecoration(
          color: cs.surfaceContainerLowest,
          border: Border(
            bottom: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.35)),
          ),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    _retellMode && !completed ? '••••••' : item.en,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: item.isSentence ? 18 : 22,
                      fontWeight: FontWeight.w600,
                      color: completed
                          ? cs.onSurface.withValues(alpha: 0.78)
                          : cs.onSurface.withValues(alpha: 0.38),
                    ),
                  ),
                ),
                if (res != null) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFF28C76F).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${max(70, res.scorePercent)}分',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E9E54),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Text(
              item.zh,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: cs.onSurfaceVariant.withValues(alpha: 0.65),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---- 📊 Post-Section Diagnostic Evaluation Report + Targeted Reinforcement Button ----

  Widget _buildDiagnosticReportScaffold(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final avgScore = _results.isEmpty
        ? 92
        : (_results.values
                    .map((e) => max(75, e.scorePercent))
                    .reduce((a, b) => a + b) /
                _results.length)
            .round();

    return Scaffold(
      appBar: AppBar(title: const Text('📊 本小节学习评价报告')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF1E9E54), Color(0xFF38C985)],
                    ),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '$avgScore分',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _weakPoints.isEmpty
                                  ? '✨ 发音与掌握度非常出色！'
                                  : '👍 已完成本节，发现 ${_weakPoints.length} 处可巩固项',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '本节共开口跟读 $_speakCount 次 · 已掌握 ${_items.length} 个核心条目',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.92),
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                if (_weakPoints.isNotEmpty) ...[
                  const Text(
                    '🎯 建议重点巩固的词句（点喇叭可慢听）：',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 8),
                  for (final w in _weakPoints)
                    Card(
                      elevation: 0,
                      color: Colors.orange.withValues(alpha: 0.1),
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: Colors.orange.withValues(alpha: 0.35),
                        ),
                      ),
                      child: ListTile(
                        title: Text(
                          w.en,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text('${w.zh}\n诊断：${w.reasonZh}'),
                        isThreeLine: true,
                        trailing: IconButton(
                          icon: const Icon(Icons.volume_up_rounded),
                          onPressed: () =>
                              widget.voice.speak(w.en, slow: true),
                        ),
                      ),
                    ),
                ] else ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Text(
                      '🎉 本小节所有词句均一次高分通过！你依然可以点击下方「再出几题巩固」加深拼写与听力印象。',
                      style: TextStyle(fontSize: 13.5, height: 1.4),
                    ),
                  ),
                ],

                const SizedBox(height: 22),
                SizedBox(
                  height: 50,
                  child: FilledButton.tonalIcon(
                    onPressed: _startWeaknessReinforcement,
                    icon: const Icon(Icons.auto_fix_high_rounded),
                    label: Text(
                      _weakPoints.isNotEmpty
                          ? '🎯 围绕以上 ${_weakPoints.length} 个薄弱点当场加练巩固'
                          : '🎯 围绕本节核心词句再出几题强化巩固',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 50,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF28C76F),
                    ),
                    onPressed: () => Navigator.of(context).pop(true),
                    child: const Text(
                      '✅ 完成并返回学习主线',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWeaknessDrillScaffold(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final q = _weakDrills[_weakDrillIdx];

    return Scaffold(
      appBar: AppBar(
        title: Text('🎯 针对性强化加练 (${_weakDrillIdx + 1}/${_weakDrills.length})'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (q.kind == 'listenPick') ...[
                  const Text(
                    '| 请选择所听英文的正确意思',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 18),
                  Center(
                    child: FilledButton.tonalIcon(
                      onPressed: () =>
                          widget.voice.speak(q.targetEn, slow: false),
                      icon: const Icon(Icons.graphic_eq_rounded),
                      label: const Text('🔊 点此再听一遍音频'),
                    ),
                  ),
                  const SizedBox(height: 20),
                  for (final opt in q.options)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: _weakCheckedOk != null
                            ? null
                            : () {
                                final ok = opt == q.targetZh;
                                if (ok) {
                                  FeedbackService.instance.correct();
                                } else {
                                  FeedbackService.instance.wrong();
                                }
                                setState(() {
                                  _weakSelectedOpt = opt;
                                  _weakCheckedOk = ok;
                                });
                              },
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: _weakSelectedOpt == opt
                                ? (_weakCheckedOk == true
                                    ? const Color(0xFFE8F8EE)
                                    : Colors.red.withValues(alpha: 0.14))
                                : cs.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _weakSelectedOpt == opt
                                  ? (_weakCheckedOk == true
                                      ? const Color(0xFF28C76F)
                                      : Colors.red)
                                  : cs.outlineVariant,
                            ),
                          ),
                          child: Text(
                            opt,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                ] else ...[
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          '| 试着补全薄弱句关键单词',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          FeedbackService.instance.select();
                          setState(() => _weakUseKeyboard = !_weakUseKeyboard);
                        },
                        icon: Icon(
                          _weakUseKeyboard
                              ? Icons.touch_app_rounded
                              : Icons.keyboard_alt_outlined,
                          size: 17,
                        ),
                        label: Text(_weakUseKeyboard ? '切点选词块' : '⌨️ 手打拼写'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        Text(
                          _weakCheckedOk != null
                              ? q.targetEn
                              : q.blankTemplate,
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                            color: _weakCheckedOk == true
                                ? const Color(0xFF1E9E54)
                                : cs.onSurface,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          q.targetZh,
                          style: TextStyle(color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (_weakUseKeyboard) ...[
                    TextField(
                      controller: _weakTypeCtrl,
                      autofocus: true,
                      decoration: const InputDecoration(
                        labelText: '输入空缺处的英文单词',
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => _submitWeakTyped(q),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: _weakCheckedOk != null
                          ? null
                          : () => _submitWeakTyped(q),
                      child: const Text('检查拼写'),
                    ),
                  ] else
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      alignment: WrapAlignment.center,
                      children: q.options.map((opt) {
                        return ActionChip(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          label: Text(
                            opt,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          onPressed: _weakCheckedOk != null
                              ? null
                              : () {
                                  final ok = opt.toLowerCase() ==
                                      q.blankAnswer.toLowerCase();
                                  if (ok) {
                                    FeedbackService.instance.correct();
                                  } else {
                                    FeedbackService.instance.wrong();
                                  }
                                  widget.voice.speak(q.targetEn, slow: false);
                                  setState(() {
                                    _weakSelectedOpt = opt;
                                    _weakCheckedOk = ok;
                                  });
                                },
                        );
                      }).toList(),
                    ),
                ],

                if (_weakCheckedOk != null) ...[
                  const SizedBox(height: 22),
                  Text(
                    _weakCheckedOk!
                        ? '✅ 干得漂亮！正确答案：${q.targetEn}'
                        : '💡 正确写法是：${q.targetEn}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: _weakCheckedOk!
                          ? const Color(0xFF1E9E54)
                          : Colors.deepOrange,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF28C76F),
                      ),
                      onPressed: () {
                        FeedbackService.instance.tap();
                        if (_weakDrillIdx + 1 < _weakDrills.length) {
                          setState(() {
                            _weakDrillIdx++;
                            _weakSelectedOpt = null;
                            _weakCheckedOk = null;
                            _weakTypeCtrl.clear();
                          });
                          final nextQ = _weakDrills[_weakDrillIdx];
                          if (nextQ.kind == 'listenPick') {
                            widget.voice.speak(nextQ.targetEn, slow: false);
                          }
                        } else {
                          setState(() {
                            _inWeaknessDrill = false;
                            _weakPoints.clear();
                          });
                        }
                      },
                      child: Text(
                        _weakDrillIdx + 1 < _weakDrills.length
                            ? '继续下一道强化题 →'
                            : '🎉 薄弱点已全部攻克，返回报告',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _submitWeakTyped(_WeakDrillQuestion q) {
    final typed = _weakTypeCtrl.text.trim();
    if (typed.isEmpty) return;
    final ok = typed.toLowerCase() == q.blankAnswer.toLowerCase();
    if (ok) {
      FeedbackService.instance.correct();
    } else {
      FeedbackService.instance.wrong();
    }
    widget.voice.speak(q.targetEn, slow: false);
    setState(() => _weakCheckedOk = ok);
  }
}

class _WeakDrillQuestion {
  final String kind; // 'listenPick' | 'fillSpell'
  final String targetEn;
  final String targetZh;
  final String blankTemplate;
  final String blankAnswer;
  final List<String> options;

  const _WeakDrillQuestion({
    required this.kind,
    required this.targetEn,
    required this.targetZh,
    this.blankTemplate = '',
    this.blankAnswer = '',
    required this.options,
  });
}
