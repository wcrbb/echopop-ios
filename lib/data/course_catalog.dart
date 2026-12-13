import '../models/course_models.dart';
import '../models/lesson.dart';
import '../models/stage_models.dart';
import 'roadmap_180.dart';

class IndustryCategory {
  final String groupName;
  final List<String> roles;
  const IndustryCategory(this.groupName, this.roles);
}

class CourseCatalog {
  static const List<IndustryCategory> industries = [
    IndustryCategory('互联网 / AI', [
      '程序员 / 软件工程师',
      '互联网产品经理',
      'AI 算法与应用开发',
      'UI / UX 设计师',
      '游戏策划 / 制作',
    ]),
    IndustryCategory('采购 / 贸易', [
      '外贸业务员',
      '进出口贸易',
      '国际采购 / 买手',
      '跨境供应链管理',
    ]),
    IndustryCategory('运营 / 客服', [
      '跨境电商运营',
      '海外社媒运营 (TikTok/IG)',
      '国际客户支持 / 客服',
      'SEO / SEM 海外增长',
    ]),
    IndustryCategory('酒店 / 旅游', [
      '出国自由行高频沟通',
      '国际酒店前台与礼宾',
      '机场地勤与乘务',
      '海外导游与领队',
    ]),
    IndustryCategory('餐饮 / 生活服务', [
      '西餐厅与咖啡馆点餐/服务',
      '海外超市与商场购物',
      '租房看房与物业沟通',
      '健身教练与运动交流',
    ]),
    IndustryCategory('职场通用 / 商务', [
      '外企英文面试高频问答',
      '英文周会与跨国电话会议',
      '商务邮件与工作汇报',
      '职场寒暄与团建破冰',
    ]),
  ];

  /// Auto-generates smooth FreeTalk [学 -> 练 -> 用] snowball concepts for ANY CourseLesson
  /// if explicit concepts weren't handwritten (such as AI-customized lessons or 180-day lessons).
  static List<FreeTalkConcept> resolveFreeTalkConcepts(CourseLesson lesson) {
    if (lesson.freeTalkConcepts.isNotEmpty) return lesson.freeTalkConcepts;
    final concepts = <FreeTalkConcept>[];
    final words = lesson.words.take(3).toList();
    const fallbacks = ['goodbye', 'yesterday', 'umbrella', 'window'];

    for (int i = 0; i < words.length; i++) {
      final w = words[i];
      final pat = i < lesson.patterns.length
          ? lesson.patterns[i]
          : (lesson.patterns.isNotEmpty ? lesson.patterns.first : null);
      final dlgLines = lesson.dialogues.isNotEmpty
          ? lesson.dialogues.first.lines
          : const <DialogueLine>[];

      final fullSent = pat != null &&
              pat.exampleEn.toLowerCase().contains(w.word.toLowerCase())
          ? pat.exampleEn
          : (dlgLines
                  .where(
                      (l) => l.en.toLowerCase().contains(w.word.toLowerCase()))
                  .map((l) => l.en)
                  .firstOrNull ??
              (pat?.exampleEn ?? '${w.word}!'));
      final fullZh = pat != null && fullSent == pat.exampleEn
          ? pat.exampleZh
          : (dlgLines
                  .where((l) => l.en == fullSent)
                  .map((l) => l.zh)
                  .firstOrNull ??
              w.zh);

      final reg = RegExp(RegExp.escape(w.word), caseSensitive: false);
      final blanked = reg.hasMatch(fullSent)
          ? fullSent.replaceFirst(reg, '_____')
          : '_____';

      final wrong = w.distractors.isNotEmpty
          ? w.distractors.first
          : fallbacks[i % fallbacks.length];

      final turns = <FreeTalkUseTurn>[];
      for (int li = 0; li + 1 < dlgLines.length && turns.length < 3; li += 2) {
        turns.add(FreeTalkUseTurn(
          tutorEn: dlgLines[li].en,
          tutorZh: dlgLines[li].zh,
          replyEn: dlgLines[li + 1].en,
          replyZh: dlgLines[li + 1].zh,
        ));
      }
      if (turns.isEmpty) {
        turns.add(FreeTalkUseTurn(
          tutorEn: "Let's try using '${w.word}' in a sentence!",
          tutorZh: '咱们试着用刚学的词回应一句吧！',
          replyEn: fullSent,
          replyZh: fullZh,
        ));
      }

      concepts.add(FreeTalkConcept(
        situationPromptZh: '当聊到「${lesson.title}」时，如果想表达“${w.zh}”，可以用...',
        targetWord: w.word,
        targetPosZh: w.zh,
        wrongWord: wrong,
        wrongPosZh: '干扰词项',
        fillBlankTemplate: blanked,
        fillBlankAnswer: w.word,
        fillBlankFullEn: fullSent,
        fillBlankZh: fullZh,
        phraseEn: pat?.exampleEn ?? fullSent,
        phraseZh: pat?.exampleZh ?? fullZh,
        wrongPhrases: const ['Not right now, thanks.', 'Maybe another time.'],
        listenAudioEn: fullSent,
        listenMeaningCorrectZh: fullZh,
        listenMeaningWrongsZh: const ['抱歉，我走错方向了', '请问账单多少钱'],
        useContextZh: lesson.goalZh,
        useContextEn: lesson.subtitleEn,
        useTurns: turns,
      ));
    }
    return concepts;
  }

  static List<CourseBook> buildSystemBooks({
    required List<Lesson> legacyLessons,
    required Map<int, LessonStage> curatedStages180,
  }) {
    return [
      _buildSocialBook(),
      _buildWeatherBook(),
      _buildDailyLifeBook(),
      _buildTravelBook(),
      _buildFitnessBook(),
      _buildEmotionOpinionBook(),
      _buildProgrammerBook(),
      _buildForeignTradeBook(),
      _buildClassic180Book(legacyLessons, curatedStages180),
    ];
  }

