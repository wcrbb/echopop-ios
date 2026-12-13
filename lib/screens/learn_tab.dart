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

/// V4.2 极简清爽整行可点主线学习页：
/// 1. 每一天/每一课收拢为 1 张铺满全宽的整行关卡卡（绝不把单词和对话标题摊在表面提前剧透！）
/// 2. 整行任何位置（包括右侧空白区域）点一下立刻进入多邻国式一页一题盲盒闯关
/// 3. 保留「＋ AI 追加本课巩固」按钮（在当前/已学关卡及课后总报告中随时可用）
/// 4. 完整保留 180 天主线的 3/10/30 天螺旋交叉复习驿站 + 底部无限续写下一单元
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

  CourseLesson? _findLessonAfter(CourseLesson current) {
    final all = widget.activeBook.allLessons;
    final idx = all.indexWhere((l) => l.id == current.id);
    if (idx != -1 && idx + 1 < all.length) return all[idx + 1];
    return null;
  }

  CourseUnit _unitForLesson(CourseLesson lesson) {
    for (final u in widget.activeBook.units) {
      if (u.lessons.any((l) => l.id == lesson.id)) return u;
    }
    return widget.activeBook.units.first;
  }

  Future<void> _openFullLesson(CourseLesson lesson) async {
    FeedbackService.instance.select();
    widget.onLessonStudied(lesson);
    final extraWords = widget.storage.getExtraWordsForLesson(lesson.id);
    final extraDlgs = widget.storage.getExtraDialoguesForLesson(lesson.id);
    final nextLesson = _findLessonAfter(lesson);

    await Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => LiulishuoPlayerScreen(
          lesson: lesson,
          nextLesson: nextLesson,
          kind: LiulishuoNodeKind.fullLesson,
          extraWords: extraWords,
          extraDialogues: extraDlgs,
          nodeId: '${lesson.id}_words',
          settings: widget.settings,
          storage: widget.storage,
          voice: widget.voice,
          dictionary: widget.dictionary,
          onCompleted: () {
            widget.onLessonStudied(lesson);
            widget.onDataChanged();
          },
          onStartNextLesson: (next) {
            _openFullLesson(next);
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

      // Directly launch the newly appended blind-box consolidation round!
      await Navigator.of(context).push(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => LiulishuoPlayerScreen(
            lesson: lesson,
            nextLesson: _findLessonAfter(lesson),
            kind: LiulishuoNodeKind.fullLesson,
            extraWords: generated.words,
            extraDialogues: [generated.dialogue],
            extraOnlyRound: true,
            nodeId: '${lesson.id}_words',
            settings: widget.settings,
            storage: widget.storage,
            voice: widget.voice,
            dictionary: widget.dictionary,
            onCompleted: () {
              widget.onLessonStudied(lesson);
              widget.onDataChanged();
            },
            onStartNextLesson: (next) => _openFullLesson(next),
          ),
        ),
      );
      if (mounted) setState(() {});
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
          content: Text(
            '🎉 已按滚雪球难度为你续写「${newUnit.title}」（新增 ${newUnit.lessons.length} 课）！',
          ),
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
                // Top-left SINGLE unified course switcher pill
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
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => _openFullLesson(currentLesson),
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
                                      color:
                                          Colors.white.withValues(alpha: 0.92),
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
                              onPressed: () => _openFullLesson(currentLesson),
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
                  ),

                // Ultra-Clean 1-Card-Per-Day Full-Width List (Zero Spoiler, Tap Anywhere!)
                Expanded(
                  child: ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                    itemCount: widget.activeBook.units.length + 1,
                    itemBuilder: (context, uIdx) {
                      if (uIdx == widget.activeBook.units.length) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 16, bottom: 20),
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
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.auto_awesome_rounded),
                            label: Text(
                              _generatingNextUnit
                                  ? '正在按滚雪球难度续写下一单元...'
                                  : '✨ 继续开启第 ${widget.activeBook.units.length + 1} 单元（滚雪球续写 3 节新课）',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        );
                      }

                      final unit = widget.activeBook.units[uIdx];
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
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
                            _buildCleanFullWidthLessonCard(
                              cs: cs,
                              lesson: lesson,
                              done: _isLessonAllDone(lesson, completed),
                              isCurrent: currentLesson?.id == lesson.id,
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

  /// Full-width 1-card-per-day tile: tap ANYWHERE (including blank area!) to launch!
  /// Never exposes internal words/dialogues on the surface!
  Widget _buildCleanFullWidthLessonCard({
    required ColorScheme cs,
    required CourseLesson lesson,
    required bool done,
    required bool isCurrent,
  }) {
    final appending = _appendingLessonId == lesson.id;
    final extraCount = widget.storage.getExtraDialoguesForLesson(lesson.id).length;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: isCurrent
            ? const Color(0xFF28C76F).withValues(alpha: 0.1)
            : (done ? cs.surfaceContainerLow : cs.surfaceContainerLowest),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _openFullLesson(lesson),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isCurrent
                    ? const Color(0xFF28C76F)
                    : (done
                        ? const Color(0xFF28C76F).withValues(alpha: 0.4)
                        : cs.outlineVariant.withValues(alpha: 0.45)),
                width: isCurrent ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                // Left Status Badge
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: done
                        ? const Color(0xFF28C76F)
                        : (isCurrent
                            ? const Color(0xFF39D98A)
                            : cs.surfaceContainerHighest),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(
                    done
                        ? Icons.check_rounded
                        : (isCurrent
                            ? Icons.play_arrow_rounded
                            : Icons.lock_open_rounded),
                    color: (done || isCurrent)
                        ? Colors.white
                        : cs.onSurfaceVariant,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),

                // Center Title & Clean Subtitle (Zero word spoiler!)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        lesson.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: (done || isCurrent)
                              ? cs.onSurface
                              : cs.onSurface.withValues(alpha: 0.78),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        done
                            ? '✅ 已掌握${extraCount > 0 ? " · 已AI加练 $extraCount 轮" : ""} · 点整行可随时复习'
                            : (isCurrent
                                ? '🚀 当前闯关 · 认词·拼写·对话一气呵成'
                                : '盲盒待解锁 · 点整行即可开始学习'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: isCurrent
                              ? const Color(0xFF1E9E54)
                              : cs.onSurfaceVariant,
                          fontWeight:
                              isCurrent ? FontWeight.w600 : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                ),

                // Optional AI Append Consolidation Button on Active/Completed Lessons Only!
                if (isCurrent || done) ...[
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'AI 追加本课新词与新对话继续巩固',
                    onPressed:
                        appending ? null : () => _appendAiConsolidation(lesson),
                    icon: appending
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.auto_awesome_rounded, size: 18),
                  ),
                ] else
                  Icon(
                    Icons.chevron_right_rounded,
                    color: cs.onSurfaceVariant.withValues(alpha: 0.6),
                  ),
              ],
            ),
          ),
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
      margin: const EdgeInsets.only(top: 2, bottom: 12),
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
}
