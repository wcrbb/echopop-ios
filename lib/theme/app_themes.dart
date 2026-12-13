import 'package:flutter/material.dart';

class AppThemeSpec {
  final String id;
  final String name;
  final Color seedColor;
  final Brightness brightness;
  final Color dotColor;

  const AppThemeSpec({
    required this.id,
    required this.name,
    required this.seedColor,
    required this.brightness,
    required this.dotColor,
  });

  ThemeData toThemeData() {
    final cs = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      scaffoldBackgroundColor:
          brightness == Brightness.dark ? const Color(0xFF0F172A) : cs.surface,
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}

class AppThemes {
  static const List<AppThemeSpec> all = [
    AppThemeSpec(
      id: 'duo',
      name: '活力多邻绿',
      seedColor: Color(0xFF58CC02),
      brightness: Brightness.light,
      dotColor: Color(0xFF58CC02),
    ),
    AppThemeSpec(
      id: 'ocean',
      name: '海盐冰蓝',
      seedColor: Color(0xFF0284C7),
      brightness: Brightness.light,
      dotColor: Color(0xFF0284C7),
    ),
    AppThemeSpec(
      id: 'teal',
      name: '清新青柠',
      seedColor: Color(0xFF0D9488),
      brightness: Brightness.light,
      dotColor: Color(0xFF0D9488),
    ),
    AppThemeSpec(
      id: 'midnight',
      name: '静谧暗黑',
      seedColor: Color(0xFF38BDF8),
      brightness: Brightness.dark,
      dotColor: Color(0xFF38BDF8),
    ),
    AppThemeSpec(
      id: 'lavender',
      name: '薰衣草紫',
      seedColor: Color(0xFF7C3AED),
      brightness: Brightness.light,
      dotColor: Color(0xFF7C3AED),
    ),
    AppThemeSpec(
      id: 'berry',
      name: '樱花莓果',
      seedColor: Color(0xFFE11D48),
      brightness: Brightness.light,
      dotColor: Color(0xFFE11D48),
    ),
  ];

  static AppThemeSpec byId(String id) {
    return all.firstWhere((t) => t.id == id, orElse: () => all.first);
  }

  static AppThemeSpec nextAfter(String id) {
    final idx = all.indexWhere((t) => t.id == id);
    if (idx == -1) return all.first;
    return all[(idx + 1) % all.length];
  }
}
