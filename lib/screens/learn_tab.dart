import 'package:flutter/material.dart';
import '../data/roadmap_180.dart';
import '../models/app_settings.dart';
import '../models/course_models.dart';
import '../models/lesson.dart';
import '../models/stage_models.dart';
import '../services/ai_chat_service.dart';
import '../services/dictionary_service.dart';
import '../services/feedback_service.dart';
import '../services/storage_service.dart';
import '../services/voice_service.dart';
import 'liulishuo_player_screen.dart';
import 'stage_player_screen.dart';

/// 纯粹清爽版主线学习地图（V4.1）：
/// 1. 左上角唯一换课入口（点击当前书名下拉切换教材或 15 大行业 125+ 岗位）
/// 2. 每一课外面地图【只保留纯粹的「基本词汇」与「对话」节点】（诊断评价报告只在小节做题最后一页内部展示；实战独立在底部第 2 栏！）
/// 3. 默认《180天零基础到流利主线》完整保留每 3 天小复习 / 每 10 天大复习 / 每 30 天月度交叉总复习驿站！
/// 4. 任何教材底部均支持「✨ 继续生成下一单元（按滚雪球难度续写新课）」，永远不会学几课就断头！
class LearnTab extends StatefulWidget {
  final CourseBook activeBook;
  final List<Lesson> legacyLessons;
  final AppSettings settings;
  final StorageService storage;
  final VoiceService voice;
  final DictionaryService dictionary;
  final VoidCallback onDataChanged;
  final VoidCallback onOpenCourseSwitcher;
  final void Function(CourseLesson studiedLesson) onLessonStudied;
  final Future<void> Function(CourseUnit newUnit) onNextUnitGenerated;

  const LearnTab({
    super.key,
    required this.activeBook,
    required this.legacyLessons,
    required this.settings,
    required this.storage,
    required this.voice,
    required this.dictionary,
    required this.onDataChanged,
    required this.onOpenCourseSwitcher,
    required this.onLessonStudied,
    required this.onNextUnitGenerated,
  });

  @override
  State<LearnTab> createState() => _LearnTabState();
}

class _LearnTabState extends State<LearnTab> {
  final AiChatService _ai = AiChatService();
  final ScrollController _scrollCtrl = ScrollController();
  String? _appendingLessonId;
  String? _generatingReviewId;
  bool _generatingNextUnit = false;

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  bool _isLessonAllDone(CourseLesson l, Set<String> completed) {
    if (!completed.contains('${l.id}_words')) return false;
    final extraDlgs = widget.storage.getExtraDialoguesForLesson(l.id);
    final totalDlgs = l.dialogues.length + extraDlgs.length;
    for (int i = 0; i < totalDlgs; i++) {
      if (!completed.contains('${l.id}_dlg_$i')) return false;
    }
    return true;
  }

  CourseLesson? _findNextActiveLesson(Set<String> completed) {
    for (final u in widget.activeBook.units) {
      for (final l in u.lessons) {
        if (!_isLessonAllDone(l, completed)) return l;
      }
    }
    return widget.activeBook.allLessons.firstOrNull;
  }

  CourseUnit _unitForLesson(CourseLesson lesson) {
    for (final u in widget.activeBook.units) {
      if (u.lessons.any((l) => l.id == lesson.id)) return u;
    }
    return widget.activeBook.units.first;
  }

