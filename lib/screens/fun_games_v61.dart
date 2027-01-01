import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../models/stage_models.dart';
import '../services/feedback_service.dart';
import '../services/voice_service.dart';

/// ============================================================================
/// 1) 🏹 词塔弹弓（真拉弓高抛物线 · 纯净木纹Y叉 · 每题仅1次机会 · 错3次重来）
/// ============================================================================
class SlingshotTowerGameScreen extends StatefulWidget {
  final List<StageWord> words;
  final VoiceService voice;
  final Future<void> Function(int reviewedCount) onWin;

  const SlingshotTowerGameScreen({
    super.key,
    required this.words,
    required this.voice,
    required this.onWin,
  });

  @override
  State<SlingshotTowerGameScreen> createState() =>
      _SlingshotTowerGameScreenState();
}

class _SlingBlock {
  final StageWord word;
  final String mat; // 'bamboo' | 'stone' | 'ice'
  double x, y, w, h;
  bool hit = false;
  double vx = 0, vy = 0, rot = 0, vrot = 0;
  double tilt = 0, vtilt = 0;
  _SlingBlock({
    required this.word,
    required this.mat,
    required this.x,
    required this.y,
    this.w = 94,
    this.h = 46,
  });
}

class _Spark {
  double x, y, vx, vy, life;
  final Color color;
  _Spark(this.x, this.y, this.vx, this.vy, this.color) : life = 1.0;
}

class _SlingshotTowerGameScreenState extends State<SlingshotTowerGameScreen>
    with SingleTickerProviderStateMixin {
  final Random _rng = Random();
  late final AnimationController _ticker;

  static const double _logicalW = 420;
  static const double _logicalH = 500;
  static const Offset _anchor = Offset(78, 400);
  static const double _gravity = 0.32;

  static const List<List<(double, double, String)>> _layouts = [
    [(176, 376, 'stone'), (248, 290, 'bamboo'), (320, 342, 'stone')],
    [(172, 340, 'bamboo'), (250, 270, 'bamboo'), (320, 368, 'ice')],
    [(176, 368, 'ice'), (246, 316, 'bamboo'), (320, 260, 'stone')],
    [(176, 300, 'bamboo'), (254, 370, 'stone'), (318, 288, 'bamboo')],
    [(172, 366, 'stone'), (248, 260, 'ice'), (320, 350, 'bamboo')],
  ];

  late List<StageWord> _roundWords;
  int _qIdx = 0;
  int _lives = 3;
  bool _ended = false;
  bool _won = false;
  bool _resolvingShot = false;

  List<_SlingBlock> _blocks = [];
  final List<_Spark> _sparks = [];
  bool _dragging = false;
  Offset? _dragOrigin;
  double _pullDx = 0, _pullDy = 0;
  double _ballX = _anchor.dx, _ballY = _anchor.dy;
  double _ballVx = 0, _ballVy = 0;
  bool _flying = false;
  String? _toast;
  Timer? _toastTimer;

  int get _targetCount =>
      widget.words.length < 6 ? widget.words.length.clamp(3, 6) : 6;

  @override
  void initState() {
    super.initState();
    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..addListener(_stepPhysics);
    _ticker.repeat();
    _restart();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _toastTimer?.cancel();
    FeedbackService.instance.stopTaunt();
    super.dispose();
  }

  void _restart() {
    FeedbackService.instance.stopTaunt();
    final shuffled = List<StageWord>.from(widget.words)..shuffle(_rng);
    _roundWords = shuffled.take(_targetCount).toList();
    _qIdx = 0;
    _lives = 3;
    _ended = false;
    _won = false;
    _sparks.clear();
    _loadWave();
  }

  void _showToast(String msg) {
    _toastTimer?.cancel();
    setState(() => _toast = msg);
    _toastTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  void _resetBall() {
    _ballX = _anchor.dx;
    _ballY = _anchor.dy;
    _ballVx = 0;
    _ballVy = 0;
    _flying = false;
    _dragging = false;
    _pullDx = 0;
    _pullDy = 0;
  }

  void _loadWave() {
    if (_ended) return;
    if (_qIdx >= _roundWords.length) {
      setState(() {
        _ended = true;
        _won = true;
      });
      FeedbackService.instance.playTaunt('game_win.mp3');
      widget.onWin(_roundWords.length);
      return;
    }
    final cur = _roundWords[_qIdx];
    final dist = widget.words
        .where((w) => w.word.toLowerCase() != cur.word.toLowerCase())
        .toList()
      ..shuffle(_rng);
    final wave = [cur, ...dist.take(2)]..shuffle(_rng);
    final lay = _layouts[_qIdx % _layouts.length];
    _blocks = [
      for (int i = 0; i < wave.length; i++)
        _SlingBlock(
          word: wave[i],
          mat: lay[i].$3,
          x: lay[i].$1,
          y: lay[i].$2,
        ),
    ];
    _resolvingShot = false;
    _resetBall();
    setState(() {});
  }

  void _failMistake(String reason) {
    _resolvingShot = true;
    _resetBall();
    FeedbackService.instance.wrong();
    _lives--;
    if (_lives <= 0) {
      setState(() {
        _ended = true;
        _won = false;
      });
      FeedbackService.instance.playTaunt('mole_fail.mp3');
      return;
    }
    _showToast(reason);
    FeedbackService.instance.playTaunt(
      _rng.nextBool() ? 'mole_taunt_1.mp3' : 'thief_taunt_2.mp3',
    );
    // Strict rule: 1 shot per question — wrong/miss advances immediately to next question!
    Future.delayed(const Duration(milliseconds: 950), () {
      if (!mounted || _ended) return;
      _qIdx++;
      _loadWave();
    });
  }

  void _stepPhysics() {
    if (_ended) return;
    bool dirty = false;

    if (_flying) {
      dirty = true;
      _ballX += _ballVx;
      _ballY += _ballVy;
      _ballVy += _gravity;

      final cur = _roundWords[_qIdx];
      for (final b in _blocks) {
        if (b.hit) continue;
        if (_ballX + 12 > b.x &&
            _ballX - 12 < b.x + b.w &&
            _ballY + 12 > b.y &&
            _ballY - 12 < b.y + b.h) {
          if (b.word.word.toLowerCase() == cur.word.toLowerCase()) {
            b.hit = true;
            b.vx = _ballVx * 0.55;
            b.vy = -5.5;
            b.vrot = 0.16;
            for (int k = 0; k < 16; k++) {
              _sparks.add(_Spark(
                b.x + b.w / 2,
                b.y + b.h / 2,
                (_rng.nextDouble() - 0.5) * 8,
                (_rng.nextDouble() - 0.5) * 8,
                const Color(0xFFFACC15),
              ));
            }
            _resolvingShot = true;
            _resetBall();
            FeedbackService.instance.correct();
            widget.voice.speak(cur.word, slow: false);
            _showToast('🎯 精准击飞 ${cur.word}！');
            Future.delayed(const Duration(milliseconds: 780), () {
              if (!mounted || _ended) return;
              _qIdx++;
              _loadWave();
            });
          } else {
            b.vtilt = _ballVx > 0 ? 0.25 : -0.25;
            _failMistake('😜 射错木牌啦！直接下一题');
          }
          break;
        }
      }

      if (_flying &&
          (_ballX > _logicalW + 30 || _ballY > _logicalH + 30 || _ballX < -30)) {
        _failMistake('💨 飞偏没砸中！直接下一题');
      }
    }

    for (final b in _blocks) {
      if (b.hit) {
        dirty = true;
        b.x += b.vx;
        b.y += b.vy;
        b.vy += 0.45;
        b.rot += b.vrot;
      } else if (b.tilt.abs() > 0.002 || b.vtilt.abs() > 0.002) {
        dirty = true;
        b.vtilt += -b.tilt * 0.18;
        b.vtilt *= 0.82;
        b.tilt += b.vtilt;
      }
    }

    if (_sparks.isNotEmpty) {
      dirty = true;
      for (final p in _sparks) {
        p.x += p.vx;
        p.y += p.vy;
        p.life -= 0.04;
      }
      _sparks.removeWhere((p) => p.life <= 0);
    }

    if (dirty && mounted) setState(() {});
  }

  void _onPanStart(DragStartDetails d, Size size) {
    if (_ended || _flying || _resolvingShot) return;
    _dragging = true;
    _dragOrigin = Offset(
      d.localPosition.dx * _logicalW / size.width,
      d.localPosition.dy * _logicalH / size.height,
    );
  }

  void _onPanUpdate(DragUpdateDetails d, Size size) {
    if (!_dragging || _dragOrigin == null) return;
    final pt = Offset(
      d.localPosition.dx * _logicalW / size.width,
      d.localPosition.dy * _logicalH / size.height,
    );
    var dx = (pt.dx - _dragOrigin!.dx).clamp(-135.0, -18.0);
    var dy = (pt.dy - _dragOrigin!.dy).clamp(38.0, 135.0);
    final dist = sqrt(dx * dx + dy * dy);
    final vScale = min(1.0, 44.0 / max(1.0, dist));
    setState(() {
      _pullDx = dx;
      _pullDy = dy;
      _ballX = _anchor.dx + dx * vScale;
      _ballY = _anchor.dy + dy * vScale;
    });
  }

  void _onPanEnd(DragEndDetails d) {
    if (!_dragging) return;
    _dragging = false;
    if (_pullDx == 0) {
      _resetBall();
      setState(() {});
      return;
    }
    setState(() {
      _ballX = _anchor.dx;
      _ballY = _anchor.dy;
      _ballVx = -_pullDx * 0.12;
      _ballVy = -_pullDy * 0.138;
      _flying = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cur = _qIdx < _roundWords.length ? _roundWords[_qIdx] : _roundWords.last;
    return Scaffold(
      backgroundColor: const Color(0xFF0369A1),
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(8, 6, 14, 10),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF0369A1), Color(0xFF0284C7)],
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
                            '🏹 词塔弹弓',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${'❤️' * _lives}${'🖤' * (3 - _lives)}',
                            style: const TextStyle(fontSize: 16),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 9),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: Colors.white.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    '按住屏幕往左下拉瞄准，松手砸中英文（每题1次机会）',
                                    style: TextStyle(
                                        color: Colors.white70, fontSize: 11),
                                  ),
                                  Text(
                                    cur.zh,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFFFEF08A),
                                      fontSize: 21,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.black38,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${min(_qIdx + 1, _roundWords.length)} / ${_roundWords.length}',
                                style: const TextStyle(
                                  color: Colors.white,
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
                Expanded(
                  child: LayoutBuilder(
                    builder: (ctx, box) {
                      final sz = Size(box.maxWidth, box.maxHeight);
                      return GestureDetector(
                        onPanStart: (d) => _onPanStart(d, sz),
                        onPanUpdate: (d) => _onPanUpdate(d, sz),
                        onPanEnd: _onPanEnd,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.asset(
                              'assets/images/games/slingshot_meadow_bg.jpg',
                              fit: BoxFit.cover,
                            ),
                            CustomPaint(
                              painter: _SlingshotPainter(
                                blocks: _blocks,
                                sparks: _sparks,
                                anchor: _anchor,
                                ballX: _ballX,
                                ballY: _ballY,
                                flying: _flying,
                                dragging: _dragging,
                                pullDx: _pullDx,
                                pullDy: _pullDy,
                              ),
                            ),
                            if (_toast != null)
                              Positioned(
                                top: 14,
                                left: 20,
                                right: 20,
                                child: Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 7),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFEF08A),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                          color: const Color(0xFFD97706),
                                          width: 2),
                                    ),
                                    child: Text(
                                      _toast!,
                                      style: const TextStyle(
                                        color: Color(0xFF451A03),
                                        fontWeight: FontWeight.w900,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            if (_ended)
              _buildGameResultOverlay(
                won: _won,
                winTitle: '🏆 词塔弹弓大获全胜！',
                winDesc: '全部 ${_roundWords.length} 个单词精准砸中，神射手！',
                failTitle: '🏹 失误满 3 次，挑战失败！',
                failDesc: '这批复习词还没吃透哦，重新来一局吧！',
                onRestart: _restart,
                onExit: () => Navigator.of(context).pop(),
              ),
          ],
        ),
      ),
    );
  }
}

