import 'dart:math';
import 'package:flutter/material.dart';
import '../models/course_models.dart';
import '../models/stage_models.dart';
import '../services/feedback_service.dart';
import '../services/storage_service.dart';
import '../services/voice_service.dart';

/// V6.1 独立「🔄 自由复习中心」：
/// 支持 4 种自由复习方式：
/// 1) 📅 只复习昨天学过的词
/// 2) 📆 复习之前学过的词（自由勾选任意已学课程）
/// 3) 🎲 全部已学词彻底打乱随机抽查
/// 4) 🧠 遗忘曲线到期词优先复习
class FreeReviewCenterScreen extends StatefulWidget {
  final CourseBook activeBook;
  final CourseLesson activeLesson;
  final StorageService storage;
  final VoiceService voice;
  final VoidCallback onDataChanged;

  const FreeReviewCenterScreen({
    super.key,
    required this.activeBook,
    required this.activeLesson,
    required this.storage,
    required this.voice,
    required this.onDataChanged,
  });

  @override
  State<FreeReviewCenterScreen> createState() => _FreeReviewCenterScreenState();
}

class _FreeReviewCenterScreenState extends State<FreeReviewCenterScreen> {
  final Random _rng = Random();
  final Set<String> _selectedLessonIds = {};

  List<CourseLesson> _getStudiedLessons() {
    final completed = widget.storage.getCompletedNodes();
    final all = widget.activeBook.allLessons;
    final list = <CourseLesson>[];
    for (final l in all) {
      if (completed.contains('${l.id}_words') || l.id == widget.activeLesson.id) {
        list.add(l);
      }
    }
    if (list.isEmpty && all.isNotEmpty) list.add(all.first);
    return list;
  }

  List<StageWord> _allLearnedWordsPool() {
    final seen = <String>{};
    final out = <StageWord>[];
    void add(StageWord w) {
      final k = w.word.trim().toLowerCase();
      if (k.isNotEmpty && seen.add(k)) out.add(w);
    }

    for (final l in _getStudiedLessons()) {
      for (final w in [...l.words, ...widget.storage.getExtraWordsForLesson(l.id)]) {
        add(w);
      }
    }
    for (final mc in widget.storage.getMemoryCards()) {
      add(StageWord(word: mc.word, zh: mc.zh, phonetic: mc.phonetic));
    }
    return out;
  }

