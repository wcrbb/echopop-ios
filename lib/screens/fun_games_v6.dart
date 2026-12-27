import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../models/stage_models.dart';
import '../services/feedback_service.dart';
import '../services/voice_service.dart';

/// ============================================================================
/// 🚔 警匪极速追击（2.5D 高清小镇大地图 · 警察/小偷双角色 · 被抓立即重来）
/// ============================================================================
class PoliceChaseGameScreen extends StatefulWidget {
  final List<StageWord> words;
  final VoiceService voice;
  final Future<void> Function(int reviewedCount) onWin;

  const PoliceChaseGameScreen({
    super.key,
    required this.words,
    required this.voice,
    required this.onWin,
  });

  @override
  State<PoliceChaseGameScreen> createState() => _PoliceChaseGameScreenState();
}

class _PoliceChaseGameScreenState extends State<PoliceChaseGameScreen>
    with SingleTickerProviderStateMixin {
  // Normalized (x, y) waypoints tracing the asphalt road loop on chase_town_map.jpg
  static const List<Offset> _roadLoop = [
    Offset(0.18, 0.66),
    Offset(0.28, 0.57),
    Offset(0.40, 0.48),
    Offset(0.52, 0.39),
    Offset(0.64, 0.30),
    Offset(0.76, 0.24),
    Offset(0.84, 0.34),
    Offset(0.78, 0.46),
    Offset(0.66, 0.56),
    Offset(0.54, 0.66),
    Offset(0.42, 0.75),
    Offset(0.28, 0.76),
  ];

  final Random _rng = Random();
  String _difficulty = 'easy'; // easy | mid | hard
  String _role = 'thief'; // thief | cop

  late List<StageWord> _roundWords;
  List<StageWord> _options = [];
  int _qIdx = 0;
  int _combo = 0;
  int _dist = 36;
  int _thiefStep = 4;
  int _copStep = 1;
  double _timeProgress = 1.0;
  Timer? _timer;
  bool _ended = false;
  bool _won = false;
  bool _locked = false;
  String? _selectedWord;
  String? _tauntBubble;
  Timer? _bubbleTimer;
  String _endTitle = '';
  String _endDesc = '';
  String _endEmoji = '';

  @override
  void initState() {
    super.initState();
    _restart();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _bubbleTimer?.cancel();
    FeedbackService.instance.stopTaunt();
    super.dispose();
  }

  int get _targetCount =>
      widget.words.length < 8 ? widget.words.length.clamp(3, 8) : 8;

  void _restart() {
    _timer?.cancel();
    _bubbleTimer?.cancel();
    FeedbackService.instance.stopTaunt();
    final shuffled = List<StageWord>.from(widget.words)..shuffle(_rng);
    _roundWords = shuffled.take(_targetCount).toList();
    setState(() {
      _qIdx = 0;
      _combo = 0;
      _dist = _role == 'thief' ? 36 : 48;
      _thiefStep = 4;
      _copStep = 1;
      _ended = false;
      _won = false;
      _locked = false;
      _selectedWord = null;
      _tauntBubble = null;
    });
    _prepareQuestion();
  }

  void _prepareQuestion() {
    _timer?.cancel();
    if (_ended) return;
    if (_qIdx >= _roundWords.length) {
      _finishRound(
        win: true,
        emoji: '🏆',
        title: '🎉 追击大获全胜！',
        desc: '本轮 ${_roundWords.length} 个已学词全部拿下，记忆力满分！',
        audioFile: 'game_win.mp3',
      );
      return;
    }

    final cur = _roundWords[_qIdx];
    final pool = widget.words
        .where((w) => w.word.toLowerCase() != cur.word.toLowerCase())
        .toList()
      ..shuffle(_rng);
    final opts = <StageWord>[cur, ...pool.take(3)]..shuffle(_rng);

    setState(() {
      _options = opts;
      _locked = false;
      _selectedWord = null;
      _timeProgress = 1.0;
    });

    final stepDec = _difficulty == 'hard'
        ? 0.024
        : (_difficulty == 'mid' ? 0.017 : 0.0115);
    _timer = Timer.periodic(const Duration(milliseconds: 100), (t) {
      if (!mounted || _ended || _locked) {
        t.cancel();
        return;
      }
      setState(() {
        _timeProgress = (_timeProgress - stepDec).clamp(0.0, 1.0);
      });
      if (_timeProgress <= 0) {
        t.cancel();
        _applyPenalty();
      }
    });
  }

  void _showTaunt(String text, String audioFile) {
    _bubbleTimer?.cancel();
    setState(() => _tauntBubble = text);
    FeedbackService.instance.playTaunt(audioFile);
    _bubbleTimer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _tauntBubble = null);
    });
  }

  void _finishRound({
    required bool win,
    required String emoji,
    required String title,
    required String desc,
    required String audioFile,
  }) {
    _timer?.cancel();
    setState(() {
      _ended = true;
      _won = win;
      _endEmoji = emoji;
      _endTitle = title;
      _endDesc = desc;
    });
    FeedbackService.instance.playTaunt(audioFile);
    if (win) {
      widget.onWin(_roundWords.length);
    }
  }

  void _applyPenalty() {
    _locked = true;
    _combo = 0;
    FeedbackService.instance.wrong();
    if (_role == 'thief') {
      _copStep = (_copStep + 2) % _roadLoop.length;
      _dist -= 18;
      if (_dist <= 0) {
        _copStep = _thiefStep;
        _dist = 0;
        _finishRound(
          win: false,
          emoji: '🚔',
          title: '被警车抓住了！挑战失败',
          desc: '说明这批复习单词还没吃透哦，必须重新开始把它们全部拿下！',
          audioFile: 'cop_catch_fail.mp3',
        );
        return;
      }
      _showTaunt('🚔 站住别跑！再答错就抓住你！', 'cop_taunt_1.mp3');
    } else {
      _thiefStep = (_thiefStep + 2) % _roadLoop.length;
      _dist += 22;
      if (_dist >= 92) {
        _finishRound(
          win: false,
          emoji: '💨',
          title: '小偷溜之大吉！挑战失败',
          desc: '单词反应太慢让小偷跑掉啦！必须重新挑战巩固这批词！',
          audioFile: 'thief_escape_fail.mp3',
        );
        return;
      }
      final file = _rng.nextBool() ? 'thief_taunt_1.mp3' : 'thief_taunt_2.mp3';
      _showTaunt('🏃 哈哈答错啦，本大盗先溜一步！', file);
    }
    setState(() {});
    Future.delayed(const Duration(milliseconds: 850), () {
      if (mounted && !_ended) _prepareQuestion();
    });
  }

  void _onPickOption(StageWord picked) {
    if (_ended || _locked) return;
    _timer?.cancel();
    final cur = _roundWords[_qIdx];
    final isCorrect = picked.word.toLowerCase() == cur.word.toLowerCase();
    setState(() {
      _locked = true;
      _selectedWord = picked.word;
    });

    if (isCorrect) {
      FeedbackService.instance.correct();
      // Immediately pronounce the English word on every correct hit!
      widget.voice.speak(cur.word, slow: false);
      _combo++;
      final boost = _combo >= 5 ? 2 : 1;
      if (_role == 'thief') {
        _thiefStep = (_thiefStep + boost) % _roadLoop.length;
        _copStep = (_copStep + 1) % _roadLoop.length;
        _dist = (_dist + (boost == 2 ? 12 : 6)).clamp(0, 78);
      } else {
        _copStep = (_copStep + boost + 1) % _roadLoop.length;
        _thiefStep = (_thiefStep + 1) % _roadLoop.length;
        _dist = (_dist - (boost == 2 ? 16 : 10)).clamp(6, 95);
      }
      _qIdx++;
      setState(() {});
      Future.delayed(const Duration(milliseconds: 580), () {
        if (mounted && !_ended) _prepareQuestion();
      });
    } else {
      _applyPenalty();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cur = _qIdx < _roundWords.length ? _roundWords[_qIdx] : _roundWords.last;
    final tPos = _roadLoop[_thiefStep % _roadLoop.length];
    final cPos = _roadLoop[_copStep % _roadLoop.length];

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                // Top Control Header
                Container(
                  padding: const EdgeInsets.fromLTRB(8, 6, 12, 10),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF1B2A41), Color(0xFF243B55)],
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                                color: Colors.white, size: 20),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                          const Text(
                            '🚔 警匪极速追击',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                          const Spacer(),
                          for (final d in [('easy', '简单'), ('mid', '中等'), ('hard', '困难')])
                            Padding(
                              padding: const EdgeInsets.only(left: 5),
                              child: GestureDetector(
                                onTap: () {
                                  FeedbackService.instance.tap();
                                  setState(() => _difficulty = d.$1);
                                  _restart();
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: _difficulty == d.$1
                                        ? const Color(0xFF28C76F)
                                        : Colors.white.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    d.$2,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: _difficulty == d.$1
                                          ? const Color(0xFF052012)
                                          : Colors.white70,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const SizedBox(width: 8),
                          Expanded(
                            child: _roleChip(
                              '🏃 我当小偷（逃跑）',
                              _role == 'thief',
                              () {
                                FeedbackService.instance.select();
                                setState(() => _role = 'thief');
                                _restart();
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _roleChip(
                              '🚔 我当警察（抓捕）',
                              _role == 'cop',
                              () {
                                FeedbackService.instance.select();
                                setState(() => _role = 'cop');
                                _restart();
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Big 2.5D Isometric Town Map Stage (~46% height!)
                Expanded(
                  flex: 5,
                  child: LayoutBuilder(
                    builder: (ctx, box) {
                      final w = box.maxWidth;
                      final h = box.maxHeight;
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            'assets/images/games/chase_town_map.jpg',
                            fit: BoxFit.cover,
                          ),
                          // Top HUD pills
                          Positioned(
                            top: 10,
                            left: 12,
                            right: 12,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                _glassPill('警匪距离：${_dist}m'),
                                _glassPill(
                                    '进度：${min(_qIdx + 1, _roundWords.length)} / ${_roundWords.length} 词'),
                              ],
                            ),
                          ),
                          // Police sprite
                          AnimatedPositioned(
                            duration: const Duration(milliseconds: 460),
                            curve: Curves.easeOutCubic,
                            left: (cPos.dx * w - 40).clamp(0.0, w - 80),
                            top: (cPos.dy * h - 46).clamp(0.0, h - 86),
                            child: _characterSprite(
                              'assets/images/games/char_cop.png',
                              '警车',
                            ),
                          ),
                          // Thief sprite
                          AnimatedPositioned(
                            duration: const Duration(milliseconds: 460),
                            curve: Curves.easeOutCubic,
                            left: (tPos.dx * w - 40).clamp(0.0, w - 80),
                            top: (tPos.dy * h - 46).clamp(0.0, h - 86),
                            child: _characterSprite(
                              'assets/images/games/char_thief.png',
                              _combo >= 5 ? '🚲 狂飙' : '小偷',
                            ),
                          ),
                          // Taunt Bubble
                          if (_tauntBubble != null)
                            Positioned(
                              top: 48,
                              left: 20,
                              right: 20,
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEF08A),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: const Color(0xFFD97706),
                                      width: 2,
                                    ),
                                  ),
                                  child: Text(
                                    _tauntBubble!,
                                    style: const TextStyle(
                                      color: Color(0xFF1C1917),
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),

                // Quiz Dock
                Expanded(
                  flex: 4,
                  child: Container(
                    width: double.infinity,
                    color: const Color(0xFFF8FAFC),
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '连击：$_combo（3连加速 · 5连自行车）',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF334155),
                              ),
                            ),
                            Text(
                              _combo >= 5
                                  ? '🚲 自行车狂飙'
                                  : (_combo >= 3 ? '⚡ 氮气加速' : '道具：待解锁'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF16A34A),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            children: [
                              Text(
                                cur.zh,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 7),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: _timeProgress,
                                  minHeight: 7,
                                  backgroundColor: const Color(0xFFE2E8F0),
                                  color: _timeProgress < 0.35
                                      ? const Color(0xFFEF4444)
                                      : const Color(0xFF22C55E),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Expanded(
                          child: GridView.count(
                            crossAxisCount: 2,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 2.5,
                            physics: const NeverScrollableScrollPhysics(),
                            children: _options.map((opt) {
                              final picked = _selectedWord == opt.word;
                              final isRight =
                                  opt.word.toLowerCase() == cur.word.toLowerCase();
                              Color bg = Colors.white;
                              Color border = const Color(0xFFCBD5E1);
                              if (_locked && picked) {
                                bg = isRight
                                    ? const Color(0xFFDCFCE7)
                                    : const Color(0xFFFEE2E2);
                                border = isRight
                                    ? const Color(0xFF16A34A)
                                    : const Color(0xFFDC2626);
                              }
                              return Material(
                                color: bg,
                                borderRadius: BorderRadius.circular(14),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () => _onPickOption(opt),
                                  child: Container(
                                    alignment: Alignment.center,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                          color: border, width: 1.8),
                                    ),
                                    child: Text(
                                      opt.word,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF0F172A),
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
                ),
              ],
            ),

            // Strict Win / Fail Overlay
            if (_ended)
              Positioned.fill(
                child: Container(
                  color: Colors.black.withValues(alpha: 0.78),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(24),
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 340),
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: _won
                            ? const Color(0xFF22C55E)
                            : const Color(0xFFEF4444),
                        width: 2,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_endEmoji, style: const TextStyle(fontSize: 48)),
                        const SizedBox(height: 8),
                        Text(
                          _endTitle,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _endDesc,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13.5,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          height: 46,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF22C55E),
                            ),
                            onPressed: _restart,
                            child: Text(
                              _won ? '🔄 再来一局巩固' : '🔄 立即重新挑战',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text(
                            '返回强化中心',
                            style: TextStyle(color: Colors.white60),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _roleChip(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active
              ? const Color(0xFF28C76F).withValues(alpha: 0.25)
              : Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active
                ? const Color(0xFF34D399)
                : Colors.white.withValues(alpha: 0.16),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : Colors.white70,
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _glassPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _characterSprite(String asset, String badge) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF08A),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            badge,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w900,
              color: Color(0xFF1C1917),
            ),
          ),
        ),
        Image.asset(asset, width: 72, height: 72, fit: BoxFit.contain),
      ],
    );
  }
}

/// ============================================================================
/// 🔨 词汇打地鼠（3D 阳光草坪 · 木牌顶层零遮挡 · 3命制 · 失败三只地鼠齐钻洞嘲讽）
/// ============================================================================
class WhackAMoleGameScreen extends StatefulWidget {
  final List<StageWord> words;
  final VoiceService voice;
  final Future<void> Function(int reviewedCount) onWin;

  const WhackAMoleGameScreen({
    super.key,
    required this.words,
    required this.voice,
    required this.onWin,
  });

  @override
  State<WhackAMoleGameScreen> createState() => _WhackAMoleGameScreenState();
}

class _WhackAMoleGameScreenState extends State<WhackAMoleGameScreen> {
  final Random _rng = Random();
  String _difficulty = 'easy'; // easy | mid | hard
  int _score = 0;
  int _lives = 3;
  bool _failed = false;
  bool _won = false;
  bool _waveLocked = false;
  late List<StageWord> _roundWords;
  StageWord? _target;
  final Map<int, StageWord> _activeHoles = {};
  final Map<int, String> _tauntingHoles = {}; // holeIdx -> bubble text
  Timer? _waveTimer;
  String? _topBanner;

  int get _targetCount =>
      widget.words.length < 8 ? widget.words.length.clamp(3, 8) : 8;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  @override
  void dispose() {
    _waveTimer?.cancel();
    FeedbackService.instance.stopTaunt();
    super.dispose();
  }

  void _restart() {
    _waveTimer?.cancel();
    FeedbackService.instance.stopTaunt();
    final shuffled = List<StageWord>.from(widget.words)..shuffle(_rng);
    _roundWords = shuffled.take(_targetCount).toList();
    setState(() {
      _score = 0;
      _lives = 3;
      _failed = false;
      _won = false;
      _waveLocked = false;
      _activeHoles.clear();
      _tauntingHoles.clear();
      _topBanner = null;
    });
    _nextWave();
  }

  void _triggerFailTrio() {
    _waveTimer?.cancel();
    FeedbackService.instance.playTaunt('mole_fail.mp3');
    setState(() {
      _failed = true;
      _activeHoles.clear();
      // 3 middle-row moles pop up simultaneously and mock!
      _tauntingHoles
        ..clear()
        ..[3] = '略略略略略！'
        ..[4] = '没背熟哦~'
        ..[5] = '快重来吧！';
    });
  }

  void _nextWave() {
    _waveTimer?.cancel();
    if (_failed || _won) return;
    if (_score >= _roundWords.length) {
      setState(() {
        _won = true;
        _activeHoles.clear();
        _tauntingHoles.clear();
      });
      FeedbackService.instance.playTaunt('game_win.mp3');
      widget.onWin(_roundWords.length);
      return;
    }

    final target = _roundWords[_score];
    final distractors = widget.words
        .where((w) => w.word.toLowerCase() != target.word.toLowerCase())
        .toList()
      ..shuffle(_rng);
    final waveWords = <StageWord>[target, ...distractors.take(2)]..shuffle(_rng);
    final holeIdxs = List<int>.generate(9, (i) => i)..shuffle(_rng);

    setState(() {
      _target = target;
      _waveLocked = false;
      _topBanner = null;
      _activeHoles.clear();
      _tauntingHoles.clear();
      for (int i = 0; i < waveWords.length; i++) {
        _activeHoles[holeIdxs[i]] = waveWords[i];
      }
    });

    final ms = _difficulty == 'hard'
        ? 3000
        : (_difficulty == 'mid' ? 4000 : 5200);
    _waveTimer = Timer(Duration(milliseconds: ms), () {
      if (!mounted || _failed || _won || _waveLocked) return;
      _waveLocked = true;
      FeedbackService.instance.wrong();
      _lives--;
      if (_lives <= 0) {
        _triggerFailTrio();
        return;
      }
      final targetEntry = _activeHoles.entries.firstWhere(
        (e) => e.value.word.toLowerCase() == target.word.toLowerCase(),
        orElse: () => _activeHoles.entries.first,
      );
      setState(() {
        _tauntingHoles[targetEntry.key] = '手慢啦~';
        _topBanner = '😜 嘿嘿，手速太慢啦！我都钻洞喽！';
      });
      FeedbackService.instance.playTaunt('mole_taunt_2.mp3');
      Future.delayed(const Duration(milliseconds: 1350), () {
        if (mounted && !_failed && !_won) _nextWave();
      });
    });
  }

  void _whack(int holeIdx) {
    if (_failed || _won || _waveLocked) return;
    final w = _activeHoles[holeIdx];
    if (w == null || _target == null) return;
    _waveTimer?.cancel();
    _waveLocked = true;

    if (w.word.toLowerCase() == _target!.word.toLowerCase()) {
      FeedbackService.instance.correct();
      // Immediately pronounce the English word on every correct hit!
      widget.voice.speak(w.word, slow: false);
      setState(() {
        _score++;
        _activeHoles.remove(holeIdx);
      });
      Future.delayed(const Duration(milliseconds: 420), () {
        if (mounted && !_failed && !_won) _nextWave();
      });
    } else {
      FeedbackService.instance.wrong();
      _lives--;
      if (_lives <= 0) {
        _triggerFailTrio();
        return;
      }
      final alt = _rng.nextBool();
      setState(() {
        _tauntingHoles[holeIdx] = alt ? '略略略~' : '打错洞啦!';
        _topBanner = alt ? '😜 略略略略略，打歪啦！' : '😜 哎呀打错洞啦，单词忘了呀？';
      });
      FeedbackService.instance
          .playTaunt(alt ? 'mole_taunt_1.mp3' : 'mole_taunt_3.mp3');
      Future.delayed(const Duration(milliseconds: 1350), () {
        if (mounted && !_failed && !_won) _nextWave();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF14532D),
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar
            Container(
              padding: const EdgeInsets.fromLTRB(8, 6, 14, 10),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF166534), Color(0xFF15803D)],
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_ios_new_rounded,
                            color: Colors.white, size: 20),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const Text(
                        '🔨 词汇打地鼠',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                      const Spacer(),
                      for (final d in [('easy', '慢'), ('mid', '中'), ('hard', '快')])
                        Padding(
                          padding: const EdgeInsets.only(right: 5),
                          child: GestureDetector(
                            onTap: () {
                              FeedbackService.instance.tap();
                              setState(() => _difficulty = d.$1);
                              _restart();
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: _difficulty == d.$1
                                    ? const Color(0xFFFEF08A)
                                    : Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                d.$2,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w900,
                                  color: _difficulty == d.$1
                                      ? const Color(0xFF451A03)
                                      : Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      Text(
                        '${'❤️' * _lives}${'🖤' * (3 - _lives)}',
                        style: const TextStyle(fontSize: 16),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '敲击对应英文单词的地鼠（失误 3 次重来）',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _target?.zh ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFFFEF08A),
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 11, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '过关 $_score / ${_roundWords.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 3D Sunny Meadow + 9 Holes (Zero Plaque Occlusion!)
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    'assets/images/games/mole_meadow_bg.jpg',
                    fit: BoxFit.cover,
                  ),
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: GridView.builder(
                        shrinkWrap: true,
                        padding: const EdgeInsets.fromLTRB(12, 24, 12, 86),
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 16,
                          crossAxisSpacing: 10,
                          childAspectRatio: 0.88,
                        ),
                        itemCount: 9,
                        itemBuilder: (_, idx) => _buildHole(idx),
                      ),
                    ),
                  ),

                  if (_topBanner != null && !_failed && !_won)
                    Positioned(
                      top: 12,
                      left: 16,
                      right: 16,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 7),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF08A),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                                color: const Color(0xFFD97706), width: 2),
                          ),
                          child: Text(
                            _topBanner!,
                            style: const TextStyle(
                              color: Color(0xFF451A03),
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ),

                  // Compact bottom retry bar on fail (keeps 3 taunting moles 100% visible!)
                  if (_failed)
                    Positioned(
                      left: 14,
                      right: 14,
                      bottom: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A).withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                              color: const Color(0xFFEF4444), width: 2),
                        ),
                        child: Row(
                          children: [
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '失误 3 次 · 挑战失败！',
                                    style: TextStyle(
                                      color: Color(0xFFFCA5A5),
                                      fontWeight: FontWeight.w900,
                                      fontSize: 15,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    '这批单词还没记牢，快重新挑战吧！',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF22C55E),
                              ),
                              onPressed: _restart,
                              child: const Text(
                                '🔄 重新开始',
                                style: TextStyle(fontWeight: FontWeight.w900),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                  // Win Overlay
                  if (_won)
                    Positioned.fill(
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.72),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.all(24),
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 330),
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E293B),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                                color: const Color(0xFF22C55E), width: 2),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('🏆', style: TextStyle(fontSize: 48)),
                              const SizedBox(height: 8),
                              const Text(
                                '🎉 打地鼠大获全胜！',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '本轮 ${_roundWords.length} 个已学词全部精准命中，地鼠都被你敲服了！',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 13.5),
                              ),
                              const SizedBox(height: 16),
                              SizedBox(
                                width: double.infinity,
                                height: 46,
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFF22C55E),
                                  ),
                                  onPressed: _restart,
                                  child: const Text(
                                    '🔄 再玩一局',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextButton(
                                onPressed: () => Navigator.of(context).pop(),
                                child: const Text(
                                  '返回强化中心',
                                  style: TextStyle(color: Colors.white60),
                                ),
                              ),
                            ],
                          ),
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

  Widget _buildHole(int idx) {
    final word = _activeHoles[idx];
    final tauntText = _tauntingHoles[idx];
    final isTaunt = tauntText != null;
    final isUp = word != null || isTaunt;

    return GestureDetector(
      onTap: () => _whack(idx),
      child: Stack(
        alignment: Alignment.bottomCenter,
        clipBehavior: Clip.none,
        children: [
          // 1. Back dirt hole pit
          Positioned(
            bottom: 16,
            child: Container(
              width: 102,
              height: 34,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: const RadialGradient(
                  colors: [Color(0xFF261408), Color(0xFF5C3214)],
                ),
                border: Border.all(color: const Color(0xFF7C471E), width: 3),
              ),
            ),
          ),

          // 2. Animated 3D Mole popping out behind the front plaque
          Positioned(
            bottom: 24,
            child: AnimatedScale(
              scale: isUp ? (isTaunt ? 1.08 : 1.0) : 0.01,
              duration: const Duration(milliseconds: 190),
              curve: Curves.elasticOut,
              child: Image.asset(
                isTaunt
                    ? 'assets/images/games/mole_taunt.png'
                    : 'assets/images/games/mole_normal.png',
                width: 82,
                height: 82,
                fit: BoxFit.contain,
              ),
            ),
          ),

          // 3. Taunt bubble above mole head when mocking
          if (isTaunt)
            Positioned(
              top: -4,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF08A),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0xFFD97706), width: 1.5),
                ),
                child: Text(
                  tauntText,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF78350F),
                  ),
                ),
              ),
            ),

          // 4. Front Wooden Word Plaque — ALWAYS TOP LAYER (ZERO OCCLUSION!)
          if (isUp)
            Positioned(
              bottom: 0,
              child: Container(
                constraints: const BoxConstraints(minWidth: 90, maxWidth: 118),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFFBEB), Color(0xFFFDE68A)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  borderRadius: BorderRadius.circular(10),
                  border:
                      Border.all(color: const Color(0xFF92400E), width: 2.2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.3),
                      blurRadius: 6,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Text(
                  word != null ? word.word : '略略略!',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF451A03),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
