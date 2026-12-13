class StageWord {
  final String word;
  final String phonetic;
  final String zh;
  final List<String> distractors;

  const StageWord({
    required this.word,
    required this.phonetic,
    required this.zh,
    this.distractors = const [],
  });

  Map<String, dynamic> toJson() => {
        'word': word,
        'phonetic': phonetic,
        'zh': zh,
        'distractors': distractors,
      };

  factory StageWord.fromJson(Map<String, dynamic> json) {
    return StageWord(
      word: json['word'] as String? ?? '',
      phonetic: json['phonetic'] as String? ?? '',
      zh: json['zh'] as String? ?? '',
      distractors: (json['distractors'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class StageSentence {
  final String en;
  final String zh;
  final String tip;
  final String swapEn;
  final String swapZh;
  final List<String> highlightWords;
  final List<String> distractorWords;

  const StageSentence({
    required this.en,
    required this.zh,
    this.tip = '',
    this.swapEn = '',
    this.swapZh = '',
    this.highlightWords = const [],
    this.distractorWords = const [],
  });

  Map<String, dynamic> toJson() => {
        'en': en,
        'zh': zh,
        'tip': tip,
        'swapEn': swapEn,
        'swapZh': swapZh,
        'highlightWords': highlightWords,
        'distractorWords': distractorWords,
      };

  factory StageSentence.fromJson(Map<String, dynamic> json) {
    return StageSentence(
      en: json['en'] as String? ?? '',
      zh: json['zh'] as String? ?? '',
      tip: json['tip'] as String? ?? '',
      swapEn: json['swapEn'] as String? ?? '',
      swapZh: json['swapZh'] as String? ?? '',
      highlightWords: (json['highlightWords'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      distractorWords: (json['distractorWords'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class LessonStage {
  final int stageIndex;
  final String title;
  final List<StageWord> words;
  final List<StageSentence> sentences;
  final bool completed;

  const LessonStage({
    required this.stageIndex,
    required this.title,
    required this.words,
    required this.sentences,
    this.completed = false,
  });

  LessonStage copyWith({bool? completed}) => LessonStage(
        stageIndex: stageIndex,
        title: title,
        words: words,
        sentences: sentences,
        completed: completed ?? this.completed,
      );

  Map<String, dynamic> toJson() => {
        'stageIndex': stageIndex,
        'title': title,
        'words': words.map((e) => e.toJson()).toList(),
        'sentences': sentences.map((e) => e.toJson()).toList(),
        'completed': completed,
      };

  factory LessonStage.fromJson(Map<String, dynamic> json) {
    return LessonStage(
      stageIndex: json['stageIndex'] as int? ?? 1,
      title: json['title'] as String? ?? '核心精编',
      words: (json['words'] as List<dynamic>? ?? [])
          .map((e) => StageWord.fromJson(e as Map<String, dynamic>))
          .toList(),
      sentences: (json['sentences'] as List<dynamic>? ?? [])
          .map((e) => StageSentence.fromJson(e as Map<String, dynamic>))
          .toList(),
      completed: json['completed'] as bool? ?? false,
    );
  }
}

class MistakeItem {
  final String id;
  final int lessonDay;
  final String type; // 'word' | 'build' | 'speak'
  final String promptZh;
  final String targetEn;
  final List<String> options;
  final int consecutiveCorrect;
  final int wrongCount;
  final String lastWrongDate; // YYYY-MM-DD
  final DateTime createdAt;

  const MistakeItem({
    required this.id,
    required this.lessonDay,
    required this.type,
    required this.promptZh,
    required this.targetEn,
    this.options = const [],
    this.consecutiveCorrect = 0,
    this.wrongCount = 1,
    this.lastWrongDate = '',
    required this.createdAt,
  });

  bool get isMastered => consecutiveCorrect >= 2;

  bool get isToday {
    final now = DateTime.now();
    final today =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    return lastWrongDate == today;
  }

  MistakeItem copyWith({
    int? consecutiveCorrect,
    int? wrongCount,
    String? lastWrongDate,
  }) =>
      MistakeItem(
        id: id,
        lessonDay: lessonDay,
        type: type,
        promptZh: promptZh,
        targetEn: targetEn,
        options: options,
        consecutiveCorrect: consecutiveCorrect ?? this.consecutiveCorrect,
        wrongCount: wrongCount ?? this.wrongCount,
        lastWrongDate: lastWrongDate ?? this.lastWrongDate,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'lessonDay': lessonDay,
        'type': type,
        'promptZh': promptZh,
        'targetEn': targetEn,
        'options': options,
        'consecutiveCorrect': consecutiveCorrect,
        'wrongCount': wrongCount,
        'lastWrongDate': lastWrongDate,
        'createdAt': createdAt.toIso8601String(),
      };

  factory MistakeItem.fromJson(Map<String, dynamic> json) {
    final created =
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now();
    final fallbackDate =
        '${created.year}-${created.month.toString().padLeft(2, '0')}-${created.day.toString().padLeft(2, '0')}';
    return MistakeItem(
      id: json['id'] as String,
      lessonDay: json['lessonDay'] as int? ?? 1,
      type: json['type'] as String? ?? 'build',
      promptZh: json['promptZh'] as String? ?? '',
      targetEn: json['targetEn'] as String? ?? '',
      options: (json['options'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      consecutiveCorrect: json['consecutiveCorrect'] as int? ?? 0,
      wrongCount: json['wrongCount'] as int? ?? 1,
      lastWrongDate:
          (json['lastWrongDate'] as String?)?.isNotEmpty == true
              ? json['lastWrongDate'] as String
              : fallbackDate,
      createdAt: created,
    );
  }
}