class _SlingshotPainter extends CustomPainter {
  final List<_SlingBlock> blocks;
  final List<_Spark> sparks;
  final Offset anchor;
  final double ballX, ballY, pullDx, pullDy;
  final bool flying, dragging;

  _SlingshotPainter({
    required this.blocks,
    required this.sparks,
    required this.anchor,
    required this.ballX,
    required this.ballY,
    required this.flying,
    required this.dragging,
    required this.pullDx,
    required this.pullDy,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 420.0, size.height / 500.0);

    // 1. Multi-material pillars
    for (final b in blocks) {
      if (b.hit) continue;
      final px = b.x + b.w / 2;
      final topY = b.y + b.h;
      const groundY = 450.0;
      for (double yy = topY; yy < groundY; yy += 22) {
        final bh = min(20.0, groundY - yy);
        final rect = Rect.fromLTWH(
            px - (b.mat == 'bamboo' ? 8 : 12), yy, b.mat == 'bamboo' ? 16 : 24, bh);
        final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(4));
        final col = b.mat == 'stone'
            ? const Color(0xFF94A3B8)
            : (b.mat == 'ice'
                ? const Color(0xFF7DD3FC)
                : const Color(0xFFD97706));
        final stroke = b.mat == 'stone'
            ? const Color(0xFF475569)
            : (b.mat == 'ice'
                ? const Color(0xFF0284C7)
                : const Color(0xFF78350F));
        canvas.drawRRect(rrect, Paint()..color = col);
        canvas.drawRRect(
          rrect,
          Paint()
            ..color = stroke
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
      }
      final shelf = RRect.fromRectAndRadius(
        Rect.fromLTWH(b.x - 6, topY - 2, b.w + 12, 9),
        const Radius.circular(3),
      );
      canvas.drawRRect(shelf, Paint()..color = const Color(0xFFD97706));
      canvas.drawRRect(
        shelf,
        Paint()
          ..color = const Color(0xFF78350F)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }

    // 2. Back fork prong
    final bandX = flying ? anchor.dx : ballX;
    final bandY = flying ? (anchor.dy - 6) : ballY;

    final backPath = Path()
      ..moveTo(anchor.dx + 2, anchor.dy + 42)
      ..lineTo(anchor.dx + 4, anchor.dy + 12)
      ..lineTo(anchor.dx + 20, anchor.dy - 16);
    canvas.drawPath(
      backPath,
      Paint()
        ..color = const Color(0xFF5C2D0C)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 16
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      backPath,
      Paint()
        ..color = const Color(0xFF9A4F1B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // 3. Back rubber band
    canvas.drawLine(
      Offset(anchor.dx + 19, anchor.dy - 13),
      Offset(bandX, bandY),
      Paint()
        ..color = const Color(0xFF4A2107)
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.round,
    );

    // 4. Dotted parabola & aimed target highlight
    _SlingBlock? aimed;
    if (dragging && pullDx != 0) {
      final pvx = -pullDx * 0.12;
      double pvy = -pullDy * 0.138;
      double px = anchor.dx, py = anchor.dy;
      for (int i = 0; i < 110; i++) {
        px += pvx;
        py += pvy;
        pvy += 0.32;
        if (py > 475 || px > 430) break;
        final hitB = blocks.cast<_SlingBlock?>().firstWhere(
              (b) =>
                  b != null &&
                  !b.hit &&
                  px + 11 > b.x &&
                  px - 11 < b.x + b.w &&
                  py + 11 > b.y &&
                  py - 11 < b.y + b.h,
              orElse: () => null,
            );
        if (hitB != null) {
          aimed = hitB;
          break;
        }
        if (i % 2 == 0) {
          canvas.drawCircle(
            Offset(px, py),
            3.3,
            Paint()..color = Colors.white.withValues(alpha: 0.95),
          );
          canvas.drawCircle(
            Offset(px, py),
            3.3,
            Paint()
              ..color = Colors.black54
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.1,
          );
        }
      }
    }

    // 5. Beveled wood-grain word plaques with brass nails
    for (final b in blocks) {
      canvas.save();
      canvas.translate(b.x + b.w / 2, b.y + b.h / 2);
      canvas.rotate(b.hit ? b.rot : b.tilt);
      final rect = Rect.fromCenter(center: Offset.zero, width: b.w, height: b.h);
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(9));
      canvas.drawRRect(
        rrect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFF7DC), Color(0xFFF6C978), Color(0xFFD98C36)],
          ).createShader(rect),
      );
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = (b == aimed)
              ? const Color(0xFF22C55E)
              : const Color(0xFF78350F)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (b == aimed) ? 4.0 : 2.6,
      );
      for (final off in [
        Offset(-b.w / 2 + 7, -b.h / 2 + 7),
        Offset(b.w / 2 - 7, -b.h / 2 + 7),
        Offset(-b.w / 2 + 7, b.h / 2 - 7),
        Offset(b.w / 2 - 7, b.h / 2 - 7),
      ]) {
        canvas.drawCircle(off, 2.0, Paint()..color = const Color(0xFF92400E));
      }
      final tp = TextPainter(
        text: TextSpan(
          text: b.word.word,
          style: const TextStyle(
            color: Color(0xFF3B1704),
            fontWeight: FontWeight.w900,
            fontSize: 13.5,
          ),
        ),
        maxLines: 1,
        ellipsis: '…',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: b.w - 10);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }

    // 6. Single golden amber stone
    final ballRect =
        Rect.fromCircle(center: Offset(ballX, ballY), radius: 12);
    canvas.drawCircle(
      Offset(ballX, ballY),
      12,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.35),
          colors: [Color(0xFFFEF9C3), Color(0xFFF59E0B), Color(0xFF92400E)],
        ).createShader(ballRect),
    );
    canvas.drawCircle(
      Offset(ballX, ballY),
      12,
      Paint()
        ..color = const Color(0xFF78350F)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // 7. Front rubber band & front fork prong
    canvas.drawLine(
      Offset(anchor.dx - 16, anchor.dy - 12),
      Offset(bandX, bandY),
      Paint()
        ..color = const Color(0xFF7C2D12)
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );
    final frontPath = Path()
      ..moveTo(anchor.dx + 2, anchor.dy + 42)
      ..lineTo(anchor.dx + 2, anchor.dy + 12)
      ..lineTo(anchor.dx - 17, anchor.dy - 15);
    canvas.drawPath(
      frontPath,
      Paint()
        ..color = const Color(0xFF5C2D0C)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 17
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      frontPath,
      Paint()
        ..color = const Color(0xFFB45D1F)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // 8. Sparks
    for (final p in sparks) {
      canvas.drawCircle(
        Offset(p.x, p.y),
        4.5,
        Paint()..color = p.color.withValues(alpha: p.life.clamp(0.0, 1.0)),
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SlingshotPainter oldDelegate) => true;
}

/// ============================================================================
/// 2) 🍉 词汇果切（12种水果轮换 · 慢速悬停抛飞 · 划屏刀光劈两半 · 只切对的）
/// ============================================================================
class FruitSliceGameScreen extends StatefulWidget {
  final List<StageWord> words;
  final VoiceService voice;
  final Future<void> Function(int reviewedCount) onWin;

  const FruitSliceGameScreen({
    super.key,
    required this.words,
    required this.voice,
    required this.onWin,
  });

  @override
  State<FruitSliceGameScreen> createState() => _FruitSliceGameScreenState();
}

class _FlyingFruit {
  final StageWord word;
  final String emoji;
  final Color juice;
  double x, y, vx, vy, rot, vrot;
  bool sliced = false;
  _FlyingFruit({
    required this.word,
    required this.emoji,
    required this.juice,
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.vrot,
  }) : rot = 0;
}

class _FruitHalf {
  final String emoji;
  final bool isLeft;
  double x, y, vx, vy, rot, vrot, life;
  _FruitHalf({
    required this.emoji,
    required this.isLeft,
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.vrot,
  })  : rot = 0,
        life = 1.0;
}

class _BladePt {
  final Offset pos;
  double life = 1.0;
  _BladePt(this.pos);
}

class _FruitSliceGameScreenState extends State<FruitSliceGameScreen>
    with SingleTickerProviderStateMixin {
  final Random _rng = Random();
  late final AnimationController _ticker;
  static const double _lw = 420, _lh = 500;
  static const List<(String, Color)> _varieties = [
    ('🍉', Color(0xFFEF4444)),
    ('🍓', Color(0xFFF43F5E)),
    ('🍍', Color(0xFFEAB308)),
    ('🥭', Color(0xFFF59E0B)),
    ('🍎', Color(0xFFDC2626)),
    ('🍋', Color(0xFFFDE047)),
    ('🍑', Color(0xFFFB923C)),
    ('🥝', Color(0xFF84CC16)),
    ('🍊', Color(0xFFF97316)),
    ('🍇', Color(0xFFA855F7)),
    ('🍐', Color(0xFFA3E635)),
    ('🥥', Color(0xFFF8FAFC)),
  ];

  late List<StageWord> _roundWords;
  int _score = 0;
  int _lives = 3;
  bool _ended = false;
  bool _won = false;
  double _cooldownSec = 0.0;
  bool _waveHitRight = false;
  DateTime _lastFrameTime = DateTime.now();

  List<_FlyingFruit> _fruits = [];
  final List<_FruitHalf> _halves = [];
  final List<_Spark> _drops = [];
  final List<_BladePt> _trail = [];
  String? _toast;
  Timer? _toastTimer;

  int get _targetCount =>
      widget.words.length < 6 ? widget.words.length.clamp(3, 6) : 6;

  @override
  void initState() {
    super.initState();
    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..addListener(_step);
    _ticker.repeat();
    _restart();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _toastTimer?.cancel();
    FeedbackService.instance.stopTaunt();
    super.dispose();
  }

  void _restart() {
    FeedbackService.instance.stopTaunt();
    final shuffled = List<StageWord>.from(widget.words)..shuffle(_rng);
    _roundWords = shuffled.take(_targetCount).toList();
    _score = 0;
    _lives = 3;
    _ended = false;
    _won = false;
    _halves.clear();
    _drops.clear();
    _trail.clear();
    _spawnWave();
  }

  void _showToast(String msg) {
    _toastTimer?.cancel();
    setState(() => _toast = msg);
    _toastTimer = Timer(const Duration(milliseconds: 1300), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  void _spawnWave() {
    if (_ended) return;
    if (_score >= _roundWords.length) {
      setState(() {
        _ended = true;
        _won = true;
      });
      FeedbackService.instance.playTaunt('game_win.mp3');
      widget.onWin(_roundWords.length);
      return;
    }
    _waveHitRight = false;
    _lastFrameTime = DateTime.now();
    final cur = _roundWords[_score];
    final dist = widget.words
        .where((w) => w.word.toLowerCase() != cur.word.toLowerCase())
        .toList()
      ..shuffle(_rng);
    final wave = [cur, ...dist.take(2)]..shuffle(_rng);
    final picks = List<(String, Color)>.from(_varieties)..shuffle(_rng);

    // Real-time physics (pixels/sec): identical on 60Hz, 90Hz & 120Hz screens!
    // Gravity = 108 px/s^2, Launch vy = -295 px/s -> peak rises ~400px in 2.7s,
    // total comfortable airtime ~5.5 seconds!
    _fruits = [
      for (int i = 0; i < wave.length; i++)
        _FlyingFruit(
          word: wave[i],
          emoji: picks[i].$1,
          juice: picks[i].$2,
          x: 84 + i * 126 + (_rng.nextDouble() - 0.5) * 18,
          y: 515 + i * 24,
          vx: i == 0 ? 14.0 : (i == 2 ? -14.0 : (_rng.nextDouble() - 0.5) * 10.0),
          vy: -(285.0 + _rng.nextDouble() * 20.0),
          vrot: (_rng.nextDouble() - 0.5) * 0.9,
        ),
    ];
    setState(() {});
  }

  void _step() {
    if (_ended) return;
    final now = DateTime.now();
    final dt = (now.difference(_lastFrameTime).inMicroseconds / 1000000.0)
        .clamp(0.004, 0.05);
    _lastFrameTime = now;

    bool allGone = true;
    for (final fr in _fruits) {
      if (fr.sliced) continue;
      fr.x += fr.vx * dt;
      fr.y += fr.vy * dt;
      fr.vy += 108.0 * dt;
      fr.rot += fr.vrot * dt;
      if (fr.y < 570) allGone = false;
    }

    for (final h in _halves) {
      h.x += h.vx * dt;
      h.y += h.vy * dt;
      h.vy += 420.0 * dt;
      h.rot += h.vrot * dt;
      h.life -= 1.15 * dt;
    }
    _halves.removeWhere((h) => h.life <= 0);

    for (final d in _drops) {
      d.x += d.vx * dt;
      d.y += d.vy * dt;
      d.vy += 320.0 * dt;
      d.life -= 1.5 * dt;
    }
    _drops.removeWhere((d) => d.life <= 0);

    for (final t in _trail) {
      t.life -= 4.8 * dt;
    }
    _trail.removeWhere((t) => t.life <= 0);

    if (_cooldownSec > 0) {
      _cooldownSec -= dt;
      if (_cooldownSec <= 0) {
        _cooldownSec = 0;
        _spawnWave();
      }
    } else if (allGone) {
      if (!_waveHitRight) {
        _lives--;
        FeedbackService.instance.wrong();
        if (_lives <= 0) {
          setState(() {
            _ended = true;
            _won = false;
          });
          FeedbackService.instance.playTaunt('mole_fail.mp3');
          return;
        }
        _showToast('😜 漏切正确水果啦！再来一波');
        FeedbackService.instance.playTaunt('mole_taunt_2.mp3');
      }
      _spawnWave();
    }
    if (mounted) setState(() {});
  }

  void _handleSwipe(Offset localPos, Size size) {
    if (_ended) return;
    final pt = Offset(
      localPos.dx * _lw / size.width,
      localPos.dy * _lh / size.height,
    );
    _trail.add(_BladePt(pt));
    if (_trail.length > 18) _trail.removeAt(0);

    final cur = _roundWords[_score];
    for (final fr in _fruits) {
      if (fr.sliced) continue;
      if ((pt - Offset(fr.x, fr.y)).distance < 44) {
        fr.sliced = true;
        _halves.add(_FruitHalf(
          emoji: fr.emoji,
          isLeft: true,
          x: fr.x - 10,
          y: fr.y,
          vx: -145.0,
          vy: -130.0,
          vrot: -4.2,
        ));
        _halves.add(_FruitHalf(
          emoji: fr.emoji,
          isLeft: false,
          x: fr.x + 10,
          y: fr.y,
          vx: 145.0,
          vy: -130.0,
          vrot: 4.2,
        ));
        for (int k = 0; k < 18; k++) {
          _drops.add(_Spark(
            fr.x,
            fr.y,
            (_rng.nextDouble() - 0.5) * 320.0,
            (_rng.nextDouble() - 0.5) * 320.0,
            fr.juice,
          ));
        }

        if (fr.word.word.toLowerCase() == cur.word.toLowerCase()) {
          _waveHitRight = true;
          _score++;
          FeedbackService.instance.correct();
          widget.voice.speak(cur.word, slow: false);
          _showToast('⚔️ 切中 ${cur.word}！');
          _cooldownSec = 0.68;
        } else {
          _lives--;
          FeedbackService.instance.wrong();
          if (_lives <= 0) {
            setState(() {
              _ended = true;
              _won = false;
            });
            FeedbackService.instance.playTaunt('mole_fail.mp3');
            return;
          }
          _showToast('😜 切错啦！那是 ${fr.word.word}，要切对的！');
          FeedbackService.instance.playTaunt('mole_taunt_1.mp3');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cur = _score < _roundWords.length ? _roundWords[_score] : _roundWords.last;
    return Scaffold(
      backgroundColor: const Color(0xFF9A3412),
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(8, 6, 14, 10),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF9A3412), Color(0xFFC2410C)],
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
                            '🍉 词汇果切',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${'❤️' * _lives}${'🖤' * (3 - _lives)}',
                            style: const TextStyle(fontSize: 16),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 9),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: Colors.white.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    '划屏只切对应汉语的正确水果（切错/漏切扣心）',
                                    style: TextStyle(
                                        color: Colors.white70, fontSize: 11),
                                  ),
                                  Text(
                                    cur.zh,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFFFEF08A),
                                      fontSize: 21,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.black38,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '切中 $_score / ${_roundWords.length}',
                                style: const TextStyle(
                                  color: Colors.white,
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
                Expanded(
                  child: LayoutBuilder(
                    builder: (ctx, box) {
                      final sz = Size(box.maxWidth, box.maxHeight);
                      return GestureDetector(
                        onPanStart: (d) => _handleSwipe(d.localPosition, sz),
                        onPanUpdate: (d) => _handleSwipe(d.localPosition, sz),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.asset(
                              'assets/images/games/fruit_dojo_bg.jpg',
                              fit: BoxFit.cover,
                            ),
                            CustomPaint(
                              painter: _FruitSlicePainter(
                                fruits: _fruits,
                                halves: _halves,
                                drops: _drops,
                                trail: _trail,
                              ),
                            ),
                            if (_toast != null)
                              Positioned(
                                top: 14,
                                left: 20,
                                right: 20,
                                child: Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 7),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFEF08A),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                          color: const Color(0xFFD97706),
                                          width: 2),
                                    ),
                                    child: Text(
                                      _toast!,
                                      style: const TextStyle(
                                        color: Color(0xFF451A03),
                                        fontWeight: FontWeight.w900,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            if (_ended)
              _buildGameResultOverlay(
                won: _won,
                winTitle: '🏆 词汇果切大获全胜！',
                winDesc: '全部 ${_roundWords.length} 个单词一刀精准切中，刀法满分！',
                failTitle: '🍉 失误满 3 次，挑战失败！',
                failDesc: '这批词汇还没记熟哦，重新再来切一遍！',
                onRestart: _restart,
                onExit: () => Navigator.of(context).pop(),
              ),
          ],
        ),
      ),
    );
  }
}

class _FruitSlicePainter extends CustomPainter {
  final List<_FlyingFruit> fruits;
  final List<_FruitHalf> halves;
  final List<_Spark> drops;
  final List<_BladePt> trail;

  _FruitSlicePainter({
    required this.fruits,
    required this.halves,
    required this.drops,
    required this.trail,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 420.0, size.height / 500.0);

    for (final fr in fruits) {
      if (fr.sliced) continue;
      canvas.save();
      canvas.translate(fr.x, fr.y);
      canvas.rotate(fr.rot);
      final ep = TextPainter(
        text: TextSpan(text: fr.emoji, style: const TextStyle(fontSize: 56)),
        textDirection: TextDirection.ltr,
      )..layout();
      ep.paint(canvas, Offset(-ep.width / 2, -ep.height / 2));
      canvas.restore();

      final tp = TextPainter(
        text: TextSpan(
          text: fr.word.word,
          style: const TextStyle(
            color: Color(0xFF0F172A),
            fontWeight: FontWeight.w900,
            fontSize: 13.5,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final bw = max(72.0, tp.width + 20);
      final pill = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(fr.x, fr.y + 38), width: bw, height: 26),
        const Radius.circular(13),
      );
      canvas.drawRRect(
          pill, Paint()..color = Colors.white.withValues(alpha: 0.96));
      canvas.drawRRect(
        pill,
        Paint()
          ..color = const Color(0xFFF59E0B)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
      tp.paint(canvas, Offset(fr.x - tp.width / 2, fr.y + 38 - tp.height / 2));
    }

    for (final h in halves) {
      canvas.save();
      canvas.translate(h.x, h.y);
      canvas.rotate(h.rot);
      canvas.clipRect(
        h.isLeft
            ? const Rect.fromLTWH(-40, -40, 40, 80)
            : const Rect.fromLTWH(0, -40, 40, 80),
      );
      final ep = TextPainter(
        text: TextSpan(
          text: h.emoji,
          style: TextStyle(
            fontSize: 54,
            color: Colors.white.withValues(alpha: h.life.clamp(0.0, 1.0)),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      ep.paint(canvas, Offset(-ep.width / 2, -ep.height / 2));
      canvas.restore();
    }

    for (final d in drops) {
      canvas.drawCircle(
        Offset(d.x, d.y),
        4.8,
        Paint()..color = d.color.withValues(alpha: d.life.clamp(0.0, 1.0)),
      );
    }

    for (int i = 1; i < trail.length; i++) {
      canvas.drawLine(
        trail[i - 1].pos,
        trail[i].pos,
        Paint()
          ..color = const Color(0xFFFFFFDC)
              .withValues(alpha: trail[i].life.clamp(0.0, 1.0))
          ..strokeWidth = trail[i].life * 10
          ..strokeCap = StrokeCap.round,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FruitSlicePainter oldDelegate) => true;
}

/// ============================================================================
/// 3) 📦 词箱归位（无底部按键 · 无绿框 · 3~4词3D木箱 · 点方向/划屏推箱）
/// ============================================================================
class WordBoxSokobanScreen extends StatefulWidget {
  final List<StageWord> words;
  final VoiceService voice;
  final Future<void> Function(int reviewedCount) onWin;

  const WordBoxSokobanScreen({
    super.key,
    required this.words,
    required this.voice,
    required this.onWin,
  });

  @override
  State<WordBoxSokobanScreen> createState() => _WordBoxSokobanScreenState();
}

class _Crate {
  int r, c;
  final StageWord word;
  _Crate(this.r, this.c, this.word);
}

class _WordBoxSokobanScreenState extends State<WordBoxSokobanScreen> {
  static const int _n = 7;
  final Random _rng = Random();
  int _pr = 3, _pc = 1;
  List<_Crate> _crates = [];
  List<(int, int, StageWord)> _targets = [];
  bool _won = false;
  Offset? _swipeStart;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  void _restart() {
    final pool = List<StageWord>.from(widget.words)..shuffle(_rng);
    final count = pool.length >= 4 ? 4 : pool.length.clamp(3, 4);
    final chosen = pool.take(count).toList();
    final tSpots = [(1, 5), (2, 5), (4, 5), (5, 5)];
    final cSpots = [(2, 2), (2, 3), (4, 2), (4, 3)];
    _pr = 3;
    _pc = 1;
    _targets = [
      for (int i = 0; i < chosen.length; i++) (tSpots[i].$1, tSpots[i].$2, chosen[i])
    ];
    _crates = [
      for (int i = 0; i < chosen.length; i++) _Crate(cSpots[i].$1, cSpots[i].$2, chosen[i])
    ];
    _won = false;
    setState(() {});
  }

  bool _isWall(int r, int c) => r <= 0 || c <= 0 || r >= _n - 1 || c >= _n - 1;

  void _move(int dr, int dc) {
    if (_won) return;
    final nr = _pr + dr, nc = _pc + dc;
    if (_isWall(nr, nc)) return;
    final crate = _crates.cast<_Crate?>().firstWhere(
          (b) => b != null && b.r == nr && b.c == nc,
          orElse: () => null,
        );
    if (crate != null) {
      final cr = nr + dr, cc = nc + dc;
      if (_isWall(cr, cc) || _crates.any((b) => b.r == cr && b.c == cc)) return;
      crate.r = cr;
      crate.c = cc;
      final hitTarget = _targets.any((t) =>
          t.$1 == cr &&
          t.$2 == cc &&
          t.$3.word.toLowerCase() == crate.word.word.toLowerCase());
      if (hitTarget) {
        FeedbackService.instance.correct();
        widget.voice.speak(crate.word.word, slow: false);
      } else {
        FeedbackService.instance.innerTap();
      }
    } else {
      FeedbackService.instance.innerTap();
    }

    _pr = nr;
    _pc = nc;

    final doneCount = _matchedCount();
    if (doneCount == _targets.length) {
      _won = true;
      FeedbackService.instance.playTaunt('game_win.mp3');
      widget.onWin(_targets.length);
    }
    setState(() {});
  }

  int _matchedCount() {
    int c = 0;
    for (final t in _targets) {
      if (_crates.any((b) =>
          b.r == t.$1 &&
          b.c == t.$2 &&
          b.word.word.toLowerCase() == t.$3.word.toLowerCase())) {
        c++;
      }
    }
    return c;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF92400E),
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(8, 6, 12, 10),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF92400E), Color(0xFFB45309)],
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
                            '📦 词箱归位',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: _restart,
                            icon: const Icon(Icons.refresh_rounded,
                                color: Colors.white, size: 18),
                            label: const Text('重置',
                                style: TextStyle(color: Colors.white)),
                          ),
                        ],
                      ),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            const Expanded(
                              child: Text(
                                '直接点熊猫的上下左右方向或划屏，把英文木箱推到对应中文格！',
                                style: TextStyle(
                                    color: Colors.white, fontSize: 12),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.black38,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '归位 ${_matchedCount()} / ${_targets.length}',
                                style: const TextStyle(
                                  color: Color(0xFFFEF08A),
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onPanStart: (d) => _swipeStart = d.localPosition,
                    onPanEnd: (_) => _swipeStart = null,
                    onPanUpdate: (d) {
                      if (_swipeStart == null) return;
                      final delta = d.localPosition - _swipeStart!;
                      if (delta.distance < 32) return;
                      _swipeStart = null;
                      if (delta.dx.abs() > delta.dy.abs()) {
                        _move(0, delta.dx > 0 ? 1 : -1);
                      } else {
                        _move(delta.dy > 0 ? 1 : -1, 0);
                      }
                    },
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.asset(
                          'assets/images/games/warehouse_floor_bg.jpg',
                          fit: BoxFit.cover,
                        ),
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 420),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF5C3D22)
                                      .withValues(alpha: 0.36),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: const Color(0xFF92400E)
                                        .withValues(alpha: 0.7),
                                    width: 3,
                                  ),
                                ),
                                child: GridView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: _n,
                                    mainAxisSpacing: 4,
                                    crossAxisSpacing: 4,
                                  ),
                                  itemCount: _n * _n,
                                  itemBuilder: (_, idx) {
                                    final r = idx ~/ _n;
                                    final c = idx % _n;
                                    return _buildCell(r, c);
                                  },
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (_won)
              _buildGameResultOverlay(
                won: true,
                winTitle: '🏆 词箱全部归位！',
                winDesc: '本关 ${_targets.length} 个英文木箱全部精准归位，太厉害啦！',
                failTitle: '',
                failDesc: '',
                onRestart: _restart,
                onExit: () => Navigator.of(context).pop(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCell(int r, int c) {
    if (_isWall(r, c)) {
      return Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFD7C3AE), Color(0xFFB59E85), Color(0xFF8F775F)],
          ),
          border: Border.all(color: const Color(0xFF7C644C), width: 1.8),
        ),
      );
    }

    final tgt = _targets
        .cast<(int, int, StageWord)?>()
        .firstWhere((t) => t != null && t.$1 == r && t.$2 == c, orElse: () => null);
    final crate = _crates.cast<_Crate?>().firstWhere(
          (b) => b != null && b.r == r && b.c == c,
          orElse: () => null,
        );
    final isPlayer = _pr == r && _pc == c;
    final matched = tgt != null &&
        crate != null &&
        tgt.$3.word.toLowerCase() == crate.word.word.toLowerCase();

    return GestureDetector(
      onTap: () {
        final dr = r - _pr;
        final dc = c - _pc;
        if (dr == 0 && dc == 0) return;
        if (dr.abs() >= dc.abs()) {
          _move(dr > 0 ? 1 : -1, 0);
        } else {
          _move(0, dc > 0 ? 1 : -1);
        }
      },
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: tgt != null
              ? const Color(0xFFFEF3C7).withValues(alpha: 0.94)
              : const Color(0xFFFFFAF0).withValues(alpha: 0.56),
          border: tgt != null
              ? Border.all(color: const Color(0xFFB45309), width: 2)
              : null,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (tgt != null)
              Padding(
                padding: const EdgeInsets.all(2),
                child: Text(
                  tgt.$3.zh,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF78350F),
                  ),
                ),
              ),
            if (crate != null)
              Container(
                margin: const EdgeInsets.all(2),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(7),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: matched
                        ? const [Color(0xFF4ADE80), Color(0xFF15803D)]
                        : const [Color(0xFFF5B963), Color(0xFFD9822B), Color(0xFFB45D14)],
                  ),
                  border: Border.all(
                    color: matched
                        ? const Color(0xFF14532D)
                        : const Color(0xFF7C3B0A),
                    width: 2.4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.32),
                      blurRadius: 5,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Text(
                  crate.word.word,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                    color: matched ? Colors.white : const Color(0xFF3B1704),
                  ),
                ),
              ),
            if (isPlayer)
              Image.asset(
                'assets/images/games/char_catcher.png',
                fit: BoxFit.contain,
              ),
          ],
        ),
      ),
    );
  }
}

