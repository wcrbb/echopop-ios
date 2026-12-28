import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../models/course_models.dart';
import '../models/stage_models.dart';
import '../services/feedback_service.dart';
import '../services/storage_service.dart';
import '../services/voice_service.dart';
import '../widgets/patterned_background.dart';
import 'fun_games_v6.dart';
import 'fun_games_v61.dart';

/// V6.1 独立第 4 栏「🎮 3D 游戏大厅」：
/// 全部 7 款游戏采用 3D 实景海报大卡 + 立体角色立绘，锁定仅考察已学与今日单词！
class GamesHubTab extends StatelessWidget {
  final CourseBook activeBook;
  final CourseLesson? activeLesson;
  final AppSettings settings;
  final StorageService storage;
  final VoiceService voice;
  final VoidCallback onDataChanged;

  const GamesHubTab({
    super.key,
    required this.activeBook,
    required this.activeLesson,
    required this.settings,
    required this.storage,
    required this.voice,
    required this.onDataChanged,
  });

  CourseLesson get _lesson => activeLesson ?? activeBook.allLessons.first;

  List<StageWord> _collectStrictLearnedWords() {
    final seen = <String>{};
    final result = <StageWord>[];
    final completedNodes = storage.getCompletedNodes();
    void addWord(StageWord w) {
      final key = w.word.trim().toLowerCase();
      if (key.isNotEmpty && seen.add(key)) result.add(w);
    }

    for (final w in [
      ..._lesson.words,
      ...storage.getExtraWordsForLesson(_lesson.id),
    ]) {
      addWord(w);
    }

    final all = activeBook.allLessons;
    final curIdx = all.indexWhere((l) => l.id == _lesson.id);
    final limit = curIdx >= 0 ? curIdx : 0;
    for (int i = limit - 1; i >= 0 && result.length < 60; i--) {
      final l = all[i];
      if (!completedNodes.contains('${l.id}_words')) continue;
      for (final w in [...l.words, ...storage.getExtraWordsForLesson(l.id)]) {
        addWord(w);
      }
    }

    for (final mc in storage.getMemoryCards()) {
      if (result.length >= 70) break;
      addWord(StageWord(word: mc.word, zh: mc.zh, phonetic: mc.phonetic));
    }
    return result;
  }

