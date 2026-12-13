import 'dart:math';
import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../models/lesson.dart';
import '../models/stage_models.dart';
import '../services/ai_chat_service.dart';
import '../services/dictionary_service.dart';
import '../services/feedback_service.dart';
import '../services/storage_service.dart';
import '../services/voice_service.dart';

enum StagePlayerMode { stage, boss, mistakes }

class _Task {
  final String kind; // learnWord | readWord | quizWord | showSentence | buildSentence | speakSentence
  final String titleTag;
  final String promptZh;
  final String targetEn;
  final String phonetic;
  final String tip;
  final List<String> options;
  final List<String> highlightWords;
  final List<String> distractorWords;
  final String? mistakeId;
  final int lessonDay;

  const _Task({
    required this.kind,
    required this.titleTag,
    required this.promptZh,
    required this.targetEn,
    this.phonetic = '',
    this.tip = '',
    this.options = const [],
    this.highlightWords = const [],
    this.distractorWords = const [],
    this.mistakeId,
    required this.lessonDay,
  });
}

/// Full-screen immersive Duolingo-style 7-step lesson player:
/// 1. 认新词 -> 2. 读新词 -> 3. 测新词 -> 4. 词变句 -> 5. 点选拼句+举一反三 -> 6. 看字说英文 -> 7. 错题回炉
/// Also powers 「🏆 今日大通关」 (Boss) and 「📕 错题本重刷」!
class StagePlayerScreen extends StatefulWidget {
  final StagePlayerMode mode;
  final Lesson? lesson;
  final LessonStage? stage;
  final List<LessonStage> allStagesOfDay;
  final List<MistakeItem> mistakeItems;
  final AppSettings settings;
  final StorageService storage;
  final VoiceService voice;
  final DictionaryService dictionary;
  final VoidCallback onFinished;

  const StagePlayerScreen({
    super.key,
    required this.mode,
    this.lesson,
    this.stage,
    this.allStagesOfDay = const [],
    this.mistakeItems = const [],
    required this.settings,
    required this.storage,
    required this.voice,
    required this.dictionary,
    required this.onFinished,
  });

  @override
  State<StagePlayerScreen> createState() => _StagePlayerScreenState();
}

class _StagePlayerScreenState extends State<StagePlayerScreen> {
  final Random _rng = Random();
  final AiChatService _ai = AiChatService();
  final TextEditingController _typeCtrl = TextEditingController();

  late List<_Task> _queue;
  final List<_Task> _retryQueue = [];
  final Set<int> _scoredIndices = {};
  final Set<String> _stageWordsToSave = {};
  final Map<String, StageWord> _stageWordLookup = {};
  int _index = 0;
  int _retryRound = 0;
  int _correctTotal = 0;
  int _wrongTotal = 0;
  bool _finishedAll = false;

  // Per-task interactive state
  String? _selectedOption;
  List<String> _wordPool = [];
  final List<int> _pickedPoolIndices = [];
  bool? _checkedCorrect; // null = not checked, true = right, false = wrong
  bool _useTypingFallback = false;
  bool _showBuildWordHints = false;

  // Recording / pronunciation state
  static const int _maxSpeakAttempts = 3;
  int _speakAttempts = 0;
  bool _isRecording = false;
  bool _isTranscribing = false;
  String? _recordedPath;
  PronunciationResult? _pronResult;
  String? _sttError;

  @override
  void initState() {
    super.initState();
    _queue = _buildTaskQueue();
    _prepareCurrentTask();
  }

  @override
  void dispose() {
    _typeCtrl.dispose();
    widget.voice.stopSpeaking();
    widget.voice.stopRecording();
    super.dispose();
  }

  List<_Task> _buildTaskQueue() {
    final tasks = <_Task>[];
    final day = widget.lesson?.day ?? 1;

    if (widget.mode == StagePlayerMode.mistakes) {
      for (final m in widget.mistakeItems) {
        if (m.type == 'word') {
          final opts = <String>{m.targetEn, ...m.options}.toList()..shuffle(_rng);
          tasks.add(_Task(
            kind: 'quizWord',
            titleTag: '📕 错题回炉 · 听音/看意选词',
            promptZh: m.promptZh,
            targetEn: m.targetEn,
            options: opts,
            mistakeId: m.id,
            lessonDay: m.lessonDay,
          ));
        } else if (m.type == 'speak') {
          tasks.add(_Task(
            kind: 'speakSentence',
            titleTag: '📕 错题回炉 · 看汉字说英文',
            promptZh: m.promptZh,
            targetEn: m.targetEn,
            mistakeId: m.id,
            lessonDay: m.lessonDay,
          ));
        } else {
          tasks.add(_Task(
            kind: 'buildSentence',
            titleTag: '📕 错题回炉 · 点选拼句',
            promptZh: m.promptZh,
            targetEn: m.targetEn,
            distractorWords: const ['very', 'yesterday'],
            mistakeId: m.id,
            lessonDay: m.lessonDay,
          ));
        }
      }
      return tasks;
    }

    if (widget.mode == StagePlayerMode.boss) {
      // Combine ALL stages of today (including AI-appended stages!)
      final allWords = widget.allStagesOfDay.expand((s) => s.words).toList()
        ..shuffle(_rng);
      final allSentences = widget.allStagesOfDay
          .expand((s) => s.sentences)
          .toList()
        ..shuffle(_rng);

      for (final w in allWords.take(4)) {
        final opts = _makeWordOptions(w, allWords);
        tasks.add(_Task(
          kind: 'quizWord',
          titleTag: '🏆 今日大通关 · 听音选词',
          promptZh: w.zh,
          targetEn: w.word,
          options: opts,
          lessonDay: day,
        ));
      }
      for (final s in allSentences.take(4)) {
        tasks.add(_Task(
          kind: 'buildSentence',
          titleTag: '🏆 今日大通关 · 综合拼句',
          promptZh: s.zh,
          targetEn: s.en,
          tip: s.tip,
          distractorWords: s.distractorWords,
          lessonDay: day,
        ));
      }
      for (final s in allSentences.take(3)) {
        tasks.add(_Task(
          kind: 'speakSentence',
          titleTag: '🏆 今日大通关 · 看汉字说英文',
          promptZh: s.zh,
          targetEn: s.en,
          lessonDay: day,
        ));
      }
      return tasks;
    }

    // Standard Stage: Zero-Unknown-Word Micro-Loop (方式 B: 3~4 new words -> immediate sentence practice)
    final stage = widget.stage!;
    return _buildMicroLoopStageTasks(stage, day);
  }

