/// Spaced-Repetition (SRS) Memory Curve Entry for a learned word.
/// Levels 0 -> 5 map to review intervals: [0d (due now), 1d, 3d, 7d, 15d, 30d (mastered)].
class MemoryWordCard {
  static const List<int> intervalDaysByLevel = [0, 1, 3, 7, 15, 30];

  final String word;
  final String zh;
  final String phonetic;
  final int lessonDay;
  final int level; // 0..5
  final int nextReviewMs;
  final int lastReviewedMs;
  final int reviewCount;
  final int lapses;

  const MemoryWordCard({
    required this.word,
    required this.zh,
    this.phonetic = '',
    this.lessonDay = 1,
    this.level = 1,
    required this.nextReviewMs,
    required this.lastReviewedMs,
    this.reviewCount = 0,
    this.lapses = 0,
  });

  bool get isDue => DateTime.now().millisecondsSinceEpoch >= nextReviewMs;
  bool get isMastered => level >= 5;

  String get levelBadgeZh {
    switch (level) {
      case 0:
        return '🔴 急需唤醒';
      case 1:
        return '🟠 初步记住';
      case 2:
        return '🟡 3天巩固';
      case 3:
        return '🟢 7天稳定';
      case 4:
        return '🔵 15天牢记';
      default:
        return '🏆 已掌握';
    }
  }

  MemoryWordCard copyWith({
    String? zh,
    String? phonetic,
    int? lessonDay,
    int? level,
    int? nextReviewMs,
    int? lastReviewedMs,
    int? reviewCount,
    int? lapses,
  }) {
    return MemoryWordCard(
      word: word,
      zh: zh ?? this.zh,
      phonetic: phonetic ?? this.phonetic,
      lessonDay: lessonDay ?? this.lessonDay,
      level: level ?? this.level,
      nextReviewMs: nextReviewMs ?? this.nextReviewMs,
      lastReviewedMs: lastReviewedMs ?? this.lastReviewedMs,
      reviewCount: reviewCount ?? this.reviewCount,
      lapses: lapses ?? this.lapses,
    );
  }

  Map<String, dynamic> toJson() => {
        'word': word,
        'zh': zh,
        'phonetic': phonetic,
        'lessonDay': lessonDay,
        'level': level,
        'nextReviewMs': nextReviewMs,
        'lastReviewedMs': lastReviewedMs,
        'reviewCount': reviewCount,
        'lapses': lapses,
      };

  factory MemoryWordCard.fromJson(Map<String, dynamic> json) => MemoryWordCard(
        word: json['word'] as String? ?? '',
        zh: json['zh'] as String? ?? '',
        phonetic: json['phonetic'] as String? ?? '',
        lessonDay: (json['lessonDay'] as num?)?.toInt() ?? 1,
        level: (json['level'] as num?)?.toInt() ?? 1,
        nextReviewMs: (json['nextReviewMs'] as num?)?.toInt() ?? 0,
        lastReviewedMs: (json['lastReviewedMs'] as num?)?.toInt() ?? 0,
        reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
        lapses: (json['lapses'] as num?)?.toInt() ?? 0,
      );
}
