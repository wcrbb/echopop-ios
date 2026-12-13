class PhraseCard {
  final String id;
  final String enText;
  final String zhText;
  final String tag;
  final String note;
  final int intervalDays;
  final double easeFactor;
  final int repetitions;
  final DateTime nextReviewAt;
  final DateTime createdAt;

  const PhraseCard({
    required this.id,
    required this.enText,
    required this.zhText,
    required this.tag,
    this.note = '',
    this.intervalDays = 0,
    this.easeFactor = 2.5,
    this.repetitions = 0,
    required this.nextReviewAt,
    required this.createdAt,
  });

  bool get isDue => !DateTime.now().isBefore(nextReviewAt);

  /// Simplified SM-2 spaced repetition algorithm
  /// quality: 1 = Forgot, 3 = Hard/Fuzzy, 5 = Easy/Fluent
  PhraseCard review(int quality) {
    int nextReps = repetitions;
    int nextInterval = intervalDays;
    double nextEase = easeFactor;

    if (quality < 3) {
      nextReps = 0;
      nextInterval = 1;
    } else {
      if (nextReps == 0) {
        nextInterval = 1;
      } else if (nextReps == 1) {
        nextInterval = 3;
      } else {
        nextInterval = (intervalDays * nextEase).round().clamp(1, 180);
      }
      nextReps += 1;
    }

    nextEase = (nextEase + (0.1 - (5 - quality) * (0.08 + (5 - quality) * 0.02)))
        .clamp(1.3, 3.0);

    return PhraseCard(
      id: id,
      enText: enText,
      zhText: zhText,
      tag: tag,
      note: note,
      intervalDays: nextInterval,
      easeFactor: nextEase,
      repetitions: nextReps,
      nextReviewAt: DateTime.now().add(Duration(days: nextInterval)),
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'enText': enText,
        'zhText': zhText,
        'tag': tag,
        'note': note,
        'intervalDays': intervalDays,
        'easeFactor': easeFactor,
        'repetitions': repetitions,
        'nextReviewAt': nextReviewAt.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory PhraseCard.fromJson(Map<String, dynamic> json) {
    return PhraseCard(
      id: json['id'] as String,
      enText: json['enText'] as String? ?? '',
      zhText: json['zhText'] as String? ?? '',
      tag: json['tag'] as String? ?? '日常表达',
      note: json['note'] as String? ?? '',
      intervalDays: json['intervalDays'] as int? ?? 0,
      easeFactor: (json['easeFactor'] as num?)?.toDouble() ?? 2.5,
      repetitions: json['repetitions'] as int? ?? 0,
      nextReviewAt: DateTime.tryParse(json['nextReviewAt'] as String? ?? '') ??
          DateTime.now(),
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
