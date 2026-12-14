import 'dart:math';
import 'package:flutter/material.dart';

/// V4.4 Soft Vector Patterned Background matching the user's selected aesthetic:
/// - 'english_doodle' (default): ① 英语趣味暗纹（气泡·星星·字母）
/// - 'soft_hills': ② 柔和山丘波浪纹理
/// - 'geo_dots': ③ 极简几何波点格纹
/// - 'warm_grid': ④ 手账笔记本淡格纹
/// - 'aurora_glow': ⑤ 柔光极光云团
/// - 'none': 纯净无图案
class PatternedBackground extends StatelessWidget {
  final String patternId;
  final Widget child;

  const PatternedBackground({
    super.key,
    required this.patternId,
    required this.child,
  });

  static const List<({String id, String label})> options = [
    (id: 'english_doodle', label: '✨ 英语趣味暗纹'),
    (id: 'soft_hills', label: '🌊 柔和山丘波浪'),
    (id: 'geo_dots', label: '🔷 极简几何波点'),
    (id: 'warm_grid', label: '📓 手账淡格纹'),
    (id: 'aurora_glow', label: '🌌 极光柔光云'),
    (id: 'none', label: '⬜ 纯净无图案'),
  ];

  @override
  Widget build(BuildContext context) {
    if (patternId == 'none') return child;
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _PatternPainter(
                patternId: patternId,
                accent: cs.primary,
                secondary: cs.tertiary,
                isDark: isDark,
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _PatternPainter extends CustomPainter {
  final String patternId;
  final Color accent;
  final Color secondary;
  final bool isDark;

  _PatternPainter({
    required this.patternId,
    required this.accent,
    required this.secondary,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final op = isDark ? 0.11 : 0.095;
    final strokePaint = Paint()
      ..color = accent.withValues(alpha: op)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final fillPaint = Paint()
      ..color = accent.withValues(alpha: op)
      ..style = PaintingStyle.fill;

    if (patternId == 'english_doodle') {
      // Soft top-right radial glow
      final glowRect = Rect.fromCircle(
        center: Offset(size.width * 0.88, size.height * 0.08),
        radius: size.width * 0.6,
      );
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = RadialGradient(
            colors: [
              accent.withValues(alpha: isDark ? 0.16 : 0.12),
              accent.withValues(alpha: 0.0),
            ],
          ).createShader(glowRect),
      );

      // Tiled speech bubbles, 4-point sparkles, circles, and subtle "A" / "Hi" badges
      const step = 132.0;
      for (double y = 16; y < size.height + step; y += step) {
        for (double x = 14; x < size.width + step; x += step) {
          // Speech bubble outline
          final bubble = RRect.fromRectAndRadius(
            Rect.fromLTWH(x + 58, y + 10, 38, 24),
            const Radius.circular(12),
          );
          canvas.drawRRect(bubble, strokePaint);

          // 4-point sparkle star
          _drawStar4(canvas, Offset(x + 42, y + 66), 9.5, fillPaint);

          // Small hollow circle
          canvas.drawCircle(Offset(x + 18, y + 98), 7, strokePaint);

          // Subtle "A" and "Hi!" letters
          _drawGlyph(canvas, 'A', Offset(x + 8, y + 8), 22, accent.withValues(alpha: op * 1.15));
          _drawGlyph(canvas, 'Hi!', Offset(x + 74, y + 84), 17, accent.withValues(alpha: op * 1.05));
        }
      }
    } else if (patternId == 'soft_hills') {
      final sky = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            accent.withValues(alpha: isDark ? 0.14 : 0.10),
            accent.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.55],
        ).createShader(Offset.zero & size);
      canvas.drawRect(Offset.zero & size, sky);

      canvas.drawCircle(
        Offset(size.width * 0.85, size.height * 0.14),
        64,
        Paint()..color = accent.withValues(alpha: op * 0.75),
      );

      final hill1 = Path()
        ..moveTo(0, size.height * 0.74)
        ..quadraticBezierTo(
          size.width * 0.28,
          size.height * 0.65,
          size.width * 0.55,
          size.height * 0.73,
        )
        ..quadraticBezierTo(
          size.width * 0.82,
          size.height * 0.80,
          size.width,
          size.height * 0.70,
        )
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(hill1, Paint()..color = accent.withValues(alpha: op * 0.7));

      final hill2 = Path()
        ..moveTo(0, size.height * 0.84)
        ..quadraticBezierTo(
          size.width * 0.35,
          size.height * 0.76,
          size.width * 0.68,
          size.height * 0.86,
        )
        ..quadraticBezierTo(
          size.width * 0.88,
          size.height * 0.90,
          size.width,
          size.height * 0.82,
        )
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(hill2, Paint()..color = accent.withValues(alpha: op * 1.1));
    } else if (patternId == 'geo_dots') {
      const gap = 28.0;
      final dotPaint = Paint()..color = accent.withValues(alpha: op * 1.25);
      for (double y = 10; y < size.height + gap; y += gap) {
        final shift = ((y / gap).round().isOdd) ? gap * 0.5 : 0.0;
        for (double x = -gap; x < size.width + gap; x += gap) {
          canvas.drawCircle(Offset(x + shift, y), 2.1, dotPaint);
        }
      }
    } else if (patternId == 'warm_grid') {
      const gap = 30.0;
      final gridPaint = Paint()
        ..color = accent.withValues(alpha: op * 0.95)
        ..strokeWidth = 1.0;
      for (double x = 0; x < size.width; x += gap) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
      }
      for (double y = 0; y < size.height; y += gap) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
      }
    } else if (patternId == 'aurora_glow') {
      final r1 = Rect.fromCircle(
        center: Offset(size.width * 0.14, size.height * 0.14),
        radius: max(size.width, size.height) * 0.45,
      );
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = RadialGradient(
            colors: [
              accent.withValues(alpha: isDark ? 0.22 : 0.16),
              accent.withValues(alpha: 0.0),
            ],
          ).createShader(r1),
      );
      final r2 = Rect.fromCircle(
        center: Offset(size.width * 0.88, size.height * 0.84),
        radius: max(size.width, size.height) * 0.48,
      );
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = RadialGradient(
            colors: [
              secondary.withValues(alpha: isDark ? 0.18 : 0.14),
              secondary.withValues(alpha: 0.0),
            ],
          ).createShader(r2),
      );
    }
  }

  void _drawStar4(Canvas canvas, Offset c, double r, Paint paint) {
    final inner = r * 0.32;
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..lineTo(c.dx + inner, c.dy - inner)
      ..lineTo(c.dx + r, c.dy)
      ..lineTo(c.dx + inner, c.dy + inner)
      ..lineTo(c.dx, c.dy + r)
      ..lineTo(c.dx - inner, c.dy + inner)
      ..lineTo(c.dx - r, c.dy)
      ..lineTo(c.dx - inner, c.dy - inner)
      ..close();
    canvas.drawPath(path, paint);
  }

  void _drawGlyph(Canvas canvas, String text, Offset offset, double size, Color color) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w900,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _PatternPainter oldDelegate) {
    return oldDelegate.patternId != patternId ||
        oldDelegate.accent != accent ||
        oldDelegate.isDark != isDark;
  }
}