/// ============================================================================
/// 4) 🪂 天降接词（3D 蓝天白云公园 · 举篮熊猫 3 车道接词 · 3命制）
/// ============================================================================
class SkyCatcherGameScreen extends StatefulWidget {
  final List<StageWord> words;
  final VoiceService voice;
  final Future<void> Function(int reviewedCount) onWin;

  const SkyCatcherGameScreen({
    super.key,
    required this.words,
    required this.voice,
    required this.onWin,
  });

  @override
  State<SkyCatcherGameScreen> createState() => _SkyCatcherGameScreenState();
}

class _DropWord {
  final StageWord word;
  final int lane;
  double y; // 0.0 -> 1.0
  _DropWord(this.word, this.lane, this.y);
}

class _SkyCatcherGameScreenState extends State<SkyCatcherGameScreen> {
  final Random _rng = Random();
  late List<StageWord> _roundWords;
  int _lane = 1;
  int _score = 0;
  int _lives = 3;
  bool _ended = false;
  bool _won = false;
  List<_DropWord> _drops = [];
  Timer? _loop;
  String? _toast;

  int get _targetCount =>
      widget.words.length < 8 ? widget.words.length.clamp(3, 8) : 8;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  @override
  void dispose() {
    _loop?.cancel();
    FeedbackService.instance.stopTaunt();
    super.dispose();
  }

