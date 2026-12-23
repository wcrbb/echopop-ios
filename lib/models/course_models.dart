import 'stage_models.dart';

class KokoroVoiceOption {
  final int sid;
  final String code;
  final String labelZh;
  final String styleZh;

  const KokoroVoiceOption({
    required this.sid,
    required this.code,
    required this.labelZh,
    required this.styleZh,
  });

  static const List<KokoroVoiceOption> all = [
    KokoroVoiceOption(sid: 2, code: 'af_nicole', labelZh: 'Nicole · 轻柔女声', styleZh: '美音 · 轻声细语超温柔'),
    KokoroVoiceOption(sid: 1, code: 'af_bella', labelZh: 'Bella · 甜美女声', styleZh: '美音 · 温暖亲切'),
    KokoroVoiceOption(sid: 0, code: 'af', labelZh: 'AF · 自然女声', styleZh: '美音 · 标准柔和'),
    KokoroVoiceOption(sid: 3, code: 'af_sarah', labelZh: 'Sarah · 干练女声', styleZh: '美音 · 清晰明快'),
    KokoroVoiceOption(sid: 4, code: 'af_sky', labelZh: 'Sky · 清脆女声', styleZh: '美音 · 轻盈活泼'),
    KokoroVoiceOption(sid: 5, code: 'am_adam', labelZh: 'Adam · 阳光男声', styleZh: '美音 · 自然日常'),
    KokoroVoiceOption(sid: 6, code: 'am_michael', labelZh: 'Michael · 沉稳男声', styleZh: '美音 · 低沉磁性'),
    KokoroVoiceOption(sid: 7, code: 'bf_emma', labelZh: 'Emma · 温柔英音女', styleZh: '英音 · 优雅舒缓'),
    KokoroVoiceOption(sid: 8, code: 'bf_isabella', labelZh: 'Isabella · 知性英音女', styleZh: '英音 · 柔和耐听'),
    KokoroVoiceOption(sid: 9, code: 'bm_george', labelZh: 'George · 绅士英音男', styleZh: '英音 · 温和礼貌'),
    KokoroVoiceOption(sid: 10, code: 'bm_lewis', labelZh: 'Lewis · 清朗英音男', styleZh: '英音 · 斯文清晰'),
  ];
}

class AiTutorProfile {
  final String id;
  final String name;
  final String roleZh;
  final String badgeZh;
  final String assetPath;
  final String gender; // 'female' | 'male' | 'child_female' | 'child_male'
  final int kokoroSid; // Speaker ID in Kokoro-82M 11-speaker pack (0..10)
  final double voiceFormantRatio; // 1.0 = adult studio, ~1.12 = natural youthful child voice
  final double pitch;
  final double rateMultiplier;
  final String greetingEn;
  final String greetingZh;

  const AiTutorProfile({
    required this.id,
    required this.name,
    required this.roleZh,
    required this.badgeZh,
    required this.assetPath,
    required this.gender,
    required this.kokoroSid,
    this.voiceFormantRatio = 1.0,
    required this.pitch,
    required this.rateMultiplier,
    required this.greetingEn,
    required this.greetingZh,
  });

  bool get prefersMaleVoice => gender == 'male' || gender == 'child_male';