  void _launch(
    BuildContext context,
    int minWords,
    Widget Function(List<StageWord> words) builder,
  ) {
    FeedbackService.instance.select();
    final words = _collectStrictLearnedWords();
    if (words.length < minWords) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('请先完成至少 1 课学习（满 $minWords 词）后再来挑战哦！')),
      );
      return;
    }
    storage.recordStudyToday();
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => builder(words)),
    );
  }

  Future<void> _onGameWin(int count) async {
    await storage.recordDailyActivity(addGames: 1, addReviewedWords: count);
    onDataChanged();
  }

  @override
  Widget build(BuildContext context) {
    final wordsCount = _collectStrictLearnedWords().length;

    return PatternedBackground(
      patternId: settings.backgroundPattern,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
            children: [
              // Clean learned-word-bank banner
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F9EF),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFF28C76F).withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  children: [
                    const Text('🎯', style: TextStyle(fontSize: 20)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '仅考已学词库 · 共 $wordsCount 词',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 13.5,
                              color: Color(0xFF065F46),
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            '绝不冒未学新词 · 每做对 1 词即时朗读原声巩固记忆',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF047857),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              const Text(
                '🔥 热门 3D 招牌挑战',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 10),

              // Hero 1: Police Chase
              _heroCard(
                bgAsset: 'assets/images/games/chase_town_map.jpg',
                spriteAsset: 'assets/images/games/char_cop.png',
                tag: '⭐ 2.5D 大地图 · 双角色',
                title: '警匪极速追击',
                desc: '扮演警察或小偷沿马路狂飙，连对骑单车，被抓重来！',
                onTap: () => _launch(
                  context,
                  4,
                  (words) => PoliceChaseGameScreen(
                    words: words,
                    voice: voice,
                    onWin: _onGameWin,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Hero 2: Whack-a-Mole
              _heroCard(
                bgAsset: 'assets/images/games/mole_meadow_bg.jpg',
                spriteAsset: 'assets/images/games/mole_taunt.png',
                tag: '⭐ 3D 阳光草坪 · 3命制',
                title: '词汇打地鼠',
                desc: '精准敲击对应英文地鼠，错 3 次三只地鼠齐钻洞嘲讽！',
                onTap: () => _launch(
                  context,
                  3,
                  (words) => WhackAMoleGameScreen(
                    words: words,
                    voice: voice,
                    onWin: _onGameWin,
                  ),
                ),
              ),
              const SizedBox(height: 18),

              const Text(
                '✨ 3D 物理益智玩法',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 10),

              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.86,
                children: [
                  _posterCard(
                    bgAsset: 'assets/images/games/slingshot_meadow_bg.jpg',
                    emoji: '🏹',
                    tag: '拉弓抛物线',
                    title: '词塔弹弓',
                    desc: '拉弓虚线瞄准砸木牌，一题一次机会',
                    onTap: () => _launch(
                      context,
                      3,
                      (words) => SlingshotTowerGameScreen(
                        words: words,
                        voice: voice,
                        onWin: _onGameWin,
                      ),
                    ),
                  ),
                  _posterCard(
                    bgAsset: 'assets/images/games/fruit_dojo_bg.jpg',
                    emoji: '🍉',
                    tag: '划屏切两半',
                    title: '词汇果切',
                    desc: '12种水果慢速抛飞，划屏只切对的',
                    onTap: () => _launch(
                      context,
                      3,
                      (words) => FruitSliceGameScreen(
                        words: words,
                        voice: voice,
                        onWin: _onGameWin,
                      ),
                    ),
                  ),
                  _posterCard(
                    bgAsset: 'assets/images/games/warehouse_floor_bg.jpg',
                    spriteAsset: 'assets/images/games/char_catcher.png',
                    tag: '点/滑推木箱',
                    title: '词箱归位',
                    desc: '无按键！把 3~4 个木箱推到中文格',
                    onTap: () => _launch(
                      context,
                      3,
                      (words) => WordBoxSokobanScreen(
                        words: words,
                        voice: voice,
                        onWin: _onGameWin,
                      ),
                    ),
                  ),
                  _posterCard(
                    bgAsset: 'assets/images/games/sky_catcher_bg.jpg',
                    spriteAsset: 'assets/images/games/char_catcher.png',
                    tag: '敏捷接词',
                    title: '天降接词',
                    desc: '移动熊猫接住正确英文降落伞',
                    onTap: () => _launch(
                      context,
                      3,
                      (words) => SkyCatcherGameScreen(
                        words: words,
                        voice: voice,
                        onWin: _onGameWin,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Classic 3D Match Card
              _heroCard(
                bgAsset: 'assets/images/games/match_garden_bg.jpg',
                tag: '🃏 3D 立体词牌 · 锁定已学词',
                title: '中英配对消消乐',
                desc: '立体浮雕双语牌，配对消除即刻朗读原声！',
                onTap: () => _launch(
                  context,
                  3,
                  (words) => WordMatch3DScreen(
                    words: words,
                    voice: voice,
                    onWin: _onGameWin,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heroCard({
    required String bgAsset,
    String? spriteAsset,
    required String tag,
    required String title,
    required String desc,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 142,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.16),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(bgAsset, fit: BoxFit.cover),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    const Color(0xFF0F172A).withValues(alpha: 0.84),
                    const Color(0xFF0F172A).withValues(alpha: 0.45),
                    const Color(0xFF0F172A).withValues(alpha: 0.08),
                  ],
                ),
              ),
            ),
            if (spriteAsset != null)
              Positioned(
                right: 10,
                bottom: 4,
                child: Image.asset(
                  spriteAsset,
                  height: 112,
                  fit: BoxFit.contain,
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 13, 120, 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      tag,
                      style: const TextStyle(
                        color: Color(0xFFFEF08A),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        desc,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF28C76F),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      '立即开玩 ▶',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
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

  Widget _posterCard({
    required String bgAsset,
    String? spriteAsset,
    String? emoji,
    required String tag,
    required String title,
    required String desc,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.14),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(bgAsset, fit: BoxFit.cover),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xFF0F172A).withValues(alpha: 0.12),
                    const Color(0xFF0F172A).withValues(alpha: 0.36),
                    const Color(0xFF0F172A).withValues(alpha: 0.88),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 9,
              left: 9,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  tag,
                  style: const TextStyle(
                    color: Color(0xFFFEF08A),
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
            if (spriteAsset != null)
              Positioned(
                right: 6,
                top: 22,
                child: Image.asset(
                  spriteAsset,
                  width: 72,
                  height: 72,
                  fit: BoxFit.contain,
                ),
              )
            else if (emoji != null)
              Positioned(
                right: 10,
                top: 22,
                child: Text(emoji, style: const TextStyle(fontSize: 44)),
              ),
            Positioned(
              left: 11,
              right: 11,
              bottom: 11,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    desc,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.86),
                      fontSize: 11,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFF28C76F),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      '立即开玩 ▶',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w900,
                      ),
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
