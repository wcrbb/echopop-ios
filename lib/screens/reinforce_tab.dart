import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../data/course_catalog.dart';
import '../models/app_settings.dart';
import '../models/course_models.dart';
import '../models/lesson.dart';
import '../models/memory_card.dart';
import '../models/phrase_card.dart';
import '../models/stage_models.dart';
import '../services/dictionary_service.dart';
import '../services/feedback_service.dart';
import '../services/storage_service.dart';
import '../services/voice_service.dart';
import '../widgets/patterned_background.dart';
import 'free_review_screen.dart';
import 'review_tab.dart';
import 'stage_player_screen.dart';

/// 开口说原创「⚡ 强化」中心：
/// 上半区：马卡龙四宫格（🟢待巩固 | 🔵词汇本 | 🟠错题本 | 🟣闪卡手册）
/// 下半区：三大趣味特训玩法：
///   1) 🃏 中英 6 卡配对消消乐（左英文发声 -> 右找中文配对消除）
///   2) 🎬 情景小短剧 · 角色配音秀（选角色一句句配音 -> 一键合成播放「我与外教的完整合演录音」）
///   3) ⚡ 老外突袭 · 5 秒快问快答（盲听街头搭话 -> 5 秒内条件反射接话）
class ReinforceTab extends StatefulWidget {
  final CourseBook activeBook;
  final CourseLesson? activeLesson;
  final List<Lesson> legacyLessons;
  final List<PhraseCard> phraseCards;
  final List<MistakeItem> mistakes;
  final AppSettings settings;
  final StorageService storage;
  final VoiceService voice;
  final DictionaryService dictionary;
  final void Function(CourseLesson lesson) onSelectLesson;
  final VoidCallback onDataChanged;

  const ReinforceTab({
    super.key,
    required this.activeBook,
    required this.activeLesson,
    required this.legacyLessons,
    required this.phraseCards,
    required this.mistakes,
    required this.settings,
    required this.storage,
    required this.voice,
    required this.dictionary,
    required this.onSelectLesson,
    required this.onDataChanged,
  });

  @override
  State<ReinforceTab> createState() => _ReinforceTabState();
}

class _ReinforceTabState extends State<ReinforceTab> {
  CourseLesson get _lesson =>
      widget.activeLesson ?? widget.activeBook.allLessons.first;

  /// Collects ONLY today's active lesson (+ AI-appended words) and previously
  /// COMPLETED lessons in this book — NEVER pulling future unlearned words!
  List<StageWord> _collectActiveAndLearnedWords() {
    final seen = <String>{};
    final result = <StageWord>[];
    final completedNodes = widget.storage.getCompletedNodes();
    void addWord(StageWord w) {
      final key = w.word.trim().toLowerCase();
      if (key.isNotEmpty && seen.add(key)) {
        result.add(w);
      }
    }

    // 1. Today's active lesson words first!
    for (final w in [
      ..._lesson.words,
      ...widget.storage.getExtraWordsForLesson(_lesson.id),
    ]) {
      addWord(w);
    }

    // 2. Previously COMPLETED lessons only (strictly learned words!)
    final all = widget.activeBook.allLessons;
    final curIdx = all.indexWhere((l) => l.id == _lesson.id);
    final limit = curIdx >= 0 ? curIdx : 0;
    for (int i = limit - 1; i >= 0 && result.length < 48; i--) {
      final l = all[i];
      if (!completedNodes.contains('${l.id}_words')) continue;
      for (final w in [
        ...l.words,
        ...widget.storage.getExtraWordsForLesson(l.id),
      ]) {
        addWord(w);
      }
    }

    // 3. Also include words from the user's SRS learned memory bank
    for (final mc in widget.storage.getMemoryCards()) {
      if (result.length >= 60) break;
      addWord(StageWord(
        word: mc.word,
        zh: mc.zh,
        phonetic: mc.phonetic,
      ));
    }

    return result;
  }

  List<MiniDramaScript> _buildSyncedMiniDramas() {
    final scripts = <MiniDramaScript>[];
    final dlgs = [
      ..._lesson.dialogues,
      ...widget.storage.getExtraDialoguesForLesson(_lesson.id),
    ];
    for (int i = 0; i < dlgs.length; i++) {
      final d = dlgs[i];
      if (d.lines.length < 2) continue;
      final roleA = d.lines.first.speakerName;
      final roleB = d.lines
          .firstWhere((e) => e.speaker != d.lines.first.speaker,
              orElse: () => d.lines.last)
          .speakerName;
      scripts.add(MiniDramaScript(
        id: 'sync_${_lesson.id}_$i',
        title: '今日配套 · ${d.title}',
        tagZh: '同步自「${_lesson.title}」',
        emoji: '🎯',
        roleA: roleA,
        roleB: roleB,
        lines: d.lines,
      ));
    }
    scripts.addAll(CourseCatalog.miniDramas);
    return scripts;
  }

  List<QuickReplyChallenge> _buildSyncedQuickReplies() {
    final challenges = <QuickReplyChallenge>[];
    final all = widget.activeBook.allLessons;
    final curIdx = all.indexWhere((l) => l.id == _lesson.id);
    final sourceLessons = <CourseLesson>[
      _lesson,
      if (curIdx > 0) all[curIdx - 1],
      if (curIdx > 1) all[curIdx - 2],
    ];
    final allReplyPool = <String>[];
    for (final l in sourceLessons) {
      for (final d in [...l.dialogues, ...widget.storage.getExtraDialoguesForLesson(l.id)]) {
        for (final line in d.lines) {
          if (!allReplyPool.contains(line.en)) allReplyPool.add(line.en);
        }
      }
    }
    const fallbackWrongs = [
      'No, yesterday is blue.',
      'Turn left at the book.',
      'Yes, I am a table.',
    ];

    for (final l in sourceLessons) {
      final dlgs = [
        ...l.dialogues,
        ...widget.storage.getExtraDialoguesForLesson(l.id),
      ];
      for (final d in dlgs) {
        for (int i = 0; i + 1 < d.lines.length; i += 2) {
          final q = d.lines[i];
          final a = d.lines[i + 1];
          final wrongs = allReplyPool
              .where((x) => x != a.en && x != q.en)
              .take(2)
              .toList();
          while (wrongs.length < 2) {
            wrongs.add(fallbackWrongs[wrongs.length]);
          }
          challenges.add(QuickReplyChallenge(
            promptEn: q.en,
            promptZh: '【${l.title}】${q.zh}',
            bestReplyEn: a.en,
            bestReplyZh: a.zh,
            wrongRepliesEn: wrongs,
          ));
          if (challenges.length >= 6) break;
        }
        if (challenges.length >= 6) break;
      }
      if (challenges.length >= 6) break;
    }

    if (challenges.isEmpty) return CourseCatalog.quickReplies;
    return challenges;
  }