  static const List<AiTutorProfile> all = [
    AiTutorProfile(
      id: 'emma',
      name: 'Emma',
      roleZh: '温柔美音女外教',
      badgeZh: '零基础耐心慢速',
      assetPath: 'assets/images/tutors/tutor_emma.jpg',
      gender: 'female',
      kokoroSid: 2, // af_nicole (gentle warm American female)
      pitch: 1.05,
      rateMultiplier: 0.94,
      greetingEn: "Hi there! Let's take it step by step today.",
      greetingZh: '嗨！今天咱们一步一步轻松开口。',
    ),
    AiTutorProfile(
      id: 'jake',
      name: 'Jake',
      roleZh: '阳光美式男语伴',
      badgeZh: '地道日常口语',
      assetPath: 'assets/images/tutors/tutor_jake.jpg',
      gender: 'male',
      kokoroSid: 5, // am_adam (sunny natural American male)
      pitch: 0.86,
      rateMultiplier: 1.0,
      greetingEn: "Hey friend! Ready for some real everyday English?",
      greetingZh: '嘿朋友！准备好练点地道日常英语了吗？',
    ),
    AiTutorProfile(
      id: 'sophia',
      name: 'Sophia',
      roleZh: '干练职场女导师',
      badgeZh: '商务沟通清晰干练',
      assetPath: 'assets/images/tutors/tutor_sophia.jpg',
      gender: 'female',
      kokoroSid: 3, // af_sarah (confident articulate female mentor)
      pitch: 0.97,
      rateMultiplier: 0.98,
      greetingEn: "Welcome! Let's make your English clear and confident.",
      greetingZh: '欢迎！让我们把你的表达练得清晰又自信。',
    ),
    AiTutorProfile(
      id: 'oliver',
      name: 'Oliver',
      roleZh: '沉稳绅士男外教',
      badgeZh: '生活出行字正腔圆',
      assetPath: 'assets/images/tutors/tutor_oliver.jpg',
      gender: 'male',
      kokoroSid: 6, // am_michael (rich calm gentleman male)
      pitch: 0.80,
      rateMultiplier: 0.95,
      greetingEn: "Good to see you! Shall we begin today's practice?",
      greetingZh: '很高兴见到你！我们开始今天的练习吧？',
    ),
    AiTutorProfile(
      id: 'lily',
      name: 'Lily',
      roleZh: '活泼小女孩语伴',
      badgeZh: '童趣简单零压力',
      assetPath: 'assets/images/tutors/tutor_lily.jpg',
      gender: 'child_female',
      kokoroSid: 4, // af_sky + child formant shift
      voiceFormantRatio: 1.13,
      pitch: 1.28,
      rateMultiplier: 0.95,
      greetingEn: "Yay! Let's play and speak English together!",
      greetingZh: '耶！咱们一起边玩边说英语吧！',
    ),
    AiTutorProfile(
      id: 'leo',
      name: 'Leo',
      roleZh: '元气小男孩语伴',
      badgeZh: '活力短句快互动',
      assetPath: 'assets/images/tutors/tutor_leo.jpg',
      gender: 'child_male',
      kokoroSid: 10, // bm_lewis + youthful boy formant shift
      voiceFormantRatio: 1.12,
      pitch: 1.18,
      rateMultiplier: 0.97,
      greetingEn: "Awesome! Let's see how many times you speak today!",
      greetingZh: '太酷啦！看看今天你能开口说多少次！',
    ),
  ];

  static AiTutorProfile byId(String id) {
    return all.firstWhere((t) => t.id == id, orElse: () => all.first);
  }
}

class PatternItem {
  final String patternEn;
  final String patternZh;
  final String exampleEn;
  final String exampleZh;
  final String tip;

  const PatternItem({
    required this.patternEn,
    required this.patternZh,
    required this.exampleEn,
    required this.exampleZh,
    this.tip = '',
  });

  Map<String, dynamic> toJson() => {
        'patternEn': patternEn,
        'patternZh': patternZh,
        'exampleEn': exampleEn,
        'exampleZh': exampleZh,
        'tip': tip,
      };

  factory PatternItem.fromJson(Map<String, dynamic> json) => PatternItem(
        patternEn: json['patternEn'] as String? ?? '',
        patternZh: json['patternZh'] as String? ?? '',
        exampleEn: json['exampleEn'] as String? ?? '',
        exampleZh: json['exampleZh'] as String? ?? '',
        tip: json['tip'] as String? ?? '',
      );
}

class DialogueLine {
  final String speaker; // 'A' or 'B'
  final String speakerName;
  final String en;
  final String zh;