  void _restart() {
    _loop?.cancel();
    FeedbackService.instance.stopTaunt();
    final shuffled = List<StageWord>.from(widget.words)..shuffle(_rng);
    _roundWords = shuffled.take(_targetCount).toList();
    _lane = 1;
    _score = 0;
    _lives = 3;
    _ended = false;
    _won = false;
    _toast = null;
    _spawnWave();
    _loop = Timer.periodic(const Duration(milliseconds: 50), (_) => _tick());
  }

  void _spawnWave() {
    if (_score >= _roundWords.length) {
      _loop?.cancel();
      setState(() {
        _ended = true;
        _won = true;
      });
      FeedbackService.instance.playTaunt('game_win.mp3');
      widget.onWin(_roundWords.length);
      return;
    }
    final cur = _roundWords[_score];
    final dist = widget.words
        .where((w) => w.word.toLowerCase() != cur.word.toLowerCase())
        .toList()
      ..shuffle(_rng);
    final wave = [cur, ...dist.take(2)]..shuffle(_rng);
    _drops = [
      for (int i = 0; i < wave.length; i++) _DropWord(wave[i], i, 0.02 + i * 0.05),
    ];
    setState(() {});
  }

  void _tick() {
    if (_ended || !mounted) return;
    final cur = _roundWords[_score];
    bool resolved = false;
    for (final d in _drops) {
      d.y += 0.0085;
      if (d.y >= 0.78 && d.lane == _lane) {
        resolved = true;
        if (d.word.word.toLowerCase() == cur.word.toLowerCase()) {
          _score++;
          FeedbackService.instance.correct();
          widget.voice.speak(cur.word, slow: false);
          _toast = '✨ 接住 ${cur.word}！';
        } else {
          _lives--;
          FeedbackService.instance.wrong();
          if (_lives <= 0) {
            _loop?.cancel();
            setState(() {
              _ended = true;
              _won = false;
            });
            FeedbackService.instance.playTaunt('mole_fail.mp3');
            return;
          }
          _toast = '😜 接错单词啦！那是 ${d.word.word}';
          FeedbackService.instance.playTaunt('mole_taunt_3.mp3');
        }
        break;
      }
    }
    if (!resolved && _drops.every((d) => d.y > 0.94)) {
      _lives--;
      FeedbackService.instance.wrong();
      if (_lives <= 0) {
        _loop?.cancel();
        setState(() {
          _ended = true;
          _won = false;
        });
        FeedbackService.instance.playTaunt('mole_fail.mp3');
        return;
      }
      _toast = '😜 漏接啦！再接再厉';
      FeedbackService.instance.playTaunt('mole_taunt_2.mp3');
      resolved = true;
    }
    if (resolved) {
      _spawnWave();
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final cur = _score < _roundWords.length ? _roundWords[_score] : _roundWords.last;
    const laneXs = [0.18, 0.50, 0.82];

    return Scaffold(
      backgroundColor: const Color(0xFF0284C7),
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(8, 6, 14, 10),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF0284C7), Color(0xFF38BDF8)],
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
                            '🪂 天降接词',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${'❤️' * _lives}${'🖤' * (3 - _lives)}',
                            style: const TextStyle(fontSize: 16),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 9),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    '点击左 / 中 / 右车道移动熊猫接住正确英文！',
                                    style: TextStyle(
                                        color: Colors.white70, fontSize: 11),
                                  ),
                                  Text(
                                    cur.zh,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFFFEF08A),
                                      fontSize: 21,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.black38,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '接中 $_score / ${_roundWords.length}',
                                style: const TextStyle(
                                  color: Colors.white,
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
                Expanded(
                  child: LayoutBuilder(
                    builder: (ctx, box) {
                      final w = box.maxWidth;
                      final h = box.maxHeight;
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            'assets/images/games/sky_catcher_bg.jpg',
                            fit: BoxFit.cover,
                          ),
                          // 3-lane tap zones
                          Row(
                            children: [
                              for (int i = 0; i < 3; i++)
                                Expanded(
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () {
                                      FeedbackService.instance.innerTap();
                                      setState(() => _lane = i);
                                    },
                                  ),
                                ),
                            ],
                          ),
                          // Falling parachutes
                          for (final d in _drops)
                            Positioned(
                              left: (laneXs[d.lane] * w - 58).clamp(4.0, w - 120),
                              top: (d.y * h).clamp(0.0, h - 50),
                              child: IgnorePointer(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text('🪂',
                                        style: TextStyle(fontSize: 22)),
                                    Container(
                                      constraints: const BoxConstraints(
                                          minWidth: 86, maxWidth: 118),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(999),
                                        border: Border.all(
                                            color: const Color(0xFF0284C7),
                                            width: 2.2),
                                      ),
                                      child: Text(
                                        d.word.word,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 13.5,
                                          color: Color(0xFF0C4A6E),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          // 3D Panda Explorer Catcher
                          AnimatedPositioned(
                            duration: const Duration(milliseconds: 160),
                            curve: Curves.easeOutCubic,
                            left: (laneXs[_lane] * w - 46).clamp(0.0, w - 92),
                            bottom: 14,
                            child: IgnorePointer(
                              child: Image.asset(
                                'assets/images/games/char_catcher.png',
                                width: 92,
                                height: 92,
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                          if (_toast != null)
                            Positioned(
                              top: 12,
                              left: 20,
                              right: 20,
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEF08A),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                        color: const Color(0xFFD97706),
                                        width: 2),
                                  ),
                                  child: Text(
                                    _toast!,
                                    style: const TextStyle(
                                      color: Color(0xFF451A03),
                                      fontWeight: FontWeight.w900,
                                      fontSize: 12.5,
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
              ],
            ),
            if (_ended)
              _buildGameResultOverlay(
                won: _won,
                winTitle: '🏆 天降接词全接住啦！',
                winDesc: '全部 ${_roundWords.length} 个词精准收入竹篮！',
                failTitle: '🪂 失误满 3 次，挑战失败！',
                failDesc: '这批复习词还没反应过来，重新挑战！',
                onRestart: _restart,
                onExit: () => Navigator.of(context).pop(),
              ),
          ],
        ),
      ),
    );
  }
}

