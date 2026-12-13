import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../models/course_models.dart';
import '../services/ai_chat_service.dart';
import '../services/dictionary_service.dart';
import '../services/feedback_service.dart';
import '../services/storage_service.dart';
import '../services/voice_service.dart';
import 'liulishuo_player_screen.dart';

/// 流利说同款六边形阶梯主线地图：
/// - 左上角一键切换当前主线教材（如「社交(精校版) ▶」）
/// - 顶部彩色单元卡片（Unit X · Lesson Y + 「去学习 ▶」）
/// - 六边形蜿蜒路径节点：基本词汇 -> 核心句式 -> 对话 1 / 对话 2 -> Lesson Quiz
/// - 每课下方支持「➕ AI 追加新词汇与对话巩固」以及一键跳「🧑‍🏫 本课实战」！
class LearnTab extends StatefulWidget {
  final CourseBook activeBook;
  final AppSettings settings;
  final StorageService storage;
  final VoiceService voice;
  final DictionaryService dictionary;
  final VoidCallback onDataChanged;
  final VoidCallback onOpenCourseLibrary;
  final void Function(CourseLesson lesson) onStartFreeTalkLesson;

  const LearnTab({
    super.key,
    required this.activeBook,
    required this.settings,
    required this.storage,
    required this.voice,
    required this.dictionary,
    required this.onDataChanged,
    required this.onOpenCourseLibrary,
    required this.onStartFreeTalkLesson,
  });

  @override
  State<LearnTab> createState() => _LearnTabState();
}

class _LearnTabState extends State<LearnTab> {
  final AiChatService _ai = AiChatService();
  final ScrollController _scrollCtrl = ScrollController();
  String? _appendingLessonId;

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  CourseLesson? _findNextActiveLesson(Set<String> completed) {
    for (final u in widget.activeBook.units) {
      for (final l in u.lessons) {
        if (!completed.contains('${l.id}_quiz')) return l;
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
          onCompleted: widget.onDataChanged,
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
      await widget.storage.appendExtraWordsForLesson(lesson.id, generated.words);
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

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final completed = widget.storage.getCompletedNodes();
    final currentLesson = _findNextActiveLesson(completed);
    final currentUnit = currentLesson != null
        ? _unitForLesson(currentLesson)
        : widget.activeBook.units.firstOrNull;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: Stack(
          children: [
            Column(
              children: [
                // Top Book Switcher Bar (流利说同款「社交(精校版) ▶」)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Row(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          FeedbackService.instance.select();
                          widget.onOpenCourseLibrary();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${widget.activeBook.coverEmoji} ${widget.activeBook.title}',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.play_arrow_rounded,
                                color: Color(0xFF28C76F),
                                size: 22,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: widget.onOpenCourseLibrary,
                        icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                        label: const Text('换教材'),
                      ),
                    ],
                  ),
                ),

                // Floating Colored Unit & Lesson Banner + Green "去学习 ▶" Button
                if (currentUnit != null && currentLesson != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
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
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          height: 60,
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

                // Main Winding Hexagon Node Roadmap
                Expanded(
                  child: ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.fromLTRB(20, 8, 44, 36),
                    itemCount: widget.activeBook.units.length,
                    itemBuilder: (context, uIdx) {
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
                          for (final lesson in unit.lessons)
                            _buildLessonPathSection(
                              cs,
                              unit,
                              lesson,
                              completed,
                              isCurrentLesson: currentLesson?.id == lesson.id,
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),

            // Right-side vertical progress ruler & quick jump target icon 🎯
            Positioned(
              right: 10,
              bottom: 18,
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

  Widget _buildLessonPathSection(
    ColorScheme cs,
    CourseUnit unit,
    CourseLesson lesson,
    Set<String> completed, {
    required bool isCurrentLesson,
  }) {
    final extraWords = widget.storage.getExtraWordsForLesson(lesson.id);
    final extraDlgs = widget.storage.getExtraDialoguesForLesson(lesson.id);
    final allDialogues = [...lesson.dialogues, ...extraDlgs];
    final appending = _appendingLessonId == lesson.id;

    final nodes = <({
      String id,
      String title,
      String sub,
      IconData icon,
      bool isHex,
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
        isHex: true,
        onTap: () => _openNode(
              lesson: lesson,
              kind: LiulishuoNodeKind.words,
              nodeId: '${lesson.id}_words',
            ),
      ),
      if (lesson.patterns.isNotEmpty)
        (
          id: '${lesson.id}_patterns',
          title: lesson.patterns.first.patternEn,
          sub: '核心句式（${lesson.patterns.length}组）',
          icon: Icons.edit_note_rounded,
          isHex: true,
          onTap: () => _openNode(
                lesson: lesson,
                kind: LiulishuoNodeKind.patterns,
                nodeId: '${lesson.id}_patterns',
              ),
        ),
      for (int i = 0; i < allDialogues.length; i++)
        (
          id: '${lesson.id}_dlg_$i',
          title: allDialogues[i].title,
          sub: '情景对话跟读 & 红黄绿纠音',
          icon: Icons.record_voice_over_rounded,
          isHex: true,
          onTap: () => _openNode(
                lesson: lesson,
                kind: LiulishuoNodeKind.dialogue,
                nodeId: '${lesson.id}_dlg_$i',
                dialogue: allDialogues[i],
              ),
        ),
      (
        id: '${lesson.id}_freetalk',
        title: 'FreeTalk 学·练·用实战',
        sub: '与真人 AI 外教渐进互动开口',
        icon: Icons.headset_mic_rounded,
        isHex: false,
        onTap: () {
          FeedbackService.instance.select();
          widget.onStartFreeTalkLesson(lesson);
        },
      ),
      (
        id: '${lesson.id}_quiz',
        title: 'Lesson Quiz',
        sub: '本课综合验收 & 诊断报告',
        icon: Icons.emoji_events_rounded,
        isHex: false,
        onTap: () => _openNode(
              lesson: lesson,
              kind: LiulishuoNodeKind.quiz,
              nodeId: '${lesson.id}_quiz',
            ),
      ),
    ];

    // Gentle winding horizontal indentation matching Liulishuo screenshots 12-14
    const indents = [12.0, 38.0, 58.0, 34.0, 14.0];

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
        for (int i = 0; i < nodes.length; i++) ...[
          Padding(
            padding: EdgeInsets.only(
              left: indents[i % indents.length],
              bottom: 14,
            ),
            child: _buildHexPathRow(
              cs: cs,
              nodeId: nodes[i].id,
              title: nodes[i].title,
              subtitle: nodes[i].sub,
              icon: nodes[i].icon,
              isHex: nodes[i].isHex,
              done: completed.contains(nodes[i].id),
              highlightActive: isCurrentLesson &&
                  !completed.contains(nodes[i].id) &&
                  (i == 0 || completed.contains(nodes[i - 1].id)),
              onTap: nodes[i].onTap,
            ),
          ),
        ],
        Padding(
          padding: const EdgeInsets.only(left: 16, bottom: 10),
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            onPressed:
                appending ? null : () => _appendAiConsolidation(lesson),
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
    required String nodeId,
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isHex,
    required bool done,
    required bool highlightActive,
    required VoidCallback onTap,
  }) {
    final Color badgeBg = done
        ? const Color(0xFF28C76F)
        : (highlightActive
            ? const Color(0xFF39D98A)
            : cs.surfaceContainerHighest.withValues(alpha: 0.7));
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
            // 3D Hexagon / Circle Node Badge
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(isHex ? 18 : 32),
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
                size: 28,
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
