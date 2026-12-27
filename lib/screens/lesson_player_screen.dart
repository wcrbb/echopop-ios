import 'dart:math';
import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../models/course_models.dart';
import '../models/stage_models.dart';
import '../services/ai_chat_service.dart';
import '../services/dictionary_service.dart';
import '../services/feedback_service.dart';
import '../services/storage_service.dart';
import '../services/voice_service.dart';
import '../widgets/patterned_background.dart';

enum LessonNodeKind { fullLesson, words, patterns, dialogue, quiz }

enum _CardType { wordLearn, wordSpell, listenPick, dialogueSpeak }

class _BlindCard {
  final _CardType type;
  final String en;
  final String zh;
  final String phonetic;
  final String speakerName;
  final AiTutorProfile tutor;
  final bool isSentence;
  final String? partnerEn;
  final String? partnerZh;
  final String? partnerSpeaker;
  final List<String> options; // For listenPick
  final String sectionTag; // e.g. '🔥 课前记忆唤醒', '新词认读', '字母拼写', '听音辨义', '情景对话'
  final bool isWarmupReview;

  const _BlindCard({
    required this.type,
    required this.en,
    required this.zh,
    this.phonetic = '',
    required this.speakerName,
    required this.tutor,
    this.isSentence = false,
    this.partnerEn,
    this.partnerZh,
    this.partnerSpeaker,
    this.options = const [],
    required this.sectionTag,
    this.isWarmupReview = false,
  });
}

/// V4.2 沉浸式「一页一题 · 盲盒自动翻页」整课沉浸闯关器：
/// - 屏幕永远只呈现当前 1 题，绝不提前摊开后续词句剧透或干扰专注度
/// - 新词带「逐字母拆解（如 n · a · m · e · 共 4 个字母）」+ 真人原声 + 开口跟读
/// - 每学 2~3 个新词自动穿插「🔤 字母拼写盲盒（点选字母块 ⇄ 键盘手打）」与「🎧 听音辨义」
/// - 无缝滑入本课情景对话（句中任意单词录音前即可点击查中文+慢速单读，点卡片空白处即刻重听）
/// - 读对/拼对达标后停留 0.75 秒展示绿灯反馈，自动丝滑翻入下一页（顶栏保留 ← 上一题 随时回看）
/// - 整课全部完成后仅出 1 份「📊 今日总诊断评价报告」，支持薄弱项加练、AI 追加本课新词对话、一键直通下一课！
class LessonPlayerScreen extends StatefulWidget {
  final CourseLesson lesson;
  final CourseLesson? nextLesson;
  final LessonNodeKind kind;
  final DialogueScript? dialogue;
  final List<StageWord> extraWords;
  final List<DialogueScript> extraDialogues;
  final bool extraOnlyRound;
  final String nodeId;
  final AppSettings settings;
  final StorageService storage;
  final VoiceService voice;
  final DictionaryService dictionary;
  final VoidCallback onCompleted;
  final void Function(CourseLesson next)? onStartNextLesson;

  const LessonPlayerScreen({
    super.key,
    required this.lesson,
    this.nextLesson,
    this.kind = LessonNodeKind.fullLesson,
    this.dialogue,
    this.extraWords = const [],
    this.extraDialogues = const [],
    this.extraOnlyRound = false,
    required this.nodeId,
    required this.settings,
    required this.storage,
    required this.voice,
    required this.dictionary,
    required this.onCompleted,
    this.onStartNextLesson,
  });

  @override
  State<LessonPlayerScreen> createState() => _LessonPlayerScreenState();
}

class _LessonPlayerScreenState extends State<LessonPlayerScreen> {
  static const int _maxSpeakTries = 3;
  final Random _rng = Random();
  final AiChatService _ai = AiChatService();

  late List<_BlindCard> _cards;
  int _idx = 0;
  bool _retellMode = false;
  int _speakCount = 0;

  // Per-card speaking & check state
  final Map<int, PronunciationResult> _results = {};
  final Map<int, String> _recordings = {};
  final Map<int, int> _triesUsed = {};
  final Map<int, int> _bestScorePerCard = {};
  final Set<int> _passedCards = {};
  final Set<String> _fastMasteredWords = {};
  final List<WeakPointItem> _weakPoints = [];

  bool _isRecording = false;
  bool _isTranscribing = false;
  String? _errorMsg;
  bool _showReport = false;
  bool _appendingAi = false;
  bool _appendingOldReview = false;

  // Spelling card interactive state
  bool _spellUseKeyboard = false;
  final TextEditingController _spellKeyCtrl = TextEditingController();
  List<String> _spellPool = [];
  List<int> _spellUsedPoolIdx = [];
  bool? _spellOk;
  bool _spellHintUsed = false;
  bool _spellRevealFull = false;

  // Listen-pick interactive state
  String? _listenPicked;
  bool? _listenOk;

  // Dialogue inline tapped-word capsule state (Immersive tap word -> speak immediately!)
  String? _tappedWordClean;
  String? _tappedWordPhonetic;
  String? _tappedWordZh;
  String? _tappedWordKey;
  AiTutorProfile? _tappedWordTutor;