/// ============================================================================
/// 5) 🃏 中英配对消消乐（全新 3D 阳光桌布 + 立体浮雕词牌 UI）
/// ============================================================================
class WordMatch3DScreen extends StatefulWidget {
  final List<StageWord> words;
  final VoiceService voice;
  final Future<void> Function(int reviewedCount) onWin;

  const WordMatch3DScreen({
    super.key,
    required this.words,
    required this.voice,
    required this.onWin,
  });

  @override
  State<WordMatch3DScreen> createState() => _WordMatch3DScreenState();
}

class _WordMatch3DScreenState extends State<WordMatch3DScreen> {
  final Random _rng = Random();
  List<StageWord> _leftEn = [];
  List<StageWord> _rightZh = [];
  String? _selEn;
  String? _wrongZh;
  final Set<String> _matched = {};
  int _combo = 0;

  @override
  void initState() {
    super.initState();
    _loadRound();
  }

  void _loadRound() {
    final pool = List<StageWord>.from(widget.words)..shuffle(_rng);
    final batch = pool.take(min(6, pool.length)).toList();
    setState(() {
      _leftEn = List<StageWord>.from(batch)..shuffle(_rng);
      _rightZh = List<StageWord>.from(batch)..shuffle(_rng);
      _selEn = null;
      _wrongZh = null;
      _matched.clear();
      _combo = 0;
    });
  }