  const DialogueLine({
    required this.speaker,
    required this.speakerName,
    required this.en,
    required this.zh,
  });

  Map<String, dynamic> toJson() => {
        'speaker': speaker,
        'speakerName': speakerName,
        'en': en,
        'zh': zh,
      };

  factory DialogueLine.fromJson(Map<String, dynamic> json) => DialogueLine(
        speaker: json['speaker'] as String? ?? 'A',
        speakerName: json['speakerName'] as String? ?? 'Alex',
        en: json['en'] as String? ?? '',
        zh: json['zh'] as String? ?? '',
      );
}

class DialogueScript {
  final String title;
  final String subtitleEn;
  final List<DialogueLine> lines;

  const DialogueScript({
    required this.title,
    this.subtitleEn = 'Dialogue',
    required this.lines,
  });

  Map<String, dynamic> toJson() => {
        'title': title,
        'subtitleEn': subtitleEn,
        'lines': lines.map((e) => e.toJson()).toList(),
      };

  factory DialogueScript.fromJson(Map<String, dynamic> json) => DialogueScript(
        title: json['title'] as String? ?? '情景对话',
        subtitleEn: json['subtitleEn'] as String? ?? 'Dialogue',
        lines: (json['lines'] as List<dynamic>? ?? [])
            .map((e) => DialogueLine.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class PracticeUseTurn {
  final String tutorEn;
  final String tutorZh;
  final String replyEn;
  final String replyZh;

  const PracticeUseTurn({
    required this.tutorEn,
    required this.tutorZh,
    required this.replyEn,
    required this.replyZh,
  });

  Map<String, dynamic> toJson() => {
        'tutorEn': tutorEn,
        'tutorZh': tutorZh,
        'replyEn': replyEn,
        'replyZh': replyZh,
      };

  factory PracticeUseTurn.fromJson(Map<String, dynamic> json) => PracticeUseTurn(
        tutorEn: json['tutorEn'] as String? ?? '',
        tutorZh: json['tutorZh'] as String? ?? '',
        replyEn: json['replyEn'] as String? ?? '',
        replyZh: json['replyZh'] as String? ?? '',
      );
}

class PracticeConcept {
  final String situationPromptZh;
  final String targetWord;
  final String targetPosZh;
  final String wrongWord;
  final String wrongPosZh;
  final String fillBlankTemplate; // e.g. '_____!' or 'My _____ is Alex.'
  final String fillBlankAnswer; // e.g. 'Hello' or 'name'
  final String fillBlankFullEn;
  final String fillBlankZh;
  final String phraseEn;
  final String phraseZh;
  final List<String> wrongPhrases;
  final String listenAudioEn;
  final String listenMeaningCorrectZh;
  final List<String> listenMeaningWrongsZh;
  final String useContextZh;
  final String useContextEn;
  final List<PracticeUseTurn> useTurns;
  // V4.8 Rich multi-sentence [学 -> 练(6步组句) -> 用(3~4轮多问法问答)] fields
  final String patternDisplay; // e.g. 'My name is ...'
  final String patternZh; // e.g. '我的名字叫...'
  final String altSentenceEn; // e.g. 'My name is Anna.'
  final String altSentenceZh; // e.g. '我的名字叫安娜。'
  final String dialogPromptEn; // e.g. 'What is your name?'
  final String dialogReplyEn; // e.g. 'My name is Anna.'
  final List<String> dialogWrongsEn;
  final List<String> chunkMissingWords; // e.g. ['My', 'name']
  final String chunkSuffix; // e.g. 'is David.'
  final String chunkTargetZh; // e.g. '我的名字叫大卫。'
  final String completionPraiseZh;

  const PracticeConcept({
    required this.situationPromptZh,
    required this.targetWord,
    required this.targetPosZh,
    required this.wrongWord,
    required this.wrongPosZh,
    required this.fillBlankTemplate,
    required this.fillBlankAnswer,
    required this.fillBlankFullEn,
    required this.fillBlankZh,
    required this.phraseEn,
    required this.phraseZh,
    required this.wrongPhrases,
    required this.listenAudioEn,
    required this.listenMeaningCorrectZh,
    required this.listenMeaningWrongsZh,
    required this.useContextZh,
    required this.useContextEn,
    required this.useTurns,
    this.patternDisplay = '',
    this.patternZh = '',
    this.altSentenceEn = '',
    this.altSentenceZh = '',
    this.dialogPromptEn = '',
    this.dialogReplyEn = '',
    this.dialogWrongsEn = const [],
    this.chunkMissingWords = const [],
    this.chunkSuffix = '',
    this.chunkTargetZh = '',
    this.completionPraiseZh = '',
  });

  String get effectivePatternDisplay =>
      patternDisplay.isNotEmpty ? patternDisplay : targetWord;
  String get effectivePatternZh =>
      patternZh.isNotEmpty ? patternZh : targetPosZh;
  String get effectiveAltEn =>
      altSentenceEn.isNotEmpty ? altSentenceEn : fillBlankFullEn;
  String get effectiveAltZh =>
      altSentenceZh.isNotEmpty ? altSentenceZh : fillBlankZh;
  String get effectiveDialogPrompt => dialogPromptEn.isNotEmpty
      ? dialogPromptEn
      : (useTurns.isNotEmpty ? useTurns.first.tutorEn : 'Can you say this in English?');
  String get effectiveDialogReply => dialogReplyEn.isNotEmpty
      ? dialogReplyEn
      : (useTurns.isNotEmpty ? useTurns.first.replyEn : fillBlankFullEn);
  List<String> get effectiveDialogWrongs => dialogWrongsEn.length >= 2
      ? dialogWrongsEn
      : const ['I like red apples.', 'The book is on the table.'];

  Map<String, dynamic> toJson() => {
        'situationPromptZh': situationPromptZh,
        'targetWord': targetWord,
        'targetPosZh': targetPosZh,
        'wrongWord': wrongWord,
        'wrongPosZh': wrongPosZh,
        'fillBlankTemplate': fillBlankTemplate,
        'fillBlankAnswer': fillBlankAnswer,
        'fillBlankFullEn': fillBlankFullEn,
        'fillBlankZh': fillBlankZh,
        'phraseEn': phraseEn,
        'phraseZh': phraseZh,
        'wrongPhrases': wrongPhrases,
        'listenAudioEn': listenAudioEn,
        'listenMeaningCorrectZh': listenMeaningCorrectZh,
        'listenMeaningWrongsZh': listenMeaningWrongsZh,
        'useContextZh': useContextZh,
        'useContextEn': useContextEn,
        'useTurns': useTurns.map((e) => e.toJson()).toList(),
        'patternDisplay': patternDisplay,
        'patternZh': patternZh,
        'altSentenceEn': altSentenceEn,
        'altSentenceZh': altSentenceZh,
        'dialogPromptEn': dialogPromptEn,
        'dialogReplyEn': dialogReplyEn,
        'dialogWrongsEn': dialogWrongsEn,
        'chunkMissingWords': chunkMissingWords,
        'chunkSuffix': chunkSuffix,
        'chunkTargetZh': chunkTargetZh,
        'completionPraiseZh': completionPraiseZh,
      };

  factory PracticeConcept.fromJson(Map<String, dynamic> json) => PracticeConcept(
        situationPromptZh: json['situationPromptZh'] as String? ?? '',
        targetWord: json['targetWord'] as String? ?? '',
        targetPosZh: json['targetPosZh'] as String? ?? '',
        wrongWord: json['wrongWord'] as String? ?? 'goodbye',
        wrongPosZh: json['wrongPosZh'] as String? ?? '再见',
        fillBlankTemplate: json['fillBlankTemplate'] as String? ?? '_____',
        fillBlankAnswer: json['fillBlankAnswer'] as String? ?? '',
        fillBlankFullEn: json['fillBlankFullEn'] as String? ?? '',
        fillBlankZh: json['fillBlankZh'] as String? ?? '',
        phraseEn: json['phraseEn'] as String? ?? '',
        phraseZh: json['phraseZh'] as String? ?? '',
        wrongPhrases: (json['wrongPhrases'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
        listenAudioEn: json['listenAudioEn'] as String? ?? '',
        listenMeaningCorrectZh: json['listenMeaningCorrectZh'] as String? ?? '',
        listenMeaningWrongsZh:
            (json['listenMeaningWrongsZh'] as List<dynamic>? ?? [])
                .map((e) => e.toString())
                .toList(),
        useContextZh: json['useContextZh'] as String? ?? '',
        useContextEn: json['useContextEn'] as String? ?? '',
        useTurns: (json['useTurns'] as List<dynamic>? ?? [])
            .map((e) => PracticeUseTurn.fromJson(e as Map<String, dynamic>))
            .toList(),
        patternDisplay: json['patternDisplay'] as String? ?? '',
        patternZh: json['patternZh'] as String? ?? '',
        altSentenceEn: json['altSentenceEn'] as String? ?? '',
        altSentenceZh: json['altSentenceZh'] as String? ?? '',
        dialogPromptEn: json['dialogPromptEn'] as String? ?? '',
        dialogReplyEn: json['dialogReplyEn'] as String? ?? '',
        dialogWrongsEn: (json['dialogWrongsEn'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
        chunkMissingWords: (json['chunkMissingWords'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
        chunkSuffix: json['chunkSuffix'] as String? ?? '',
        chunkTargetZh: json['chunkTargetZh'] as String? ?? '',
        completionPraiseZh: json['completionPraiseZh'] as String? ?? '',
      );
}

class CourseLesson {
  final String id;
  final int lessonIndex;
  final String title;
  final String subtitleEn;
  final String goalZh;
  final int legacyDay; // Links back to 1..180 for unified mistake tracking
  final List<StageWord> words;
  final List<PatternItem> patterns;
  final List<DialogueScript> dialogues;
  final List<PracticeConcept> practiceConcepts;

  const CourseLesson({
    required this.id,
    required this.lessonIndex,
    required this.title,
    required this.subtitleEn,
    required this.goalZh,
    this.legacyDay = 1,
    required this.words,
    required this.patterns,
    required this.dialogues,
    this.practiceConcepts = const [],
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'lessonIndex': lessonIndex,
        'title': title,
        'subtitleEn': subtitleEn,
        'goalZh': goalZh,
        'legacyDay': legacyDay,
        'words': words.map((e) => e.toJson()).toList(),
        'patterns': patterns.map((e) => e.toJson()).toList(),
        'dialogues': dialogues.map((e) => e.toJson()).toList(),
        'practiceConcepts': practiceConcepts.map((e) => e.toJson()).toList(),
      };

  factory CourseLesson.fromJson(Map<String, dynamic> json) => CourseLesson(
        id: json['id'] as String? ?? 'custom_lesson',
        lessonIndex: json['lessonIndex'] as int? ?? 1,
        title: json['title'] as String? ?? '',
        subtitleEn: json['subtitleEn'] as String? ?? '',
        goalZh: json['goalZh'] as String? ?? '',
        legacyDay: json['legacyDay'] as int? ?? 1,
        words: (json['words'] as List<dynamic>? ?? [])
            .map((e) => StageWord.fromJson(e as Map<String, dynamic>))
            .toList(),
        patterns: (json['patterns'] as List<dynamic>? ?? [])
            .map((e) => PatternItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        dialogues: (json['dialogues'] as List<dynamic>? ?? [])
            .map((e) => DialogueScript.fromJson(e as Map<String, dynamic>))
            .toList(),
        practiceConcepts: (json['practiceConcepts'] as List<dynamic>? ?? [])
            .map((e) => PracticeConcept.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class CourseUnit {
  final int unitIndex;
  final String title;
  final int bannerColorValue;
  final List<CourseLesson> lessons;

  const CourseUnit({
    required this.unitIndex,
    required this.title,
    required this.bannerColorValue,
    required this.lessons,
  });

  Map<String, dynamic> toJson() => {
        'unitIndex': unitIndex,
        'title': title,
        'bannerColorValue': bannerColorValue,
        'lessons': lessons.map((e) => e.toJson()).toList(),
      };

  factory CourseUnit.fromJson(Map<String, dynamic> json) => CourseUnit(
        unitIndex: json['unitIndex'] as int? ?? 1,
        title: json['title'] as String? ?? 'Unit 1',
        bannerColorValue: json['bannerColorValue'] as int? ?? 0xFF39C56A,
        lessons: (json['lessons'] as List<dynamic>? ?? [])
            .map((e) => CourseLesson.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class CourseBook {
  final String id;
  final String title;
  final String subtitle;
  final String category; // '通用' | '职场提升' | '海外出行' | '各行各业' | '我的定制'
  final String industryGroup;
  final String levelTag;
  final String coverEmoji;
  final int primaryColorValue;
  final int secondaryColorValue;
  final bool isCustom;
  final List<CourseUnit> units;

  const CourseBook({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.category,
    this.industryGroup = '',
    required this.levelTag,
    required this.coverEmoji,
    required this.primaryColorValue,
    required this.secondaryColorValue,
    this.isCustom = false,
    required this.units,
  });

  List<CourseLesson> get allLessons =>
      units.expand((u) => u.lessons).toList();

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'category': category,
        'industryGroup': industryGroup,
        'levelTag': levelTag,
        'coverEmoji': coverEmoji,
        'primaryColorValue': primaryColorValue,
        'secondaryColorValue': secondaryColorValue,
        'isCustom': isCustom,
        'units': units.map((e) => e.toJson()).toList(),
      };

  factory CourseBook.fromJson(Map<String, dynamic> json) => CourseBook(
        id: json['id'] as String? ?? 'custom_book',
        title: json['title'] as String? ?? '定制课程',
        subtitle: json['subtitle'] as String? ?? '',
        category: json['category'] as String? ?? '我的定制',
        industryGroup: json['industryGroup'] as String? ?? '',
        levelTag: json['levelTag'] as String? ?? '零基础定制',
        coverEmoji: json['coverEmoji'] as String? ?? '📘',
        primaryColorValue: json['primaryColorValue'] as int? ?? 0xFF2CB67D,
        secondaryColorValue: json['secondaryColorValue'] as int? ?? 0xFF7CE8B3,
        isCustom: json['isCustom'] as bool? ?? true,
        units: (json['units'] as List<dynamic>? ?? [])
            .map((e) => CourseUnit.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class WeakPointItem {
  final String en;
  final String zh;
  final String phonetic;
  final String reasonZh;
  final bool isSentence;

  const WeakPointItem({
    required this.en,
    required this.zh,
    this.phonetic = '',
    required this.reasonZh,
    this.isSentence = false,
  });
}

class MiniDramaScript {
  final String id;
  final String title;
  final String tagZh;
  final String emoji;
  final String roleA;
  final String roleB;
  final List<DialogueLine> lines;

  const MiniDramaScript({
    required this.id,
    required this.title,
    required this.tagZh,
    required this.emoji,
    required this.roleA,
    required this.roleB,
    required this.lines,
  });
}

class QuickReplyChallenge {
  final String promptEn;
  final String promptZh;
  final String bestReplyEn;
  final String bestReplyZh;
  final List<String> wrongRepliesEn;

  const QuickReplyChallenge({
    required this.promptEn,
    required this.promptZh,
    required this.bestReplyEn,
    required this.bestReplyZh,
    required this.wrongRepliesEn,
  });
}