  Future<void> _openNode({
    required CourseLesson lesson,
    required LiulishuoNodeKind kind,
    required String nodeId,
    DialogueScript? dialogue,
  }) async {
    FeedbackService.instance.select();
    widget.onLessonStudied(lesson);
    final extraWords = widget.storage.getExtraWordsForLesson(lesson.id);
    await Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => LiulishuoPlayerScreen(
          lesson: lesson,
          kind: kind,
          dialogue: dialogue,
          extraWords: extraWords,
          nodeId: nodeId,
          settings: widget.settings,
          storage: widget.storage,
          voice: widget.voice,
          dictionary: widget.dictionary,
          onCompleted: () {
            widget.onLessonStudied(lesson);
            widget.onDataChanged();
          },
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _appendAiConsolidation(CourseLesson lesson) async {
    if (_appendingLessonId != null) return;
    FeedbackService.instance.tap();
    setState(() => _appendingLessonId = lesson.id);
    try {
      final extraDlgs = widget.storage.getExtraDialoguesForLesson(lesson.id);
      final nextIdx = lesson.dialogues.length + extraDlgs.length + 1;
      final generated = await _ai.generateExtraLessonDialogue(
        settings: widget.settings,
        lesson: lesson,
        nextDialogueIndex: nextIdx,
        learnedWords: widget.storage.getLearnedWords(),
      );
      await widget.storage
          .appendExtraWordsForLesson(lesson.id, generated.words);
      await widget.storage
          .appendExtraDialogueForLesson(lesson.id, generated.dialogue);
      widget.onDataChanged();
      if (!mounted) return;
      setState(() => _appendingLessonId = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '✨ 已为「${lesson.title}」追加 ${generated.words.length} 个新词与「${generated.dialogue.title}」！',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _appendingLessonId = null);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _continueNextUnit() async {
    if (_generatingNextUnit) return;
    FeedbackService.instance.tap();
    setState(() => _generatingNextUnit = true);
    try {
      final newUnit = await _ai.generateNextUnitForBook(
        settings: widget.settings,
        book: widget.activeBook,
        learnedWords: widget.storage.getLearnedWords(),
      );
      await widget.onNextUnitGenerated(newUnit);
      if (!mounted) return;
      setState(() => _generatingNextUnit = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('🎉 已按滚雪球难度为你续写「${newUnit.title}」（新增 ${newUnit.lessons.length} 课）！'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _generatingNextUnit = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  // ---- 3 / 10 / 30-Day Spiral Cross-Review Station Handlers ----

  Future<void> _openSpiralReviewMixed(ReviewStation station) async {
    FeedbackService.instance.select();
    final rangeLessons = widget.legacyLessons
        .where((l) => l.day >= station.startDay && l.day <= station.endDay)
        .toList();
    final combinedStages = <LessonStage>[];
    for (final l in rangeLessons) {
      combinedStages.addAll(widget.storage.getStagesForLesson(l));
    }
    combinedStages.addAll(widget.storage.getReviewStationAiStages(station.id));

    await Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => StagePlayerScreen(
          mode: StagePlayerMode.boss,
          lesson: rangeLessons.isNotEmpty ? rangeLessons.last : null,
          allStagesOfDay: combinedStages,
          settings: widget.settings,
          storage: widget.storage,
          voice: widget.voice,
          dictionary: widget.dictionary,
          onFinished: () async {
            await widget.storage.markReviewStationCompleted(station.id);
            widget.onDataChanged();
          },
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _generateSpiralAiReview(ReviewStation station) async {
    if (_generatingReviewId != null) return;
    setState(() => _generatingReviewId = station.id);
    try {
      final rangeLessons = widget.legacyLessons
          .where((l) => l.day >= station.startDay && l.day <= station.endDay)
          .toList();
      final wordsPool = <String>[];
      for (final l in rangeLessons) {
        for (final s in widget.storage.getStagesForLesson(l)) {
          for (final w in s.words) {
            if (!wordsPool.contains(w.word)) wordsPool.add(w.word);
          }
        }
      }
      final existingAi = widget.storage.getReviewStationAiStages(station.id);
      final rawStage = await _ai.generateCrossReviewStage(
        settings: widget.settings,
        stationTitle: station.title,
        wordsPool: wordsPool,
        nextIndex: existingAi.length + 1,
      );
      final verified = widget.dictionary.verifyAndEnrichStage(rawStage);
      await widget.storage.appendReviewStationAiStage(station.id, verified);
      if (!mounted) return;
      setState(() => _generatingReviewId = null);
      await Navigator.of(context).push(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => StagePlayerScreen(
            mode: StagePlayerMode.stage,
            lesson: rangeLessons.isNotEmpty ? rangeLessons.last : null,
            stage: verified,
            settings: widget.settings,
            storage: widget.storage,
            voice: widget.voice,
            dictionary: widget.dictionary,
            onFinished: () async {
              await widget.storage.markReviewStationCompleted(station.id);
              widget.onDataChanged();
            },
          ),
        ),
      );
      if (mounted) setState(() {});
    } catch (e) {
      if (!mounted) return;
      setState(() => _generatingReviewId = null);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final completed = widget.storage.getCompletedNodes();
    final doneStations = widget.storage.getCompletedReviewStations();
    final currentLesson = _findNextActiveLesson(completed);
    final currentUnit = currentLesson != null
        ? _unitForLesson(currentLesson)
        : widget.activeBook.units.firstOrNull;
    final is180Main = widget.activeBook.id == 'roadmap_180';

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: Stack(
          children: [
            Column(
              children: [
                // Top-left SINGLE unified course switcher pill (zero duplicate bottom tab or extra button!)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Row(
                    children: [
                      Flexible(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            FeedbackService.instance.select();
                            widget.onOpenCourseSwitcher();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: cs.outlineVariant.withValues(alpha: 0.6),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    '${widget.activeBook.coverEmoji} ${widget.activeBook.title}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  color: Color(0xFF28C76F),
                                  size: 22,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Floating Colored Unit & Current Lesson Banner + Green "去学习 ▶"
                if (currentUnit != null && currentLesson != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 13,
                            ),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Color(currentUnit.bannerColorValue),
                                  Color(currentUnit.bannerColorValue)
                                      .withValues(alpha: 0.78),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  currentUnit.title,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.92),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  currentLesson.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          height: 58,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF28C76F),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            onPressed: () => _openNode(
                              lesson: currentLesson,
                              kind: LiulishuoNodeKind.words,
                              nodeId: '${currentLesson.id}_words',
                            ),
                            child: const Row(
                              children: [
                                Text(
                                  '去学习',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                SizedBox(width: 2),
                                Icon(Icons.play_arrow_rounded, size: 20),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Pure Vocabulary + Dialogue Winding Map (+ 3/10/30-Day Spiral Reviews + Next Unit Generator!)
                Expanded(
                  child: ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.fromLTRB(20, 6, 36, 36),
                    itemCount: widget.activeBook.units.length + 1,
                    itemBuilder: (context, uIdx) {
                      if (uIdx == widget.activeBook.units.length) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 18, bottom: 20),
                          child: FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            onPressed:
                                _generatingNextUnit ? null : _continueNextUnit,
                            icon: _generatingNextUnit
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : const Icon(Icons.auto_awesome_rounded),
                            label: Text(
                              _generatingNextUnit
                                  ? '正在按滚雪球难度续写下一单元...'
                                  : '✨ 继续开启第 ${widget.activeBook.units.length + 1} 单元（按滚雪球续写 3 节新课）',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        );
                      }

                      final unit = widget.activeBook.units[uIdx];
                      return Column(
                        children: [
                          if (uIdx > 0)
                            Padding(
                              padding:
                                  const EdgeInsets.only(top: 16, bottom: 10),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: Color(unit.bannerColorValue)
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Text(
                                  unit.title,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: Color(unit.bannerColorValue),
                                  ),
                                ),
                              ),
                            ),
                          for (final lesson in unit.lessons) ...[
                            _buildLessonPathSection(
                              cs,
                              lesson,
                              completed,
                              isCurrentLesson: currentLesson?.id == lesson.id,
                            ),
                            if (is180Main)
                              _buildOptionalSpiralStation(
                                cs,
                                lesson.legacyDay,
                                doneStations,
                              ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),

            Positioned(
              right: 10,
              bottom: 16,
              child: FloatingActionButton.small(
                heroTag: 'jump_top_target',
                backgroundColor: cs.surfaceContainerHighest,
                foregroundColor: const Color(0xFF28C76F),
                onPressed: () {
                  FeedbackService.instance.tap();
                  _scrollCtrl.animateTo(
                    0,
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOut,
                  );
                },
                child: const Icon(Icons.gps_fixed_rounded, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOptionalSpiralStation(
    ColorScheme cs,
    int day,
    Set<String> doneStations,
  ) {
    final station = Roadmap180.reviewStationAfterDay(day);
    if (station == null) return const SizedBox.shrink();

    final done = doneStations.contains(station.id);
    final generating = _generatingReviewId == station.id;
    final savedAi = widget.storage.getReviewStationAiStages(station.id);
    final isMajor = station.kind != '3day';

    return Container(
      margin: const EdgeInsets.only(top: 6, bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isMajor
            ? cs.tertiaryContainer.withValues(alpha: 0.5)
            : cs.secondaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: done
              ? const Color(0xFF28C76F)
              : cs.outlineVariant.withValues(alpha: 0.6),
          width: 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  station.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                  ),
                ),
              ),
              if (done)
                const Text(
                  '✅ 已复习',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E9E54),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            station.subtitle,
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => _openSpiralReviewMixed(station),
                icon: const Icon(Icons.shuffle_rounded, size: 16),
                label: Text(done ? '再刷交叉混练' : '开始交叉混练'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: generating
                    ? null
                    : () => _generateSpiralAiReview(station),
                icon: generating
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome_rounded, size: 16),
                label: Text(
                  generating
                      ? '融合出题中...'
                      : 'AI 交叉出新题 (${savedAi.length})',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLessonPathSection(
    ColorScheme cs,
    CourseLesson lesson,
    Set<String> completed, {
    required bool isCurrentLesson,
  }) {
    final extraWords = widget.storage.getExtraWordsForLesson(lesson.id);
    final extraDlgs = widget.storage.getExtraDialoguesForLesson(lesson.id);
    final allDialogues = [...lesson.dialogues, ...extraDlgs];
    final appending = _appendingLessonId == lesson.id;

    // PURE MAIN-LINE NODES ONLY: Basic Vocabulary -> Dialogue 1 -> Dialogue 2 (+ any AI-appended Dialogues)
    // ZERO outer report node (report shows inside at the end of every section) & ZERO outer practice node!
    final nodes = <({
      String id,
      String title,
      String sub,
      IconData icon,
      VoidCallback onTap,
    })>[
      (
        id: '${lesson.id}_words',
        title: [...lesson.words, ...extraWords]
            .take(3)
            .map((w) => w.word)
            .join(' · '),
        sub: '基本词汇（${lesson.words.length + extraWords.length}词）',
        icon: Icons.search_rounded,
        onTap: () => _openNode(
              lesson: lesson,
              kind: LiulishuoNodeKind.words,
              nodeId: '${lesson.id}_words',
            ),
      ),
      for (int i = 0; i < allDialogues.length; i++)
        (
          id: '${lesson.id}_dlg_$i',
          title: allDialogues[i].title,
          sub: '情景双人对话 · 跟读/复述',
          icon: Icons.forum_rounded,
          onTap: () => _openNode(
                lesson: lesson,
                kind: LiulishuoNodeKind.dialogue,
                nodeId: '${lesson.id}_dlg_$i',
                dialogue: allDialogues[i],
              ),
        ),
    ];

    const indents = [12.0, 42.0, 22.0, 48.0];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  lesson.title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
              const Expanded(child: Divider()),
            ],
          ),
        ),
        for (int i = 0; i < nodes.length; i++)
          Padding(
            padding: EdgeInsets.only(
              left: indents[i % indents.length],
              bottom: 14,
            ),
            child: _buildHexPathRow(
              cs: cs,
              title: nodes[i].title,
              subtitle: nodes[i].sub,
              icon: nodes[i].icon,
              done: completed.contains(nodes[i].id),
              highlightActive: isCurrentLesson &&
                  !completed.contains(nodes[i].id) &&
                  (i == 0 || completed.contains(nodes[i - 1].id)),
              onTap: nodes[i].onTap,
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(left: 14, bottom: 8),
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            onPressed: appending ? null : () => _appendAiConsolidation(lesson),
            icon: appending
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.auto_awesome_rounded, size: 16),
            label: Text(
              appending ? 'AI 正在追加词汇与新对话...' : '＋ AI 追加本课新词与对话巩固',
              style: const TextStyle(fontSize: 12.5),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHexPathRow({
    required ColorScheme cs,
    required String title,
    required String subtitle,
    required IconData icon,
    required bool done,
    required bool highlightActive,
    required VoidCallback onTap,
  }) {
    final Color badgeBg = done
        ? const Color(0xFF28C76F)
        : (highlightActive
            ? const Color(0xFF39D98A)
            : cs.surfaceContainerHighest.withValues(alpha: 0.72));
    final Color iconColor =
        (done || highlightActive) ? Colors.white : cs.onSurfaceVariant;

    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: (done || highlightActive)
                        ? const Color(0xFF1E9E54).withValues(alpha: 0.35)
                        : Colors.black.withValues(alpha: 0.08),
                    offset: const Offset(0, 5),
                    blurRadius: 0,
                  ),
                ],
                border: highlightActive
                    ? Border.all(color: Colors.white, width: 3)
                    : null,
              ),
              child: Icon(
                done ? Icons.check_rounded : icon,
                color: iconColor,
                size: 27,
              ),
            ),
            const SizedBox(width: 14),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.bold,
                      color: (done || highlightActive)
                          ? cs.onSurface
                          : cs.onSurface.withValues(alpha: 0.72),
                    ),
                  ),
                  const SizedBox(height: 2),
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
          ],
        ),
      ),
    );
  }
}