  void _tapEn(StageWord w) {
    final k = w.word.toLowerCase();
    if (_matched.contains(k)) return;
    FeedbackService.instance.innerTap();
    widget.voice.speak(w.word, slow: false);
    setState(() {
      _selEn = k;
      _wrongZh = null;
    });
  }

  void _tapZh(StageWord w) {
    final k = w.word.toLowerCase();
    if (_matched.contains(k) || _selEn == null) return;
    if (_selEn == k) {
      FeedbackService.instance.correct();
      widget.voice.speak(w.word, slow: false);
      setState(() {
        _matched.add(k);
        _selEn = null;
        _wrongZh = null;
        _combo++;
      });
      if (_matched.length == _leftEn.length) {
        FeedbackService.instance.playTaunt('game_win.mp3');
        widget.onWin(_leftEn.length);
      }
    } else {
      FeedbackService.instance.wrong();
      setState(() {
        _wrongZh = k;
        _combo = 0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final done = _leftEn.isNotEmpty && _matched.length == _leftEn.length;
    return Scaffold(
      backgroundColor: const Color(0xFF065F46),
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(8, 6, 14, 10),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF065F46), Color(0xFF047857)],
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
                            '🃏 中英配对消消乐',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.black26,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '连击 $_combo 🔥',
                              style: const TextStyle(
                                color: Color(0xFFFEF08A),
                                fontWeight: FontWeight.w900,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '已消除 ${_matched.length} / ${_leftEn.length} 组 · 左点英文听读音，右点中文配对',
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 12.5),
                              ),
                            ),
                            TextButton(
                              onPressed: _loadRound,
                              child: const Text(
                                '换一组',
                                style: TextStyle(
                                  color: Color(0xFFFEF08A),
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
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        'assets/images/games/match_garden_bg.jpg',
                        fit: BoxFit.cover,
                      ),
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      children: _leftEn.map((w) {
                                        final k = w.word.toLowerCase();
                                        return _tile3D(
                                          text: '🔊 ${w.word}',
                                          selected: _selEn == k,
                                          matched: _matched.contains(k),
                                          wrong: false,
                                          onTap: () => _tapEn(w),
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      children: _rightZh.map((w) {
                                        final k = w.word.toLowerCase();
                                        return _tile3D(
                                          text: w.zh,
                                          selected: false,
                                          matched: _matched.contains(k),
                                          wrong: _wrongZh == k,
                                          onTap: () => _tapZh(w),
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (done)
              _buildGameResultOverlay(
                won: true,
                winTitle: '🎉 消消乐全部通关！',
                winDesc: '本组 ${_leftEn.length} 个已学词全部配对成功！',
                failTitle: '',
                failDesc: '',
                onRestart: _loadRound,
                onExit: () => Navigator.of(context).pop(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _tile3D({
    required String text,
    required bool selected,
    required bool matched,
    required bool wrong,
    required VoidCallback onTap,
  }) {
    final bg = matched
        ? const Color(0xFFDCFCE7)
        : (wrong
            ? const Color(0xFFFEE2E2)
            : (selected ? const Color(0xFFE0F2FE) : Colors.white));
    final border = matched
        ? const Color(0xFF22C55E)
        : (wrong
            ? const Color(0xFFEF4444)
            : (selected ? const Color(0xFF0284C7) : const Color(0xFFCBD5E1)));

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Opacity(
        opacity: matched ? 0.3 : 1.0,
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          elevation: matched ? 0 : 4,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: matched ? null : onTap,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 15),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border(
                  top: BorderSide(color: border, width: 2),
                  left: BorderSide(color: border, width: 2),
                  right: BorderSide(color: border, width: 2),
                  bottom: BorderSide(color: border, width: 5),
                ),
              ),
              child: Text(
                text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w900,
                  color: selected
                      ? const Color(0xFF0369A1)
                      : const Color(0xFF0F172A),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Widget _buildGameResultOverlay({
  required bool won,
  required String winTitle,
  required String winDesc,
  required String failTitle,
  required String failDesc,
  required VoidCallback onRestart,
  required VoidCallback onExit,
}) {
  return Positioned.fill(
    child: Container(
      color: Colors.black.withValues(alpha: 0.78),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 330),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: won ? const Color(0xFF22C55E) : const Color(0xFFEF4444),
            width: 2,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(won ? '🏆' : '😜', style: const TextStyle(fontSize: 48)),
            const SizedBox(height: 8),
            Text(
              won ? winTitle : failTitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 19.5,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              won ? winDesc : failDesc,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 13.5,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF22C55E),
                ),
                onPressed: onRestart,
                child: Text(
                  won ? '🔄 再玩一局' : '🔄 立即重新挑战',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: onExit,
              child: const Text(
                '返回游戏大厅',
                style: TextStyle(color: Colors.white60),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
