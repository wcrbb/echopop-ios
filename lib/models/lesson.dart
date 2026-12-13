class ChunkItem {
  final String en;
  final String zh;
  final String tip;
  final String exampleEn;
  final String exampleZh;

  const ChunkItem({
    required this.en,
    required this.zh,
    required this.tip,
    required this.exampleEn,
    required this.exampleZh,
  });

  factory ChunkItem.fromJson(Map<String, dynamic> json) {
    return ChunkItem(
      en: json['en'] as String? ?? '',
      zh: json['zh'] as String? ?? '',
      tip: json['tip'] as String? ?? '',
      exampleEn: json['exampleEn'] as String? ?? '',
      exampleZh: json['exampleZh'] as String? ?? '',
    );
  }
}

class Lesson {
  final int day;
  final int week;
  final String weekTitle;
  final String title;
  final String subtitle;
  final String level;
  final bool isReviewDay;
  final String scenarioTitle;
  final String scenarioRole;
  final String scenarioPrompt;
  final String goalZh;
  final String goalEn;
  final String openingLineEn;
  final String openingLineZh;
  final List<ChunkItem> chunks;

  const Lesson({
    required this.day,
    required this.week,
    required this.weekTitle,
    required this.title,
    required this.subtitle,
    required this.level,
    required this.isReviewDay,
    required this.scenarioTitle,
    required this.scenarioRole,
    required this.scenarioPrompt,
    required this.goalZh,
    required this.goalEn,
    required this.openingLineEn,
    required this.openingLineZh,
    required this.chunks,
  });

  factory Lesson.fromJson(Map<String, dynamic> json) {
    final rawChunks = (json['chunks'] as List<dynamic>? ?? []);
    return Lesson(
      day: json['day'] as int,
      week: json['week'] as int,
      weekTitle: json['weekTitle'] as String? ?? '',
      title: json['title'] as String? ?? '',
      subtitle: json['subtitle'] as String? ?? '',
      level: json['level'] as String? ?? 'A0',
      isReviewDay: json['isReviewDay'] as bool? ?? false,
      scenarioTitle: json['scenarioTitle'] as String? ?? '',
      scenarioRole: json['scenarioRole'] as String? ?? '',
      scenarioPrompt: json['scenarioPrompt'] as String? ?? '',
      goalZh: json['goalZh'] as String? ?? '',
      goalEn: json['goalEn'] as String? ?? '',
      openingLineEn: json['openingLineEn'] as String? ?? '',
      openingLineZh: json['openingLineZh'] as String? ?? '',
      chunks: rawChunks
          .map((e) => ChunkItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