  void _showLessonSyncPicker() {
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
                  '选择强化配套课时（${widget.activeBook.title}）',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              for (final l in widget.activeBook.allLessons)
                ListTile(
                  selected: l.id == _lesson.id,
                  leading: const Icon(Icons.auto_stories_rounded),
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

  List<StageWord> _collectAllBookWords() {
    final seen = <String>{};
    final result = <StageWord>[];
    for (final l in widget.activeBook.allLessons) {
      for (final w in [
        ...l.words,
        ...widget.storage.getExtraWordsForLesson(l.id),
      ]) {
        final key = w.word.trim().toLowerCase();
        if (key.isNotEmpty && seen.add(key)) {
          result.add(w);
        }
      }
    }
    return result;
  }

  void _openFreeReviewCenter() {
    FeedbackService.instance.select();
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => FreeReviewCenterScreen(
              activeBook: widget.activeBook,
              activeLesson: _lesson,
              storage: widget.storage,
              voice: widget.voice,
              onDataChanged: widget.onDataChanged,
            ),
          ),
        )
        .then((_) {
          if (mounted) setState(() {});
        });
  }

  void _openMemoryWakeup() {
    FeedbackService.instance.select();
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => _MemoryWakeupScreen(
              storage: widget.storage,
              voice: widget.voice,
              settings: widget.settings,
              onDataChanged: widget.onDataChanged,
            ),
          ),
        )
        .then((_) {
          if (mounted) setState(() {});
        });
  }

  void _openDueConsolidation() {
    FeedbackService.instance.select();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _ConsolidationArchiveScreen(
          lessons: widget.legacyLessons,
          settings: widget.settings,
          storage: widget.storage,
          voice: widget.voice,
          dictionary: widget.dictionary,
          onDataChanged: widget.onDataChanged,
        ),
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  void _openVocabularyBook() {
    FeedbackService.instance.select();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _VocabNotebookScreen(
          activeBook: widget.activeBook,
          storage: widget.storage,
          voice: widget.voice,
          dictionary: widget.dictionary,
          onDataChanged: widget.onDataChanged,
        ),
      ),
    );
  }

  void _openMistakeBook() {
    FeedbackService.instance.select();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('🟠 错题本 & 收藏语料（按天折叠）')),
          body: ReviewTab(
            lessons: widget.legacyLessons,
            cards: widget.phraseCards,
            mistakes: widget.mistakes,
            settings: widget.settings,
            storage: widget.storage,
            voice: widget.voice,
            dictionary: widget.dictionary,
            onDataChanged: widget.onDataChanged,
          ),
        ),
      ),
    );
  }

  void _openFlashcardDeck() {
    FeedbackService.instance.select();
    final words = _collectActiveAndLearnedWords();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _FlashcardDeckScreen(
          bookTitle: _lesson.title,
          words: words,
          storage: widget.storage,
          voice: widget.voice,
        ),
      ),
    );
  }

  void _openMatchCardGame() {
    FeedbackService.instance.select();
    final words = _collectActiveAndLearnedWords();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _WordMatchMadnessScreen(
          words: words,
          voice: widget.voice,
          onDone: () async {
            await widget.storage.recordDailyActivity(
              addGames: 1,
              addReviewedWords: words.length.clamp(1, 6),
            );
            widget.onDataChanged();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pendingMistakes =
        widget.mistakes.where((m) => !m.isMastered).length;
    final consolidations = widget.storage.getConsolidations();
    final pendingConsolidations =
        consolidations.where((c) => !c.isMastered).length;
    final allWords = _collectAllBookWords();
    final masteredFlash = widget.storage.getMasteredFlashcards().length;
    final allMem = widget.storage.getMemoryCards();
    final dueMemCount = allMem.where((c) => c.isDue).length;
    final masteredMemCount = allMem.where((c) => c.isMastered).length;

    return PatternedBackground(
      patternId: widget.settings.backgroundPattern,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
          children: [
            const Text(
              '强化',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _showLessonSyncPicker,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF28C76F).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFF28C76F).withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.sync_rounded,
                      size: 17,
                      color: Color(0xFF1E9E54),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '当前同步配套：${_lesson.title}（点此切换其他课时）',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E9E54),
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: Color(0xFF1E9E54),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // V5.0 Prominent Anti-Forgetting SRS Memory Wakeup Banner!
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: _openMemoryWakeup,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1E9E54), Color(0xFF38C985)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text('🧠', style: TextStyle(fontSize: 24)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            dueMemCount > 0
                                ? '记忆唤醒专场 · $dueMemCount 个旧词待复习'
                                : '记忆唤醒专场 · 抗遗忘复习库',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            allMem.isEmpty
                                ? '完成主线课程后，系统会自动按 1-3-7-15-30 天记忆曲线安排复习'
                                : '已收录 ${allMem.length} 词（已牢记 $masteredMemCount 词）· 记得秒过升级，忘了明天强化',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.92),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: Colors.white,
                      size: 16,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // V6.1 Dedicated Free Review Center Banner (Yesterday / Custom Lessons / Random All / SRS)
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: _openFreeReviewCenter,
              child: Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0284C7), Color(0xFF38BDF8)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text('🔄', style: TextStyle(fontSize: 23)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '自由复习中心 · 随心选词抽查',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '支持「只复习昨天」·「自选以前课程」·「全部已学词打乱随机」',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.92),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: Colors.white,
                      size: 16,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 开口说精选：马卡龙四宫格 Bento Grid!
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 0.92,
              children: [
                _buildMacaronCard(
                  bgColor: const Color(0xFFEAFBF0),
                  accentColor: const Color(0xFF23A859),
                  iconBg: const Color(0xFF5CE07A),
                  icon: Icons.access_time_filled_rounded,
                  title: '待巩固 ✨',
                  badge: pendingConsolidations > 0
                      ? '待巩固 $pendingConsolidations 条'
                      : '共 ${consolidations.length} 条记录',
                  desc: '专门收录 40～68 分有小瑕疵的词句（与错题本独立分离），按天折叠目录、勾选重刷更清爽。',
                  onTap: _openDueConsolidation,
                ),
                _buildMacaronCard(
                  bgColor: const Color(0xFFEAF4FF),
                  accentColor: const Color(0xFF1975D2),
                  iconBg: const Color(0xFF429BFF),
                  icon: Icons.folder_special_rounded,
                  title: '词汇本 ✨',
                  badge: '共 ${allWords.length} 词',
                  desc: '按课时清爽折叠全部词汇，支持离线查词、星标收藏与掌握状态查看。',
                  onTap: _openVocabularyBook,
                ),
                _buildMacaronCard(
                  bgColor: const Color(0xFFFFF2E8),
                  accentColor: const Color(0xFFD96B1F),
                  iconBg: const Color(0xFFFF9E44),
                  icon: Icons.cancel_presentation_rounded,
                  title: '错题本 ✨',
                  badge: pendingMistakes > 0 ? '待攻克 $pendingMistakes' : '全部清零',
                  desc: '按天折叠收集做错的题与未掌握跟读，专项刷题、逐一击破薄弱环节。',
                  onTap: _openMistakeBook,
                ),
                _buildMacaronCard(
                  bgColor: const Color(0xFFF4EDFF),
                  accentColor: const Color(0xFF7B3FE4),
                  iconBg: const Color(0xFFA770FF),
                  icon: Icons.stars_rounded,
                  title: '闪卡手册 ✨',
                  badge: '已解锁 $masteredFlash/${allWords.length}',
                  desc: '收藏当前教材所有记忆闪卡，正反翻转自测，解锁完整词汇图鉴。',
                  onTap: _openFlashcardDeck,
                ),
              ],
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    ),
    );
  }

  Widget _buildMacaronCard({
    required Color bgColor,
    required Color accentColor,
    required Color iconBg,
    required IconData icon,
    required String title,
    required String badge,
    required String desc,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: Colors.white, size: 26),
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    badge,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: accentColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: accentColor,
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: Text(
                desc,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.black87,
                  height: 1.38,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFunGameBanner({
    required String emoji,
    required String title,
    required String subtitle,
    required Color color1,
    required Color color2,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [color1, color2]),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 36)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.94),
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded,
                color: Colors.white, size: 28),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// 1. 🃏 6-Card Bilingual Word Match Madness (左列英文发声 -> 右列找对应中文消除!)