  static const Map<String, List<String>> _contractionGlossary = {
    "i'm": ['/aɪm/', '我是（I am 缩写）'],
    "you're": ['/jʊr/', '你是（you are 缩写）'],
    "we're": ['/wɪr/', '我们是（we are 缩写）'],
    "they're": ['/ðer/', '他们是（they are 缩写）'],
    "he's": ['/hiːz/', '他是（he is 缩写）'],
    "she's": ['/ʃiːz/', '她是（she is 缩写）'],
    "it's": ['/ɪts/', '它是（it is 缩写）'],
    "that's": ['/ðæts/', '那是（that is 缩写）'],
    "what's": ['/wʌts/', '什么是（what is 缩写）'],
    "who's": ['/huːz/', '谁是（who is 缩写）'],
    "where's": ['/werz/', '在哪里（where is 缩写）'],
    "here's": ['/hɪrz/', '这是（here is 缩写）'],
    "there's": ['/ðerz/', '有/那是（there is 缩写）'],
    "don't": ['/doʊnt/', '不（do not 缩写）'],
    "doesn't": ['/ˈdʌznt/', '不（does not 缩写）'],
    "didn't": ['/ˈdɪdnt/', '没有（did not 缩写）'],
    "can't": ['/kænt/', '不能（cannot 缩写）'],
    "won't": ['/woʊnt/', '不会（will not 缩写）'],
    "isn't": ['/ˈɪznt/', '不是（is not 缩写）'],
    "aren't": ['/ɑːrnt/', '不是（are not 缩写）'],
    "haven't": ['/ˈhævnt/', '还没有（have not 缩写）'],
    "let's": ['/lets/', '让我们（let us 缩写）'],
    "i'd": ['/aɪd/', '我想要/我会（I would 缩写）'],
    "i'll": ['/aɪl/', '我将要（I will 缩写）'],
    "i've": ['/aɪv/', '我已经（I have 缩写）'],
  };