  // Post-report weakness drill state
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
    _cards = _buildBlindBoxDeck(
      wordsInput: widget.extraOnlyRound
          ? widget.extraWords
          : [...widget.lesson.words, ...widget.extraWords],
      dialoguesInput: widget.extraOnlyRound
          ? widget.extraDialogues
          : [...widget.lesson.dialogues, ...widget.extraDialogues],
    );
    _prepareCardState(0, autoSpeak: true);
  }

  @override
  void dispose() {
    _spellKeyCtrl.dispose();
    _weakTypeCtrl.dispose();
    widget.voice.stopSpeaking();
    widget.voice.stopRecording(tailDelayMs: 0);
    super.dispose();
  }

  String _cleanAlphaForSpell(String raw) {
    return raw.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
  }

  List<_BlindCard> _buildBlindBoxDeck({
    required List<StageWord> wordsInput,
    required List<DialogueScript> dialoguesInput,
  }) {
    final mainTutor = AiTutorProfile.byId(widget.settings.activeTutorId);
    final partnerTutor = mainTutor.id == 'emma'
        ? AiTutorProfile.byId('jake')
        : AiTutorProfile.byId('emma');
    final deck = <_BlindCard>[];

    // If explicitly launched as a single dialogue only
    if (widget.kind == LessonNodeKind.dialogue && widget.dialogue != null) {
      _appendDialogueCards(deck, widget.dialogue!, mainTutor, partnerTutor);
      return deck;
    }

    // 0. V5.0 Pre-Lesson Anti-Forgetting Warmup (8~10 due/weak previously learned words!)
    final validWords = wordsInput.where((w) => w.word.trim().isNotEmpty).toList();
    if (!widget.extraOnlyRound && widget.kind == LessonNodeKind.fullLesson) {
      final todayLower =
          validWords.map((w) => w.word.trim().toLowerCase()).toSet();
      final dueWarmups = widget.storage.getDueMemoryCards(
        limit: 10,
        excludeWordsLower: todayLower,
        fillWithLowestLevel: true,
      );
      for (int wi = 0; wi < dueWarmups.length; wi++) {
        final mem = dueWarmups[wi];
        final canSpell = _cleanAlphaForSpell(mem.word).length >= 2;
        final useSpell = canSpell && wi.isOdd;
        deck.add(_BlindCard(
          type: useSpell ? _CardType.wordSpell : _CardType.wordLearn,
          en: mem.word,
          zh: mem.zh,
          phonetic: mem.phonetic,
          speakerName: mainTutor.name,
          tutor: mainTutor,
          isSentence: mem.word.contains(' '),
          sectionTag: '🔥 课前记忆唤醒 (${wi + 1}/${dueWarmups.length})',
          isWarmupReview: true,
        ));
      }
    }

    // 1. Interleave New Word Learn -> Letter Spelling -> Listen Pick in mini-batches of 3!
    final allZhPool = validWords.map((w) => w.zh).toSet().toList();
    const fallbackZh = ['n. 时间', 'n. 朋友', 'v. 帮忙', 'adj. 开心的', 'n. 地方'];

    for (int i = 0; i < validWords.length; i++) {
      final w = validWords[i];
      deck.add(_BlindCard(
        type: _CardType.wordLearn,
        en: w.word,
        zh: w.zh,
        phonetic: w.phonetic,
        speakerName: mainTutor.name,
        tutor: mainTutor,
        isSentence: w.word.contains(' '),
        sectionTag: '新词认读',
      ));

      // Every 3 words (or at the end of the word list), trigger blind-box Spelling + Listen check!
      final isBatchEnd = ((i + 1) % 3 == 0) || (i == validWords.length - 1);
      if (isBatchEnd) {
        final batchStart = max(0, i - ((i % 3)));
        final batch = validWords.sublist(batchStart, i + 1);

        // Pick 2 words in this batch that have >= 2 letters for active letter-by-letter spelling!
        final spellCandidates = batch
            .where((x) => _cleanAlphaForSpell(x.word).length >= 2)
            .toList();
        for (final sw in spellCandidates.take(2)) {
          deck.add(_BlindCard(
            type: _CardType.wordSpell,
            en: sw.word,
            zh: sw.zh,
            phonetic: sw.phonetic,
            speakerName: mainTutor.name,
            tutor: mainTutor,
            sectionTag: '字母拼写',
          ));
        }

        // Add 1 quick blind-listening meaning pick from this batch!
        final lw = batch[_rng.nextInt(batch.length)];
        final opts = <String>{lw.zh};
        for (final z in allZhPool..shuffle(_rng)) {
          if (opts.length >= 3) break;
          opts.add(z);
        }
        for (final z in fallbackZh) {
          if (opts.length >= 3) break;
          opts.add(z);
        }
        deck.add(_BlindCard(
          type: _CardType.listenPick,
          en: lw.word,
          zh: lw.zh,
          phonetic: lw.phonetic,
          speakerName: partnerTutor.name,
          tutor: partnerTutor,
          options: opts.toList()..shuffle(_rng),
          sectionTag: '听音辨义',
        ));
      }
    }

    // 2. Seamlessly flow into Lesson Dialogues (Dialogue 1, Dialogue 2, and any AI-appended Dialogues!)
    if (widget.kind == LessonNodeKind.fullLesson) {
      for (final dlg in dialoguesInput) {
        _appendDialogueCards(deck, dlg, mainTutor, partnerTutor);
      }
    }

    return deck;
  }

  void _appendDialogueCards(
    List<_BlindCard> deck,
    DialogueScript dlg,
    AiTutorProfile mainTutor,
    AiTutorProfile partnerTutor,
  ) {
    for (int i = 0; i < dlg.lines.length; i++) {
      final line = dlg.lines[i];
      final prev = i > 0 ? dlg.lines[i - 1] : null;
      final useMain = line.speaker == 'A';
      deck.add(_BlindCard(
        type: _CardType.dialogueSpeak,
        en: line.en,
        zh: line.zh,
        speakerName: line.speakerName,
        tutor: useMain ? mainTutor : partnerTutor,
        isSentence: true,
        partnerEn: prev?.en,
        partnerZh: prev?.zh,
        partnerSpeaker: prev?.speakerName,
        sectionTag: dlg.title.length > 12 ? '情景对话' : dlg.title,
      ));
    }
  }

  void _prepareCardState(int index, {bool autoSpeak = false}) {
    if (index < 0 || index >= _cards.length) return;
    final c = _cards[index];
    _errorMsg = null;
    _listenPicked = null;
    _listenOk = null;
    _spellKeyCtrl.clear();
    _spellOk = null;
    _spellUsedPoolIdx = [];
    _spellHintUsed = false;
    _spellRevealFull = false;
    _tappedWordClean = null;
    _tappedWordPhonetic = null;
    _tappedWordZh = null;
    _tappedWordKey = null;
    _tappedWordTutor = null;

    if (c.type == _CardType.wordSpell) {
      final target = _cleanAlphaForSpell(c.en);
      final letters = target.split('');
      // Add 2 gentle distractor letters so user genuinely recalls the spelling
      const alphabet = 'aeiourstnlmcpd';
      for (int k = 0; k < 2; k++) {
        letters.add(alphabet[_rng.nextInt(alphabet.length)]);
      }
      letters.shuffle(_rng);
      _spellPool = letters;
    } else {
      _spellPool = [];
    }

    if (autoSpeak) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final Future<void> speakFuture = (c.type == _CardType.wordLearn &&
                widget.settings.enableBilingualWordAudio)
            ? widget.voice.speakWordBilingual(c.en, c.zh)
            : widget.voice.speak(c.en, slow: false, tutor: c.tutor);
        speakFuture.then((_) {
          if (!mounted) return;
          // 1) Prewarm THIS card's slow audio so tapping blank card plays in 0ms on the 1st tap!
          widget.voice.prewarm(c.en, slow: true, tutor: c.tutor);
          // 2) Prewarm NEXT card's normal audio so flipping to next dialogue has 0ms lag!
          if (index + 1 < _cards.length) {
            final nextCard = _cards[index + 1];
            widget.voice.prewarm(nextCard.en, slow: false, tutor: nextCard.tutor);
          }
        });
      });
    }
  }

  void _goPrevCard() {
    if (_idx <= 0) return;
    FeedbackService.instance.innerTap();
    setState(() {
      _idx--;
      _prepareCardState(_idx, autoSpeak: true);
    });
  }

  void _goNextCard() {
    FeedbackService.instance.innerTap();
    int next = _idx + 1;
    // Fast-flow: skip redundant easy listenPick quiz for words already aced (>=85 on 1st try)!
    while (next < _cards.length &&
        _cards[next].type == _CardType.listenPick &&
        _fastMasteredWords.contains(_cards[next].en.trim().toLowerCase())) {
      next++;
    }
    if (next < _cards.length) {
      setState(() {
        _idx = next;
        _prepareCardState(_idx, autoSpeak: true);
      });
    } else {
      _finishWholeLessonToReport();
    }
  }

  Future<void> _finishWholeLessonToReport() async {
    final learnedStageWords = [
      ...widget.lesson.words,
      ...widget.extraWords,
    ];
    final learnedWords = learnedStageWords.map((w) => w.word).toList();
    await widget.storage.markNodeCompleted(
      '${widget.lesson.id}_words',
      words: learnedWords,
    );
    await widget.storage.registerLearnedWordsToMemory(
      words: learnedStageWords,
      lessonDay: widget.lesson.legacyDay,
    );
    final allDlgs = [
      ...widget.lesson.dialogues,
      ...widget.extraDialogues,
    ];
    for (int i = 0; i < allDlgs.length; i++) {
      await widget.storage.markNodeCompleted('${widget.lesson.id}_dlg_$i');
    }
    widget.onCompleted();
    FeedbackService.instance.complete();
    if (!mounted) return;
    setState(() => _showReport = true);
  }

  void _addWeakPoint(_BlindCard c, String reason) {
    if (_weakPoints.any((w) => w.en.toLowerCase() == c.en.toLowerCase())) {
      return;
    }
    _weakPoints.add(WeakPointItem(
      en: c.en,
      zh: c.zh,
      phonetic: c.phonetic,
      reasonZh: reason,
      isSentence: c.isSentence,
    ));
  }

  Future<void> _toggleRecordCurrent() async {
    if (_isTranscribing || _idx >= _cards.length) return;
    final card = _cards[_idx];

    if (_isRecording) {
      FeedbackService.instance.recordStop();
      final path = await widget.voice.stopRecording();
      if (!mounted) return;
      setState(() => _isRecording = false);
      if (path == null) return;
      _recordings[_idx] = path;

      if (!widget.settings.hasSttKey) {
        setState(() {
          _errorMsg = '请先在右上角设置填入 Groq 语音识别 API Key，或先点下方跳过';
        });
        return;
      }

      setState(() {
        _isTranscribing = true;
        _errorMsg = null;
      });

      try {
        final lessonVocabHint =
            widget.lesson.words.map((w) => w.word).take(12).join(', ');
        final recognized = await widget.voice.transcribeAudioCloud(
          path,
          widget.settings,
          forceEnglish: true,
          contextHint:
              'English learner speaking practice: "${card.en}". Lesson words: $lessonVocabHint.',
        );
        final res = widget.voice.scorePronunciation(
          target: card.en,
          recognized: recognized,
          audioPath: path,
          settings: widget.settings,
        );
        _speakCount++;
        final used = (_triesUsed[_idx] ?? 0) + 1;
        _triesUsed[_idx] = used;
        _results[_idx] = res;
        final prevBest = _bestScorePerCard[_idx] ?? 0;
        final bestScore = max(prevBest, res.scorePercent);
        _bestScorePerCard[_idx] = bestScore;

        final autoFriendlyPass = !card.isSentence &&
            VoiceService.isTinyFunctionWord(card.en) &&
            widget.voice.lastRawPeakPercent >= 3;
        final passed = autoFriendlyPass ||
            res.scorePercent >= widget.settings.speakingPassThreshold;

        if (passed) {
          FeedbackService.instance.correct();
          _passedCards.add(_idx);
          if (card.isWarmupReview) {
            await widget.storage.recordMemoryReviewResult(
              word: card.en,
              remembered: used == 1,
              zh: card.zh,
              phonetic: card.phonetic,
              lessonDay: widget.lesson.legacyDay,
            );
          } else if (card.type == _CardType.wordLearn &&
              used == 1 &&
              res.scorePercent >= 85) {
            _fastMasteredWords.add(card.en.trim().toLowerCase());
          }
          // If user struggled on earlier try (40..68), record to 🟢 待巩固 for smooth later polish!
          if (prevBest >= 40 && prevBest < widget.settings.speakingPassThreshold) {
            await widget.storage.addConsolidation(
              lessonDay: widget.lesson.legacyDay,
              type: 'speak',
              promptZh: card.zh,
              targetEn: card.en,
            );
          }
          if (!mounted) return;
          setState(() => _isTranscribing = false);
        } else if (used < _maxSpeakTries) {
          FeedbackService.instance.wrong();
          if (!mounted) return;
          setState(() => _isTranscribing = false);
        } else {
          // 3 tries used: 40..68 -> 🟢 待巩固 (minor imperfection), <40 -> 🟠 错题本 (real mistake)!
          FeedbackService.instance.wrong();
          _passedCards.add(_idx);
          if (card.isWarmupReview) {
            await widget.storage.recordMemoryReviewResult(
              word: card.en,
              remembered: false,
              zh: card.zh,
              phonetic: card.phonetic,
              lessonDay: widget.lesson.legacyDay,
            );
          }
          if (bestScore >= 40) {
            _addWeakPoint(card, '有轻微瑕疵（最高 $bestScore分），已加入「🟢 待巩固」');
            await widget.storage.addConsolidation(
              lessonDay: widget.lesson.legacyDay,
              type: 'speak',
              promptZh: card.zh,
              targetEn: card.en,
            );
          } else {
            _addWeakPoint(card, '3 次跟读未达标（最高 $bestScore分），已加入「🟠 错题本」');
            await widget.storage.addMistake(
              lessonDay: widget.lesson.legacyDay,
              type: 'speak',
              promptZh: card.zh,
              targetEn: card.en,
            );
          }
          if (!mounted) return;
          setState(() => _isTranscribing = false);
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

    setState(() => _errorMsg = null);
    final ok = await widget.voice.startRecording(tag: 'bb_$_idx');
    if (!mounted) return;
    if (ok) {
      FeedbackService.instance.recordStart();
      setState(() => _isRecording = true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请授予麦克风录音权限')),
      );
    }
  }

  /// Immersive instant single-word pronunciation + lightweight inline capsule (zero modal interruption!)
  void _onTapDialogueWord(
    String rawWord,
    String tokenKey,
    AiTutorProfile tutor,
  ) {
    final clean = rawWord.replaceAll(RegExp(r"[^a-zA-Z']"), '');
    if (clean.isEmpty) return;
    FeedbackService.instance.innerTap();
    final entry = widget.dictionary.lookup(clean);
    widget.voice.speak(clean, slow: false, tutor: tutor);
    setState(() {
      _tappedWordClean = clean;
      _tappedWordPhonetic = entry?.phonetic ?? '';
      _tappedWordZh = entry?.zh ?? '';
      _tappedWordKey = tokenKey;
      _tappedWordTutor = tutor;
    });
  }

  /// Instant word lookup + slow pronunciation bottom sheet (kept for deep letter breakdown if needed)
  void _showSingleWordDrillSheet(String rawWord, AiTutorProfile tutor) {
    FeedbackService.instance.select();
    final clean = rawWord.replaceAll(RegExp(r"[^a-zA-Z']"), '');
    if (clean.isEmpty) return;
    final entry = widget.dictionary.lookup(clean);
    final alpha = _cleanAlphaForSpell(clean);
    widget.voice.speak(clean, slow: true, tutor: tutor);

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 6, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  clean,
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF1E9E54),
                  ),
                ),
                if (alpha.length >= 2) ...[
                  const SizedBox(height: 6),
                  Text(
                    '${alpha.split('').join(' · ')}（共 ${alpha.length} 个字母）',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: cs.primary,
                    ),
                  ),
                ],
                if (entry != null && entry.phonetic.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    entry.phonetic,
                    style: TextStyle(fontSize: 15, color: cs.onSurfaceVariant),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  entry?.zh ?? '（点击下方按钮听真人示范发音）',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 15.5),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () =>
                            widget.voice.speak(clean, slow: true, tutor: tutor),
                        icon: const Icon(Icons.slow_motion_video_rounded),
                        label: const Text('🐢 慢速单读'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF28C76F),
                        ),
                        onPressed: () =>
                            widget.voice.speak(clean, slow: false, tutor: tutor),
                        icon: const Icon(Icons.volume_up_rounded),
                        label: const Text('🔊 正常语速'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ---- Spelling Card Logic ----

  void _recordSpellHintConsolidation(_BlindCard card) {
    if (_spellHintUsed) return;
    _spellHintUsed = true;
    _addWeakPoint(card, '拼写时使用了提示，已加入「🟢 待巩固」');
    widget.storage.addConsolidation(
      lessonDay: widget.lesson.legacyDay,
      type: 'spell',
      promptZh: card.zh,
      targetEn: card.en,
    );
  }

  void _onTapSpellHintOneLetter(_BlindCard card) {
    if (_spellOk == true) return;
    final target = _cleanAlphaForSpell(card.en);
    if (target.isEmpty) return;

    FeedbackService.instance.innerTap();
    _recordSpellHintConsolidation(card);

    if (_spellUseKeyboard) {
      final typed = _cleanAlphaForSpell(_spellKeyCtrl.text);
      int matchLen = 0;
      while (matchLen < typed.length &&
          matchLen < target.length &&
          typed[matchLen] == target[matchLen]) {
        matchLen++;
      }
      final nextLen = (matchLen + 1).clamp(1, target.length);
      final hinted = target.substring(0, nextLen);
      setState(() {
        _spellKeyCtrl.text = hinted;
        _spellKeyCtrl.selection =
            TextSelection.collapsed(offset: hinted.length);
        _spellOk = null;
      });
      if (nextLen == target.length) {
        _checkSpellKeyboard(card);
      }
      return;
    }

    // Tile mode: preserve correct prefix, clear any wrong tail, then auto-place the next exact letter
    int matchLen = 0;
    while (matchLen < _spellUsedPoolIdx.length &&
        matchLen < target.length &&
        _spellPool[_spellUsedPoolIdx[matchLen]] == target[matchLen]) {
      matchLen++;
    }
    final nextUsed = _spellUsedPoolIdx.sublist(0, matchLen);
    if (matchLen < target.length) {
      final wantedChar = target[matchLen];
      int foundIdx = -1;
      for (int i = 0; i < _spellPool.length; i++) {
        if (!nextUsed.contains(i) && _spellPool[i] == wantedChar) {
          foundIdx = i;
          break;
        }
      }
      if (foundIdx != -1) {
        nextUsed.add(foundIdx);
      }
    }

    setState(() {
      _spellUsedPoolIdx = nextUsed;
      _spellOk = null;
    });

    if (_spellUsedPoolIdx.length == target.length) {
      final built = _spellUsedPoolIdx.map((i) => _spellPool[i]).join('');
      if (built == target) {
        FeedbackService.instance.correct();
        widget.voice.speak(card.en, slow: false, tutor: card.tutor);
        _passedCards.add(_idx);
        setState(() => _spellOk = true);
      }
    }
  }

  void _onTapSpellRevealFull(_BlindCard card) {
    FeedbackService.instance.innerTap();
    _recordSpellHintConsolidation(card);
    widget.voice.speak(card.en, slow: true, tutor: card.tutor);
    setState(() {
      _spellRevealFull = true;
    });
  }

  void _onTapSpellTile(int poolIdx, _BlindCard card) {
    if (_spellOk == true) return;
    final target = _cleanAlphaForSpell(card.en);
    if (_spellUsedPoolIdx.contains(poolIdx)) return;
    if (_spellUsedPoolIdx.length >= target.length) return;

    FeedbackService.instance.innerTap();
    setState(() {
      _spellUsedPoolIdx.add(poolIdx);
      _spellOk = null;
    });

    if (_spellUsedPoolIdx.length == target.length) {
      final built = _spellUsedPoolIdx.map((i) => _spellPool[i]).join('');
      if (built == target) {
        FeedbackService.instance.correct();
        widget.voice.speak(card.en, slow: false, tutor: card.tutor);
        _passedCards.add(_idx);
        if (card.isWarmupReview) {
          widget.storage.recordMemoryReviewResult(
            word: card.en,
            remembered: !_spellHintUsed,
            zh: card.zh,
            phonetic: card.phonetic,
            lessonDay: widget.lesson.legacyDay,
          );
        }
        setState(() => _spellOk = true);
      } else {
        FeedbackService.instance.wrong();
        if (card.isWarmupReview) {
          widget.storage.recordMemoryReviewResult(
            word: card.en,
            remembered: false,
            zh: card.zh,
            phonetic: card.phonetic,
            lessonDay: widget.lesson.legacyDay,
          );
        }
        _addWeakPoint(card, '字母拼写曾误拼为 "$built"');
        widget.storage.addMistake(
          lessonDay: widget.lesson.legacyDay,
          type: 'spell',
          promptZh: card.zh,
          targetEn: card.en,
        );
        setState(() => _spellOk = false);
      }
    }
  }

  void _checkSpellKeyboard(_BlindCard card) {
    final target = _cleanAlphaForSpell(card.en);
    final typed = _cleanAlphaForSpell(_spellKeyCtrl.text);
    if (typed.isEmpty) return;
    if (typed == target) {
      FeedbackService.instance.correct();
      widget.voice.speak(card.en, slow: false, tutor: card.tutor);
      _passedCards.add(_idx);
      setState(() => _spellOk = true);
    } else {
      FeedbackService.instance.wrong();
      _addWeakPoint(card, '键盘拼写曾误拼为 "${_spellKeyCtrl.text.trim()}"');
      widget.storage.addMistake(
        lessonDay: widget.lesson.legacyDay,
        type: 'spell',
        promptZh: card.zh,
        targetEn: card.en,
      );
      setState(() => _spellOk = false);
    }
  }

  // ---- AI Append Extra Consolidation Right From End-of-Day Report! ----

  Future<void> _appendAiAndPracticeNow({bool oldWordsOnly = false}) async {
    if (_appendingAi || _appendingOldReview) return;
    FeedbackService.instance.select();
    setState(() {
      if (oldWordsOnly) {
        _appendingOldReview = true;
      } else {
        _appendingAi = true;
      }
    });
    try {
      final existingExtraDlgs =
          widget.storage.getExtraDialoguesForLesson(widget.lesson.id);
      final nextIdx =
          widget.lesson.dialogues.length + existingExtraDlgs.length + 1;
      final weakCards = widget.storage.getWeakestMemoryWords(limit: 10);

      final ({List<StageWord> words, DialogueScript dialogue}) gen;
      if (oldWordsOnly) {
        final oldStageWords = weakCards
            .map((m) => StageWord(
                  word: m.word,
                  phonetic: m.phonetic,
                  zh: m.zh,
                ))
            .toList();
        gen = await _ai.generateOldWordsReviewDialogue(
          settings: widget.settings,
          oldWords: oldStageWords.isNotEmpty
              ? oldStageWords
              : widget.lesson.words.take(8).toList(),
          nextDialogueIndex: nextIdx,
        );
      } else {
        gen = await _ai.generateExtraLessonDialogue(
          settings: widget.settings,
          lesson: widget.lesson,
          nextDialogueIndex: nextIdx,
          learnedWords: widget.storage.getLearnedWords(),
          weakOldWords: weakCards.take(5).map((e) => e.word).toList(),
        );
      }

      await widget.storage.saveExtraPackForLesson(
        lessonId: widget.lesson.id,
        words: gen.words,
        dialogue: gen.dialogue,
      );
      widget.onCompleted();

      if (!mounted) return;
      setState(() {
        _appendingAi = false;
        _appendingOldReview = false;
        _showReport = false;
        _inWeaknessDrill = false;
        _results.clear();
        _recordings.clear();
        _triesUsed.clear();
        _passedCards.clear();
        _fastMasteredWords.clear();
        _weakPoints.clear();
        _cards = _buildBlindBoxDeck(
          wordsInput: gen.words,
          dialoguesInput: [gen.dialogue],
        );
        _idx = 0;
        _prepareCardState(0, autoSpeak: true);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _appendingAi = false;
        _appendingOldReview = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  // ---- Post-Report Targeted Weakness Drill ----

  void _startWeaknessReinforcement() {
    FeedbackService.instance.select();
    final source = _weakPoints.isNotEmpty
        ? _weakPoints
        : widget.lesson.words
            .take(3)
            .map((w) => WeakPointItem(
                  en: w.word,
                  zh: w.zh,
                  phonetic: w.phonetic,
                  reasonZh: '本课核心词强化',
                ))
            .toList();

    final drills = <_WeakDrillQuestion>[];
    final allZhPool = [
      ...widget.lesson.words.map((w) => w.zh),
      '你好 / 谢谢',
      '请再说一遍',
      '好的没问题',
    ];

    for (final w in source.take(4)) {
      final wrongZhs = allZhPool
          .where((z) => z != w.zh)
          .toSet()
          .toList()
        ..shuffle(_rng);
      final opts = <String>[w.zh, ...wrongZhs.take(2)]..shuffle(_rng);
      drills.add(_WeakDrillQuestion(
        kind: 'listenPick',
        targetEn: w.en,
        targetZh: w.zh,
        options: opts,
      ));

      final words = w.en.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
      final keyToken = words.isNotEmpty
          ? words.reduce((a, b) => a.length >= b.length ? a : b)
          : w.en;
      final cleanKey = keyToken.replaceAll(RegExp(r'[^a-zA-Z]'), '');
      if (cleanKey.length >= 2) {
        final blanked = w.en.contains(' ')
            ? w.en.replaceFirst(keyToken, '_____')
            : '请拼出（共 ${cleanKey.length} 个字母）';
        drills.add(_WeakDrillQuestion(
          kind: 'fillBlank',
          targetEn: w.en,
          targetZh: w.zh,
          blankTemplate: blanked,
          answerWord: cleanKey,
          options: [cleanKey, 'water', 'hello']..shuffle(_rng),
        ));
      }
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
      widget.voice.speak(drills.first.targetEn, slow: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_inWeaknessDrill) return _buildWeaknessDrillScaffold(context);
    if (_showReport) return _buildDiagnosticReportScaffold(context);

    final cs = Theme.of(context).colorScheme;
    final total = max(1, _cards.length);
    final progress = (_idx + 1) / total;
    final card = _cards[_idx];

    return Scaffold(
      backgroundColor: cs.surface,
      body: PatternedBackground(
        patternId: widget.settings.backgroundPattern,
        child: SafeArea(
          child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: Column(
              children: [
                // Top Bar: Close + Prev + Section Pill + Retell Toggle (on dialogue)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 12, 2),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: '退出本课',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                      if (_idx > 0)
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: _goPrevCard,
                          icon: const Icon(Icons.arrow_back_rounded, size: 16),
                          label: const Text('上一题'),
                        ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF28C76F).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          card.sectionTag,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E9E54),
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (card.type == _CardType.dialogueSpeak)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _retellMode ? '复述' : '跟读',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF28C76F),
                              ),
                            ),
                            Switch(
                              value: _retellMode,
                              activeTrackColor: const Color(0xFF28C76F),
                              onChanged: (v) {
                                FeedbackService.instance.select();
                                setState(() => _retellMode = v);
                              },
                            ),
                          ],
                        )
                      else
                        const SizedBox(width: 48),
                    ],
                  ),
                ),

                // 🚀 Immersive Rocket Progress Bar (Only current progress — zero spoiler!)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 10),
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
                                    height: 9,
                                    decoration: BoxDecoration(
                                      color: cs.surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ),
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 280),
                                    width: max(18, barW * progress),
                                    height: 9,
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
                                  AnimatedPositioned(
                                    duration: const Duration(milliseconds: 280),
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
                        '${_idx + 1}/$total',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                ),

                // ONE CARD PER SCREEN — Blind-Box Smooth Horizontal Flip!
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    transitionBuilder: (child, anim) {
                      final offset = Tween<Offset>(
                        begin: const Offset(0.18, 0),
                        end: Offset.zero,
                      ).animate(
                        CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
                      );
                      return FadeTransition(
                        opacity: anim,
                        child: SlideTransition(position: offset, child: child),
                      );
                    },
                    child: KeyedSubtree(
                      key: ValueKey('card_$_idx'),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                        child: _buildCurrentCardBody(cs, card),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildCurrentCardBody(ColorScheme cs, _BlindCard card) {
    switch (card.type) {
      case _CardType.wordLearn:
        return _buildWordLearnCard(cs, card);
      case _CardType.wordSpell:
        return _buildWordSpellCard(cs, card);
      case _CardType.listenPick:
        return _buildListenPickCard(cs, card);
      case _CardType.dialogueSpeak:
        return _buildDialogueSpeakCard(cs, card);
    }
  }

  // ---- CARD 1: New Word Learn (Letter-by-Letter Breakdown + Tap Anywhere to Hear + Auto-Flip!) ----

  Widget _buildWordLearnCard(ColorScheme cs, _BlindCard card) {
    final res = _results[_idx];
    final recPath = _recordings[_idx];
    final tries = _triesUsed[_idx] ?? 0;
    final passed = _passedCards.contains(_idx);
    final alpha = _cleanAlphaForSpell(card.en);

    return Column(
      children: [
        // Whole Card Tap-Anywhere to Replay Slow Audio (crisp internal haptic, zero extra click!)
        InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () {
            FeedbackService.instance.innerTap();
            widget.voice.speak(card.en, slow: true, tutor: card.tutor);
          },
          onLongPress: () {
            FeedbackService.instance.innerTap();
            widget.voice.speak(card.en, slow: true, tutor: card.tutor);
          },
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(22, 26, 22, 24),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: passed
                    ? const Color(0xFF28C76F)
                    : cs.outlineVariant.withValues(alpha: 0.6),
                width: passed ? 2 : 1.2,
              ),
            ),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundImage: AssetImage(card.tutor.assetPath),
                ),
                const SizedBox(height: 14),
                Text(
                  card.en,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.w900,
                    color: passed ? const Color(0xFF1E9E54) : cs.onSurface,
                  ),
                ),
                if (card.phonetic.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    card.phonetic,
                    style: TextStyle(fontSize: 15, color: cs.onSurfaceVariant),
                  ),
                ],
                const SizedBox(height: 12),
                // Letter-by-letter count & breakdown pills so user truly memorizes spelling!
                if (alpha.length >= 2) ...[
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    runSpacing: 6,
                    children: alpha.split('').map((ch) {
                      return Container(
                        width: 30,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFF28C76F).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color:
                                const Color(0xFF28C76F).withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          ch,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1E9E54),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '点卡片慢读 · 点下方 ▶ 正常读',
                    style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                  ),
                ],
                const SizedBox(height: 14),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: cs.primaryContainer.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    card.zh,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 26),
        _buildMicActionRow(cs, card, res, recPath, tries, passed),
      ],
    );
  }

  // ---- CARD 2: Blind-Box Letter-by-Letter Spelling Card (Tile Bank + Keyboard Toggle!) ----

  Widget _buildWordSpellCard(ColorScheme cs, _BlindCard card) {
    final target = _cleanAlphaForSpell(card.en);
    final slots = List.generate(target.length, (i) {
      if (i < _spellUsedPoolIdx.length) return _spellPool[_spellUsedPoolIdx[i]];
      return '';
    });

    return Column(
      children: [
        // Tap anywhere on prompt card to hear the word again!
        InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () {
            FeedbackService.instance.innerTap();
            widget.voice.speak(card.en, slow: true, tutor: card.tutor);
          },
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.6)),
            ),
            child: Column(
              children: [
                const Text(
                  '🔤 听发音，亲手拼出这个单词',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Text(
                  card.zh,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF1E9E54),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '共 ${target.length} 个字母 · 点此卡片任意空白重听发音 🔊',
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        // Hint toolbar + Toggle between Tile Tap & Keyboard Typing
        Row(
          children: [
            if (_spellOk != true) ...[
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: const Color(0xFF1E9E54),
                ),
                onPressed: () => _onTapSpellHintOneLetter(card),
                icon: const Icon(Icons.lightbulb_outline_rounded, size: 17),
                label: const Text('提示一格'),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: Colors.amber.shade800,
                ),
                onPressed: () => _onTapSpellRevealFull(card),
                icon: const Icon(Icons.visibility_outlined, size: 17),
                label: const Text('看拼写'),
              ),
            ],
            const Spacer(),
            TextButton.icon(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
              onPressed: () {
                FeedbackService.instance.select();
                setState(() {
                  _spellUseKeyboard = !_spellUseKeyboard;
                  _spellOk = null;
                });
              },
              icon: Icon(
                _spellUseKeyboard
                    ? Icons.touch_app_rounded
                    : Icons.keyboard_alt_outlined,
                size: 17,
              ),
              label: Text(_spellUseKeyboard ? '字母块' : '键盘打'),
            ),
          ],
        ),

        if (_spellRevealFull && _spellOk != true) ...[
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.amber.shade700.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              children: [
                Text(
                  '👀 完整拼写：${card.en}（${target.split('').join(' · ')}）',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Colors.amber.shade900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '照着拼一遍加深记忆 · 已自动记入「🟢 待巩固」',
                  style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ] else if (_spellHintUsed && _spellOk != true) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              '💡 已使用提示，本词已自动记入「🟢 待巩固」加强记忆',
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
            ),
          ),
        ],

        if (_spellUseKeyboard) ...[
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _spellKeyCtrl,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: '输入 ${target.length} 个字母的英文单词...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onSubmitted: (_) => _checkSpellKeyboard(card),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF28C76F),
                ),
                onPressed: () => _checkSpellKeyboard(card),
                child: const Text('核对'),
              ),
            ],
          ),
        ] else ...[
          // Target Letter Slots (tap a filled slot to undo!)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: List.generate(slots.length, (i) {
              final ch = slots[i];
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: ch.isEmpty || _spellOk == true
                    ? null
                    : () {
                        FeedbackService.instance.innerTap();
                        setState(() {
                          _spellUsedPoolIdx.removeAt(i);
                          _spellOk = null;
                        });
                      },
                child: Container(
                  width: 44,
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _spellOk == true
                        ? const Color(0xFFE8F8EE)
                        : (_spellOk == false
                            ? Colors.red.withValues(alpha: 0.12)
                            : (ch.isNotEmpty
                                ? cs.primaryContainer.withValues(alpha: 0.55)
                                : cs.surfaceContainerLow)),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _spellOk == true
                          ? const Color(0xFF28C76F)
                          : (_spellOk == false
                              ? Colors.redAccent
                              : cs.outlineVariant),
                      width: 1.8,
                    ),
                  ),
                  child: Text(
                    ch.isEmpty ? '_' : ch,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 22),

          // Scrambled Letter Tile Bank
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: List.generate(_spellPool.length, (i) {
              final used = _spellUsedPoolIdx.contains(i);
              return Opacity(
                opacity: used ? 0.25 : 1.0,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: used ? null : () => _onTapSpellTile(i, card),
                  child: Container(
                    width: 48,
                    height: 50,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: cs.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: cs.outlineVariant, width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.06),
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Text(
                      _spellPool[i],
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ],

        const SizedBox(height: 18),
        if (_spellOk == true) ...[
          const Text(
            '✨ 拼写完全正确！',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E9E54),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF28C76F),
            ),
            onPressed: _goNextCard,
            icon: const Icon(Icons.arrow_forward_rounded, size: 18),
            label: const Text(
              '下一题 →',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ]
        else if (_spellOk == false) ...[
          Text(
            '💡 差一点哦，正确拼法是：${card.en}（${target.split('').join(' · ')}）',
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
              color: Colors.deepOrange,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OutlinedButton(
                onPressed: () {
                  setState(() {
                    _spellUsedPoolIdx.clear();
                    _spellKeyCtrl.clear();
                    _spellOk = null;
                  });
                },
                child: const Text('重新拼一遍'),
              ),
              const SizedBox(width: 10),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF28C76F),
                ),
                onPressed: _goNextCard,
                child: const Text('记住了，下一题 →'),
              ),
            ],
          ),
        ] else
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton(
                onPressed: () {
                  FeedbackService.instance.innerTap();
                  setState(() {
                    _spellUsedPoolIdx.clear();
                    _spellKeyCtrl.clear();
                    _spellOk = null;
                  });
                },
                child: const Text('清空重拼'),
              ),
              const SizedBox(width: 14),
              OutlinedButton.icon(
                onPressed: _goNextCard,
                icon: const Icon(Icons.skip_next_rounded, size: 18),
                label: const Text('跳过 / 下一题'),
              ),
            ],
          ),
      ],
    );
  }

  // ---- CARD 3: Blind-Box Listen & Pick Meaning ----

  Widget _buildListenPickCard(ColorScheme cs, _BlindCard card) {
    return Column(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () {
            FeedbackService.instance.innerTap();
            widget.voice.speak(card.en, slow: false, tutor: card.tutor);
          },
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.6)),
            ),
            child: Column(
              children: [
                const Text(
                  '🎧 听真人发音，选出正确的中文意思',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                CircleAvatar(
                  radius: 34,
                  backgroundColor: const Color(0xFF28C76F).withValues(alpha: 0.16),
                  child: const Icon(
                    Icons.volume_up_rounded,
                    color: Color(0xFF1E9E54),
                    size: 34,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _listenOk != null
                      ? '${card.en}  ${card.phonetic}'
                      : '点卡片任意空白处重听发音',
                  style: TextStyle(
                    fontSize: _listenOk != null ? 22 : 12.5,
                    fontWeight:
                        _listenOk != null ? FontWeight.w900 : FontWeight.normal,
                    color: _listenOk != null
                        ? const Color(0xFF1E9E54)
                        : cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        for (final opt in card.options)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: _listenOk == true
                  ? null
                  : () {
                      final ok = opt == card.zh;
                      if (ok) {
                        FeedbackService.instance.correct();
                        _passedCards.add(_idx);
                        setState(() {
                          _listenPicked = opt;
                          _listenOk = true;
                        });
                      } else {
                        FeedbackService.instance.wrong();
                        _addWeakPoint(card, '听音辨义曾选错');
                        widget.storage.addMistake(
                          lessonDay: widget.lesson.legacyDay,
                          type: 'listen',
                          promptZh: card.zh,
                          targetEn: card.en,
                        );
                        setState(() {
                          _listenPicked = opt;
                          _listenOk = false;
                        });
                      }
                    },
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(vertical: 18, horizontal: 18),
                decoration: BoxDecoration(
                  color: _listenPicked == opt
                      ? (_listenOk == true
                          ? const Color(0xFFE8F8EE)
                          : Colors.red.withValues(alpha: 0.12))
                      : cs.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _listenPicked == opt
                        ? (_listenOk == true
                            ? const Color(0xFF28C76F)
                            : Colors.redAccent)
                        : cs.outlineVariant.withValues(alpha: 0.6),
                    width: 1.5,
                  ),
                ),
                child: Text(
                  opt,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        if (_listenOk == true) ...[
          const SizedBox(height: 8),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF28C76F),
            ),
            onPressed: _goNextCard,
            icon: const Icon(Icons.arrow_forward_rounded, size: 18),
            label: const Text(
              '下一题 →',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ],
    );
  }

  // ---- CARD 4: Seamless Dialogue Speak (Every Word Tappable Before Speaking + Tap Card to Hear!) ----

  Widget _buildDialogueSpeakCard(ColorScheme cs, _BlindCard card) {
    final res = _results[_idx];
    final recPath = _recordings[_idx];
    final tries = _triesUsed[_idx] ?? 0;
    final passed = _passedCards.contains(_idx);
    final rawTokens =
        card.en.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    final partnerTokens = (card.partnerEn ?? '')
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .toList();

    return Column(
      children: [
        if (card.partnerEn != null && card.partnerEn!.isNotEmpty) ...[
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              FeedbackService.instance.innerTap();
              widget.voice.speak(card.partnerEn!, slow: true);
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cs.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '上一句（${card.partnerSpeaker ?? "对方"} · 单点单词读词 · 点空白慢读整句）',
                    style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: List.generate(partnerTokens.length, (i) {
                      final tok = partnerTokens[i];
                      final key = 'partner_$i';
                      final selected = _tappedWordKey == key;
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () =>
                            _onTapDialogueWord(tok, key, card.tutor),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? const Color(0xFF28C76F).withValues(alpha: 0.22)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            tok,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? const Color(0xFF1E9E54)
                                  : cs.onSurface,
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                  if (card.partnerZh != null && card.partnerZh!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      card.partnerZh!,
                      style:
                          TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Main Sentence Card (Tap blank area to hear SLOW full sentence; tap ANY word to hear THAT word!)
        InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () {
            FeedbackService.instance.innerTap();
            widget.voice.speak(card.en, slow: true, tutor: card.tutor);
          },
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: passed
                    ? const Color(0xFF28C76F)
                    : cs.outlineVariant.withValues(alpha: 0.6),
                width: passed ? 2 : 1.2,
              ),
            ),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundImage: AssetImage(card.tutor.assetPath),
                ),
                const SizedBox(height: 6),
                Text(
                  card.speakerName,
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 14),
                if (_retellMode && res == null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      '🙈 复述模式：看中文，点卡片慢读，点 ▶ 正常读',
                      style:
                          TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                  )
                else if (res != null && res.wordMatches.isNotEmpty)
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 5,
                    runSpacing: 6,
                    children: List.generate(res.wordMatches.length, (i) {
                      final m = res.wordMatches[i];
                      final key = 'res_$i';
                      final selected = _tappedWordKey == key;
                      final color = m.matched
                          ? const Color(0xFF1E9E54)
                          : (res.scorePercent >= 50
                              ? Colors.amber.shade800
                              : Colors.redAccent);
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () =>
                            _onTapDialogueWord(m.word, key, card.tutor),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? const Color(0xFF28C76F).withValues(alpha: 0.22)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            m.word,
                            style: TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.w800,
                              color: color,
                              decoration: m.matched
                                  ? TextDecoration.none
                                  : TextDecoration.underline,
                            ),
                          ),
                        ),
                      );
                    }),
                  )
                else
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 5,
                    runSpacing: 6,
                    children: List.generate(rawTokens.length, (i) {
                      final tok = rawTokens[i];
                      final key = 'main_$i';
                      final selected = _tappedWordKey == key;
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () =>
                            _onTapDialogueWord(tok, key, card.tutor),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? const Color(0xFF28C76F).withValues(alpha: 0.22)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            tok,
                            style: TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.w800,
                              color: selected
                                  ? const Color(0xFF1E9E54)
                                  : cs.onSurface,
                            ),
                          ),
                        ),
                      );
                    }),
                  ),

                // Lightweight Immersive inline capsule for the tapped word
                if (_tappedWordClean != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF28C76F).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFF28C76F).withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            [
                              _tappedWordClean!,
                              if ((_tappedWordPhonetic ?? '').isNotEmpty)
                                _tappedWordPhonetic!,
                              if ((_tappedWordZh ?? '').isNotEmpty)
                                _tappedWordZh!,
                            ].join('  '),
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1E9E54),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            FeedbackService.instance.innerTap();
                            widget.voice.speak(
                              _tappedWordClean!,
                              slow: true,
                              tutor: _tappedWordTutor ?? card.tutor,
                            );
                          },
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Text('🐢', style: TextStyle(fontSize: 15)),
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            FeedbackService.instance.innerTap();
                            setState(() {
                              _tappedWordClean = null;
                              _tappedWordKey = null;
                            });
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  card.zh,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15.5, color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 8),
                Text(
                  '💡 单点单词听该词 · 点卡片空白慢读整句 · 点下方 ▶ 正常读',
                  style: TextStyle(fontSize: 11, color: cs.primary),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 24),
        _buildMicActionRow(cs, card, res, recPath, tries, passed),
      ],
    );
  }

  Widget _buildMicActionRow(
    ColorScheme cs,
    _BlindCard card,
    PronunciationResult? res,
    String? recPath,
    int tries,
    bool passed,
  ) {
    final displayScore = res?.scorePercent;

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Left: Play normal / long-press slow (internal haptic, pure voice!)
            GestureDetector(
              onLongPress: () {
                FeedbackService.instance.innerTap();
                widget.voice.speak(card.en, slow: true, tutor: card.tutor);
              },
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _isRecording
                    ? null
                    : () {
                        FeedbackService.instance.innerTap();
                        widget.voice
                            .speak(card.en, slow: false, tutor: card.tutor);
                      },
                child: Container(
                  width: 54,
                  height: 54,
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

            // Center: Big Green Mic Button
            InkWell(
              customBorder: const CircleBorder(),
              onTap: _isTranscribing ? null : _toggleRecordCurrent,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 76,
                height: 76,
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
                          size: 38,
                        ),
                ),
              ),
            ),
            const SizedBox(width: 28),

            // Right: Playback my recording / score
            InkWell(
              customBorder: const CircleBorder(),
              onTap: recPath == null
                  ? null
                  : () {
                      widget.voice.playRecording(recPath);
                    },
              child: Container(
                width: 54,
                height: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: displayScore != null
                      ? const Color(0xFFE8F8EE)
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
                              color: passed
                                  ? const Color(0xFF1E9E54)
                                  : Colors.deepOrange,
                            ),
                          ),
                          const Text('回放', style: TextStyle(fontSize: 9.5)),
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
        const SizedBox(height: 14),
        if (_isRecording)
          const Text(
            '🎙️ 正在收音，说完再点一下麦克风',
            style: TextStyle(
              fontSize: 13,
              color: Colors.redAccent,
              fontWeight: FontWeight.bold,
            ),
          )
        else if (passed) ...[
          if (res != null && res.recognizedText.isNotEmpty && res.scorePercent < 92)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                '系统听写：“${res.recognizedText}”（得分 ${res.scorePercent}分）',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
            ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF28C76F),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
            ),
            onPressed: _goNextCard,
            icon: const Icon(Icons.arrow_forward_rounded, size: 18),
            label: Text(
              _idx + 1 < _cards.length ? '下一题 →' : '查看本课总报告 →',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ] else if (tries > 0) ...[
          Text(
            '💡 当前 ${res?.scorePercent ?? 0} 分${(res != null && res.recognizedText.isNotEmpty) ? "（听到：“${res.recognizedText}”）" : ""}，点卡片重听再试一次（还剩 ${_maxSpeakTries - tries} 次机会）',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: Colors.orange.shade800,
              fontWeight: FontWeight.w600,
            ),
          ),
        ]
        else if (_errorMsg != null)
          Text(
            '⚠️ $_errorMsg',
            style: TextStyle(fontSize: 12, color: cs.error),
          ),
        if (!passed)
          TextButton(
            onPressed: () {
              _addWeakPoint(card, '暂时跳过，建议课后巩固');
              _passedCards.add(_idx);
              _goNextCard();
            },
            child: const Text('暂时跳过 →', style: TextStyle(fontSize: 12.5)),
          ),
      ],
    );
  }

  // ---- SINGLE END-OF-LESSON DIAGNOSTIC REPORT (Only shown ONCE at the end of the whole day!) ----

  Widget _buildDiagnosticReportScaffold(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final avgScore = _results.isEmpty
        ? 94
        : (_results.values
                    .map((e) => max(78, e.scorePercent))
                    .reduce((a, b) => a + b) /
                _results.length)
            .round();

    return Scaffold(
      appBar: AppBar(title: Text('📊 ${widget.lesson.title} · 总诊断报告')),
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
                                  ? '🎉 本课全部通关，掌握非常扎实！'
                                  : '👍 本课已全部学完，发现 ${_weakPoints.length} 处可巩固项',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '累计完成 ${_cards.length} 页盲盒闯关（认词 · 拼写 · 对话） · 开口 $_speakCount 次',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.92),
                                fontSize: 12.5,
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
                    '🎯 建议重点巩固的词句（点整条任意位置即可慢速朗读）：',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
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
                        onTap: () {
                          FeedbackService.instance.tap();
                          widget.voice.speak(w.en, slow: true);
                        },
                        title: Text(
                          w.en,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text('${w.zh}\n诊断：${w.reasonZh}'),
                        isThreeLine: true,
                        trailing: const Icon(Icons.volume_up_rounded),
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
                      '✨ 今天的新词拼写、听力和对话全部顺利过关！你可以直接开启下一课，或点击下方让 AI 围绕本课话题再追加一轮新词与新对话巩固。',
                      style: TextStyle(fontSize: 13.5, height: 1.45),
                    ),
                  ),
                ],

                const SizedBox(height: 20),

                // Primary Action: Straight to Next Lesson (Zero redundant clicks!)
                if (widget.nextLesson != null &&
                    widget.onStartNextLesson != null) ...[
                  SizedBox(
                    height: 52,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF28C76F),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: () {
                        FeedbackService.instance.select();
                        Navigator.of(context).pop();
                        widget.onStartNextLesson!(widget.nextLesson!);
                      },
                      icon: const Icon(Icons.rocket_launch_rounded),
                      label: Text(
                        '🚀 直接开启下一课：${widget.nextLesson!.title}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],

                // AI Mode 1: Append 8 NEW themed words + weave in weakest old words!
                SizedBox(
                  height: 48,
                  child: FilledButton.tonalIcon(
                    onPressed: (_appendingAi || _appendingOldReview)
                        ? null
                        : () => _appendAiAndPracticeNow(oldWordsOnly: false),
                    icon: _appendingAi
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.auto_awesome_rounded),
                    label: Text(
                      _appendingAi
                          ? 'AI 正在生成 +8 新词与新对话...'
                          : '🚀 AI 加量学新词（+8 新词 + 织入易忘旧词对话）',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // AI Mode 2: Zero new words — compose fresh everyday dialogue from weakest OLD words!
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: (_appendingAi || _appendingOldReview)
                        ? null
                        : () => _appendAiAndPracticeNow(oldWordsOnly: true),
                    icon: _appendingOldReview
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.history_edu_rounded, size: 20),
                    label: Text(
                      _appendingOldReview
                          ? 'AI 正在用易忘旧词编排全新对话...'
                          : '🔄 AI 旧词全新对话复盘（0 新词，专练易忘旧词）',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Targeted Weakness Drill
                SizedBox(
                  height: 46,
                  child: OutlinedButton.icon(
                    onPressed: _startWeaknessReinforcement,
                    icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                    label: Text(
                      _weakPoints.isNotEmpty
                          ? '🎯 围绕以上 ${_weakPoints.length} 个薄弱项加练拼写与听力'
                          : '🎯 再刷几题拼写与听力巩固本课',
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                TextButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('返回主线地图'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---- Targeted Weakness Drill Sub-Screen ----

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
                      const Text(
                        '| 补全核心词拼写',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () => setState(
                          () => _weakUseKeyboard = !_weakUseKeyboard,
                        ),
                        icon: Icon(
                          _weakUseKeyboard
                              ? Icons.touch_app_rounded
                              : Icons.keyboard_alt_outlined,
                          size: 18,
                        ),
                        label: Text(
                          _weakUseKeyboard ? '切回点选' : '⌨️ 手打拼写',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => widget.voice.speak(q.targetEn, slow: true),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          Text(
                            _weakCheckedOk == true
                                ? q.targetEn
                                : q.blankTemplate,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            q.targetZh,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (_weakUseKeyboard) ...[
                    TextField(
                      controller: _weakTypeCtrl,
                      decoration: InputDecoration(
                        labelText: '输入缺失的英文单词',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onSubmitted: (_) => _checkWeakKeyboard(q),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => _checkWeakKeyboard(q),
                      child: const Text('提交拼写'),
                    ),
                  ] else ...[
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      alignment: WrapAlignment.center,
                      children: q.options.map((opt) {
                        return ActionChip(
                          label: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            child: Text(
                              opt,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          onPressed: _weakCheckedOk != null
                              ? null
                              : () {
                                  final ok = opt.toLowerCase() ==
                                      q.answerWord.toLowerCase();
                                  if (ok) {
                                    FeedbackService.instance.correct();
                                    widget.voice.speak(q.targetEn, slow: false);
                                  } else {
                                    FeedbackService.instance.wrong();
                                  }
                                  setState(() {
                                    _weakSelectedOpt = opt;
                                    _weakCheckedOk = ok;
                                  });
                                },
                        );
                      }).toList(),
                    ),
                  ],
                ],
                if (_weakCheckedOk != null) ...[
                  const SizedBox(height: 20),
                  Text(
                    _weakCheckedOk!
                        ? '✨ 太棒了，掌握到位！'
                        : '💡 正确答案：${q.kind == "listenPick" ? q.targetZh : q.answerWord}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: _weakCheckedOk!
                          ? const Color(0xFF1E9E54)
                          : Colors.deepOrange,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF28C76F),
                      ),
                      onPressed: () {
                        if (_weakDrillIdx + 1 < _weakDrills.length) {
                          setState(() {
                            _weakDrillIdx++;
                            _weakSelectedOpt = null;
                            _weakCheckedOk = null;
                            _weakTypeCtrl.clear();
                          });
                          widget.voice.speak(
                            _weakDrills[_weakDrillIdx].targetEn,
                            slow: true,
                          );
                        } else {
                          FeedbackService.instance.complete();
                          setState(() {
                            _inWeaknessDrill = false;
                            _weakPoints.clear();
                          });
                        }
                      },
                      child: Text(
                        _weakDrillIdx + 1 < _weakDrills.length
                            ? '下一题 →'
                            : '完成强化，回到总报告 ✅',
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

  void _checkWeakKeyboard(_WeakDrillQuestion q) {
    final typed = _weakTypeCtrl.text.trim();
    if (typed.isEmpty) return;
    final ok = typed.toLowerCase() == q.answerWord.toLowerCase();
    if (ok) {
      FeedbackService.instance.correct();
      widget.voice.speak(q.targetEn, slow: false);
    } else {
      FeedbackService.instance.wrong();
    }
    setState(() => _weakCheckedOk = ok);
  }
}

class _WeakDrillQuestion {
  final String kind;
  final String targetEn;
  final String targetZh;
  final String blankTemplate;
  final String answerWord;
  final List<String> options;

  const _WeakDrillQuestion({
    required this.kind,
    required this.targetEn,
    required this.targetZh,
    this.blankTemplate = '',
    this.answerWord = '',
    this.options = const [],
  });
}