// ============================================================================

class _WordMatchMadnessScreen extends StatefulWidget {
  final List<StageWord> words;
  final VoiceService voice;
  final VoidCallback onDone;

  const _WordMatchMadnessScreen({
    required this.words,
    required this.voice,
    required this.onDone,
  });

  @override
  State<_WordMatchMadnessScreen> createState() =>
      _WordMatchMadnessScreenState();
}

class _WordMatchMadnessScreenState extends State<_WordMatchMadnessScreen> {
  final Random _rng = Random();

  static const List<StageWord> _richStarterPool = [
    StageWord(word: 'hello', phonetic: '/həˈloʊ/', zh: '你好'),
    StageWord(word: 'orange', phonetic: '/ˈɔːrɪndʒ/', zh: '橙子'),
    StageWord(word: 'apple', phonetic: '/ˈæpl/', zh: '苹果'),
    StageWord(word: 'banana', phonetic: '/bəˈnænə/', zh: '香蕉'),
    StageWord(word: 'weather', phonetic: '/ˈweðər/', zh: '天气'),
    StageWord(word: 'friend', phonetic: '/frend/', zh: '朋友'),
    StageWord(word: 'coffee', phonetic: '/ˈkɔːfi/', zh: '咖啡'),
    StageWord(word: 'morning', phonetic: '/ˈmɔːrnɪŋ/', zh: '早晨'),
    StageWord(word: 'hungry', phonetic: '/ˈhʌŋɡri/', zh: '饥饿的'),
    StageWord(word: 'umbrella', phonetic: '/ʌmˈbrelə/', zh: '雨伞'),
    StageWord(word: 'passport', phonetic: '/ˈpæspɔːrt/', zh: '护照'),
    StageWord(word: 'sunny', phonetic: '/ˈsʌni/', zh: '晴朗的'),
  ];

  late List<StageWord> _allPool;
  List<StageWord> _leftEn = [];
  List<StageWord> _rightZh = [];
  final Set<String> _matchedKeys = {};
  String? _selectedEnKey;
  String? _wrongZhKey;
  int _round = 1;
  int _combo = 0;
  int _totalMatched = 0;

  @override
  void initState() {
    super.initState();
    final map = <String, StageWord>{};
    for (final w in [...widget.words, ..._richStarterPool]) {
      final k = w.word.trim().toLowerCase();
      if (k.isNotEmpty) map.putIfAbsent(k, () => w);
    }
    _allPool = map.values.toList();
    _dealSixCards();
  }

  String _cleanZh(String raw) {
    return raw.replaceAll(RegExp(r'^[a-z]+\.\s*'), '').trim();
  }

  void _dealSixCards() {
    final shuffled = List<StageWord>.from(_allPool)..shuffle(_rng);
    final batch = shuffled.take(min(6, shuffled.length)).toList();
    _leftEn = List<StageWord>.from(batch)..shuffle(_rng);
    _rightZh = List<StageWord>.from(batch)..shuffle(_rng);
    _matchedKeys.clear();
    _selectedEnKey = null;
    _wrongZhKey = null;
    setState(() {});
  }

  void _onTapEnglish(StageWord w) {
    final k = w.word.toLowerCase();
    if (_matchedKeys.contains(k)) return;
    FeedbackService.instance.select();
    widget.voice.speak(w.word, slow: false);
    setState(() {
      _selectedEnKey = k;
      _wrongZhKey = null;
    });
  }