  void _startQuiz(String title, List<StageWord> targetWords) {
    if (targetWords.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('该范围内暂时还没有已学单词，先去主线学一课吧！')),
      );
      return;
    }
    final distractorPool = _allLearnedWordsPool();
    FeedbackService.instance.select();
    widget.storage.recordStudyToday();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _FreeReviewQuizPlayer(
          title: title,
          targetWords: targetWords,
          distractorPool: distractorPool,
          storage: widget.storage,
          voice: widget.voice,
          onDone: (reviewedCount) async {
            await widget.storage.recordDailyActivity(
              addReviewedWords: reviewedCount,
            );
            widget.onDataChanged();
          },
        ),
      ),
    );
  }

  void _startYesterdayReview() {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final yWords = widget.storage
        .getWordsStudiedOnDate(yesterday)
        .map((e) => e.toLowerCase())
        .toSet();
    final pool = _allLearnedWordsPool();
    var matched =
        pool.where((w) => yWords.contains(w.word.trim().toLowerCase())).toList();

    // If user didn't have V6.1 per-date log yesterday yet, fallback cleanly to the previous completed lesson!
    if (matched.isEmpty) {
      final studied = _getStudiedLessons();
      if (studied.length >= 2) {
        matched = List<StageWord>.from(studied[studied.length - 2].words);
      } else if (studied.isNotEmpty) {
        matched = List<StageWord>.from(studied.last.words);
      }
    }
    matched.shuffle(_rng);
    _startQuiz('📅 昨日所学专项复习', matched);
  }

  void _startRandomAllReview() {
    final pool = _allLearnedWordsPool()..shuffle(_rng);
    final batch = pool.take(16).toList();
    _startQuiz('🎲 全部已学词随机大抽查', batch);
  }

  void _startDueSrsReview() {
    final due = widget.storage.getDueMemoryCards();
    final words = due
        .map((c) => StageWord(word: c.word, zh: c.zh, phonetic: c.phonetic))
        .toList()
      ..shuffle(_rng);
    _startQuiz('🧠 遗忘曲线到期词复习', words);
  }

  void _startSelectedLessonsReview() {
    final studied = _getStudiedLessons();
    final chosen = _selectedLessonIds.isEmpty
        ? studied.reversed.take(3).toList()
        : studied.where((l) => _selectedLessonIds.contains(l.id)).toList();
    final seen = <String>{};
    final words = <StageWord>[];
    for (final l in chosen) {
      for (final w in [...l.words, ...widget.storage.getExtraWordsForLesson(l.id)]) {
        if (seen.add(w.word.trim().toLowerCase())) words.add(w);
      }
    }
    words.shuffle(_rng);
    _startQuiz(
      _selectedLessonIds.isEmpty
          ? '📆 最近 3 课综合复习'
          : '📆 自选 ${chosen.length} 课定向复习',
      words,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final studied = _getStudiedLessons();
    final allCount = _allLearnedWordsPool().length;
    final dueCount = widget.storage.getDueMemoryCards().length;

    return Scaffold(
      appBar: AppBar(title: const Text('🔄 自由复习中心')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              _modeCard(
                cs: cs,
                emoji: '📅',
                color: const Color(0xFF0EA5E9),
                title: '只复习昨天学过的词',
                subtitle: '精准回顾昨天刚学完的新词，趁热打铁防止第二天遗忘',
                actionText: '立即复习',
                onTap: _startYesterdayReview,
              ),
              const SizedBox(height: 10),
              _modeCard(
                cs: cs,
                emoji: '🎲',
                color: const Color(0xFF8B5CF6),
                title: '全部已学词打乱随机抽查',
                subtitle: '从已学 $allCount 个词中彻底打乱顺序随机出题，检验真实掌握度',
                actionText: '随机抽查',
                onTap: _startRandomAllReview,
              ),
              const SizedBox(height: 10),
              _modeCard(
                cs: cs,
                emoji: '🧠',
                color: const Color(0xFF28C76F),
                title: '遗忘曲线到期词优先复习',
                subtitle: dueCount > 0
                    ? '当前有 $dueCount 个到期旧词急需唤醒'
                    : '今天到期词已全部清空，真棒！',
                actionText: '开始唤醒',
                onTap: _startDueSrsReview,
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  const Text(
                    '📆 自选之前学过的课程复习',
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900),
                  ),
                  const Spacer(),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF28C76F),
                    ),
                    onPressed: _startSelectedLessonsReview,
                    child: Text(
                      _selectedLessonIds.isEmpty
                          ? '复习最近 3 课'
                          : '开始复习已选 (${_selectedLessonIds.length} 课)',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: studied.reversed.map((l) {
                  final sel = _selectedLessonIds.contains(l.id);
                  return FilterChip(
                    selected: sel,
                    label: Text('${l.title} (${l.words.length}词)'),
                    onSelected: (v) {
                      FeedbackService.instance.tap();
                      setState(() {
                        if (v) {
                          _selectedLessonIds.add(l.id);
                        } else {
                          _selectedLessonIds.remove(l.id);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modeCard({
    required ColorScheme cs,
    required String emoji,
    required Color color,
    required String title,
    required String subtitle,
    required String actionText,
    required VoidCallback onTap,
  }) {
    return Material(
      color: cs.surfaceContainerLow,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color.withValues(alpha: 0.4)),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(emoji, style: const TextStyle(fontSize: 24)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  actionText,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FreeReviewQuizPlayer extends StatefulWidget {
  final String title;
  final List<StageWord> targetWords;
  final List<StageWord> distractorPool;
  final StorageService storage;
  final VoiceService voice;
  final Future<void> Function(int reviewedCount) onDone;

  const _FreeReviewQuizPlayer({
    required this.title,
    required this.targetWords,
    required this.distractorPool,
    required this.storage,
    required this.voice,
    required this.onDone,
  });

  @override
  State<_FreeReviewQuizPlayer> createState() => _FreeReviewQuizPlayerState();
}

class _FreeReviewQuizPlayerState extends State<_FreeReviewQuizPlayer> {
  final Random _rng = Random();
  int _idx = 0;
  int _correctCount = 0;
  List<StageWord> _options = [];
  String? _pickedWord;
  bool _locked = false;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _prepareCard();
  }

  void _prepareCard() {
    if (_idx >= widget.targetWords.length) {
      setState(() => _finished = true);
      FeedbackService.instance.complete();
      widget.onDone(widget.targetWords.length);
      return;
    }
    final cur = widget.targetWords[_idx];
    final pool = widget.distractorPool
        .where((w) => w.word.toLowerCase() != cur.word.toLowerCase())
        .toList()
      ..shuffle(_rng);
    final opts = <StageWord>[cur, ...pool.take(3)]..shuffle(_rng);
    setState(() {
      _options = opts;
      _pickedWord = null;
      _locked = false;
    });
  }

  void _pick(StageWord opt) {
    if (_locked || _finished) return;
    final cur = widget.targetWords[_idx];
    final ok = opt.word.toLowerCase() == cur.word.toLowerCase();
    setState(() {
      _locked = true;
      _pickedWord = opt.word;
    });
    widget.voice.speak(cur.word, slow: false);
    if (ok) {
      _correctCount++;
      FeedbackService.instance.correct();
      widget.storage.recordMemoryReviewResult(
        word: cur.word,
        remembered: true,
        zh: cur.zh,
        phonetic: cur.phonetic,
      );
    } else {
      FeedbackService.instance.wrong();
      widget.storage.recordMemoryReviewResult(
        word: cur.word,
        remembered: false,
        zh: cur.zh,
        phonetic: cur.phonetic,
      );
    }
    Future.delayed(Duration(milliseconds: ok ? 650 : 1200), () {
      if (!mounted) return;
      _idx++;
      _prepareCard();
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (_finished) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('🎉', style: TextStyle(fontSize: 62)),
                const SizedBox(height: 10),
                const Text(
                  '自由复习完成！今日已打卡 🔥',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 8),
                Text(
                  '共复习 ${widget.targetWords.length} 个词，一次答对 $_correctCount 个！',
                  style: TextStyle(fontSize: 14.5, color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF28C76F),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 14,
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('返回自由复习中心',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final cur = widget.targetWords[_idx];
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.title} (${_idx + 1}/${widget.targetWords.length})'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                LinearProgressIndicator(
                  value: (_idx + 1) / widget.targetWords.length,
                  minHeight: 7,
                  borderRadius: BorderRadius.circular(999),
                  color: const Color(0xFF28C76F),
                ),
                const Spacer(),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(26),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: cs.outlineVariant.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        '请选择对应的英文单词',
                        style: TextStyle(
                          fontSize: 13,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        cur.zh,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () {
                          FeedbackService.instance.innerTap();
                          widget.voice.speak(cur.word, slow: true);
                        },
                        icon: const Icon(Icons.volume_up_rounded, size: 18),
                        label: const Text('听读音提示'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                for (final opt in _options) ...[
                  SizedBox(
                    width: double.infinity,
                    child: _buildOptBtn(opt, cur, cs),
                  ),
                  const SizedBox(height: 10),
                ],
                const Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOptBtn(StageWord opt, StageWord cur, ColorScheme cs) {
    final isRight = opt.word.toLowerCase() == cur.word.toLowerCase();
    final isPicked = _pickedWord == opt.word;
    Color bg = cs.surfaceContainerLow;
    Color border = cs.outlineVariant;
    if (_locked) {
      if (isRight) {
        bg = const Color(0xFFDCFCE7);
        border = const Color(0xFF16A34A);
      } else if (isPicked) {
        bg = const Color(0xFFFEE2E2);
        border = const Color(0xFFDC2626);
      }
    }
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _pick(opt),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border, width: 1.8),
          ),
          child: Text(
            opt.word,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}