  static CourseBook _buildSocialBook() {
    return const CourseBook(
      id: 'social_core',
      title: '社交（精校版）',
      subtitle: '破冰问好、自我介绍、介绍朋友与日常寒暄',
      category: '通用',
      levelTag: '零基础 A0',
      coverEmoji: '🤝',
      primaryColorValue: 0xFF2CB67D,
      secondaryColorValue: 0xFF8CE9B8,
      units: [
        CourseUnit(
          unitIndex: 1,
          title: 'Unit 1 破冰与初识',
          bannerColorValue: 0xFF34C759,
          lessons: [
            CourseLesson(
              id: 'social_u1_l1',
              lessonIndex: 1,
              title: 'Lesson 1 简单问好',
              subtitleEn: 'Simple Greetings',
              goalZh: '在初次见面或偶遇熟人时，自然打招呼与介绍自己来自哪里',
              legacyDay: 1,
              words: [
                StageWord(
                  word: 'hello',
                  phonetic: '/həˈloʊ/',
                  zh: 'excl. 你好',
                  distractors: ['goodbye', 'sorry', 'thanks'],
                ),
                StageWord(
                  word: 'morning',
                  phonetic: '/ˈmɔːrnɪŋ/',
                  zh: 'n. 早晨，上午',
                  distractors: ['evening', 'night', 'dinner'],
                ),
                StageWord(
                  word: 'name',
                  phonetic: '/neɪm/',
                  zh: 'n. 名字',
                  distractors: ['game', 'time', 'home'],
                ),
                StageWord(
                  word: 'from',
                  phonetic: '/frʌm/',
                  zh: 'prep. 来自',
                  distractors: ['for', 'with', 'about'],
                ),
                StageWord(
                  word: 'nice',
                  phonetic: '/naɪs/',
                  zh: 'adj. 愉快的，友好的',
                  distractors: ['busy', 'cold', 'late'],
                ),
                StageWord(
                  word: 'meet',
                  phonetic: '/miːt/',
                  zh: 'v. 见面，结识',
                  distractors: ['eat', 'wait', 'read'],
                ),
              ],
              patterns: [
                PatternItem(
                  patternEn: 'My name is ... .',
                  patternZh: '我的名字是……',
                  exampleEn: 'Hello! My name is Alex.',
                  exampleZh: '你好！我的名字是 Alex。',
                  tip: '初次见面最自然稳妥的自我介绍句式',
                ),
                PatternItem(
                  patternEn: 'I am from ... .',
                  patternZh: '我来自……',
                  exampleEn: 'I am from China. Nice to meet you!',
                  exampleZh: '我来自中国。很高兴认识你！',
                  tip: 'from 后面直接加国家或城市名',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 初次见面问好',
                  subtitleEn: 'Dialogue 1',
                  lines: [
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'Emma',
                      en: 'Hello! Good morning!',
                      zh: '你好！早上好！',
                    ),
                    DialogueLine(
                      speaker: 'B',
                      speakerName: 'You',
                      en: 'Hello, good morning! My name is Alex.',
                      zh: '你好，早上好！我叫 Alex。',
                    ),
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'Emma',
                      en: 'Nice to meet you, Alex! Where are you from?',
                      zh: '很高兴认识你，Alex！你来自哪里？',
                    ),
                    DialogueLine(
                      speaker: 'B',
                      speakerName: 'You',
                      en: 'I am from China. Nice to meet you too!',
                      zh: '我来自中国。我也很高兴认识你！',
                    ),
                  ],
                ),
                DialogueScript(
                  title: '对话 2 · 街角偶遇熟人',
                  subtitleEn: 'Dialogue 2',
                  lines: [
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'Jake',
                      en: 'Hey! Nice to see you!',
                      zh: '嘿！真高兴见到你！',
                    ),
                    DialogueLine(
                      speaker: 'B',
                      speakerName: 'You',
                      en: 'Hello! Nice to see you too!',
                      zh: '你好！我也很高兴见到你！',
                    ),
                  ],
                ),
              ],
              freeTalkConcepts: [
                FreeTalkConcept(
                  situationPromptZh: 'Hi！当聊到简单问好时，如果你想表达“你好”，可以用...',
                  targetWord: 'hello',
                  targetPosZh: 'excl. 你好',
                  wrongWord: 'goodbye',
                  wrongPosZh: 'excl. 再见',
                  fillBlankTemplate: '_____!',
                  fillBlankAnswer: 'Hello',
                  fillBlankFullEn: 'Hello!',
                  fillBlankZh: '你好！',
                  phraseEn: 'say hello',
                  phraseZh: '说你好，打招呼',
                  wrongPhrases: ['say sorry', 'say goodbye'],
                  listenAudioEn: 'Hello, good morning!',
                  listenMeaningCorrectZh: '一个热情的早晨问候',
                  listenMeaningWrongsZh: ['一杯热茶', '一次匆忙的道别'],
                  useContextZh: '当你遇到朋友或熟人，想要简单地打招呼时...',
                  useContextEn:
                      'When you meet a friend or acquaintance and want to say a simple hello...',
                  useTurns: [
                    FreeTalkUseTurn(
                      tutorEn: 'Hi there!',
                      tutorZh: '嗨，你好呀！',
                      replyEn: 'Hello!',
                      replyZh: '你好！',
                    ),
                    FreeTalkUseTurn(
                      tutorEn: 'Good morning.',
                      tutorZh: '早上好。',
                      replyEn: 'Hello, good morning.',
                      replyZh: '你好，早上好。',
                    ),
                    FreeTalkUseTurn(
                      tutorEn: 'Hey, nice to see you.',
                      tutorZh: '嘿，很高兴见到你。',
                      replyEn: 'Hello, nice to see you too.',
                      replyZh: '你好，我也很高兴见到你。',
                    ),
                  ],
                ),
                FreeTalkConcept(
                  situationPromptZh: '打完招呼后，如果想表达“名字”这个概念，可以用...',
                  targetWord: 'name',
                  targetPosZh: 'n. 名字',
                  wrongWord: 'game',
                  wrongPosZh: 'n. 游戏',
                  fillBlankTemplate: 'My _____ is Alex.',
                  fillBlankAnswer: 'name',
                  fillBlankFullEn: 'My name is Alex.',
                  fillBlankZh: '我的名字是 Alex。',
                  phraseEn: 'your name',
                  phraseZh: '你的名字',
                  wrongPhrases: ['your room', 'your book'],
                  listenAudioEn: 'My name is Alex. Nice to meet you!',
                  listenMeaningCorrectZh: '介绍自己的名字并表达很高兴认识对方',
                  listenMeaningWrongsZh: ['询问今天天气怎么样', '点一杯冰美式咖啡'],
                  useContextZh: '当新朋友主动介绍自己并问你叫什么名字时...',
                  useContextEn:
                      'When a new friend introduces themselves and asks your name...',
                  useTurns: [
                    FreeTalkUseTurn(
                      tutorEn: "Hi! I'm Emma. What's your name?",
                      tutorZh: '嗨！我是 Emma。你叫什么名字？',
                      replyEn: 'Hello! My name is Alex.',
                      replyZh: '你好！我的名字是 Alex。',
                    ),
                    FreeTalkUseTurn(
                      tutorEn: 'Where are you from, Alex?',
                      tutorZh: '你来自哪里，Alex？',
                      replyEn: 'I am from China.',
                      replyZh: '我来自中国。',
                    ),
                    FreeTalkUseTurn(
                      tutorEn: 'Awesome! Nice to meet you!',
                      tutorZh: '太棒了！很高兴认识你！',
                      replyEn: 'Nice to meet you too!',
                      replyZh: '我也很高兴认识你！',
                    ),
                  ],
                ),
              ],
            ),
            CourseLesson(
              id: 'social_u1_l2',
              lessonIndex: 2,
              title: 'Lesson 2 介绍他人',
              subtitleEn: 'Introducing Friends',
              goalZh: '用 he / she / friend 自然把身边的朋友或同事介绍给对方',
              legacyDay: 2,
              words: [
                StageWord(
                  word: 'you',
                  phonetic: '/juː/',
                  zh: 'pron. 你，你们',
                  distractors: ['our', 'his', 'her'],
                ),
                StageWord(
                  word: 'she',
                  phonetic: '/ʃiː/',
                  zh: 'pron. 她',
                  distractors: ['see', 'sea', 'shy'],
                ),
                StageWord(
                  word: 'he',
                  phonetic: '/hiː/',
                  zh: 'pron. 他',
                  distractors: ['hi', 'we', 'me'],
                ),
                StageWord(
                  word: 'friend',
                  phonetic: '/frend/',
                  zh: 'n. 朋友',
                  distractors: ['front', 'fruit', 'Friday'],
                ),
                StageWord(
                  word: 'this',
                  phonetic: '/ðɪs/',
                  zh: 'pron. 这，这位',
                  distractors: ['that', 'time', 'team'],
                ),
              ],
              patterns: [
                PatternItem(
                  patternEn: 'This is my ... .',
                  patternZh: '这位是我的……',
                  exampleEn: 'This is my friend, Mia.',
                  exampleZh: '这位是我的朋友 Mia。',
                  tip: '介绍身边人时用 This is...，千万别说 She is my friend 作为第一句引荐',
                ),
                PatternItem(
                  patternEn: 'She / He is from ... .',
                  patternZh: '她 / 他来自……',
                  exampleEn: 'She is from Canada.',
                  exampleZh: '她来自加拿大。',
                  tip: '帮两位新朋友找共同话题的超好用衔接句',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 聚会引荐好朋友',
                  subtitleEn: 'Dialogue 1',
                  lines: [
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'You',
                      en: 'Hi Jake! This is my friend, Mia.',
                      zh: '嗨 Jake！这位是我的朋友 Mia。',
                    ),
                    DialogueLine(
                      speaker: 'B',
                      speakerName: 'Jake',
                      en: 'Hi Mia! Nice to meet you.',
                      zh: '嗨 Mia！很高兴认识你。',
                    ),
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'You',
                      en: 'She is from Canada.',
                      zh: '她来自加拿大。',
                    ),
                  ],
                ),
                DialogueScript(
                  title: '对话 2 · 认识新同事',
                  subtitleEn: 'Dialogue 2',
                  lines: [
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'Sophia',
                      en: 'Who is he?',
                      zh: '他是谁呀？',
                    ),
                    DialogueLine(
                      speaker: 'B',
                      speakerName: 'You',
                      en: 'He is my friend, Leo. He is super nice!',
                      zh: '他是我的朋友 Leo。他人特别好！',
                    ),
                  ],
                ),
              ],
            ),
            CourseLesson(
              id: 'social_u1_l3',
              lessonIndex: 3,
              title: 'Lesson 3 状态寒暄',
              subtitleEn: 'How Are You Doing?',
              goalZh: '用地道状态词回应 How are you，并礼貌反问对方近况',
              legacyDay: 3,
              words: [
                StageWord(
                  word: 'fine',
                  phonetic: '/faɪn/',
                  zh: 'adj. 挺好的，不错的',
                  distractors: ['five', 'find', 'line'],
                ),
                StageWord(
                  word: 'great',
                  phonetic: '/ɡreɪt/',
                  zh: 'adj. 太棒了，非常好',
                  distractors: ['green', 'grade', 'late'],
                ),
                StageWord(
                  word: 'busy',
                  phonetic: '/ˈbɪzi/',
                  zh: 'adj. 忙碌的',
                  distractors: ['easy', 'lazy', 'noisy'],
                ),
                StageWord(
                  word: 'tired',
                  phonetic: '/ˈtaɪərd/',
                  zh: 'adj. 累的，疲惫的',
                  distractors: ['tried', 'quiet', 'bored'],
                ),
                StageWord(
                  word: 'today',
                  phonetic: '/təˈdeɪ/',
                  zh: 'adv. 今天',
                  distractors: ['tomorrow', 'tonight', 'Monday'],
                ),
              ],
              patterns: [
                PatternItem(
                  patternEn: 'Are you ... ?',
                  patternZh: '你……吗？',
                  exampleEn: 'Are you busy today?',
                  exampleZh: '你今天忙吗？',
                  tip: '约朋友或开启闲聊前最礼貌的试探句',
                ),
                PatternItem(
                  patternEn: "I'm doing great! How about you?",
                  patternZh: '我过得超棒！你呢？',
                  exampleEn: "I'm doing great today! How about you?",
                  exampleZh: '我今天状态超好！你呢？',
                  tip: '用 How about you? 把话球自然抛回给对方',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 茶水间日常寒暄',
                  subtitleEn: 'Dialogue 1',
                  lines: [
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'Emma',
                      en: 'Hey! How are you today?',
                      zh: '嘿！你今天怎么样？',
                    ),
                    DialogueLine(
                      speaker: 'B',
                      speakerName: 'You',
                      en: "I'm doing great! How about you?",
                      zh: '我状态挺棒的！你呢？',
                    ),
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'Emma',
                      en: 'A little tired, today is busy!',
                      zh: '有一点累，今天挺忙的！',
                    ),
                  ],
                ),
                DialogueScript(
                  title: '对话 2 · 下班前约空档',
                  subtitleEn: 'Dialogue 2',
                  lines: [
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'You',
                      en: 'Are you busy today?',
                      zh: '你今天忙吗？',
                    ),
                    DialogueLine(
                      speaker: 'B',
                      speakerName: 'Jake',
                      en: "Not really, I'm fine! What's up?",
                      zh: '不怎么忙，我挺空的！怎么啦？',
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        CourseUnit(
          unitIndex: 2,
          title: 'Unit 2 约饭与兴趣闲聊',
          bannerColorValue: 0xFFFF9F43,
          lessons: [
            CourseLesson(
              id: 'social_u2_l1',
              lessonIndex: 4,
              title: 'Lesson 4 约饭与饥饿感',
              subtitleEn: 'Grabbing Lunch',
              goalZh: '像流利说示范课一样自然约午饭、聊早饭吃了什么',
              legacyDay: 4,
              words: [
                StageWord(
                  word: 'hungry',
                  phonetic: '/ˈhʌŋɡri/',
                  zh: 'adj. 饥饿的',
                  distractors: ['angry', 'hurry', 'happy'],
                ),
                StageWord(
                  word: 'full',
                  phonetic: '/fʊl/',
                  zh: 'adj. 饱的；满的',
                  distractors: ['fall', 'feel', 'cool'],
                ),
                StageWord(
                  word: 'breakfast',
                  phonetic: '/ˈbrekfəst/',
                  zh: 'n. 早餐',
                  distractors: ['lunch', 'dinner', 'coffee'],
                ),
                StageWord(
                  word: 'lunch',
                  phonetic: '/lʌntʃ/',
                  zh: 'n. 午餐',
                  distractors: ['bunch', 'brunch', 'snack'],
                ),
                StageWord(
                  word: 'now',
                  phonetic: '/naʊ/',
                  zh: 'adv. 现在',
                  distractors: ['new', 'know', 'low'],
                ),
              ],
              patterns: [
                PatternItem(
                  patternEn: 'Shall we go for ... now?',
                  patternZh: '我们现在去吃/喝……好吗？',
                  exampleEn: 'Shall we go for lunch now?',
                  exampleZh: '我们现在去吃午饭吗？',
                  tip: 'Shall we... 是非常温和体面的提议句型',
                ),
                PatternItem(
                  patternEn: 'What did you have for ... ?',
                  patternZh: '你（早/午/晚餐）吃了什么？',
                  exampleEn: 'What did you have for breakfast?',
                  exampleZh: '你早餐吃了什么？',
                  tip: '口语里吃三餐最地道动词是 have 而不是 eat',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 中午约饭',
                  subtitleEn: 'Dialogue 1',
                  lines: [
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'Oliver',
                      en: 'Shall we go for lunch now?',
                      zh: '我们现在去吃午饭吗？',
                    ),
                    DialogueLine(
                      speaker: 'B',
                      speakerName: 'You',
                      en: "I'm not hungry. I'm still full!",
                      zh: '我不饿，我还饱着呢！',
                    ),
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'Oliver',
                      en: 'What did you have for breakfast?',
                      zh: '你早餐吃了什么呀？',
                    ),
                    DialogueLine(
                      speaker: 'B',
                      speakerName: 'You',
                      en: 'A big sandwich and hot coffee!',
                      zh: '一个大三明治和热咖啡！',
                    ),
                  ],
                ),
              ],
            ),
            CourseLesson(
              id: 'social_u2_l2',
              lessonIndex: 5,
              title: 'Lesson 5 聊聊喜欢的动物',
              subtitleEn: 'Favorite Animals',
              goalZh: '围绕最喜欢的宠物与动物轻松打开破冰话匣子',
              legacyDay: 5,
              words: [
                StageWord(
                  word: 'animal',
                  phonetic: '/ˈænɪml/',
                  zh: 'n. 动物',
                  distractors: ['apple', 'answer', 'autumn'],
                ),
                StageWord(
                  word: 'dog',
                  phonetic: '/dɔːɡ/',
                  zh: 'n. 狗',
                  distractors: ['dig', 'bag', 'fog'],
                ),
                StageWord(
                  word: 'cat',
                  phonetic: '/kæt/',
                  zh: 'n. 猫',
                  distractors: ['hat', 'cup', 'cut'],
                ),
                StageWord(
                  word: 'favorite',
                  phonetic: '/ˈfeɪvərɪt/',
                  zh: 'adj. 最喜爱的',
                  distractors: ['famous', 'friendly', 'funny'],
                ),
                StageWord(
                  word: 'cute',
                  phonetic: '/kjuːt/',
                  zh: 'adj. 可爱的',
                  distractors: ['cool', 'quiet', 'kind'],
                ),
              ],
              patterns: [
                PatternItem(
                  patternEn: "What's your favorite ... ?",
                  patternZh: '你最喜欢的……是什么？',
                  exampleEn: "What's your favorite animal?",
                  exampleZh: '你最喜欢什么动物？',
                  tip: '聊天破冰必背神句，后面可换 food / movie / sport / fruit',
                ),
                PatternItem(
                  patternEn: 'My favorite ... is ... .',
                  patternZh: '我最喜爱的……是……',
                  exampleEn: 'My favorite animal is the dog.',
                  exampleZh: '我最喜爱的动物是狗。',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 聊聊宠物喜好',
                  subtitleEn: 'Dialogue 1',
                  lines: [
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'Lily',
                      en: "What's your favorite animal?",
                      zh: '你最喜欢什么动物？',
                    ),
                    DialogueLine(
                      speaker: 'B',
                      speakerName: 'You',
                      en: 'My favorite animal is the dog. Dogs are so cute!',
                      zh: '我最喜欢的动物是狗。小狗太可爱了！',
                    ),
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'Lily',
                      en: 'I love cats! My cat sleeps all day.',
                      zh: '我喜欢猫！我家猫睡一整天。',
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  static CourseBook _buildWeatherBook() {
    return const CourseBook(
      id: 'weather_chat',
      title: '天气（精校版）',
      subtitle: '在谈论天气的场景中，掌握好天气与坏天气的地道表达',
      category: '通用',
      levelTag: '零基础 A0',
      coverEmoji: '🌤️',
      primaryColorValue: 0xFF38A3FF,
      secondaryColorValue: 0xFF96D4FF,
      units: [
        CourseUnit(
          unitIndex: 1,
          title: 'Unit 1 聊聊好天气与坏天气',
          bannerColorValue: 0xFF38A3FF,
          lessons: [
            CourseLesson(
              id: 'weather_u1_l1',
              lessonIndex: 1,
              title: 'Lesson 1 晴天与温暖好天气',
              subtitleEn: 'Sunny & Warm Days',
              goalZh: '在谈论天气的场景中，自然夸赞温暖晴朗的好天气',
              legacyDay: 6,
              words: [
                StageWord(
                  word: 'weather',
                  phonetic: '/ˈweðər/',
                  zh: 'n. 天气',
                  distractors: ['water', 'winter', 'waiter'],
                ),
                StageWord(
                  word: 'warm',
                  phonetic: '/wɔːrm/',
                  zh: 'adj. 温暖的',
                  distractors: ['cold', 'wind', 'work'],
                ),
                StageWord(
                  word: 'sunny',
                  phonetic: '/ˈsʌni/',
                  zh: 'adj. 晴朗的',
                  distractors: ['funny', 'rainy', 'snowy'],
                ),
                StageWord(
                  word: 'outside',
                  phonetic: '/ˌaʊtˈsaɪd/',
                  zh: 'adv. 在外面',
                  distractors: ['inside', 'online', 'around'],
                ),
                StageWord(
                  word: 'walk',
                  phonetic: '/wɔːk/',
                  zh: 'n./v. 散步，走路',
                  distractors: ['talk', 'work', 'wake'],
                ),
              ],
              patterns: [
                PatternItem(
                  patternEn: 'The weather is ... today!',
                  patternZh: '今天天气……！',
                  exampleEn: 'The weather is nice and warm today!',
                  exampleZh: '今天天气又好又温暖！',
                  tip: 'nice and warm 是欧美口语超地道的连用，表示“暖洋洋很舒服”',
                ),
                PatternItem(
                  patternEn: "It's a ... day!",
                  patternZh: '真是……的一天！',
                  exampleEn: "It's a sunny day! Let's take a walk outside.",
                  exampleZh: '今天是个大晴天！咱们出去散步吧。',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 阳光午后邀约',
                  subtitleEn: 'Dialogue 1',
                  lines: [
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'Emma',
                      en: 'How is the weather outside?',
                      zh: '外面天气怎么样？',
                    ),
                    DialogueLine(
                      speaker: 'B',
                      speakerName: 'You',
                      en: "It's a sunny day, nice and warm!",
                      zh: '是个大晴天，又好又暖和！',
                    ),
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'Emma',
                      en: "Awesome! Let's go for a walk.",
                      zh: '太棒啦！咱们去散散步吧。',
                    ),
                  ],
                ),
                DialogueScript(
                  title: '对话 2 · 电梯间天气寒暄',
                  subtitleEn: 'Dialogue 2',
                  lines: [
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'Oliver',
                      en: 'Lovely weather today, right?',
                      zh: '今天天气真好，对吧？',
                    ),
                    DialogueLine(
                      speaker: 'B',
                      speakerName: 'You',
                      en: 'Yes! Warm and sunny at last.',
                      zh: '是呀！总算暖和又晴朗了。',
                    ),
                  ],
                ),
              ],
            ),
            CourseLesson(
              id: 'weather_u1_l2',
              lessonIndex: 2,
              title: 'Lesson 2 下雨与降温提醒',
              subtitleEn: 'Rainy & Cold Weather',
              goalZh: '谈论下雨、刮风降温，并贴心提醒朋友带伞加衣',
              legacyDay: 7,
              words: [
                StageWord(
                  word: 'rain',
                  phonetic: '/reɪn/',
                  zh: 'n./v. 雨；下雨',
                  distractors: ['train', 'pain', 'main'],
                ),
                StageWord(
                  word: 'umbrella',
                  phonetic: '/ʌmˈbrelə/',
                  zh: 'n. 雨伞',
                  distractors: ['camera', 'banana', 'jacket'],
                ),
                StageWord(
                  word: 'cold',
                  phonetic: '/koʊld/',
                  zh: 'adj. 寒冷的',
                  distractors: ['cool', 'gold', 'hold'],
                ),
                StageWord(
                  word: 'windy',
                  phonetic: '/ˈwɪndi/',
                  zh: 'adj. 刮风的',
                  distractors: ['window', 'winter', 'cloudy'],
                ),
                StageWord(
                  word: 'coat',
                  phonetic: '/koʊt/',
                  zh: 'n. 外套，大衣',
                  distractors: ['boat', 'hat', 'shoe'],
                ),
              ],
              patterns: [
                PatternItem(
                  patternEn: "Don't forget your ... !",
                  patternZh: '别忘了带你的……！',
                  exampleEn: "It looks like rain. Don't forget your umbrella!",
                  exampleZh: '看起来要下雨了，别忘了带伞！',
                ),
                PatternItem(
                  patternEn: "It's getting ... outside.",
                  patternZh: '外面变得越来越……了。',
                  exampleEn: "It's getting cold and windy outside.",
                  exampleZh: '外面越来越冷、风也大了。',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 出门前提醒带伞',
                  subtitleEn: 'Dialogue 1',
                  lines: [
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'Sophia',
                      en: "It's getting windy outside. Is it going to rain?",
                      zh: '外面起风了，是要下雨了吗？',
                    ),
                    DialogueLine(
                      speaker: 'B',
                      speakerName: 'You',
                      en: "Yes! Don't forget your umbrella and coat.",
                      zh: '是呀！别忘了带你的雨伞和外套。',
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  static CourseBook _buildDailyLifeBook() {
    return const CourseBook(
      id: 'daily_life_100',
      title: '衣食住行·高频句式',
      subtitle: '买水果超市采购、点咖啡、买衣服与日常出行',
      category: '通用',
      industryGroup: '餐饮 / 生活服务',
      levelTag: '零基础高频',
      coverEmoji: '🍊',
      primaryColorValue: 0xFFF77F00,
      secondaryColorValue: 0xFFFFBF69,
      units: [
        CourseUnit(
          unitIndex: 1,
          title: 'Unit 1 超市买水果与咖啡点单',
          bannerColorValue: 0xFFF77F00,
          lessons: [
            CourseLesson(
              id: 'daily_u1_l1',
              lessonIndex: 1,
              title: 'Lesson 1 买水果与问价格',
              subtitleEn: 'Buying Fresh Fruit',
              goalZh: '轻松说出常见水果名称并询问价格、新鲜度',
              legacyDay: 8,
              words: [
                StageWord(
                  word: 'orange',
                  phonetic: '/ˈɔːrɪndʒ/',
                  zh: 'n. 橙子；柑橘',
                  distractors: ['apple', 'onion', 'order'],
                ),
                StageWord(
                  word: 'apple',
                  phonetic: '/ˈæpl/',
                  zh: 'n. 苹果',
                  distractors: ['april', 'table', 'bottle'],
                ),
                StageWord(
                  word: 'banana',
                  phonetic: '/bəˈnænə/',
                  zh: 'n. 香蕉',
                  distractors: ['butter', 'bread', 'berry'],
                ),
                StageWord(
                  word: 'sweet',
                  phonetic: '/swiːt/',
                  zh: 'adj. 甜的',
                  distractors: ['street', 'smart', 'short'],
                ),
                StageWord(
                  word: 'price',
                  phonetic: '/praɪs/',
                  zh: 'n. 价格',
                  distractors: ['piece', 'place', 'prize'],
                ),
              ],
              patterns: [
                PatternItem(
                  patternEn: 'How much are these ... ?',
                  patternZh: '这些……多少钱？',
                  exampleEn: 'How much are these oranges?',
                  exampleZh: '这些橙子多少钱？',
                ),
                PatternItem(
                  patternEn: 'Are they fresh and sweet?',
                  patternZh: '它们新鲜又甜吗？',
                  exampleEn: 'These apples look great! Are they sweet?',
                  exampleZh: '这些苹果看着真棒！甜不甜呀？',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 果蔬摊挑橙子',
                  subtitleEn: 'Dialogue 1',
                  lines: [
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'You',
                      en: 'Excuse me, how much are these oranges?',
                      zh: '打扰一下，这些橙子多少钱？',
                    ),
                    DialogueLine(
                      speaker: 'B',
                      speakerName: 'Clerk',
                      en: 'Three dollars a pound. They are super sweet!',
                      zh: '三美元一磅，特别甜！',
                    ),
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'You',
                      en: "Great! I'll take four oranges and two apples.",
                      zh: '太棒了！我要四个橙子和两个苹果。',
                    ),
                  ],
                ),
              ],
            ),
            CourseLesson(
              id: 'daily_u1_l2',
              lessonIndex: 2,
              title: 'Lesson 2 咖啡店丝滑点单',
              subtitleEn: 'Ordering Coffee',
              goalZh: '自如选择冰热、杯型与少冰半糖',
              legacyDay: 9,
              words: [
                StageWord(
                  word: 'coffee',
                  phonetic: '/ˈkɔːfi/',
                  zh: 'n. 咖啡',
                  distractors: ['cookie', 'candy', 'office'],
                ),
                StageWord(
                  word: 'iced',
                  phonetic: '/aɪst/',
                  zh: 'adj. 加冰的，冰镇的',
                  distractors: ['nice', 'rice', 'hot'],
                ),
                StageWord(
                  word: 'medium',
                  phonetic: '/ˈmiːdiəm/',
                  zh: 'adj. 中号的，中杯的',
                  distractors: ['large', 'small', 'modern'],
                ),
                StageWord(
                  word: 'sugar',
                  phonetic: '/ˈʃʊɡər/',
                  zh: 'n. 糖',
                  distractors: ['salad', 'water', 'super'],
                ),
                StageWord(
                  word: 'here',
                  phonetic: '/hɪr/',
                  zh: 'adv. 在这里（堂食）',
                  distractors: ['hear', 'hair', 'near'],
                ),
              ],
              patterns: [
                PatternItem(
                  patternEn: 'Could I get a ... , please?',
                  patternZh: '麻烦给我来一杯/份……好吗？',
                  exampleEn: 'Could I get a medium iced coffee, please?',
                  exampleZh: '麻烦给我来一杯中杯冰咖啡好吗？',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 点一杯少糖冰咖啡',
                  subtitleEn: 'Dialogue 1',
                  lines: [
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'Barista',
                      en: 'Hi! What can I get for you today?',
                      zh: '嗨！今天想喝点什么？',
                    ),
                    DialogueLine(
                      speaker: 'B',
                      speakerName: 'You',
                      en: 'Could I get a medium iced coffee, less sugar?',
                      zh: '能给我来一杯中杯冰咖啡、少糖吗？',
                    ),
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'Barista',
                      en: 'Sure! For here or to go?',
                      zh: '没问题！堂食还是带走？',
                    ),
                    DialogueLine(
                      speaker: 'B',
                      speakerName: 'You',
                      en: 'To go, please. Thank you!',
                      zh: '带走，谢谢！',
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  static CourseBook _buildTravelBook() {
    return const CourseBook(
      id: 'travel_abroad',
      title: '出国旅游（精校版）',
      subtitle: '机场值机过海关、酒店办理入住、街头问路与买单',
      category: '海外出行',
      industryGroup: '酒店 / 旅游',
      levelTag: 'A0-A1 必备',
      coverEmoji: '✈️',
      primaryColorValue: 0xFF00B4D8,
      secondaryColorValue: 0xFF90E0EF,
      units: [
        CourseUnit(
          unitIndex: 1,
          title: 'Unit 1 机场通关与酒店入住',
          bannerColorValue: 0xFF00B4D8,
          lessons: [
            CourseLesson(
              id: 'travel_u1_l1',
              lessonIndex: 1,
              title: 'Lesson 1 机场值机与选座',
              subtitleEn: 'Airport Check-in',
              goalZh: '递交护照、托运行李并选一个靠窗或靠过道座位',
              legacyDay: 10,
              words: [
                StageWord(
                  word: 'passport',
                  phonetic: '/ˈpæspɔːrt/',
                  zh: 'n. 护照',
                  distractors: ['ticket', 'airport', 'pocket'],
                ),
                StageWord(
                  word: 'window',
                  phonetic: '/ˈwɪndoʊ/',
                  zh: 'n. 窗户（靠窗座）',
                  distractors: ['windy', 'winter', 'pillow'],
                ),
                StageWord(
                  word: 'aisle',
                  phonetic: '/aɪl/',
                  zh: 'n. 过道（靠过道座）',
                  distractors: ['island', 'smile', 'mile'],
                ),
                StageWord(
                  word: 'bag',
                  phonetic: '/bæɡ/',
                  zh: 'n. 包，行李箱',
                  distractors: ['big', 'bus', 'bed'],
                ),
                StageWord(
                  word: 'gate',
                  phonetic: '/ɡeɪt/',
                  zh: 'n. 登机口',
                  distractors: ['game', 'date', 'late'],
                ),
              ],
              patterns: [
                PatternItem(
                  patternEn: 'Could I have a ... seat?',
                  patternZh: '能给我一个……座位吗？',
                  exampleEn: 'Could I have a window seat, please?',
                  exampleZh: '请问能给我一个靠窗的座位吗？',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 柜台办理登机牌',
                  subtitleEn: 'Dialogue 1',
                  lines: [
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'Staff',
                      en: 'May I see your passport, please?',
                      zh: '请问能看一下您的护照吗？',
                    ),
                    DialogueLine(
                      speaker: 'B',
                      speakerName: 'You',
                      en: 'Here you go. Could I have an aisle seat?',
                      zh: '给您。请问能给我靠过道的座位吗？',
                    ),
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'Staff',
                      en: 'Sure! Your boarding gate is Gate 12.',
                      zh: '好的！您的登机口是 12 号登机口。',
                    ),
                  ],
                ),
              ],
            ),
            CourseLesson(
              id: 'travel_u1_l2',
              lessonIndex: 2,
              title: 'Lesson 2 酒店入住与问早餐',
              subtitleEn: 'Hotel Check-in',
              goalZh: '顺利报预订名字拿房卡，问清早餐时间和 Wi-Fi',
              legacyDay: 11,
              words: [
                StageWord(
                  word: 'room',
                  phonetic: '/ruːm/',
                  zh: 'n. 房间',
                  distractors: ['road', 'roof', 'rule'],
                ),
                StageWord(
                  word: 'reservation',
                  phonetic: '/ˌrezərˈveɪʃn/',
                  zh: 'n. 预订',
                  distractors: ['station', 'vacation', 'question'],
                ),
                StageWord(
                  word: 'key',
                  phonetic: '/kiː/',
                  zh: 'n. 钥匙，房卡',
                  distractors: ['tea', 'fee', 'sea'],
                ),
                StageWord(
                  word: 'password',
                  phonetic: '/ˈpæswɜːrd/',
                  zh: 'n. 密码',
                  distractors: ['passport', 'postcard', 'forward'],
                ),
              ],
              patterns: [
                PatternItem(
                  patternEn: 'I have a reservation under ... .',
                  patternZh: '我有预订，预订人名字是……',
                  exampleEn: 'Hi, I have a reservation under Alex.',
                  exampleZh: '您好，我有预订，名字是 Alex。',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 前台拿房卡问 Wi-Fi',
                  subtitleEn: 'Dialogue 1',
                  lines: [
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'You',
                      en: 'Hi! I have a reservation under Alex.',
                      zh: '您好！我有预订，名字是 Alex。',
                    ),
                    DialogueLine(
                      speaker: 'B',
                      speakerName: 'Front Desk',
                      en: 'Welcome! Here is your room key.',
                      zh: '欢迎入住！这是您的房卡。',
                    ),
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'You',
                      en: 'Thanks! What is the Wi-Fi password?',
                      zh: '谢谢！请问 Wi-Fi 密码是多少？',
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  static CourseBook _buildFitnessBook() {
    return const CourseBook(
      id: 'fitness_health',
      title: '运动健身（精校版）',
      subtitle: '健身房器械共用、跑步打卡、减脂控糖与运动恢复',
      category: '通用',
      industryGroup: '餐饮 / 生活服务',
      levelTag: 'A1 活力生活',
      coverEmoji: '🏃‍♀️',
      primaryColorValue: 0xFF10B981,
      secondaryColorValue: 0xFF6EE7B7,
      units: [
        CourseUnit(
          unitIndex: 1,
          title: 'Unit 1 健身房礼貌交流',
          bannerColorValue: 0xFF10B981,
          lessons: [
            CourseLesson(
              id: 'fit_u1_l1',
              lessonIndex: 1,
              title: 'Lesson 1 询问器械与组数',
              subtitleEn: 'Sharing Gym Equipment',
              goalZh: '礼貌询问器械是否有人用、还剩几组',
              legacyDay: 12,
              words: [
                StageWord(
                  word: 'workout',
                  phonetic: '/ˈwɜːrkaʊt/',
                  zh: 'n. 锻炼，健身',
                  distractors: ['weekend', 'walkway', 'weather'],
                ),
                StageWord(
                  word: 'machine',
                  phonetic: '/məˈʃiːn/',
                  zh: 'n. 器械，机器',
                  distractors: ['magazine', 'medicine', 'minute'],
                ),
                StageWord(
                  word: 'set',
                  phonetic: '/set/',
                  zh: 'n. （健身）一组',
                  distractors: ['sit', 'sat', 'seat'],
                ),
                StageWord(
                  word: 'rest',
                  phonetic: '/rest/',
                  zh: 'v./n. 休息',
                  distractors: ['test', 'best', 'west'],
                ),
              ],
              patterns: [
                PatternItem(
                  patternEn: 'Are you using this ... ?',
                  patternZh: '请问你正在用这台……吗？',
                  exampleEn: 'Excuse me, are you using this machine?',
                  exampleZh: '打扰一下，这台器械你正在用吗？',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 健身房轮流练',
                  subtitleEn: 'Dialogue 1',
                  lines: [
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'You',
                      en: 'Hey, are you using this machine?',
                      zh: '嗨，请问这台器械你在用吗？',
                    ),
                    DialogueLine(
                      speaker: 'B',
                      speakerName: 'Jake',
                      en: 'Just one last set! Then it is all yours.',
                      zh: '就剩最后一组！练完就归你啦。',
                    ),
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'You',
                      en: 'No rush, take your time!',
                      zh: '不急，你慢慢练！',
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  static CourseBook _buildEmotionOpinionBook() {
    return const CourseBook(
      id: 'emotion_opinion',
      title: '情绪与观点表达',
      subtitle: '开心惊喜、压力吐槽、礼貌赞同与委婉表达不同看法',
      category: '通用',
      levelTag: 'A1-A2 进阶',
      coverEmoji: '💬',
      primaryColorValue: 0xFF8B5CF6,
      secondaryColorValue: 0xFFC4B5FD,
      units: [
        CourseUnit(
          unitIndex: 1,
          title: 'Unit 1 真实情绪与观点互动',
          bannerColorValue: 0xFF8B5CF6,
          lessons: [
            CourseLesson(
              id: 'emo_u1_l1',
              lessonIndex: 1,
              title: 'Lesson 1 惊喜、赞同与委婉不同意',
              subtitleEn: 'Feelings & Opinions',
              goalZh: '摆脱只会说 Yes/Good，用地道短句表达态度与情绪',
              legacyDay: 13,
              words: [
                StageWord(
                  word: 'excited',
                  phonetic: '/ɪkˈsaɪtɪd/',
                  zh: 'adj. 兴奋的，期待的',
                  distractors: ['tired', 'worried', 'surprised'],
                ),
                StageWord(
                  word: 'agree',
                  phonetic: '/əˈɡriː/',
                  zh: 'v. 同意，赞成',
                  distractors: ['again', 'angry', 'afraid'],
                ),
                StageWord(
                  word: 'point',
                  phonetic: '/pɔɪnt/',
                  zh: 'n. 观点，要点',
                  distractors: ['paint', 'part', 'plan'],
                ),
                StageWord(
                  word: 'honestly',
                  phonetic: '/ˈɑːnɪstli/',
                  zh: 'adv. 老实说，坦白讲',
                  distractors: ['usually', 'finally', 'quickly'],
                ),
              ],
              patterns: [
                PatternItem(
                  patternEn: 'That makes sense, but ...',
                  patternZh: '有道理，不过……',
                  exampleEn: 'That makes sense, but I prefer a quiet place.',
                  exampleZh: '有道理，不过我更喜欢安静点的地方。',
                  tip: '先肯定对方再说自己想法，老外最受用的高情商句式',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 讨论周末去哪玩',
                  subtitleEn: 'Dialogue 1',
                  lines: [
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'Sophia',
                      en: "I'm so excited for Friday! Let's go to that club.",
                      zh: '好期待周五呀！咱们去那家俱乐部吧。',
                    ),
                    DialogueLine(
                      speaker: 'B',
                      speakerName: 'You',
                      en: 'Good point, but honestly I prefer a quiet cafe.',
                      zh: '好主意，不过老实说我更想去安静的咖啡馆。',
                    ),
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'Sophia',
                      en: 'I agree! Coffee sounds much better.',
                      zh: '我同意！喝咖啡听起来棒多了。',
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  static CourseBook _buildProgrammerBook() {
    return const CourseBook(
      id: 'programmer_it',
      title: '程序员英语（精校版）',
      subtitle: '每日英文站会、Code Review、修 Bug 排期与远程协作',
      category: '职场提升',
      industryGroup: '互联网 / AI',
      levelTag: 'IT 职场实战',
      coverEmoji: '💻',
      primaryColorValue: 0xFF3B82F6,
      secondaryColorValue: 0xFF93C5FD,
      units: [
        CourseUnit(
          unitIndex: 1,
          title: 'Unit 1 每日站会与开发协作',
          bannerColorValue: 0xFF3B82F6,
          lessons: [
            CourseLesson(
              id: 'dev_u1_l1',
              lessonIndex: 1,
              title: 'Lesson 1 英文站会汇报进度',
              subtitleEn: 'Daily Standup Sync',
              goalZh: '三句话讲清昨天完成了什么、今天做什么、有没有卡点',
              legacyDay: 14,
              words: [
                StageWord(
                  word: 'feature',
                  phonetic: '/ˈfiːtʃər/',
                  zh: 'n. 功能特性',
                  distractors: ['future', 'figure', 'folder'],
                ),
                StageWord(
                  word: 'fix',
                  phonetic: '/fɪks/',
                  zh: 'v. 修复，解决',
                  distractors: ['mix', 'six', 'fit'],
                ),
                StageWord(
                  word: 'issue',
                  phonetic: '/ˈɪʃuː/',
                  zh: 'n. 问题，故障单',
                  distractors: ['idea', 'item', 'input'],
                ),
                StageWord(
                  word: 'deploy',
                  phonetic: '/dɪˈplɔɪ/',
                  zh: 'v. 部署，上线',
                  distractors: ['delay', 'design', 'decide'],
                ),
                StageWord(
                  word: 'blocker',
                  phonetic: '/ˈblɑːkər/',
                  zh: 'n. 阻碍，卡点',
                  distractors: ['browser', 'builder', 'buffer'],
                ),
              ],
              patterns: [
                PatternItem(
                  patternEn: "Today I'm working on ... .",
                  patternZh: '今天我正在做……',
                  exampleEn: "Today I'm working on fixing the login issue.",
                  exampleZh: '今天我在修复登录问题。',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 早会 30 秒极速同步',
                  subtitleEn: 'Dialogue 1',
                  lines: [
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'Sophia',
                      en: 'Morning! Any updates or blockers today?',
                      zh: '早！今天有什么进展或卡点吗？',
                    ),
                    DialogueLine(
                      speaker: 'B',
                      speakerName: 'You',
                      en: 'I finished the new feature and will deploy it today. No blockers!',
                      zh: '我做完了新功能，今天部署上线，没有卡点！',
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  static CourseBook _buildForeignTradeBook() {
    return const CourseBook(
      id: 'foreign_trade',
      title: '高频句式·外贸 100 句',
      subtitle: '客户询盘报价、寄送样品、交货期协商与订单跟进',
      category: '职场提升',
      industryGroup: '采购 / 贸易',
      levelTag: '商务外贸必备',
      coverEmoji: '🚢',
      primaryColorValue: 0xFF0F766E,
      secondaryColorValue: 0xFF5EEAD4,
      units: [
        CourseUnit(
          unitIndex: 1,
          title: 'Unit 1 询盘报价与寄样沟通',
          bannerColorValue: 0xFF0F766E,
          lessons: [
            CourseLesson(
              id: 'trade_u1_l1',
              lessonIndex: 1,
              title: 'Lesson 1 报价与寄送样品',
              subtitleEn: 'Quotes & Samples',
              goalZh: '专业回复海外客户报价询问并安排样品寄送',
              legacyDay: 15,
              words: [
                StageWord(
                  word: 'sample',
                  phonetic: '/ˈsæmpl/',
                  zh: 'n. 样品',
                  distractors: ['simple', 'single', 'symbol'],
                ),
                StageWord(
                  word: 'order',
                  phonetic: '/ˈɔːrdər/',
                  zh: 'n./v. 订单；订购',
                  distractors: ['offer', 'other', 'owner'],
                ),
                StageWord(
                  word: 'discount',
                  phonetic: '/ˈdɪskaʊnt/',
                  zh: 'n. 折扣',
                  distractors: ['distance', 'account', 'amount'],
                ),
                StageWord(
                  word: 'delivery',
                  phonetic: '/dɪˈlɪvəri/',
                  zh: 'n. 交货，配送',
                  distractors: ['discovery', 'directory', 'decision'],
                ),
              ],
              patterns: [
                PatternItem(
                  patternEn: 'We can offer a ... discount for bulk orders.',
                  patternZh: '大批量订单我们可以提供……折扣。',
                  exampleEn: 'We can offer a nice discount for bulk orders.',
                  exampleZh: '大批量订单我们可以给到很棒的折扣。',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 展会接待海外买家',
                  subtitleEn: 'Dialogue 1',
                  lines: [
                    DialogueLine(
                      speaker: 'A',
                      speakerName: 'Oliver',
                      en: 'Could you send us a sample first?',
                      zh: '你们能先给我们寄个样品吗？',
                    ),
                    DialogueLine(
                      speaker: 'B',
                      speakerName: 'You',
                      en: 'Of course! Delivery takes about five days.',
                      zh: '当然可以！寄达大约需要五天。',
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  /// Preserves the entire 180-Day Complete Journey as a switchable system textbook!
  static CourseBook _buildClassic180Book(
    List<Lesson> legacyLessons,
    Map<int, LessonStage> curatedStages180,
  ) {
    final units = <CourseUnit>[];
    const unitColors = [
      0xFF2CB67D,
      0xFF38A3FF,
      0xFFF77F00,
      0xFF8B5CF6,
      0xFFEC4899,
      0xFF0F766E,
    ];

    for (final m in Roadmap180.months) {
      final startDay = (m.month - 1) * 30 + 1;
      final endDay = m.month * 30;
      final mLessons = legacyLessons
          .where((l) => l.day >= startDay && l.day <= endDay)
          .map((l) {
        final st = curatedStages180[l.day] ?? Roadmap180.buildDefaultStage1(l);
        final patterns = st.sentences
            .take(2)
            .map((s) => PatternItem(
                  patternEn: s.en,
                  patternZh: s.zh,
                  exampleEn: s.swapEn.isNotEmpty ? s.swapEn : s.en,
                  exampleZh: s.swapZh.isNotEmpty ? s.swapZh : s.zh,
                  tip: s.tip,
                ))
            .toList();
        final lines = <DialogueLine>[
          if (l.openingLineEn.isNotEmpty)
            DialogueLine(
              speaker: 'A',
              speakerName: 'Tutor',
              en: l.openingLineEn,
              zh: l.openingLineZh,
            ),
          for (int i = 0; i < st.sentences.length; i++)
            DialogueLine(
              speaker: i.isEven ? 'B' : 'A',
              speakerName: i.isEven ? 'You' : 'Tutor',
              en: st.sentences[i].en,
              zh: st.sentences[i].zh,
            ),
        ];
        return CourseLesson(
          id: 'r180_d${l.day}',
          lessonIndex: l.day,
          title: 'Day ${l.day} ${l.title}',
          subtitleEn: l.subtitle,
          goalZh: l.goalZh,
          legacyDay: l.day,
          words: st.words,
          patterns: patterns,
          dialogues: [
            DialogueScript(
              title: '对话 1 · ${l.scenarioTitle}',
              subtitleEn: 'Dialogue 1',
              lines: lines,
            ),
          ],
        );
      }).toList();

      if (mLessons.isNotEmpty) {
        units.add(CourseUnit(
          unitIndex: m.month,
          title: m.title,
          bannerColorValue: unitColors[(m.month - 1) % unitColors.length],
          lessons: mLessons,
        ));
      }
    }

    return CourseBook(
      id: 'roadmap_180',
      title: '180 天全能口语通关',
      subtitle: '6 个月从零基础破冰一路进阶到自由深聊（完整 180 课）',
      category: '通用',
      levelTag: 'A0 → B2 全集',
      coverEmoji: '🏆',
      primaryColorValue: 0xFF6366F1,
      secondaryColorValue: 0xFFA5B4FC,
      units: units,
    );
  }

  // ---- Fun Mini-Dramas for Roleplay Dubbing Show (🎬 情景小短剧 · 角色配音秀) ----

  static const List<MiniDramaScript> miniDramas = [
    MiniDramaScript(
      id: 'drama_coffee_name',
      title: '星巴克写错名字乌龙',
      tagZh: '搞笑日常 · 4 句轻松配',
      emoji: '☕',
      roleA: '店员 Jake',
      roleB: '顾客 You',
      lines: [
        DialogueLine(
          speaker: 'A',
          speakerName: '店员 Jake',
          en: 'One iced latte for... Alien?!',
          zh: '一杯冰拿铁，给……外星人（Alien）？！',
        ),
        DialogueLine(
          speaker: 'B',
          speakerName: '顾客 You',
          en: 'Haha, I think that is mine! My name is Allen.',
          zh: '哈哈，我想那是我的！我叫 Allen。',
        ),
        DialogueLine(
          speaker: 'A',
          speakerName: '店员 Jake',
          en: 'Oh, my bad! Welcome to Earth, Allen!',
          zh: '噢我的锅！欢迎来到地球，Allen！',
        ),
        DialogueLine(
          speaker: 'B',
          speakerName: '顾客 You',
          en: 'Good one! Have a great day!',
          zh: '这梗不错！祝你今天愉快！',
        ),
      ],
    ),
    MiniDramaScript(
      id: 'drama_elevator_weather',
      title: '电梯偶遇外国邻居破冰',
      tagZh: '社交破冰 · 零压力',
      emoji: '🏢',
      roleA: '邻居 Emma',
      roleB: '我 You',
      lines: [
        DialogueLine(
          speaker: 'A',
          speakerName: '邻居 Emma',
          en: 'Morning! Crazy rain outside today, right?',
          zh: '早呀！今天外面雨下得太猛了，对吧？',
        ),
        DialogueLine(
          speaker: 'B',
          speakerName: '我 You',
          en: 'Tell me about it! My shoes are soaked.',
          zh: '可不是嘛！我的鞋都湿透了。',
        ),
        DialogueLine(
          speaker: 'A',
          speakerName: '邻居 Emma',
          en: 'Hopefully tomorrow will be nice and sunny!',
          zh: '希望明天能阳光明媚！',
        ),
        DialogueLine(
          speaker: 'B',
          speakerName: '我 You',
          en: 'Fingers crossed! See you around!',
          zh: '借你吉言！回头见啦！',
        ),
      ],
    ),
    MiniDramaScript(
      id: 'drama_lost_tourist',
      title: '街头拯救迷路背包客',
      tagZh: '旅行助人 · 超有成就感',
      emoji: '🗺️',
      roleA: '游客 Oliver',
      roleB: '热心市民 You',
      lines: [
        DialogueLine(
          speaker: 'A',
          speakerName: '游客 Oliver',
          en: 'Excuse me! Am I going the right way to the subway?',
          zh: '打扰一下！我去地铁站走的方向对吗？',
        ),
        DialogueLine(
          speaker: 'B',
          speakerName: '热心市民 You',
          en: 'Almost! Turn left at that coffee shop.',
          zh: '快到了！在那家咖啡店左转就行。',
        ),
        DialogueLine(
          speaker: 'A',
          speakerName: '游客 Oliver',
          en: 'You are a lifesaver! Thank you so much!',
          zh: '你真是救星！太感谢你啦！',
        ),
        DialogueLine(
          speaker: 'B',
          speakerName: '热心市民 You',
          en: 'Anytime! Enjoy your trip!',
          zh: '客气啥！旅途愉快！',
        ),
      ],
    ),
  ];

  // ---- Rapid-Fire Street Ambush Challenges (⚡ 老外突袭 · 5秒快问快答) ----

  static const List<QuickReplyChallenge> quickReplies = [
    QuickReplyChallenge(
      promptEn: "Hey! How's it going?",
      promptZh: '嘿！最近怎么样呀？',
      bestReplyEn: 'Pretty good! How about you?',
      bestReplyZh: '挺不错的！你呢？',
      wrongRepliesEn: ['Yes, I am a book.', 'Goodbye yesterday.'],
    ),
    QuickReplyChallenge(
      promptEn: 'For here or to go?',
      promptZh: '（点餐时）在这吃还是打包带走？',
      bestReplyEn: 'To go, please!',
      bestReplyZh: '打包带走，谢谢！',
      wrongRepliesEn: ['I am from China.', 'Nice to meet you.'],
    ),
    QuickReplyChallenge(
      promptEn: 'Thank you so much for your help!',
      promptZh: '非常感谢你的帮忙！',
      bestReplyEn: 'No problem at all! Anytime.',
      bestReplyZh: '完全没事！随时效劳。',
      wrongRepliesEn: ['Sorry, I am late.', 'How much is this?'],
    ),
    QuickReplyChallenge(
      promptEn: 'Shall we go for lunch now?',
      promptZh: '我们现在去吃午饭吗？',
      bestReplyEn: "Sounds great! I'm starving.",
      bestReplyZh: '听起来太棒了！我饿坏了。',
      wrongRepliesEn: ['My name is Alex.', 'Turn left at the bank.'],
    ),
    QuickReplyChallenge(
      promptEn: 'Would you like a window seat or an aisle seat?',
      promptZh: '您想要靠窗座位还是靠过道座位？',
      bestReplyEn: 'A window seat, please.',
      bestReplyZh: '麻烦给我靠窗的座位。',
      wrongRepliesEn: ['Two apples, please.', 'It is raining outside.'],
    ),
    QuickReplyChallenge(
      promptEn: 'Have a wonderful weekend!',
      promptZh: '祝你周末愉快！',
      bestReplyEn: 'Thanks, you too!',
      bestReplyZh: '谢谢，你也是！',
      wrongRepliesEn: ['Where is the restroom?', 'I have a reservation.'],
    ),
  ];
}