  void _onTapChinese(StageWord w) {
    final k = w.word.toLowerCase();
    if (_matchedKeys.contains(k)) return;
    if (_selectedEnKey == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('👆 请先点击左列的一个英文单词，再点右列对应的中文！'),
            duration: Duration(milliseconds: 1100),
          ),
        );
      return;
    }

    if (_selectedEnKey == k) {
      FeedbackService.instance.correct();
      widget.voice.speak(w.word, slow: false);
      setState(() {
        _matchedKeys.add(k);
        _selectedEnKey = null;
        _wrongZhKey = null;
        _combo++;
        _totalMatched++;
      });
      if (_matchedKeys.length == _leftEn.length) {
        widget.onDone();
      }
    } else {
      FeedbackService.instance.wrong();
      setState(() {
        _wrongZhKey = k;
        _combo = 0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final roundFinished =
        _leftEn.isNotEmpty && _matchedKeys.length == _leftEn.length;

    return Scaffold(
      appBar: AppBar(
        title: Text('🃏 中英配对消消乐 · 第 $_round 轮'),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text(
                '🔥 连击 $_combo · 已消 $_totalMatched 对',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E9E54),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  Text(
                    '先点左列英文卡（自动发音），再在右列找到对应的中文意思！',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13.5),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: Row(
                      children: [
                        // Left Column: 6 English Cards
                        Expanded(
                          child: Column(
                            children: _leftEn.map((w) {
                              final k = w.word.toLowerCase();
                              final matched = _matchedKeys.contains(k);
                              final selected = _selectedEnKey == k;
                              return Expanded(
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 5),
                                  child: AnimatedOpacity(
                                    duration: const Duration(milliseconds: 220),
                                    opacity: matched ? 0.22 : 1.0,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(16),
                                      onTap: matched
                                          ? null
                                          : () => _onTapEnglish(w),
                                      child: Container(
                                        width: double.infinity,
                                        alignment: Alignment.center,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10),
                                        decoration: BoxDecoration(
                                          color: matched
                                              ? const Color(0xFFE8F8EE)
                                              : (selected
                                                  ? const Color(0xFF28C76F)
                                                  : cs.surfaceContainerLow),
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          border: Border.all(
                                            color: selected || matched
                                                ? const Color(0xFF28C76F)
                                                : cs.outlineVariant,
                                            width: selected ? 2.2 : 1.3,
                                          ),
                                        ),
                                        child: Text(
                                          w.word,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800,
                                            color: selected
                                                ? Colors.white
                                                : cs.onSurface,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(width: 14),
                        // Right Column: 6 Shuffled Chinese Cards
                        Expanded(
                          child: Column(
                            children: _rightZh.map((w) {
                              final k = w.word.toLowerCase();
                              final matched = _matchedKeys.contains(k);
                              final wrong = _wrongZhKey == k;
                              return Expanded(
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 5),
                                  child: AnimatedOpacity(
                                    duration: const Duration(milliseconds: 220),
                                    opacity: matched ? 0.22 : 1.0,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(16),
                                      onTap: matched
                                          ? null
                                          : () => _onTapChinese(w),
                                      child: Container(
                                        width: double.infinity,
                                        alignment: Alignment.center,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10),
                                        decoration: BoxDecoration(
                                          color: matched
                                              ? const Color(0xFFE8F8EE)
                                              : (wrong
                                                  ? Colors.red
                                                      .withValues(alpha: 0.14)
                                                  : cs.surfaceContainerLow),
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          border: Border.all(
                                            color: matched
                                                ? const Color(0xFF28C76F)
                                                : (wrong
                                                    ? Colors.redAccent
                                                    : cs.outlineVariant),
                                            width: 1.4,
                                          ),
                                        ),
                                        child: Text(
                                          _cleanZh(w.zh),
                                          textAlign: TextAlign.center,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (roundFinished) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF28C76F),
                        ),
                        onPressed: () {
                          FeedbackService.instance.complete();
                          _round++;
                          _dealSixCards();
                        },
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text(
                          '🎉 6 对全部秒杀！再来一组新词 →',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// 2. 🎬 Mini-Drama Roleplay Dubbing Show (情景小短剧 · 双人合演录音回放!)
// ============================================================================

class _MiniDramaShowScreen extends StatefulWidget {
  final List<MiniDramaScript> dramas;
  final AppSettings settings;
  final VoiceService voice;
  final VoidCallback onDone;

  const _MiniDramaShowScreen({
    required this.dramas,
    required this.settings,
    required this.voice,
    required this.onDone,
  });

  @override
  State<_MiniDramaShowScreen> createState() => _MiniDramaShowScreenState();
}

class _MiniDramaShowScreenState extends State<_MiniDramaShowScreen> {
  int _dramaIdx = 0;
  String _myRole = 'B'; // User dubs Role B by default (can switch to A!)
  final Map<int, String> _dubbedAudioPaths = {};
  final Map<int, int> _dubbedScores = {};
  int? _recordingLineIdx;
  bool _playingFullShow = false;

  MiniDramaScript get _drama => widget.dramas[_dramaIdx];

  Future<void> _toggleDubLine(int lineIdx, DialogueLine line) async {
    if (_recordingLineIdx == lineIdx) {
      final path = await widget.voice.stopRecording();
      if (!mounted) return;
      setState(() => _recordingLineIdx = null);
      if (path != null) {
        _dubbedAudioPaths[lineIdx] = path;
        int score = 92;
        if (widget.settings.hasSttKey) {
          try {
            final rec = await widget.voice
                .transcribeAudioCloud(path, widget.settings);
            final res = widget.voice.scorePronunciation(
              target: line.en,
              recognized: rec,
              settings: widget.settings,
            );
            score = max(80, res.scorePercent);
          } catch (_) {}
        }
        FeedbackService.instance.correct();
        setState(() => _dubbedScores[lineIdx] = score);
        widget.onDone();
      }
      return;
    }

    final ok = await widget.voice.startRecording(tag: 'dub_$lineIdx');
    if (ok && mounted) {
      setState(() => _recordingLineIdx = lineIdx);
    }
  }

  /// Plays the entire two-person mini-drama combining AI tutor's lines + user's own dubbed WAV lines!
  Future<void> _playCombinedShow() async {
    if (_playingFullShow) return;
    FeedbackService.instance.tap();
    setState(() => _playingFullShow = true);
    final tutorA = AiTutorProfile.byId('jake');
    final tutorB = AiTutorProfile.byId('emma');

    for (int i = 0; i < _drama.lines.length; i++) {
      if (!mounted) break;
      final line = _drama.lines[i];
      final myPath = _dubbedAudioPaths[i];
      if (line.speaker == _myRole && myPath != null) {
        await widget.voice.playRecording(myPath);
        await Future.delayed(const Duration(milliseconds: 2600));
      } else {
        await widget.voice.speak(
          line.en,
          tutor: line.speaker == 'A' ? tutorA : tutorB,
        );
        await Future.delayed(
          Duration(milliseconds: 1100 + line.en.length * 55),
        );
      }
    }
    if (mounted) setState(() => _playingFullShow = false);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('🎬 情景小短剧 · 角色配音秀')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                // Drama selector pills
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: List.generate(widget.dramas.length, (i) {
                      final d = widget.dramas[i];
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          selected: _dramaIdx == i,
                          label: Text('${d.emoji} ${d.title}'),
                          onSelected: (_) {
                            setState(() {
                              _dramaIdx = i;
                              _dubbedAudioPaths.clear();
                              _dubbedScores.clear();
                            });
                          },
                        ),
                      );
                    }),
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SegmentedButton<String>(
                    segments: [
                      ButtonSegment(
                        value: 'A',
                        label: Text('我配：${_drama.roleA}'),
                      ),
                      ButtonSegment(
                        value: 'B',
                        label: Text('我配：${_drama.roleB}'),
                      ),
                    ],
                    selected: {_myRole},
                    onSelectionChanged: (s) =>
                        setState(() => _myRole = s.first),
                  ),
                ),
                const SizedBox(height: 8),

                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _drama.lines.length,
                    itemBuilder: (_, i) {
                      final line = _drama.lines[i];
                      final isMine = line.speaker == _myRole;
                      final recNow = _recordingLineIdx == i;
                      final score = _dubbedScores[i];

                      return Card(
                        elevation: 0,
                        margin: const EdgeInsets.only(bottom: 12),
                        color: isMine
                            ? const Color(0xFFEAFBF0)
                            : cs.surfaceContainerLow,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: BorderSide(
                            color: isMine
                                ? const Color(0xFF28C76F)
                                : cs.outlineVariant,
                          ),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () {
                            FeedbackService.instance.tap();
                            widget.voice.speak(line.en);
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    isMine
                                        ? '🎙️ 你的台词（${line.speakerName}）'
                                        : '🤖 外教搭档（${line.speakerName}）',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                      color: isMine
                                          ? const Color(0xFF1E9E54)
                                          : cs.onSurfaceVariant,
                                    ),
                                  ),
                                  const Spacer(),
                                  if (score != null)
                                    Text(
                                      '✨ 配音 $score分',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF1E9E54),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                line.en,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                line.zh,
                                style: TextStyle(color: cs.onSurfaceVariant),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                children: [
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    onPressed: () =>
                                        widget.voice.speak(line.en),
                                    icon: const Icon(Icons.volume_up_rounded,
                                        size: 16),
                                    label: const Text('听原声'),
                                  ),
                                  if (isMine)
                                    FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        backgroundColor: recNow
                                            ? Colors.redAccent
                                            : const Color(0xFF28C76F),
                                      ),
                                      onPressed: () => _toggleDubLine(i, line),
                                      icon: Icon(
                                        recNow
                                            ? Icons.stop_rounded
                                            : Icons.mic_rounded,
                                        size: 16,
                                      ),
                                      label: Text(recNow ? '停止配音' : '给这句配音'),
                                    ),
                                  if (_dubbedAudioPaths[i] != null)
                                    TextButton.icon(
                                      onPressed: () => widget.voice
                                          .playRecording(_dubbedAudioPaths[i]!),
                                      icon: const Icon(Icons.play_arrow_rounded,
                                          size: 17),
                                      label: const Text('听我的配音'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        ),
                      );
                    },
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                  child: SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF6366F1),
                      ),
                      onPressed: _playingFullShow ? null : _playCombinedShow,
                      icon: const Icon(Icons.headphones_rounded),
                      label: Text(
                        _playingFullShow
                            ? '🎧 正在播放你与外教的合演作品...'
                            : '🎧 合成播放整段「我与外教合演短剧」',
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                        ),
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
}

// ============================================================================
// 3. ⚡ 5-Second Foreigner Street Ambush (老外突袭 · 5秒快问快答!)
// ============================================================================

class _QuickAmbushScreen extends StatefulWidget {
  final List<QuickReplyChallenge> challenges;
  final AppSettings settings;
  final VoiceService voice;
  final VoidCallback onDone;

  const _QuickAmbushScreen({
    required this.challenges,
    required this.settings,
    required this.voice,
    required this.onDone,
  });

  @override
  State<_QuickAmbushScreen> createState() => _QuickAmbushScreenState();
}

class _QuickAmbushScreenState extends State<_QuickAmbushScreen> {
  final Random _rng = Random();
  int _idx = 0;
  int _secondsLeft = 5;
  Timer? _timer;
  bool _showTranscript = false;
  List<String> _options = [];
  String? _picked;
  bool? _ok;

  QuickReplyChallenge get _item => widget.challenges[_idx];

  @override
  void initState() {
    super.initState();
    _startRound();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startRound() {
    _timer?.cancel();
    _picked = null;
    _ok = null;
    _showTranscript = false;
    _secondsLeft = 5;
    _options = <String>[
      _item.bestReplyEn,
      ..._item.wrongRepliesEn,
    ]..shuffle(_rng);
    widget.voice.speak(_item.promptEn, tutor: AiTutorProfile.byId('jake'));

    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_secondsLeft > 1) {
        setState(() => _secondsLeft--);
      } else {
        t.cancel();
        setState(() {
          _secondsLeft = 0;
          _showTranscript = true;
        });
      }
    });
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          '⚡ 老外街头突袭 (${_idx + 1}/${widget.challenges.length})',
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Row(
                  children: [
                    const CircleAvatar(
                      radius: 26,
                      backgroundImage:
                          AssetImage('assets/images/tutors/tutor_jake.jpg'),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '外国路人突然向你搭话：',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            _secondsLeft > 0
                                ? '⏱️ 反应倒计时 $_secondsLeft 秒...'
                                : '⏱️ 时间到，看看你能不能秒接上！',
                            style: const TextStyle(
                              color: Colors.deepOrange,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => widget.voice.speak(_item.promptEn),
                      icon: const Icon(Icons.volume_up_rounded),
                      label: const Text('重听'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      Text(
                        _showTranscript || _ok != null
                            ? _item.promptEn
                            : '🔊 （盲听挑战中，点下方可偷看字幕）',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      if (_showTranscript || _ok != null) ...[
                        const SizedBox(height: 6),
                        Text(_item.promptZh),
                      ] else
                        TextButton(
                          onPressed: () =>
                              setState(() => _showTranscript = true),
                          child: const Text('👁️ 显示对方说了什么'),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  '最快选出最自然地道的回应：',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                for (final opt in _options)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: _ok != null
                          ? null
                          : () {
                              _timer?.cancel();
                              final right = opt == _item.bestReplyEn;
                              if (right) {
                                FeedbackService.instance.correct();
                                widget.voice.speak(_item.bestReplyEn);
                                widget.onDone();
                              } else {
                                FeedbackService.instance.wrong();
                              }
                              setState(() {
                                _picked = opt;
                                _ok = right;
                              });
                            },
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: _picked == opt
                              ? (_ok == true
                                  ? const Color(0xFFE8F8EE)
                                  : Colors.red.withValues(alpha: 0.14))
                              : cs.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _picked == opt
                                ? (_ok == true
                                    ? const Color(0xFF28C76F)
                                    : Colors.redAccent)
                                : cs.outlineVariant,
                          ),
                        ),
                        child: Text(
                          opt,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (_ok != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    '地道回应：${_item.bestReplyEn}（${_item.bestReplyZh}）',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E9E54),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF28C76F),
                    ),
                    onPressed: () {
                      if (_idx + 1 < widget.challenges.length) {
                        _idx++;
                      } else {
                        _idx = 0;
                      }
                      _startRound();
                    },
                    child: const Text('下一波突袭 →'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// 4. 🔵 Collapsible Vocabulary Notebook & 🟣 Interactive Flip Flashcard Deck
// ============================================================================

class _VocabNotebookScreen extends StatelessWidget {
  final CourseBook activeBook;
  final StorageService storage;
  final VoiceService voice;
  final DictionaryService dictionary;
  final VoidCallback onDataChanged;

  const _VocabNotebookScreen({
    required this.activeBook,
    required this.storage,
    required this.voice,
    required this.dictionary,
    required this.onDataChanged,
  });

  @override
  Widget build(BuildContext context) {
    final learned = storage.getLearnedWords();
    return Scaffold(
      appBar: AppBar(title: Text('🔵 词汇本 · ${activeBook.title}')),
      body: ListView.builder(
        padding: const EdgeInsets.all(14),
        itemCount: activeBook.allLessons.length,
        itemBuilder: (ctx, i) {
          final l = activeBook.allLessons[i];
          final words = [...l.words, ...storage.getExtraWordsForLesson(l.id)];
          final doneCount = words
              .where((w) => learned.contains(w.word.toLowerCase()))
              .length;
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ExpansionTile(
              initiallyExpanded: i == 0,
              title: Text(
                l.title,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text('共 ${words.length} 词 · 已掌握 $doneCount 词'),
              children: words.map((w) {
                final isLearned = learned.contains(w.word.toLowerCase());
                return ListTile(
                  dense: true,
                  onTap: () {
                    FeedbackService.instance.tap();
                    voice.speak(w.word);
                  },
                  title: Text(
                    '${w.word}  ${w.phonetic}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(w.zh),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isLearned)
                        const Text(
                          '✅已学',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF1E9E54),
                          ),
                        ),
                      IconButton(
                        icon: const Icon(Icons.volume_up_rounded, size: 20),
                        onPressed: () => voice.speak(w.word),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          );
        },
      ),
    );
  }
}

class _FlashcardDeckScreen extends StatefulWidget {
  final String bookTitle;
  final List<StageWord> words;
  final StorageService storage;
  final VoiceService voice;

  const _FlashcardDeckScreen({
    required this.bookTitle,
    required this.words,
    required this.storage,
    required this.voice,
  });

  @override
  State<_FlashcardDeckScreen> createState() => _FlashcardDeckScreenState();
}

class _FlashcardDeckScreenState extends State<_FlashcardDeckScreen> {
  int _idx = 0;
  bool _flipped = false;

  @override
  Widget build(BuildContext context) {
    if (widget.words.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('🟣 闪卡手册')),
        body: const Center(child: Text('当前教材暂无闪卡')),
      );
    }
    final w = widget.words[_idx];
    final mastered =
        widget.storage.getMasteredFlashcards().contains(w.word.toLowerCase());

    return Scaffold(
      appBar: AppBar(
        title: Text('🟣 闪卡图鉴 (${_idx + 1}/${widget.words.length})'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GestureDetector(
                    onTap: () {
                      FeedbackService.instance.select();
                      widget.voice.speak(w.word);
                      setState(() => _flipped = !_flipped);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: double.infinity,
                      height: 290,
                      padding: const EdgeInsets.all(26),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: _flipped
                              ? [
                                  const Color(0xFF7B3FE4),
                                  const Color(0xFFA770FF),
                                ]
                              : [
                                  const Color(0xFFF4EDFF),
                                  const Color(0xFFE9DCFF),
                                ],
                        ),
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            w.word,
                            style: TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w900,
                              color: _flipped ? Colors.white : Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            w.phonetic,
                            style: TextStyle(
                              fontSize: 16,
                              color:
                                  _flipped ? Colors.white70 : Colors.black54,
                            ),
                          ),
                          const SizedBox(height: 18),
                          if (_flipped)
                            Text(
                              w.zh,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            )
                          else
                            const Text(
                              '👆 点击卡片翻面看释义 & 听读音',
                              style: TextStyle(
                                fontSize: 13,
                                color: Color(0xFF7B3FE4),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            await widget.storage
                                .toggleFlashcardMastered(w.word, false);
                            setState(() {
                              _flipped = false;
                              _idx = (_idx + 1) % widget.words.length;
                            });
                          },
                          child: const Text('🤔 还要再练'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF28C76F),
                          ),
                          onPressed: () async {
                            FeedbackService.instance.correct();
                            await widget.storage
                                .toggleFlashcardMastered(w.word, true);
                            setState(() {
                              _flipped = false;
                              _idx = (_idx + 1) % widget.words.length;
                            });
                          },
                          child: Text(mastered ? '✅ 已秒懂（下一张）' : '✨ 已秒懂'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// 5. 🟢 Collapsible-By-Day Consolidation Archive (40~68 分小瑕疵独立按天折叠管理)
// ============================================================================

class _ConsolidationArchiveScreen extends StatefulWidget {
  final List<Lesson> lessons;
  final AppSettings settings;
  final StorageService storage;
  final VoiceService voice;
  final DictionaryService dictionary;
  final VoidCallback onDataChanged;

  const _ConsolidationArchiveScreen({
    required this.lessons,
    required this.settings,
    required this.storage,
    required this.voice,
    required this.dictionary,
    required this.onDataChanged,
  });

  @override
  State<_ConsolidationArchiveScreen> createState() =>
      _ConsolidationArchiveScreenState();
}

class _ConsolidationArchiveScreenState
    extends State<_ConsolidationArchiveScreen> {
  int _filter = 0; // 0 = 全部, 1 = 待巩固, 2 = 已巩固
  final Set<int> _expandedDays = {};
  final Set<int> _selectedDays = {};

  List<MistakeItem> get _allItems => widget.storage.getConsolidations();

  List<MistakeItem> get _filteredItems {
    final all = _allItems;
    if (_filter == 1) return all.where((m) => !m.isMastered).toList();
    if (_filter == 2) return all.where((m) => m.isMastered).toList();
    return all;
  }

  String _dayTitle(int day) {
    final found = widget.lessons.where((l) => l.day == day).firstOrNull;
    return found != null ? 'Day $day · ${found.title}' : 'Day $day 巩固记录';
  }

  Future<void> _practiceItems(List<MistakeItem> items) async {
    if (items.isEmpty) return;
    FeedbackService.instance.select();
    await Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => StagePlayerScreen(
          mode: StagePlayerMode.mistakes,
          mistakeItems: items,
          settings: widget.settings,
          storage: widget.storage,
          voice: widget.voice,
          dictionary: widget.dictionary,
          onFinished: () async {
            for (final item in items) {
              await widget.storage.recordConsolidationAttempt(item.id, true);
            }
            widget.onDataChanged();
          },
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final all = _allItems;
    final filtered = _filteredItems;
    final todayItems = all.where((m) => m.isToday && !m.isMastered).toList();

    final grouped = <int, List<MistakeItem>>{};
    for (final m in filtered) {
      grouped.putIfAbsent(m.lessonDay, () => []).add(m);
    }
    final sortedDays = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
    final selectedItems =
        filtered.where((m) => _selectedDays.contains(m.lessonDay)).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('🟢 待巩固档案（按天折叠）')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAFBF0),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: const Color(0xFF28C76F).withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '🟢 轻度瑕疵待巩固档案（40～68 分收录于此，与错题本分开）',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E9E54),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '这里专门收留「读出大概但还有小瑕疵」的词句，按天折叠不杂乱；点开某天整行空白随便点即可慢听，也可勾选任意几天一起重刷！',
                      style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (todayItems.isNotEmpty)
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF28C76F),
                            ),
                            onPressed: () => _practiceItems(todayItems),
                            icon: const Icon(Icons.today_rounded, size: 17),
                            label: Text('只刷今日待巩固 (${todayItems.length} 条)'),
                          ),
                        if (selectedItems.isNotEmpty) ...[
                          FilledButton.tonalIcon(
                            onPressed: () => _practiceItems(selectedItems),
                            icon: const Icon(Icons.checklist_rounded, size: 17),
                            label: Text(
                              '重刷已选 ${_selectedDays.length} 天 (${selectedItems.length} 条)',
                            ),
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.redAccent,
                            ),
                            onPressed: () async {
                              final ok = await _confirmClear(
                                '删除已选 ${_selectedDays.length} 天待巩固？',
                                '将清除已勾选的 ${selectedItems.length} 条记录。',
                              );
                              if (!ok) return;
                              final remain = all
                                  .where((m) =>
                                      !_selectedDays.contains(m.lessonDay))
                                  .toList();
                              await widget.storage.saveConsolidations(remain);
                              _selectedDays.clear();
                              widget.onDataChanged();
                              if (mounted) setState(() {});
                            },
                            icon: const Icon(Icons.delete_sweep_rounded, size: 17),
                            label: const Text('删除已选天数'),
                          ),
                        ],
                        if (all.isNotEmpty)
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.redAccent,
                            ),
                            onPressed: () async {
                              final ok = await _confirmClear(
                                '清空全部待巩固档案？',
                                '确定要清空全部 ${all.length} 条待巩固记录吗？',
                              );
                              if (!ok) return;
                              await widget.storage.saveConsolidations([]);
                              _selectedDays.clear();
                              widget.onDataChanged();
                              if (mounted) setState(() {});
                            },
                            icon: const Icon(Icons.delete_forever_rounded, size: 17),
                            label: const Text('一键清空全部'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: Text('全部记录 (${all.length})'),
                    selected: _filter == 0,
                    onSelected: (_) => setState(() => _filter = 0),
                  ),
                  ChoiceChip(
                    label: Text(
                      '待巩固 (${all.where((m) => !m.isMastered).length})',
                    ),
                    selected: _filter == 1,
                    onSelected: (_) => setState(() => _filter = 1),
                  ),
                  ChoiceChip(
                    label: Text(
                      '✅ 已巩固 (${all.where((m) => m.isMastered).length})',
                    ),
                    selected: _filter == 2,
                    onSelected: (_) => setState(() => _filter = 2),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (sortedDays.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 56),
                  child: Center(
                    child: Text(
                      '暂无待巩固记录（当跟读出现 40～68 分小瑕疵时会自动按天收录到这里）',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                  ),
                )
              else
                for (final day in sortedDays) ...[
                  _buildDayCard(cs, day, grouped[day]!),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        ),
      ),
    );
  }

  Future<bool> _confirmClear(String title, String content) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确定清除'),
          ),
        ],
      ),
    );
    return res == true;
  }

  Widget _buildDayCard(ColorScheme cs, int day, List<MistakeItem> items) {
    final expanded = _expandedDays.contains(day);
    final selected = _selectedDays.contains(day);
    final pendingCount = items.where((m) => !m.isMastered).length;

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected
              ? const Color(0xFF28C76F)
              : cs.outlineVariant.withValues(alpha: 0.7),
          width: selected ? 1.8 : 1,
        ),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              FeedbackService.instance.tap();
              setState(() {
                if (expanded) {
                  _expandedDays.remove(day);
                } else {
                  _expandedDays.add(day);
                }
              });
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 12, 12),
              child: Row(
                children: [
                  Checkbox(
                    value: selected,
                    activeColor: const Color(0xFF28C76F),
                    onChanged: (v) {
                      setState(() {
                        if (v == true) {
                          _selectedDays.add(day);
                        } else {
                          _selectedDays.remove(day);
                        }
                      });
                    },
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _dayTitle(day),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '共 ${items.length} 条记录 · 待巩固 $pendingCount 条',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => _practiceItems(items),
                    child: const Text('重刷本日'),
                  ),
                  IconButton(
                    tooltip: '删除本日全部待巩固',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 20,
                      color: Colors.redAccent,
                    ),
                    onPressed: () async {
                      final ok = await _confirmClear(
                        '删除 Day $day 全部待巩固？',
                        '将清除 Day $day 共 ${items.length} 条待巩固记录。',
                      );
                      if (!ok) return;
                      final remain = _allItems
                          .where((m) => m.lessonDay != day)
                          .toList();
                      await widget.storage.saveConsolidations(remain);
                      _selectedDays.remove(day);
                      widget.onDataChanged();
                      if (mounted) setState(() {});
                    },
                  ),
                  Icon(
                    expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
              child: Column(
                children: [
                  for (final m in items)
                    ListTile(
                      dense: true,
                      onTap: () {
                        FeedbackService.instance.tap();
                        widget.voice.speak(m.targetEn, slow: true);
                      },
                      contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              m.targetEn,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: m.isMastered
                                  ? Colors.green.withValues(alpha: 0.15)
                                  : Colors.teal.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              m.isMastered
                                  ? '✅ 已巩固'
                                  : '巩固进度 ${m.consecutiveCorrect}/2',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: m.isMastered
                                    ? Colors.green.shade800
                                    : Colors.teal.shade800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      subtitle: Text(
                        '${m.promptZh} · 最近 ${m.lastWrongDate}（点整行慢听）',
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.play_arrow_rounded, size: 20),
                            onPressed: () => _practiceItems([m]),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 19,
                            ),
                            onPressed: () async {
                              await widget.storage.deleteConsolidation(m.id);
                              widget.onDataChanged();
                              if (mounted) setState(() {});
                            },
                          ),
                        ],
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
}

/// V5.0 Interactive SRS Memory Wake-Up Screen (1-3-7-15-30 day spaced repetition)
class _MemoryWakeupScreen extends StatefulWidget {
  final StorageService storage;
  final VoiceService voice;
  final AppSettings settings;
  final VoidCallback onDataChanged;

  const _MemoryWakeupScreen({
    required this.storage,
    required this.voice,
    required this.settings,
    required this.onDataChanged,
  });

  @override
  State<_MemoryWakeupScreen> createState() => _MemoryWakeupScreenState();
}

class _MemoryWakeupScreenState extends State<_MemoryWakeupScreen> {
  late List<MemoryWordCard> _queue;
  int _idx = 0;
  bool _revealed = false;
  int _rememberedCount = 0;
  int _forgotCount = 0;

  @override
  void initState() {
    super.initState();
    _loadQueue();
  }

  void _loadQueue() {
    _queue = widget.storage.getDueMemoryCards(
      limit: 15,
      fillWithLowestLevel: true,
    );
    _idx = 0;
    _revealed = false;
  }

  Future<void> _answer(bool remembered) async {
    if (_idx >= _queue.length) return;
    final card = _queue[_idx];
    if (remembered) {
      FeedbackService.instance.correct();
      _rememberedCount++;
    } else {
      FeedbackService.instance.wrong();
      _forgotCount++;
    }
    await widget.storage.recordMemoryReviewResult(
      word: card.word,
      remembered: remembered,
      zh: card.zh,
      phonetic: card.phonetic,
      lessonDay: card.lessonDay,
    );
    widget.onDataChanged();
    if (!mounted) return;
    setState(() {
      _idx++;
      _revealed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final done = _queue.isEmpty || _idx >= _queue.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('🧠 记忆唤醒专场'),
        actions: [
          if (!done)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text(
                  '${_idx + 1}/${_queue.length}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
        ],
      ),
      body: PatternedBackground(
        patternId: widget.settings.backgroundPattern,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: done
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text('🎉', style: TextStyle(fontSize: 56)),
                          const SizedBox(height: 12),
                          Text(
                            _queue.isEmpty
                                ? '目前还没有已学旧词，先去主线学一课吧！'
                                : '本轮记忆唤醒完成！',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          if (_queue.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              '✅ 稳稳记得 $_rememberedCount 词（已升级拉长间隔）\n🔴 需再强化 $_forgotCount 词（明天优先重现）',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14.5,
                                color: cs.onSurfaceVariant,
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: 22),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF28C76F),
                              ),
                              onPressed: () {
                                FeedbackService.instance.innerTap();
                                setState(() {
                                  _rememberedCount = 0;
                                  _forgotCount = 0;
                                  _loadQueue();
                                });
                              },
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('再刷下一批旧词'),
                            ),
                          ],
                        ],
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          const Spacer(),
                          InkWell(
                            borderRadius: BorderRadius.circular(24),
                            onTap: () {
                              FeedbackService.instance.innerTap();
                              widget.voice.speak(
                                _queue[_idx].word,
                                slow: !_revealed,
                              );
                              if (!_revealed) {
                                setState(() => _revealed = true);
                              }
                            },
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
                              decoration: BoxDecoration(
                                color: cs.surfaceContainerLowest,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: cs.outlineVariant.withValues(alpha: 0.7),
                                ),
                              ),
                              child: Column(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF28C76F)
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      'Day ${_queue[_idx].lessonDay} · ${_queue[_idx].levelBadgeZh}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF1E9E54),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 22),
                                  Text(
                                    _queue[_idx].zh,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  if (_revealed) ...[
                                    Text(
                                      _queue[_idx].word,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 34,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFF1E9E54),
                                      ),
                                    ),
                                    if (_queue[_idx].phonetic.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        _queue[_idx].phonetic,
                                        style: TextStyle(
                                          fontSize: 15,
                                          color: cs.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 10),
                                    Text(
                                      '点卡片重听慢读 🔊',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: cs.onSurfaceVariant,
                                      ),
                                    ),
                                  ] else ...[
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 18,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: cs.primaryContainer
                                            .withValues(alpha: 0.5),
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: const Text(
                                        '先在脑海里想出英文并读出来，再点卡片核对 👀',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (!_revealed)
                            SizedBox(
                              width: double.infinity,
                              height: 52,
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF28C76F),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                ),
                                onPressed: () {
                                  FeedbackService.instance.innerTap();
                                  widget.voice.speak(_queue[_idx].word);
                                  setState(() => _revealed = true);
                                },
                                icon: const Icon(Icons.visibility_rounded),
                                label: const Text(
                                  '查看英文并听原声',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            )
                          else
                            Row(
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    height: 52,
                                    child: OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.deepOrange,
                                        side: const BorderSide(
                                          color: Colors.deepOrange,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(18),
                                        ),
                                      ),
                                      onPressed: () => _answer(false),
                                      icon: const Icon(Icons.replay_rounded),
                                      label: const Text(
                                        '忘了 · 明天再练',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: SizedBox(
                                    height: 52,
                                    child: FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFF28C76F),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(18),
                                        ),
                                      ),
                                      onPressed: () => _answer(true),
                                      icon: const Icon(
                                        Icons.check_circle_rounded,
                                      ),
                                      label: const Text(
                                        '记得 · 升级间隔',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          const SizedBox(height: 10),
                        ],
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