  String _shortZh(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'^[a-z]+\.\s*'), '')
        .trim();
    final parts = cleaned.split(RegExp(r'[;；,，\n]')).where((e) => e.trim().isNotEmpty).toList();
    if (parts.isEmpty) return cleaned;
    final joined = parts.take(2).map((e) => e.trim()).join('；');
    return joined.length > 22 ? '${joined.substring(0, 22)}…' : joined;
  }

  StageWord? _resolveWordForTeaching(String rawToken, Map<String, StageWord> curatedMap) {
    final key = rawToken.trim().toLowerCase().replaceAll(RegExp(r"[^a-z'\-]"), '');
    if (key.isEmpty) return null;
    if (curatedMap.containsKey(key)) return curatedMap[key];
    if (_contractionGlossary.containsKey(key)) {
      final g = _contractionGlossary[key]!;
      return StageWord(
        word: key == "i'm" ? "I'm" : (key == 'i' ? 'I' : key),
        phonetic: g[0],
        zh: g[1],
        distractors: const [],
      );
    }
    final hit = widget.dictionary.lookup(key);
    if (hit != null && hit.zh.trim().isNotEmpty) {
      return StageWord(
        word: key == 'i' ? 'I' : hit.word,
        phonetic: hit.phonetic,
        zh: _shortZh(hit.zh),
        distractors: const [],
      );
    }
    return null;
  }

  String _quickMeaning(String rawToken) {
    final key = rawToken.trim().toLowerCase().replaceAll(RegExp(r"[^a-z'\-]"), '');
    if (key.isEmpty) return '';
    if (_stageWordLookup.containsKey(key)) return _shortZh(_stageWordLookup[key]!.zh);
    if (_contractionGlossary.containsKey(key)) return _contractionGlossary[key]![1];
    final hit = widget.dictionary.lookup(key);
    if (hit != null) return _shortZh(hit.zh);
    return '';
  }

  List<_Task> _buildMicroLoopStageTasks(LessonStage stage, int day) {
    final tasks = <_Task>[];
    final known = widget.storage.getLearnedWords();
    final curatedMap = <String, StageWord>{};

    for (final w in stage.words) {
      final k = w.word.trim().toLowerCase().replaceAll(RegExp(r"[^a-z'\-]"), '');
      if (k.isNotEmpty) {
        curatedMap[k] = w;
        _stageWordLookup[k] = w;
        _stageWordsToSave.add(k);
      }
      for (final sub in StorageService.extractWords(w.word)) {
        _stageWordsToSave.add(sub);
      }
    }

    final allPoolWords = <StageWord>[...stage.words];
    int groupNum = 0;
    int totalNewWordsTaught = 0;

    void emitMicroLoop(List<StageWord> wordsBatch, List<StageSentence> sentsBatch) {
      groupNum++;
      final prefix = '第 $groupNum 组';

      // Split word waves to max 4 words per wave so zero cognitive overload
      for (int start = 0; start < wordsBatch.length; start += 4) {
        final wave = wordsBatch.sublist(start, min(start + 4, wordsBatch.length));
        for (final w in wave) {
          tasks.add(_Task(
            kind: 'learnWord',
            titleTag: '$prefix · 认新词',
            promptZh: w.zh,
            targetEn: w.word,
            phonetic: w.phonetic,
            lessonDay: day,
          ));
        }
        for (final w in wave) {
          if (VoiceService.isTinyFunctionWord(w.word)) continue;
          tasks.add(_Task(
            kind: 'readWord',
            titleTag: '$prefix · 单词跟读',
            promptZh: w.zh,
            targetEn: w.word,
            phonetic: w.phonetic,
            lessonDay: day,
          ));
        }
        for (final w in wave) {
          tasks.add(_Task(
            kind: 'quizWord',
            titleTag: '$prefix · 听音选词',
            promptZh: w.zh,
            targetEn: w.word,
            options: _makeWordOptions(w, allPoolWords),
            lessonDay: day,
          ));
        }
      }

      // Immediately practice the unlocked sentence(s)
      for (final s in sentsBatch) {
        tasks.add(_Task(
          kind: 'showSentence',
          titleTag: '$prefix · 词组成句',
          promptZh: s.zh,
          targetEn: s.en,
          tip: s.tip,
          highlightWords: s.highlightWords,
          lessonDay: day,
        ));
        tasks.add(_Task(
          kind: 'buildSentence',
          titleTag: '$prefix · 点选拼句',
          promptZh: s.zh,
          targetEn: s.en,
          tip: s.tip,
          distractorWords: s.distractorWords,
          lessonDay: day,
        ));
        if (s.swapEn.isNotEmpty && s.swapEn != s.en) {
          tasks.add(_Task(
            kind: 'buildSentence',
            titleTag: '$prefix · 举一反三拼句',
            promptZh: s.swapZh.isNotEmpty ? s.swapZh : s.zh,
            targetEn: s.swapEn,
            distractorWords: s.distractorWords,
            lessonDay: day,
          ));
        }
        tasks.add(_Task(
          kind: 'speakSentence',
          titleTag: '$prefix · 看字说英文',
          promptZh: s.zh,
          targetEn: s.en,
          lessonDay: day,
        ));
      }
    }

    // Check if user is replaying an already-learned stage (all words already in `known`)
    final hasAnyUntaughtInStage = stage.words.any((w) {
          final k = w.word.trim().toLowerCase().replaceAll(RegExp(r"[^a-z'\-]"), '');
          return k.isNotEmpty && !known.contains(k);
        }) ||
        stage.sentences.any((s) =>
            StorageService.extractWords(s.en).any((tok) => !known.contains(tok)));

    final workingKnown = hasAnyUntaughtInStage ? Set<String>.from(known) : <String>{};

    final batchWords = <StageWord>[];
    final batchSents = <StageSentence>[];

    for (int i = 0; i < stage.sentences.length; i++) {
      final s = stage.sentences[i];
      final sentTokens = [
        ..._tokenizeSentence(s.en),
        if (s.swapEn.isNotEmpty) ..._tokenizeSentence(s.swapEn),
      ];

      for (final rawTok in sentTokens) {
        final key = rawTok.trim().toLowerCase().replaceAll(RegExp(r"[^a-z'\-]"), '');
        if (key.isEmpty) continue;
        _stageWordsToSave.add(key);
        if (!workingKnown.contains(key)) {
          final resolved = _resolveWordForTeaching(rawTok, curatedMap);
          if (resolved != null) {
            batchWords.add(resolved);
            allPoolWords.add(resolved);
            _stageWordLookup[key] = resolved;
            workingKnown.add(key);
            totalNewWordsTaught++;
          } else {
            workingKnown.add(key);
          }
        }
      }

      batchSents.add(s);

      final isLast = i == stage.sentences.length - 1;
      if (batchWords.length >= 3 || isLast) {
        emitMicroLoop(List<StageWord>.from(batchWords), List<StageSentence>.from(batchSents));
        batchWords.clear();
        batchSents.clear();
      }
    }

    // Ensure any curated stage.words not appearing in sentences are still taught
    final leftoverWords = <StageWord>[];
    for (final w in stage.words) {
      final key = w.word.trim().toLowerCase().replaceAll(RegExp(r"[^a-z'\-]"), '');
      if (key.isNotEmpty && !workingKnown.contains(key)) {
        leftoverWords.add(w);
        workingKnown.add(key);
        totalNewWordsTaught++;
      }
    }
    if (leftoverWords.isNotEmpty) {
      emitMicroLoop(leftoverWords, const []);
    }

    // Fallback if a stage had no sentences at all
    if (tasks.isEmpty && stage.words.isNotEmpty && totalNewWordsTaught == 0) {
      emitMicroLoop(stage.words, const []);
    }

    return tasks;
  }

  List<String> _makeWordOptions(StageWord target, List<StageWord> pool) {
    const fallback = ['water', 'please', 'coffee', 'friend', 'today', 'thanks'];
    final set = <String>{target.word};
    for (final d in target.distractors) {
      if (set.length < 4 && d.trim().isNotEmpty) set.add(d.trim());
    }
    for (final other in pool) {
      if (set.length < 4 && other.word != target.word) set.add(other.word);
    }
    for (final f in fallback) {
      if (set.length < 4) set.add(f);
    }
    return set.toList()..shuffle(_rng);
  }

  List<String> _tokenizeSentence(String en) {
    return en
        .replaceAll(RegExp(r'[,.?!;:"]'), '')
        .split(RegExp(r'\s+'))
        .where((w) => w.trim().isNotEmpty)
        .toList();
  }

  void _prepareCurrentTask() {
    _selectedOption = null;
    _pickedPoolIndices.clear();
    _checkedCorrect = null;
    _useTypingFallback = false;
    _showBuildWordHints = false;
    _typeCtrl.clear();
    _speakAttempts = 0;
    _isRecording = false;
    _isTranscribing = false;
    _recordedPath = null;
    _pronResult = null;
    _sttError = null;

    if (_queue.isEmpty || _index >= _queue.length) return;
    final task = _queue[_index];

    if (task.kind == 'buildSentence') {
      final tokens = _tokenizeSentence(task.targetEn);
      final pool = [...tokens];
      if (widget.settings.isHardMode) {
        for (final d in task.distractorWords.take(2)) {
          if (!pool.any((x) => x.toLowerCase() == d.toLowerCase())) {
            pool.add(d);
          }
        }
      }
      pool.shuffle(_rng);
      _wordPool = pool;
    }

    // Auto-speak audio on word/sentence introduction, word shadowing, and listening quiz
    if (task.kind == 'learnWord' ||
        task.kind == 'readWord' ||
        task.kind == 'quizWord' ||
        task.kind == 'showSentence') {
      widget.voice.speak(task.targetEn, slow: !widget.settings.isHardMode);
    }
  }

  Future<void> _recordWrong(_Task task, {bool lockInRetryLoop = true}) async {
    FeedbackService.instance.wrong();
    if (!_scoredIndices.add(_index)) return;
    _wrongTotal++;
    if (lockInRetryLoop &&
        !_retryQueue.any((t) => t.targetEn == task.targetEn && t.kind == task.kind)) {
      _retryQueue.add(task);
    }
    if (task.mistakeId != null) {
      await widget.storage.recordMistakeAttempt(task.mistakeId!, false);
    } else {
      final mType = task.kind == 'quizWord'
          ? 'word'
          : (task.kind == 'speakSentence' || task.kind == 'readWord'
              ? 'speak'
              : 'build');
      await widget.storage.addMistake(
        lessonDay: task.lessonDay,
        type: mType,
        promptZh: task.promptZh,
        targetEn: task.targetEn,
        options: task.options,
      );
    }
  }

  Future<void> _recordRight(_Task task) async {
    FeedbackService.instance.correct();
    if (!_scoredIndices.add(_index)) return;
    _correctTotal++;
    if (task.mistakeId != null) {
      await widget.storage.recordMistakeAttempt(task.mistakeId!, true);
    }
  }

  Future<void> _prevTask() async {
    if (_index <= 0) return;
    FeedbackService.instance.tap();
    await widget.voice.stopSpeaking();
    await widget.voice.stopRecording();
    setState(() {
      _index--;
      _prepareCurrentTask();
    });
  }

  void _showWordLookupPopup(String rawWord) {
    final clean = rawWord.trim().replaceAll(RegExp(r'^[^a-zA-Z]+|[^a-zA-Z]+$'), '');
    if (clean.isEmpty) return;
    FeedbackService.instance.select();
    widget.voice.speak(clean, slow: false);

    final key = clean.toLowerCase();
    final stageHit = _stageWordLookup[key];
    final contractionHit = _contractionGlossary[key];
    final dictHit = widget.dictionary.lookup(key);

    final phonetic = stageHit?.phonetic.isNotEmpty == true
        ? stageHit!.phonetic
        : (contractionHit != null ? contractionHit[0] : (dictHit?.phonetic ?? ''));
    final zh = stageHit?.zh.isNotEmpty == true
        ? stageHit!.zh
        : (contractionHit != null
            ? contractionHit[1]
            : (dictHit?.zh ?? '（词典暂未收录该专有名词或变形）'));

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  clean,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(ctx).colorScheme.primary,
                  ),
                ),
                if (phonetic.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  Text(
                    phonetic,
                    style: TextStyle(
                      fontSize: 14,
                      color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const Spacer(),
                IconButton.filledTonal(
                  onPressed: () {
                    FeedbackService.instance.tap();
                    widget.voice.speak(clean, slow: true);
                  },
                  icon: const Icon(Icons.volume_up_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(zh, style: const TextStyle(fontSize: 16, height: 1.4)),
            const SizedBox(height: 14),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    FeedbackService.instance.tap();
                    await widget.storage.addPhraseCard(
                      enText: clean,
                      zhText: zh,
                      tag: '句子点查',
                      note: phonetic,
                    );
                    if (ctx.mounted) {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('⭐ 已收藏「$clean」到语料本'),
                          duration: const Duration(seconds: 1),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.star_border_rounded, size: 18),
                  label: const Text('收藏到语料本'),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('知道了'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showGrammarHelper(_Task task) async {
    final tokens = _tokenizeSentence(task.targetEn);
    final dictHits = <DictEntry>[];
    final seen = <String>{};
    for (final w in tokens) {
      final hit = widget.dictionary.lookup(w);
      if (hit != null && seen.add(hit.word)) {
        dictHits.add(hit);
      }
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: FutureBuilder<String>(
          future: _ai.explainGrammar(
            settings: widget.settings,
            targetEn: task.targetEn,
            promptZh: task.promptZh,
          ),
          builder: (_, snap) {
            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '❓ 词典拆解 & 语法讲解',
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    task.targetEn,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  Text(task.promptZh, style: const TextStyle(fontSize: 13.5)),
                  if (dictHits.isNotEmpty) ...[
                    const Divider(height: 20),
                    const Text('📖 内置权威词典逐词释义：',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 6),
                    for (final e in dictHits)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '• ${e.word} ${e.phonetic} — ${e.zh}',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                  ],
                  const Divider(height: 20),
                  const Text('🤖 DeepSeek 大白话语法讲解：',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  if (snap.connectionState == ConnectionState.waiting)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 10),
                          Text('正在生成通俗语法讲解...'),
                        ],
                      ),
                    )
                  else
                    Text(
                      snap.data ?? '暂时无法获取 AI 讲解，请检查网络或 DeepSeek Key。',
                      style: const TextStyle(fontSize: 14, height: 1.5),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _nextTask() async {
    FeedbackService.instance.tap();
    await widget.voice.stopSpeaking();
    await widget.voice.stopRecording();

    if (_index + 1 < _queue.length) {
      setState(() {
        _index++;
        _prepareCurrentTask();
      });
      return;
    }

    // STRICT LOOP: Keep retrying until EVERY missed question is answered RIGHT!
    if (_retryQueue.isNotEmpty) {
      setState(() {
        _retryRound++;
        _queue = List<_Task>.from(_retryQueue);
        _retryQueue.clear();
        _scoredIndices.clear();
        _index = 0;
        _prepareCurrentTask();
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '🔁 错题回炉第 $_retryRound 轮：还有 ${_queue.length} 题未做对，全部改对才算通关！',
            ),
          ),
        );
      }
      return;
    }

    // All done AND every question answered right!
    if (widget.mode == StagePlayerMode.stage &&
        widget.lesson != null &&
        widget.stage != null) {
      await widget.storage
          .markStageCompleted(widget.lesson!, widget.stage!.stageIndex);
      if (_stageWordsToSave.isNotEmpty) {
        await widget.storage.addLearnedWords(_stageWordsToSave);
      }
    } else if (widget.mode == StagePlayerMode.boss && widget.lesson != null) {
      await widget.storage.markBossPassed(widget.lesson!.day);
    } else if (widget.mode == StagePlayerMode.mistakes) {
      await widget.storage.recordStudyToday();
    }

    FeedbackService.instance.complete();
    widget.onFinished();
    if (!mounted) return;
    setState(() => _finishedAll = true);
  }

  Future<void> _toggleRecord(_Task task) async {
    if (_isTranscribing) return;
    if (_isRecording) {
      final path = await widget.voice.stopRecording();
      if (!mounted) return;
      setState(() {
        _isRecording = false;
        _recordedPath = path;
      });
      if (path == null) return;

      if (!widget.settings.hasSttKey) {
        setState(() {
          _sttError = '请先在右上角设置里点击「Groq 免费极速 Whisper」预设并填入 Groq API Key';
        });
        return;
      }

      setState(() {
        _isTranscribing = true;
        _sttError = null;
      });
      try {
        final topicHint = widget.lesson?.subtitle ?? 'daily English conversation';
        final recognized = await widget.voice.transcribeAudioCloud(
          path,
          widget.settings,
          forceEnglish: true,
          contextHint:
              'Everyday spoken English learner practice ($topicHint). Clear short words and simple daily phrases.',
        );
        final res = widget.voice.scorePronunciation(
          target: task.targetEn,
          recognized: recognized,
          audioPath: path,
          settings: widget.settings,
        );
        final passed = res.scorePercent >= widget.settings.speakingPassThreshold;
        if (passed) {
          await _recordRight(task);
          if (!mounted) return;
          setState(() {
            _isTranscribing = false;
            _pronResult = res;
            _checkedCorrect = true;
          });
        } else {
          final nextAttempts = _speakAttempts + 1;
          if (nextAttempts < _maxSpeakAttempts) {
            // Duolingo-style gentle retry (Attempt 1 or 2 missed -> let user listen & try again!)
            FeedbackService.instance.tap();
            if (!mounted) return;
            setState(() {
              _isTranscribing = false;
              _speakAttempts = nextAttempts;
              _pronResult = res;
              _checkedCorrect = null;
            });
          } else {
            // 3rd attempt failed -> no 4th chance, directly mark not passed (do not trap in infinite retry loop)
            await _recordWrong(task, lockInRetryLoop: false);
            if (!mounted) return;
            setState(() {
              _isTranscribing = false;
              _speakAttempts = nextAttempts;
              _pronResult = res;
              _checkedCorrect = false;
            });
          }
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

    setState(() {
      _sttError = null;
      _pronResult = null;
    });
    final ok = await widget.voice.startRecording(tag: 'stage_$_index');
    if (!mounted) return;
    if (ok) {
      setState(() => _isRecording = true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先授予麦克风录音权限')),
      );
    }
  }

  Future<void> _checkTypedAnswer(_Task task) async {
    final typed = _typeCtrl.text.trim();
    if (typed.isEmpty) return;
    final res = widget.voice.scorePronunciation(
      target: task.targetEn,
      recognized: typed,
    );
    final passed = res.scorePercent >= widget.settings.speakingPassThreshold;
    if (passed) {
      await _recordRight(task);
    } else {
      await _recordWrong(task);
    }
    setState(() {
      _pronResult = res;
      _checkedCorrect = passed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    if (_finishedAll || _queue.isEmpty) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(28),
                      child: Image.asset(
                        'assets/images/mascot_panda.png',
                        width: 110,
                        height: 110,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      widget.mode == StagePlayerMode.boss
                          ? '👑 今日大通关成功！'
                          : (widget.mode == StagePlayerMode.mistakes
                              ? '🎉 错题重刷完成！'
                              : '🔥 太棒了，本小节完美通关！'),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _wrongTotal == 0
                          ? '全对无错题！今日打卡火焰已点亮 🔥'
                          : '本次答对 $_correctTotal 次、错题回炉 $_retryRound 轮已全部改对！错题记录已永久保存在「错题本」方便随时复习。',
                      style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 28),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).pop(true),
                        child: const Text(
                          '返回主地图',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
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

    final task = _queue[_index];
    final progress = (_index + 1) / _queue.length;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Column(
              children: [
                // Top Progress Bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 16, 6),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        icon: const Icon(Icons.close_rounded),
                      ),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 11,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${_index + 1}/${_queue.length}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),

                // Phase Badge
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: _retryRound > 0
                              ? Colors.orange.withValues(alpha: 0.18)
                              : cs.primaryContainer,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _retryRound > 0
                              ? '🔁 错题回炉第 $_retryRound 轮'
                              : task.titleTag,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: _retryRound > 0
                                ? Colors.orange.shade800
                                : cs.onPrimaryContainer,
                          ),
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: () => _showGrammarHelper(task),
                        icon: const Icon(Icons.help_outline_rounded, size: 16),
                        label: const Text('问语法', style: TextStyle(fontSize: 12)),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        widget.settings.isHardMode ? '🔥困难' : '🟢简单',
                        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),

                // Main Interactive Body
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                    child: _buildTaskBody(context, task),
                  ),
                ),

                // Bottom Feedback / Action Bar
                _buildBottomBar(context, task),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTaskBody(BuildContext context, _Task task) {
    final cs = Theme.of(context).colorScheme;

    switch (task.kind) {
      case 'learnWord':
        return Column(
          children: [
            const SizedBox(height: 16),
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: BorderSide(color: cs.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                child: Column(
                  children: [
                    Text(
                      task.targetEn,
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        color: cs.primary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (task.phonetic.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        task.phonetic,
                        style: TextStyle(fontSize: 16, color: cs.onSurfaceVariant),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      task.promptZh,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FilledButton.icon(
                          onPressed: () => widget.voice.speak(task.targetEn, slow: false),
                          icon: const Icon(Icons.volume_up_rounded),
                          label: const Text('常速听'),
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton.icon(
                          onPressed: () => widget.voice.speak(task.targetEn, slow: true),
                          icon: const Icon(Icons.slow_motion_video_rounded),
                          label: const Text('慢速听'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );

      case 'showSentence':
        final hlSet = task.highlightWords.map((e) => e.toLowerCase()).toSet();
        final words = task.targetEn.split(' ');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 10),
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
                side: BorderSide(color: cs.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 8,
                      children: words.map((w) {
                        final clean =
                            w.toLowerCase().replaceAll(RegExp(r"[^a-z']"), '');
                        final isHl = hlSet.contains(clean);
                        return InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => _showWordLookupPopup(w),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isHl
                                  ? cs.primaryContainer
                                  : cs.surfaceContainerHighest.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              w,
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: isHl ? cs.primary : cs.onSurface,
                                decoration: TextDecoration.underline,
                                decorationStyle: TextDecorationStyle.dotted,
                                decorationColor: cs.outlineVariant,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '👆 点任意单词可查中文意思 + 听单读',
                      style: TextStyle(fontSize: 12, color: cs.primary),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      task.promptZh,
                      style: TextStyle(fontSize: 16, color: cs.onSurfaceVariant),
                    ),
                    if (task.tip.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text('💡 ${task.tip}', style: const TextStyle(fontSize: 13.5)),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 10,
                      children: [
                        FilledButton.icon(
                          onPressed: () => widget.voice.speak(task.targetEn, slow: false),
                          icon: const Icon(Icons.volume_up_rounded),
                          label: const Text('常速听整句'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => widget.voice.speak(task.targetEn, slow: true),
                          icon: const Icon(Icons.slow_motion_video_rounded),
                          label: const Text('慢速听'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );

      case 'quizWord':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.settings.isHardMode
                        ? '听发音，选出正确的英文单词：'
                        : '听发音 / 看意思，选出「${task.promptZh}」：',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: () =>
                      widget.voice.speak(task.targetEn, slow: !widget.settings.isHardMode),
                  icon: const Icon(Icons.volume_up_rounded),
                  label: const Text('听发音'),
                ),
              ],
            ),
            const SizedBox(height: 20),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                mainAxisExtent: 74,
              ),
              itemCount: task.options.length,
              itemBuilder: (context, i) {
                final opt = task.options[i];
                final selected = _selectedOption == opt;
                Color? bg;
                Color border = cs.outlineVariant;
                if (_checkedCorrect != null) {
                  if (opt.toLowerCase() == task.targetEn.toLowerCase()) {
                    bg = Colors.green.withValues(alpha: 0.16);
                    border = Colors.green;
                  } else if (selected) {
                    bg = Colors.red.withValues(alpha: 0.16);
                    border = Colors.red;
                  }
                } else if (selected) {
                  bg = cs.primaryContainer;
                  border = cs.primary;
                }
                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: _checkedCorrect != null
                      ? null
                      : () async {
                          final ok = opt.toLowerCase() == task.targetEn.toLowerCase();
                          setState(() {
                            _selectedOption = opt;
                            _checkedCorrect = ok;
                          });
                          if (ok) {
                            await _recordRight(task);
                          } else {
                            await _recordWrong(task);
                          }
                        },
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: bg ?? cs.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: border, width: 1.8),
                    ),
                    child: Text(
                      opt,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                );
              },
            ),
          ],
        );

      case 'buildSentence':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    task.promptZh,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ),
                if (!widget.settings.isHardMode)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    ),
                    onPressed: () {
                      FeedbackService.instance.select();
                      setState(() => _showBuildWordHints = !_showBuildWordHints);
                    },
                    icon: Icon(
                      _showBuildWordHints
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 16,
                    ),
                    label: Text(
                      _showBuildWordHints ? '隐藏中文' : '👁️ 词块提示',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
              ],
            ),
            if (task.tip.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                '💡 ${task.tip}',
                style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: 18),
            // Drop zone
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 74),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: cs.outlineVariant, width: 1.5),
              ),
              child: _pickedPoolIndices.isEmpty
                  ? Center(
                      child: Text(
                        '点击下方英文词块，按顺序拼出完整句子',
                        style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13.5),
                      ),
                    )
                  : Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _pickedPoolIndices.map((idx) {
                        return ActionChip(
                          backgroundColor: cs.primary,
                          labelStyle: TextStyle(
                            color: cs.onPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                          label: Text(_wordPool[idx]),
                          onPressed: _checkedCorrect != null
                              ? null
                              : () {
                                  FeedbackService.instance.select();
                                  setState(() => _pickedPoolIndices.remove(idx));
                                },
                        );
                      }).toList(),
                    ),
            ),
            const SizedBox(height: 20),
            // Word Bank
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: List.generate(_wordPool.length, (i) {
                final used = _pickedPoolIndices.contains(i);
                final wordText = _wordPool[i];
                final hintZh = (_showBuildWordHints && !widget.settings.isHardMode)
                    ? _quickMeaning(wordText)
                    : '';
                return Opacity(
                  opacity: used ? 0.25 : 1.0,
                  child: ActionChip(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    label: hintZh.isEmpty
                        ? Text(
                            wordText,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                            ),
                          )
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                wordText,
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                hintZh,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                    onPressed: (_checkedCorrect != null || used)
                        ? null
                        : () {
                            FeedbackService.instance.select();
                            setState(() => _pickedPoolIndices.add(i));
                          },
                  ),
                );
              }),
            ),
          ],
        );

      case 'readWord':
      case 'speakSentence':
        final showEn = task.kind == 'readWord';
        final hintWords = _tokenizeSentence(task.targetEn).take(3).join(' / ');
        final remainingTries = _maxSpeakAttempts - _speakAttempts;
        return Column(
          children: [
            const SizedBox(height: 8),
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
                side: BorderSide(color: cs.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  children: [
                    // Duolingo-style top model audio bar: listen again anytime before speaking!
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: _isRecording
                              ? null
                              : () {
                                  FeedbackService.instance.tap();
                                  widget.voice.speak(task.targetEn, slow: false);
                                },
                          icon: const Icon(Icons.volume_up_rounded, size: 19),
                          label: const Text('🔊 听示范'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _isRecording
                              ? null
                              : () {
                                  FeedbackService.instance.tap();
                                  widget.voice.speak(task.targetEn, slow: true);
                                },
                          icon: const Icon(Icons.slow_motion_video_rounded, size: 18),
                          label: const Text('🐢 慢速听'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (showEn) ...[
                      Text(
                        task.targetEn,
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: cs.primary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      if (task.phonetic.isNotEmpty) Text(task.phonetic),
                      const SizedBox(height: 6),
                      Text(
                        task.promptZh,
                        style: TextStyle(fontSize: 15, color: cs.onSurfaceVariant),
                      ),
                    ] else ...[
                      Text(
                        '请用英文说出：',
                        style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        task.promptZh,
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                      if (!widget.settings.isHardMode) ...[
                        const SizedBox(height: 8),
                        Text(
                          '关键词提示：$hintWords',
                          style: TextStyle(fontSize: 13, color: cs.primary),
                        ),
                      ],
                    ],
                    const SizedBox(height: 18),
                    if (!_useTypingFallback) ...[
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 13,
                              ),
                              backgroundColor: _isRecording ? cs.error : null,
                              foregroundColor: _isRecording ? cs.onError : null,
                            ),
                            onPressed: (_isTranscribing || _checkedCorrect != null)
                                ? null
                                : () => _toggleRecord(task),
                            icon: _isTranscribing
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Icon(
                                    _isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                                  ),
                            label: Text(
                              _isRecording
                                  ? '说完点此结束'
                                  : (_isTranscribing
                                      ? '正在识别发音...'
                                      : (_speakAttempts > 0
                                          ? '🎤 再试一次（剩 $remainingTries 次机会）'
                                          : '🎤 点击开始跟读（共 3 次机会）')),
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                          if (_recordedPath != null && !_isRecording)
                            OutlinedButton.icon(
                              onPressed: () =>
                                  widget.voice.playRecording(_recordedPath!),
                              icon: const Icon(Icons.play_circle_outline_rounded),
                              label: const Text('回放我的声音'),
                            ),
                        ],
                      ),
                    ] else ...[
                      TextField(
                        controller: _typeCtrl,
                        decoration: const InputDecoration(
                          labelText: '输入你的英文回答',
                          border: OutlineInputBorder(),
                        ),
                        onSubmitted: (_) => _checkTypedAnswer(task),
                      ),
                      const SizedBox(height: 10),
                      FilledButton(
                        onPressed: () => _checkTypedAnswer(task),
                        child: const Text('提交打字答案'),
                      ),
                    ],

                    if (_speakAttempts > 0 && _checkedCorrect == null) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.amber.shade700.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Text(
                          remainingTries == 1
                              ? '💡 差一点点！可点上方「🔊 听示范」再试最后 1 次（第 3 次不过将直接记为未通过）'
                              : '💡 没太听清，可点上方「🔊 听示范」再读一次试试（还剩 $remainingTries 次机会）',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.orange.shade900,
                          ),
                        ),
                      ),
                    ],

                    if (_sttError != null) ...[
                      const SizedBox(height: 10),
                      Text('⚠️ $_sttError', style: TextStyle(color: cs.error, fontSize: 12)),
                    ],

                    if (_pronResult != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerHighest.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '发音近似度 ${_pronResult!.scorePercent}%（过关线 ${widget.settings.speakingPassThreshold}% · 自动放大 ${widget.voice.lastAppliedGain}x）',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: _pronResult!.wordMatches
                                  .map(
                                    (m) => Text(
                                      m.word,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: m.matched
                                            ? Colors.green.shade700
                                            : Colors.deepOrange,
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _pronResult!.recognizedText.isEmpty
                                  ? '识别到：（未检测到清晰人声，请稍靠近麦克风）'
                                  : '识别到：${_pronResult!.recognizedText}',
                              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => setState(
                            () => _useTypingFallback = !_useTypingFallback,
                          ),
                          child: Text(_useTypingFallback ? '切回录音' : '⌨️ 不方便出声？切打字'),
                        ),
                        TextButton(
                          onPressed: _nextTask,
                          child: const Text('暂时跳过 →'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );

      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildBackButton({double height = 48}) {
    return SizedBox(
      height: height,
      child: OutlinedButton.icon(
        onPressed: _index > 0 ? _prevTask : null,
        icon: const Icon(Icons.arrow_back_rounded, size: 18),
        label: const Text('上一步', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context, _Task task) {
    final cs = Theme.of(context).colorScheme;

    // Feedback banner when checked!
    if (_checkedCorrect != null) {
      final ok = _checkedCorrect!;
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
        color: ok
            ? Colors.green.withValues(alpha: 0.16)
            : Colors.red.withValues(alpha: 0.14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              ok
                  ? '🎉 太棒了，答对啦！'
                  : ((task.kind == 'readWord' || task.kind == 'speakSentence')
                      ? '❌ 3 次跟读未通过，已记入错题本（不卡关，继续下一题）'
                      : '❌ 差一点点，已加入错题本并安排回炉'),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: ok ? Colors.green.shade800 : Colors.red.shade800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '参考表达：${task.targetEn}',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (_index > 0) ...[
                  _buildBackButton(height: 46),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: ok ? Colors.green.shade600 : Colors.red.shade600,
                      ),
                      onPressed: _nextTask,
                      child: const Text(
                        '继续下一题 →',
                        style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    // Before check
    if (task.kind == 'buildSentence') {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: Row(
          children: [
            if (_index > 0) ...[
              _buildBackButton(height: 48),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: SizedBox(
                height: 48,
                child: FilledButton(
                  onPressed: _pickedPoolIndices.isEmpty
                      ? null
                      : () async {
                          final userBuilt = _pickedPoolIndices
                              .map((i) => _wordPool[i])
                              .join(' ')
                              .toLowerCase();
                          final expected =
                              _tokenizeSentence(task.targetEn).join(' ').toLowerCase();
                          final ok = userBuilt == expected;
                          setState(() => _checkedCorrect = ok);
                          widget.voice.speak(task.targetEn, slow: false);
                          if (ok) {
                            await _recordRight(task);
                          } else {
                            await _recordWrong(task);
                          }
                        },
                  child: const Text(
                    '检查答案',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (task.kind == 'learnWord' || task.kind == 'showSentence') {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: Row(
          children: [
            if (_index > 0) ...[
              _buildBackButton(height: 48),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: SizedBox(
                height: 48,
                child: FilledButton(
                  onPressed: _nextTask,
                  child: const Text(
                    '学会了，下一步 →',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
      child: Row(
        children: [
          if (_index > 0) ...[
            _buildBackButton(height: 42),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              task.kind == 'quizWord' ? '请点选上方答案' : '请录音读出英文，或点右侧切打字/跳过',
              style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}
