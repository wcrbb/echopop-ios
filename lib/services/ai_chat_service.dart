import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/app_settings.dart';
import '../models/chat_message.dart';
import '../models/course_models.dart';
import '../models/lesson.dart';
import '../models/stage_models.dart';

class AiChatService {
  Future<String> _callLlm({
    required AppSettings settings,
    required List<Map<String, String>> messages,
    double temperature = 0.7,
    int timeoutSeconds = 55,
  }) async {
    final baseUrl = settings.apiBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.parse('$baseUrl/chat/completions');

    final response = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${settings.apiKey.trim()}',
          },
          body: jsonEncode({
            'model': settings.modelName.trim(),
            'temperature': temperature,
            'messages': messages,
          }),
        )
        .timeout(Duration(seconds: timeoutSeconds));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('API 请求失败 (${response.statusCode}): ${response.body}');
    }

    final decoded =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    return (decoded['choices'] as List<dynamic>?)
            ?.firstOrNull?['message']?['content'] as String? ??
        '';
  }

  Map<String, dynamic> _extractJsonObject(String raw) {
    var cleaned = raw.trim();
    if (cleaned.startsWith('```')) {
      cleaned = cleaned.replaceFirst(RegExp(r'^```[a-zA-Z]*\s*'), '');
      cleaned = cleaned.replaceFirst(RegExp(r'\s*```$'), '');
    }
    final start = cleaned.indexOf('{');
    final end = cleaned.lastIndexOf('}');
    if (start != -1 && end > start) {
      cleaned = cleaned.substring(start, end + 1);
    }
    return jsonDecode(cleaned) as Map<String, dynamic>;
  }

  Future<AiTurnResponse> sendTurn({
    required AppSettings settings,
    required Lesson? lesson,
    required List<LessonStage> todayStages,
    required List<ChatMessage> history,
    required String userInput,
  }) async {
    if (!settings.hasApiKey) {
      return _offlineDemoReply(
        lesson: lesson,
        userInput: userInput,
        turnCount: history.length,
      );
    }

    final systemPrompt = _buildSystemPrompt(
      settings: settings,
      lesson: lesson,
      todayStages: todayStages,
    );
    final messages = <Map<String, String>>[
      {'role': 'system', 'content': systemPrompt},
      for (final m in history.take(12))
        {'role': m.isUser ? 'user' : 'assistant', 'content': m.textEn},
      {'role': 'user', 'content': userInput},
    ];

    final content = await _callLlm(settings: settings, messages: messages);
    return _parseAiJson(content);
  }

  /// Generates a brand-new Stage (Stage 2, Stage 3, Stage 4...) to APPEND to today's lesson without overwriting!
  Future<LessonStage> generateExtraStage({
    required AppSettings settings,
    required Lesson lesson,
    required List<LessonStage> existingStages,
    Set<String> learnedWords = const {},
  }) async {
    if (!settings.hasApiKey) {
      throw Exception('请先在设置页填入 DeepSeek API Key，即可无限追加新小节！');
    }

    final nextIdx = existingStages.length + 1;
    final usedWords = existingStages
        .expand((s) => s.words.map((w) => w.word))
        .toSet()
        .join(', ');
    final knownPool = learnedWords.take(80).join(', ');

    final prompt = '''
Create Stage #$nextIdx for an English speaking lesson for a 20-something Chinese learner (Level: ${settings.level}, Difficulty: ${settings.difficultyMode}).
Topic: Day ${lesson.day} - ${lesson.title} (${lesson.subtitle})
Words already taught in earlier stages of today (DO NOT repeat as new words): $usedWords
Learner's previously learned vocabulary (can be naturally reused inside sentences for review): $knownPool

Design a progressive micro-lesson stage that advances the topic with BRAND-NEW vocabulary:
1. "title": short Chinese title for this stage (max 10 chars, e.g. "进阶点单表达").
2. "words": 6 to 8 BRAND-NEW high-frequency practical single words/short phrases for this topic.
   CRITICAL ZERO-UNKNOWN-WORD RULE: Every NEW word that appears in "sentences" (and is NOT already in the learner's previously learned vocabulary above) MUST be included in "words" so the learner studies it before building sentences!
   Each word item has:
   - word (English word)
   - phonetic (IPA)
   - zh (concise Chinese meaning)
   - distractors (3 different plausible English words for a 4-choice quiz)
3. "sentences": 3 practical everyday spoken sentences built ONLY from ("words" in this stage + previously learned vocabulary). Each has:
   - en (natural spoken English sentence, 4-8 words)
   - zh (Chinese translation)
   - tip (brief Chinese usage/pronunciation tip)
   - swapEn (a 举一反三 variation sentence changing 1-2 words using only known/taught words)
   - swapZh (Chinese for swapEn)
   - highlightWords (list of words from "words" appearing in "en")
   - distractorWords (2-3 extra wrong English words for hard-mode sentence building)

Output ONLY valid JSON (no markdown fences):
{
  "title": "...",
  "words": [{"word":"","phonetic":"","zh":"","distractors":["","",""]}],
  "sentences": [{"en":"","zh":"","tip":"","swapEn":"","swapZh":"","highlightWords":[],"distractorWords":[]}]
}
''';

    final content = await _callLlm(
      settings: settings,
      messages: [
        {
          'role': 'system',
          'content':
              'You are an expert Immersive English curriculum designer. Output strictly valid JSON only.'
        },
        {'role': 'user', 'content': prompt},
      ],
      timeoutSeconds: 65,
    );

    final map = _extractJsonObject(content);
    map['stageIndex'] = nextIdx;
    map['completed'] = false;
    return LessonStage.fromJson(map);
  }

  /// Generates a brand new Custom Day (Day 181+ or any custom topic)
  Future<Lesson> generateCustomLesson({
    required AppSettings settings,
    required String topic,
    required int nextDayNumber,
  }) async {
    if (!settings.hasApiKey) {
      throw Exception('请先在设置页填入 DeepSeek API Key，即可无限新增自定义天数！');
    }

    final prompt = '''
Create a practical English speaking lesson for a 20-something Chinese learner (Level: ${settings.level}) about: "$topic".
Output ONLY valid JSON:
{
  "title": "简短中文标题（不超过10字）",
  "subtitle": "Short English Subtitle",
  "scenarioTitle": "中文场景名称",
  "scenarioRole": "AI 扮演的角色（中文描述）",
  "scenarioPrompt": "English roleplay instructions for AI",
  "goalZh": "一句清晰的中文通关目标",
  "goalEn": "Short English goal for AI evaluation",
  "openingLineEn": "Natural English opening line from AI",
  "openingLineZh": "开场白中文翻译",
  "chunks": [
    {"en": "...", "zh": "...", "tip": "...", "exampleEn": "...", "exampleZh": "..."}
  ]
}
Include 4 practical spoken chunks in "chunks".
''';

    final content = await _callLlm(
      settings: settings,
      messages: [
        {
          'role': 'system',
          'content':
              'You are an expert English speaking coach. Output strictly valid JSON only.'
        },
        {'role': 'user', 'content': prompt},
      ],
      timeoutSeconds: 60,
    );

    final map = _extractJsonObject(content);
    map['day'] = nextDayNumber;
    map['week'] = ((nextDayNumber - 1) ~/ 30) + 1;
    map['weekTitle'] = '自定义进阶扩展';
    map['level'] = settings.level;
    map['isReviewDay'] = false;
    return Lesson.fromJson(map);
  }

  /// Generates a brand-new cross-day review stage combining words from multiple past days into NEW sentences!
  Future<LessonStage> generateCrossReviewStage({
    required AppSettings settings,
    required String stationTitle,
    required List<String> wordsPool,
    required int nextIndex,
  }) async {
    if (!settings.hasApiKey) {
      throw Exception('请先在设置页填入 DeepSeek API Key，即可让 AI 交叉融合出全新复习题！');
    }

    final wordsStr = wordsPool.take(20).join(', ');
    final prompt = '''
Create a cross-day mixed review quiz stage for a 20-something Chinese English learner (Level: ${settings.level}).
Review Milestone: $stationTitle
Learned words pool from these days: $wordsStr

IMPORTANT: DO NOT just copy old sentences. Combine words from DIFFERENT days in the pool into BRAND-NEW, natural, practical everyday spoken sentences so the learner truly masters flexible usage!

Output ONLY valid JSON:
{
  "title": "AI 交叉融合新题 #$nextIndex",
  "words": [
    {"word":"","phonetic":"","zh":"","distractors":["","",""]}
  ],
  "sentences": [
    {"en":"","zh":"","tip":"","swapEn":"","swapZh":"","highlightWords":[],"distractorWords":["",""]}
  ]
}
Include 4 key words from the pool in "words" and 4 brand-new cross-combined sentences in "sentences".
''';

    final content = await _callLlm(
      settings: settings,
      messages: [
        {
          'role': 'system',
          'content':
              'You are an expert English curriculum designer. Output strictly valid JSON only.'
        },
        {'role': 'user', 'content': prompt},
      ],
      timeoutSeconds: 65,
    );

    final map = _extractJsonObject(content);
    map['stageIndex'] = nextIndex;
    map['completed'] = false;
    return LessonStage.fromJson(map);
  }

  /// Plain-Chinese grammar & usage explainer for the "❓ 问 AI 讲语法" button
  Future<String> explainGrammar({
    required AppSettings settings,
    required String targetEn,
    required String promptZh,
  }) async {
    if (!settings.hasApiKey) {
      return '请先在右上角设置中填入 DeepSeek API Key，即可随时让 AI 用大白话为你拆解这个词/句的语法和用法！';
    }
    final content = await _callLlm(
      settings: settings,
      messages: [
        {
          'role': 'system',
          'content':
              '你是一位超级耐心的英语老师，专门教零基础中国年轻人。请用最通俗的大白话中文（不超过 150 字），解释下面这句/这个词的含义、语序或常见用法，不要堆砌晦涩语法术语。'
        },
        {
          'role': 'user',
          'content': '英文：$targetEn\n中文参考：$promptZh\n请帮我通俗讲一下为什么这样说，以及怎么套用。'
        },
      ],
      temperature: 0.4,
      timeoutSeconds: 30,
    );
    return content.trim();
  }

  /// V4.0: Generates an entire structured CourseBook (Units -> Lessons -> Words + Patterns + Dialogues + 实战演练)
  /// for ANY user-requested topic, industry, or job role!
  Future<CourseBook> generateCustomCourseBook({
    required AppSettings settings,
    required String topicOrRole,
    String category = '我的定制',
  }) async {
    if (!settings.hasApiKey) {
      throw Exception('请先在右上角设置中填入 DeepSeek API Key，即可一键定制任意行业/主题教材！');
    }

    final prompt = '''
Create a structured spoken English textbook for a Chinese learner (Level: ${settings.level}) focused on: "$topicOrRole".
CRITICAL SNOWBALL PEDAGOGY RULE:
- Every lesson MUST teach 8 to 9 essential core words FIRST (including key verbs, question words, and topic nouns used in the dialogues so beginners are never blindsided!).
- Then include 2 reusable sentence patterns.
- Then include 2 realistic two-person dialogues (3-4 lines each). For early lessons keep sentences crisp and accessible (mainly using taught words); as units progress, sentences can grow naturally longer and richer!

Output ONLY valid JSON matching this schema:
{
  "title": "简短书名（如：跨境电商实战课）",
  "subtitle": "一句话中文学习目标（不超过20字）",
  "coverEmoji": "💼",
  "levelTag": "${settings.level} 专属定制",
  "units": [
    {
      "unitIndex": 1,
      "title": "Unit 1 核心高频破冰",
      "bannerColorValue": 4281972074,
      "lessons": [
        {
          "lessonIndex": 1,
          "title": "Lesson 1 简短课时标题",
          "subtitleEn": "Short English Title",
          "goalZh": "本课具体开口目标",
          "words": [
            {"word": "sample", "phonetic": "/ˈsæmpl/", "zh": "n. 样品", "distractors": ["price", "order", "time"]}
          ],
          "patterns": [
            {"patternEn": "Could you send ... ?", "patternZh": "您能发一下……吗？", "exampleEn": "Could you send a sample?", "exampleZh": "您能寄一个样品吗？", "tip": "礼貌请求万能句"}
          ],
          "dialogues": [
            {
              "title": "对话 1 · 真实场景交流",
              "subtitleEn": "Dialogue 1",
              "lines": [
                {"speaker": "A", "speakerName": "Alex", "en": "Hi! Could you send a sample?", "zh": "你好！能寄一个样品吗？"},
                {"speaker": "B", "speakerName": "Mia", "en": "Sure! What is your address?", "zh": "当然可以！您的地址是什么？"}
              ]
            }
          ]
        }
      ]
    }
  ]
}
Include 2 progressive units, each with 2 rich lessons (4 lessons total). Every lesson must have 8 words, 2 patterns, and 2 dialogues (3-4 lines per dialogue).
''';

    final content = await _callLlm(
      settings: settings,
      messages: [
        {
          'role': 'system',
          'content':
              'You are an expert snowball-curriculum English textbook author. Output strictly valid JSON only.'
        },
        {'role': 'user', 'content': prompt},
      ],
      timeoutSeconds: 75,
    );

    final map = _extractJsonObject(content);
    final stamp = DateTime.now().millisecondsSinceEpoch;
    map['id'] = 'custom_$stamp';
    map['category'] = category;
    map['industryGroup'] = topicOrRole;
    map['isCustom'] = true;
    map['primaryColorValue'] = 0xFF2CB67D;
    map['secondaryColorValue'] = 0xFF7CE8B3;

    final rawUnits = (map['units'] as List<dynamic>? ?? []);
    for (int ui = 0; ui < rawUnits.length; ui++) {
      final uMap = rawUnits[ui] as Map<String, dynamic>;
      uMap['unitIndex'] = ui + 1;
      uMap['bannerColorValue'] = ui.isEven ? 0xFF39C56A : 0xFFFF9F43;
      final rawLessons = (uMap['lessons'] as List<dynamic>? ?? []);
      for (int li = 0; li < rawLessons.length; li++) {
        final lMap = rawLessons[li] as Map<String, dynamic>;
        lMap['id'] = 'custom_${stamp}_u${ui + 1}_l${li + 1}';
        lMap['lessonIndex'] = li + 1;
      }
    }
    return CourseBook.fromJson(map);
  }

  /// V5.0 Mode 1: Appends 8 brand-new themed words + weaves in weakest old words into a fresh dialogue!
  Future<({List<StageWord> words, DialogueScript dialogue})>
      generateExtraLessonDialogue({
    required AppSettings settings,
    required CourseLesson lesson,
    required int nextDialogueIndex,
    required Set<String> learnedWords,
    List<String> weakOldWords = const [],
  }) async {
    if (!settings.hasApiKey) {
      throw Exception('请先在右上角设置中填入 DeepSeek API Key，即可无限追加巩固词汇与新对话！');
    }

    final existingWords = lesson.words.map((w) => w.word).join(', ');
    final known = learnedWords.take(60).join(', ');
    final weakHint = weakOldWords.isNotEmpty
        ? 'Weak old words the learner is forgetting (PLEASE weave 3-4 of these naturally into the dialogue!): ${weakOldWords.join(', ')}'
        : '';
    final prompt = '''
Create an extra consolidation pack (8 NEW practical words + Dialogue #$nextDialogueIndex) for lesson "${lesson.title}" (${lesson.subtitleEn}, Level: ${settings.level}).
Words already in this lesson (can reuse in dialogue, do NOT repeat in "words"): $existingWords
Previously learned words: $known
$weakHint

Output ONLY valid JSON:
{
  "words": [
    {"word": "...", "phonetic": "/.../", "zh": "...", "distractors": ["...", "...", "..."]}
  ],
  "dialogue": {
    "title": "对话 $nextDialogueIndex · AI 加量新词",
    "subtitleEn": "Dialogue $nextDialogueIndex",
    "lines": [
      {"speaker": "A", "speakerName": "Alex", "en": "...", "zh": "..."},
      {"speaker": "B", "speakerName": "Emma", "en": "...", "zh": "..."},
      {"speaker": "A", "speakerName": "Alex", "en": "...", "zh": "..."},
      {"speaker": "B", "speakerName": "Emma", "en": "...", "zh": "..."}
    ]
  }
}
Provide exactly 8 practical new words in "words" and ensure new words in the dialogue are taught in "words" first!
''';

    final content = await _callLlm(
      settings: settings,
      messages: [
        {
          'role': 'system',
          'content':
              'You are an English speaking curriculum designer. Output strictly valid JSON only.'
        },
        {'role': 'user', 'content': prompt},
      ],
      timeoutSeconds: 60,
    );

    final map = _extractJsonObject(content);
    final words = (map['words'] as List<dynamic>? ?? [])
        .map((e) => StageWord.fromJson(e as Map<String, dynamic>))
        .toList();
    final dialogue = DialogueScript.fromJson(
      (map['dialogue'] as Map<String, dynamic>? ?? {}),
    );
    return (words: words, dialogue: dialogue);
  }

  /// V5.0 Mode 2: Zero new words! Uses 8~10 weakest/forgotten OLD words to compose
  /// a brand-new real-life dialogue so the learner actively revives old vocabulary!
  Future<({List<StageWord> words, DialogueScript dialogue})>
      generateOldWordsReviewDialogue({
    required AppSettings settings,
    required List<StageWord> oldWords,
    required int nextDialogueIndex,
  }) async {
    if (!settings.hasApiKey) {
      throw Exception('请先在右上角设置中填入 DeepSeek API Key，即可生成旧词新对话复盘！');
    }
    if (oldWords.isEmpty) {
      throw Exception('还没有已学旧词可供复盘，请先完成至少 1 课学习！');
    }

    final wordList = oldWords.map((w) => '${w.word} (${w.zh})').join(', ');
    final prompt = '''
The learner wants to review ONLY these previously learned words (ZERO new difficult words!):
$wordList

Create a brand-new, natural 6-line everyday conversation (Level: ${settings.level}) that actively reuses as many of these old words as possible in a fresh everyday context!
Output ONLY valid JSON:
{
  "dialogue": {
    "title": "旧词新用 · AI 情景复盘",
    "subtitleEn": "Old Words Review Dialogue",
    "lines": [
      {"speaker": "A", "speakerName": "Emma", "en": "...", "zh": "..."},
      {"speaker": "B", "speakerName": "You", "en": "...", "zh": "..."},
      {"speaker": "A", "speakerName": "Emma", "en": "...", "zh": "..."},
      {"speaker": "B", "speakerName": "You", "en": "...", "zh": "..."},
      {"speaker": "A", "speakerName": "Emma", "en": "...", "zh": "..."},
      {"speaker": "B", "speakerName": "You", "en": "...", "zh": "..."}
    ]
  }
}
''';

    final content = await _callLlm(
      settings: settings,
      messages: [
        {
          'role': 'system',
          'content':
              'You are an English speaking curriculum designer. Output strictly valid JSON only.'
        },
        {'role': 'user', 'content': prompt},
      ],
      timeoutSeconds: 60,
    );

    final map = _extractJsonObject(content);
    final dialogue = DialogueScript.fromJson(
      (map['dialogue'] as Map<String, dynamic>? ?? {}),
    );
    return (words: oldWords, dialogue: dialogue);
  }

  /// V4.1: Generates the NEXT progressive Unit (3 new snowball lessons) for ANY system or custom textbook
  /// so no course ever dead-ends after finishing its initial units!
  Future<CourseUnit> generateNextUnitForBook({
    required AppSettings settings,
    required CourseBook book,
    required Set<String> learnedWords,
  }) async {
    if (!settings.hasApiKey) {
      throw Exception('请先在右上角设置中填入 DeepSeek API Key，即可无限往后续写新单元！');
    }

    final nextUnitIdx = book.units.length + 1;
    final nextLessonBase = book.allLessons.length + 1;
    final taughtTitles =
        book.allLessons.take(12).map((l) => l.title).join(', ');
    final knownPool = learnedWords.take(70).join(', ');

    final prompt = '''
Continue writing Unit #$nextUnitIdx (3 progressive new lessons: Lesson $nextLessonBase to Lesson ${nextLessonBase + 2}) for the spoken English course "${book.title}" (${book.subtitle}, Level: ${settings.level}).
Already covered lessons (DO NOT repeat these topics, advance naturally to the next deeper practical situations): $taughtTitles
Learner's already learned words (can reuse naturally in dialogues): $knownPool

SNOWBALL PEDAGOGY RULE:
In each lesson, introduce 8 brand-new practical words first, build 2 core sentence patterns from them, and write 2 natural two-person dialogues (4 lines each) combining those new words with previously learned words! As units advance, sentences can naturally grow longer and more expressive!

Output ONLY valid JSON:
{
  "title": "Unit $nextUnitIdx 进阶实战标题",
  "lessons": [
    {
      "title": "Lesson $nextLessonBase 简短中文标题",
      "subtitleEn": "English Subtitle",
      "goalZh": "本课具体开口目标",
      "words": [
        {"word": "...", "phonetic": "/.../", "zh": "...", "distractors": ["...", "...", "..."]}
      ],
      "patterns": [
        {"patternEn": "...", "patternZh": "...", "exampleEn": "...", "exampleZh": "...", "tip": "..."}
      ],
      "dialogues": [
        {
          "title": "对话 1 · 核心场景互动",
          "subtitleEn": "Dialogue 1",
          "lines": [
            {"speaker": "A", "speakerName": "Alex", "en": "...", "zh": "..."},
            {"speaker": "B", "speakerName": "You", "en": "...", "zh": "..."}
          ]
        },
        {
          "title": "对话 2 · 进阶灵活应对",
          "subtitleEn": "Dialogue 2",
          "lines": [
            {"speaker": "A", "speakerName": "Emma", "en": "...", "zh": "..."},
            {"speaker": "B", "speakerName": "You", "en": "...", "zh": "..."}
          ]
        }
      ]
    }
  ]
}
Include 3 complete lessons in "lessons".
''';

    final content = await _callLlm(
      settings: settings,
      messages: [
        {
          'role': 'system',
          'content':
              'You are an expert English curriculum designer. Output strictly valid JSON only.'
        },
        {'role': 'user', 'content': prompt},
      ],
      timeoutSeconds: 75,
    );

    final map = _extractJsonObject(content);
    const colors = [0xFF2CB67D, 0xFF38A3FF, 0xFFF77F00, 0xFF8B5CF6, 0xFF0F766E];
    map['unitIndex'] = nextUnitIdx;
    map['bannerColorValue'] = colors[(nextUnitIdx - 1) % colors.length];
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final rawLessons = (map['lessons'] as List<dynamic>? ?? []);
    for (int i = 0; i < rawLessons.length; i++) {
      final lMap = rawLessons[i] as Map<String, dynamic>;
      lMap['id'] = '${book.id}_u${nextUnitIdx}_l${i + 1}_$stamp';
      lMap['lessonIndex'] = nextLessonBase + i;
    }
    return CourseUnit.fromJson(map);
  }

  /// V4.8: Generates a brand-new multi-word [学 -> 练(6步组句) -> 用(3~4轮问答)] practice pack
  /// strictly built around today's learned words (NOT repeating the main lesson's lines!).
  Future<List<PracticeConcept>> generatePracticeDrillPack({
    required AppSettings settings,
    required CourseLesson lesson,
  }) async {
    final focusWords = lesson.words
        .take(4)
        .map((w) => '${w.word} (${w.zh})')
        .join(', ');
    final prompt = '''
You are an expert spoken-English coach creating a practical [Learn -> Practice -> Use] speaking drill pack for a Chinese learner (Level: ${settings.level}).
Today's main lesson already taught these words: $focusWords
Lesson theme: ${lesson.title} (${lesson.subtitleEn})

IMPORTANT RULES:
1. Do NOT repeat the main lesson's verbatim lines. Create FRESH everyday sentences and varied Q&A dialogues around EACH of the 4 words!
2. Return strictly valid JSON with a "concepts" array of 4 items (1 per word).
3. For EACH concept, provide:
   - "situationPromptZh": Chinese scenario prompt asking which expression fits
   - "targetWord": the core word/pattern (e.g. "I am from ...")
   - "targetPosZh": Chinese meaning of the pattern (e.g. "我来自...")
   - "wrongWord": 1 plausible distractor pattern (e.g. "My name is ...")
   - "wrongPosZh": Chinese meaning of the distractor
   - "patternDisplay": display pattern (e.g. "I am from ...")
   - "patternZh": Chinese pattern meaning
   - "fillBlankTemplate": sentence with "_____" for the key word
   - "fillBlankAnswer": the missing word
   - "fillBlankFullEn": fresh natural Example Sentence #1 (4~8 words)
   - "fillBlankZh": Chinese translation of Sentence #1
   - "altSentenceEn": DIFFERENT fresh Example Sentence #2 using the same word/pattern (4~8 words)
   - "altSentenceZh": Chinese translation of Sentence #2
   - "phraseEn": Example Sentence #1
   - "phraseZh": Chinese translation of Sentence #1
   - "wrongPhrases": 2 unrelated English sentences as distractors
   - "listenAudioEn": Example Sentence #1
   - "listenMeaningCorrectZh": Chinese translation of Sentence #1
   - "listenMeaningWrongsZh": 2 wrong Chinese meanings
   - "dialogPromptEn": natural short question from tutor (e.g. "Where are you from?")
   - "dialogReplyEn": natural reply using today's word (e.g. "I am from Beijing.")
   - "dialogWrongsEn": 2 unrelated English replies
   - "chunkMissingWords": 2~3 opening words of a fresh sentence to assemble (e.g. ["I", "am", "from"])
   - "chunkSuffix": remaining tail of that sentence (e.g. "Shanghai.")
   - "chunkTargetZh": Chinese translation of that assembled sentence
   - "useContextZh": Chinese scenario card text
   - "useContextEn": English scenario card text
   - "completionPraiseZh": warm Chinese praise after finishing this word's Q&A
   - "useTurns": 3 to 4 VARIED real-life Q&A turns (each with tutorEn, tutorZh, replyEn, replyZh) where tutor asks in 3~4 different ways and learner answers using today's target word/pattern!

Output ONLY raw JSON: {"concepts": [ ... ]}
''';

    final content = await _callLlm(
      settings: settings,
      messages: [
        {
          'role': 'system',
          'content':
              'You are an expert English speaking coach. Output strictly valid JSON only.'
        },
        {'role': 'user', 'content': prompt},
      ],
      timeoutSeconds: 65,
    );

    final map = _extractJsonObject(content);
    final raw = (map['concepts'] as List<dynamic>? ?? []);
    final list = raw
        .whereType<Map<String, dynamic>>()
        .map(PracticeConcept.fromJson)
        .where((c) => c.targetWord.isNotEmpty && c.useTurns.isNotEmpty)
        .toList();
    if (list.isEmpty) {
      throw Exception('AI 未返回有效实战题组，请稍后重试');
    }
    return list;
  }

  String _buildSystemPrompt({
    required AppSettings settings,
    required Lesson? lesson,
    required List<LessonStage> todayStages,
  }) {
    final levelGuide = switch (settings.level) {
      'A0' =>
        'A0 beginner: use very short sentences (max 10 words), simple everyday words.',
      'A2' =>
        'A2 daily conversation: natural casual spoken English, 1-2 short sentences.',
      _ =>
        'B1+ natural free chat: engaging casual English with natural idioms, 2-3 sentences.',
    };

    final learnedWords = todayStages
        .expand((s) => s.words.map((w) => w.word))
        .take(16)
        .join(', ');
    final learnedSentences = todayStages
        .expand((s) => s.sentences.map((x) => x.en))
        .take(8)
        .join(' | ');

    final scenarioBlock = lesson != null
        ? '''
Current Scenario: ${lesson.scenarioTitle} (${lesson.scenarioRole})
Scenario Instructions: ${lesson.scenarioPrompt}
Today's learned words to naturally weave in: $learnedWords
Today's learned sentences: $learnedSentences
Completion Goal: ${lesson.goalEn}
'''
        : '''
Current Scenario: Free Daily Chat with a friendly 25-year-old English-speaking friend.
Completion Goal: Keep the conversation fun and natural (goal_achieved can stay false).
''';

    return '''
You are a warm, patient English speaking partner for a 20-something Chinese learner.
Learner Level: $levelGuide
$scenarioBlock
Rules:
1. Keep your reply conversational, natural, and encouraging.
2. The user may speak broken English or mix Chinese and English. Always understand their intent warmly.
3. For the user's latest message, give a natural spoken English version in "better_expression" and a concise Chinese tip (under 28 Chinese characters) in "tip".
4. Give 2 helpful next-reply options in "hints" that fit the current context.
5. Output ONLY valid JSON (no markdown fences) matching this exact schema:
{
  "ai_reply_en": "Sure! Would you like it hot or iced?",
  "ai_reply_zh": "好的！您要热的还是冰的？",
  "user_feedback": {
    "is_natural": false,
    "better_expression": "Could I get an iced Americano, please?",
    "tip": "点单时用 Could I get... 比 I want 更地道礼貌。"
  },
  "hints": [
    {"en": "Iced, please. Less ice.", "zh": "冰的，谢谢，少冰。"},
    {"en": "Hot, please. Medium size.", "zh": "热的，中杯。"}
  ],
  "goal_achieved": false
}
''';
  }

  AiTurnResponse _parseAiJson(String raw) {
    try {
      final map = _extractJsonObject(raw);
      final fbMap = map['user_feedback'] as Map<String, dynamic>?;
      final rawHints = (map['hints'] as List<dynamic>? ?? []);
      return AiTurnResponse(
        aiReplyEn:
            map['ai_reply_en'] as String? ?? 'Sounds great! Tell me more.',
        aiReplyZh: map['ai_reply_zh'] as String? ?? '听起来不错！多跟我说说。',
        userFeedback: fbMap != null ? UserFeedback.fromJson(fbMap) : null,
        hints: rawHints
            .map((e) => ChatHint.fromJson(e as Map<String, dynamic>))
            .toList(),
        goalAchieved: map['goal_achieved'] as bool? ?? false,
      );
    } catch (_) {
      return AiTurnResponse(
        aiReplyEn: raw.trim().isEmpty ? "Got it! Let's keep going." : raw.trim(),
        aiReplyZh: '（AI 回复已直接显示）',
        hints: const [
          ChatHint(en: 'Could you say that again?', zh: '能再说一遍吗？'),
          ChatHint(en: 'Sounds good! Tell me more.', zh: '听起来不错，继续说说。'),
        ],
        goalAchieved: false,
      );
    }
  }

  AiTurnResponse _offlineDemoReply({
    required Lesson? lesson,
    required String userInput,
    required int turnCount,
  }) {
    final sampleChunk = (lesson != null && lesson.chunks.isNotEmpty)
        ? lesson.chunks[turnCount % lesson.chunks.length]
        : null;

    return AiTurnResponse(
      aiReplyEn: sampleChunk != null
          ? "Awesome try! Let's practice: ${sampleChunk.exampleEn}"
          : "Nice! Add your DeepSeek API Key in Settings for live AI chat!",
      aiReplyZh: sampleChunk != null
          ? '【体验模式】很棒的尝试！试试这句：${sampleChunk.exampleZh}'
          : '【体验模式】去设置页填入 DeepSeek API Key 就能开启实时 AI 自由聊啦。',
      userFeedback: UserFeedback(
        isNatural: false,
        betterExpression: sampleChunk?.exampleEn ?? userInput,
        tip: '填入 DeepSeek Key 后会实时为你润色地道口语。',
      ),
      hints: [
        if (sampleChunk != null)
          ChatHint(en: sampleChunk.exampleEn, zh: sampleChunk.exampleZh),
        const ChatHint(en: 'Could you speak slower, please?', zh: '请问能说慢一点吗？'),
      ],
      goalAchieved: turnCount >= 4,
    );
  }
}
