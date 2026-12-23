import '../models/course_models.dart';
import '../models/lesson.dart';
import '../models/stage_models.dart';
import 'roadmap_180.dart';

class IndustryCategory {
  final String groupName;
  final List<String> roles;
  const IndustryCategory(this.groupName, this.roles);
}

/// V4.1 Original EchoPop Course & Recruitment-Grade Industry Catalog:
/// 1) Default #1 Main Path: Complete 180-Day (A0 -> B2) Progressive Snowball Curriculum
///    with 3-day / 10-day / 30-day Spiral Review Stations!
/// 2) 5 Scientific English Categories (分级进阶 / 海外生活生存 / 出国旅行通关 / 通用商务职场 / 口语专项突破)
///    — 100% original content, zero copied competitor titles or sample questions, infinite AI unit continuation!
/// 3) Full Recruitment-App Standard 15 Major Industries × 125+ Specific Job Roles!
class CourseCatalog {
  static const List<String> systemCategories = [
    '全部',
    '分级进阶',
    '海外生活',
    '出国旅行',
    '商务职场',
    '口语专项',
  ];

  /// Full recruitment-platform standard 15 industry categories × 125+ real-world job roles!
  static const List<IndustryCategory> industries = [
    IndustryCategory('互联网 / AI / 软件', [
      '后端开发工程师',
      '前端 / 全栈工程师',
      'iOS / Android / Flutter 开发',
      'AI 大模型与算法工程师',
      '数据分析与数据挖掘',
      '测试开发 / QA 工程师',
      '运维 / DevOps / 云计算',
      '互联网产品经理',
      '游戏策划与游戏开发',
      '技术研发项目经理',
    ]),
    IndustryCategory('电子 / 半导体 / 硬件', [
      '嵌入式软硬件工程师',
      '芯片 IC 设计与验证',
      '硬件电路 / PCB 工程师',
      '通信与射频工程师',
      '物联网 (IoT) 解决方案工程师',
      '自动化与电气工程师',
      '机器人与智能硬件研发',
      '硬件产品经理',
    ]),
    IndustryCategory('外贸 / 跨境电商 / 采购', [
      '外贸业务员 / 海外销售',
      '外贸跟单与单证专员',
      'Amazon 亚马逊跨境运营',
      'TikTok Shop 海外直播与运营',
      'Shopify 独立站运营增长',
      '国际采购与全球买手',
      '跨境供应链管理专家',
      '海外仓与跨境关务专员',
      '国际展会招商与参展代表',
    ]),
    IndustryCategory('市场 / 品牌 / 海外营销', [
      '海外市场推广 (Overseas Marketing)',
      '海外社媒运营 (IG/YouTube/X)',
      '海外红人 / KOL 商务媒介',
      '品牌公关与品牌策划',
      'SEO / SEM 海外广告投放',
      '内容营销与英文文案策划',
      '海外线下活动与展会策划',
      '用户增长运营 (Growth)',
    ]),
    IndustryCategory('销售 / 商务(BD) / 客服', [
      '海外商务拓展 (Global BD)',
      '大客户销售经理 (KA Sales)',
      '售前解决方案工程师',
      '售后技术支持工程师',
      '国际客户服务专员 (Customer Support)',
      '海外渠道代理管理',
      '电话与在线英文客服',
      '客户成功经理 (CSM)',
    ]),
    IndustryCategory('金融 / 银行 / 财务审计', [
      '外企财务会计 / 总账会计',
      '国际审计与内控合规',
      '跨境税务筹划专员',
      '商业银行涉外柜面与客户经理',
      '投资分析与并购顾问',
      '外汇交易与资金管理',
      '保险顾问与财富管理',
      '金融风控分析师',
    ]),
    IndustryCategory('智能制造 / 汽车 / 新能源', [
      '机械结构设计工程师',
      '新能源汽车研发与出海售后',
      '光伏 / 储能海外项目工程师',
      '工厂生产运营与车间主管',
      '质量管理工程师 (QE / SQE)',
      '工艺工程与精益生产 (IE)',
      '模具与数控加工工程师',
      '海外驻厂技术支持',
      '工业设备海外安装调试',
    ]),
    IndustryCategory('医疗健康 / 护理 / 医药', [
      '涉外门诊医生与全科接诊',
      '国际医院 / 海外注册护士 (RN)',
      '牙科诊所与医美咨询接待',
      '药剂师与药房用药指导',
      '医疗器械海外销售与临床支持',
      '生物医药研发与临床试验 (CRA)',
      '康复理疗与心理咨询师',
      '养老照护与健康管理师',
    ]),
    IndustryCategory('酒店 / 旅游 / 民航 / 餐饮', [
      '国际五星酒店前台与礼宾',
      '酒店客房与餐饮部管理',
      '西餐厅服务与领位接待',
      '精品咖啡师与调酒师',
      '西餐厨师与烘焙师后厨沟通',
      '国际航班空乘人员',
      '机场值机与地勤服务',
      '出境游领队与涉外英语导游',
      '海外民宿房东 (Airbnb Host)',
    ]),
    IndustryCategory('教育培训 / 留学 / 科研', [
      '海外留学课堂讨论与小组汇报',
      '留学导师沟通与办公室答疑',
      '国际学术会议英文演讲',
      '国际学校双语教师',
      '对外汉语教师 (教老外学中文)',
      '少儿英语启蒙指导',
      '留学规划与签证顾问',
      '实验室科研协作交流',
    ]),
    IndustryCategory('设计创意 / 影视 / 传媒', [
      'UI / UX 交互与视觉设计师',
      '平面与品牌包装设计师',
      '工业与产品造型设计师',
      '摄影师与视频剪辑导演',
      '3D 建模与动画特效师',
      '服装设计与时尚买手',
      '艺术策展与画廊接待',
      '自媒体博主与海外 Vlog 创作者',
    ]),
    IndustryCategory('建筑工程 / 房产 / 物业', [
      '海外工程总包与现场施工管理',
      '建筑设计师与景观设计师',
      '室内设计与软装陈列',
      '工程造价与招投标专员',
      '海外房产置业顾问 / 房产经纪人',
      '涉外公寓租赁与物业管家',
      '土木与市政基础设施工程师',
      '安全环保工程师 (EHS)',
    ]),
    IndustryCategory('法律 / 咨询 / 人力行政', [
      '涉外律师与国际商事法务',
      '知识产权与海外商标专利专员',
      '管理咨询与战略分析师',
      '外企 HRBP 与海外招聘官',
      '薪酬绩效与外籍员工签证管理',
      '外企高管秘书 / 总裁助理',
      '外企前台行政与外宾接待',
      '商务随行翻译与口译辅助',
    ]),
    IndustryCategory('零售快消 / 美业 / 健身', [
      '机场免税店与奢侈品专柜导购',
      '超市收银与理货导购服务',
      '美发造型师 (与外国顾客沟通发型)',
      '美甲美睫与皮肤管理师',
      '私人健身教练与团课教练',
      '瑜伽 / 普拉提 / 游泳教练',
      '宠物店美容与宠物医院前台',
      '花艺师与礼品定制导购',
    ]),
    IndustryCategory('交通海运 / 物流 / 海外蓝领', [
      '国际货代与海运空运操作',
      '远洋船员与海事港口沟通',
      '海外网约车 (Uber) 与出租车司机',
      '海外快递配送与卡车货运司机',
      '海外房屋装修与木工油漆技师',
      '海外水电暖通维修技师',
      '汽车保养与汽修技师',
      '园林园艺与家政保洁服务',
    ]),
  ];

  /// V4.8: Builds rich, freshly-composed [学 -> 练(6步组句) -> 用(3~4轮多问法问答)] concepts
  /// around today's learned words (4 words => 12~16 unique real-life Q&A turns!).
  /// Never just repeats the main lesson's verbatim dialogue — actively expands each word into new sentences!
  static List<PracticeConcept> resolvePracticeConcepts(CourseLesson lesson) {
    if (lesson.practiceConcepts.isNotEmpty &&
        lesson.practiceConcepts.first.patternDisplay.isNotEmpty) {
      return lesson.practiceConcepts;
    }

    final concepts = <PracticeConcept>[];
    final words = lesson.words.take(4).toList();
    const fallbackWrongs = ['I am from ...', 'See you later', 'Excuse me', 'Thank you'];

    for (int i = 0; i < words.length; i++) {
      final w = words[i];
      final key = w.word.trim().toLowerCase().replaceAll(RegExp(r"[^a-z']"), '');
      final curated = _curatedWordExpansionBank[key];
      if (curated != null) {
        concepts.add(curated);
        continue;
      }

      // Smart expansion for any other word from any textbook or AI-generated unit
      final cleanWord = w.word.trim();
      final pat = i < lesson.patterns.length
          ? lesson.patterns[i]
          : (lesson.patterns.isNotEmpty ? lesson.patterns.first : null);
      final dlgLines = lesson.dialogues.isNotEmpty
          ? lesson.dialogues.first.lines
          : const <DialogueLine>[];

      String baseSent = '';
      String baseZh = '';
      for (final line in dlgLines) {
        if (line.en.toLowerCase().contains(cleanWord.toLowerCase())) {
          baseSent = line.en;
          baseZh = line.zh;
          break;
        }
      }
      if (baseSent.isEmpty && pat != null) {
        baseSent = pat.exampleEn;
        baseZh = pat.exampleZh;
      }
      if (baseSent.isEmpty) {
        baseSent = 'I like $cleanWord very much.';
        baseZh = '我非常喜欢${w.zh}。';
      }

      final tokens = baseSent
          .replaceAll(RegExp(r'[.?!,"]'), '')
          .split(RegExp(r'\s+'))
          .where((t) => t.isNotEmpty)
          .toList();
      final missing = tokens.length >= 3
          ? tokens.take(2).toList()
          : [cleanWord];
      final suffix = tokens.length >= 3
          ? '${tokens.sublist(2).join(' ')}.'
          : '';

      final altSent = 'Could we talk about $cleanWord?';
      final altZh = '我们可以聊聊关于「${w.zh}」吗？';
      final thirdSent = 'I really need $cleanWord today.';
      final thirdZh = '我今天真的很需要「${w.zh}」。';

      final wrongExpr = w.distractors.isNotEmpty
          ? w.distractors.first
          : fallbackWrongs[i % fallbackWrongs.length];

      concepts.add(PracticeConcept(
        situationPromptZh: '在「${lesson.title}」场景中，想表达“${w.zh}”可以用...',
        targetWord: cleanWord,
        targetPosZh: w.zh,
        wrongWord: wrongExpr,
        wrongPosZh: '非本意干扰项',
        patternDisplay: cleanWord,
        patternZh: w.zh,
        fillBlankTemplate: baseSent.replaceFirst(
          RegExp(RegExp.escape(cleanWord), caseSensitive: false),
          '_____',
        ),
        fillBlankAnswer: cleanWord,
        fillBlankFullEn: baseSent,
        fillBlankZh: baseZh,
        altSentenceEn: altSent,
        altSentenceZh: altZh,
        phraseEn: baseSent,
        phraseZh: baseZh,
        wrongPhrases: const [
          'The train leaves at nine.',
          'She bought a blue umbrella.',
        ],
        listenAudioEn: baseSent,
        listenMeaningCorrectZh: baseZh,
        listenMeaningWrongsZh: const [
          '今天下午可能会下大雨。',
          '我把钥匙落在桌子上了。',
        ],
        dialogPromptEn: 'Hi! Do you remember how to use "$cleanWord" in a sentence?',
        dialogReplyEn: baseSent,
        dialogWrongsEn: const [
          'I like red apples.',
          'The book is on the table.',
        ],
        chunkMissingWords: missing,
        chunkSuffix: suffix,
        chunkTargetZh: baseZh,
        useContextZh: '在「${lesson.title}」真实交流中，灵活运用“$cleanWord（${w.zh}）”完成多轮问答...',
        useContextEn: 'Use "$cleanWord" naturally across multiple real-life questions...',
        completionPraiseZh: '非常棒！你已经能灵活运用“$cleanWord（${w.zh}）”进行多轮问答了，趁热打铁继续下一个！',
        useTurns: [
          PracticeUseTurn(
            tutorEn: 'Hey! In this situation, what would you say first?',
            tutorZh: '嗨！在这种场景下，你第一句会怎么说？',
            replyEn: baseSent,
            replyZh: baseZh,
          ),
          PracticeUseTurn(
            tutorEn: 'Nice! What if you want to bring up "$cleanWord" politely?',
            tutorZh: '不错！如果你想礼貌地提起“${w.zh}”呢？',
            replyEn: altSent,
            replyZh: altZh,
          ),
          PracticeUseTurn(
            tutorEn: 'Got it! And what do you need right now?',
            tutorZh: '明白！那你现在最需要什么？',
            replyEn: thirdSent,
            replyZh: thirdZh,
          ),
        ],
      ));
    }
    return concepts;
  }

  /// High-frequency core word expansion bank: turns single learned words into
  /// genuine multi-sentence patterns + 6-step drills + 3~4 varied real-life Q&A turns!
  static const Map<String, PracticeConcept> _curatedWordExpansionBank = {
    'hello': PracticeConcept(
      situationPromptZh: '当聊到简单问好、见到新朋友或熟人想打招呼时，可以用...',
      targetWord: 'Hello',
      targetPosZh: '你好',
      wrongWord: 'Goodbye',
      wrongPosZh: '再见',
      patternDisplay: 'Hello, ...',
      patternZh: '你好，……',
      fillBlankTemplate: '_____, nice to meet you.',
      fillBlankAnswer: 'Hello',
      fillBlankFullEn: 'Hello, good morning.',
      fillBlankZh: '你好，早上好。',
      altSentenceEn: 'Hello, nice to meet you.',
      altSentenceZh: '你好，很高兴认识你。',
      phraseEn: 'Hello, good morning.',
      phraseZh: '你好，早上好。',
      wrongPhrases: ['See you tomorrow morning.', 'Good night, sleep well.'],
      listenAudioEn: 'Hello, good morning.',
      listenMeaningCorrectZh: '你好，早上好。',
      listenMeaningWrongsZh: ['晚安，祝你好梦。', '不好意思，请让一下。'],
      dialogPromptEn: 'Hi there! Good morning!',
      dialogReplyEn: 'Hello, good morning.',
      dialogWrongsEn: ['I like red apples.', 'The book is on the table.'],
      chunkMissingWords: ['Hello,', 'nice'],
      chunkSuffix: 'to meet you.',
      chunkTargetZh: '你好，很高兴认识你。',
      useContextZh: '当你遇到朋友或新同事，想要热情自然地打招呼时...',
      useContextEn: 'When you meet a friend or colleague and want to say a warm hello...',
      completionPraiseZh: '非常棒！你已经熟练掌握了“打招呼问好”，趁热打铁，练下一个核心词！',
      useTurns: [
        PracticeUseTurn(
          tutorEn: 'Hi there!',
          tutorZh: '嗨，你好呀！',
          replyEn: 'Hello!',
          replyZh: '你好！',
        ),
        PracticeUseTurn(
          tutorEn: 'Good morning! How are you today?',
          tutorZh: '早上好！你今天怎么样？',
          replyEn: 'Hello, good morning. I am fine.',
          replyZh: '你好，早上好。我很好。',
        ),
        PracticeUseTurn(
          tutorEn: 'Hey, nice to see you again!',
          tutorZh: '嘿，很高兴再次见到你！',
          replyEn: 'Hello, nice to see you too.',
          replyZh: '你好，我也很高兴见到你。',
        ),
      ],
    ),
    'hi': PracticeConcept(
      situationPromptZh: '和同龄人或朋友轻松打招呼时，最自然的开场词是...',
      targetWord: 'Hi',
      targetPosZh: '嗨 / 你好',
      wrongWord: 'Bye',
      wrongPosZh: '拜拜',
      patternDisplay: 'Hi, I am ...',
      patternZh: '嗨，我是……',
      fillBlankTemplate: '_____, I am new here.',
      fillBlankAnswer: 'Hi',
      fillBlankFullEn: 'Hi, I am new here.',
      fillBlankZh: '嗨，我是新来的。',
      altSentenceEn: 'Hi there, how is it going?',
      altSentenceZh: '嗨，最近怎么样？',
      phraseEn: 'Hi, I am new here.',
      phraseZh: '嗨，我是新来的。',
      wrongPhrases: ['Bye, see you next week.', 'Wait here for a minute.'],
      listenAudioEn: 'Hi, I am new here.',
      listenMeaningCorrectZh: '嗨，我是新来的。',
      listenMeaningWrongsZh: ['我在这里住了五年。', '再见，下周见。'],
      dialogPromptEn: 'Hey! Welcome to the team!',
      dialogReplyEn: 'Hi, I am new here.',
      dialogWrongsEn: ['It is raining outside.', 'My phone is on the desk.'],
      chunkMissingWords: ['Hi,', 'I', 'am'],
      chunkSuffix: 'new here.',
      chunkTargetZh: '嗨，我是新来的。',
      useContextZh: '当你刚到一个新环境，轻松自然地和身边人打招呼时...',
      useContextEn: 'When you arrive somewhere new and greet people casually...',
      completionPraiseZh: '太赞了！你已经能用 Hi 轻松破冰，马上进入下一个词！',
      useTurns: [
        PracticeUseTurn(
          tutorEn: 'Hey! Are you new in this neighborhood?',
          tutorZh: '嘿！你是刚搬来这个社区的吗？',
          replyEn: 'Hi, I am new here.',
          replyZh: '嗨，我是新来的。',
        ),
        PracticeUseTurn(
          tutorEn: 'Welcome! I am your neighbor.',
          tutorZh: '欢迎！我是你的邻居。',
          replyEn: 'Hi, nice to meet you.',
          replyZh: '嗨，很高兴认识你。',
        ),
        PracticeUseTurn(
          tutorEn: 'Hey, are you free for coffee later?',
          tutorZh: '嘿，待会儿有空喝杯咖啡吗？',
          replyEn: 'Hi! Yes, sounds great.',
          replyZh: '嗨！好的，听起来很棒。',
        ),
      ],
    ),
    'i': PracticeConcept(
      situationPromptZh: '向别人介绍“我是……”或表达自己的状态时，主语要说...',
      targetWord: 'I am',
      targetPosZh: '我是……',
      wrongWord: 'You are',
      wrongPosZh: '你是……',
      patternDisplay: 'I am ...',
      patternZh: '我是……',
      fillBlankTemplate: '_____ happy to be here.',
      fillBlankAnswer: 'I am',
      fillBlankFullEn: 'I am happy to meet you.',
      fillBlankZh: '我很高兴见到你。',
      altSentenceEn: 'I am from China.',
      altSentenceZh: '我来自中国。',
      phraseEn: 'I am happy to meet you.',
      phraseZh: '我很高兴见到你。',
      wrongPhrases: ['They are late for class.', 'She is at the station.'],
      listenAudioEn: 'I am happy to meet you.',
      listenMeaningCorrectZh: '我很高兴见到你。',
      listenMeaningWrongsZh: ['他们上课迟到了。', '现在是下午三点。'],
      dialogPromptEn: 'Welcome! How do you feel today?',
      dialogReplyEn: 'I am happy to be here.',
      dialogWrongsEn: ['The coffee is too hot.', 'Close the door please.'],
      chunkMissingWords: ['I', 'am'],
      chunkSuffix: 'from China.',
      chunkTargetZh: '我来自中国。',
      useContextZh: '初次见面时，用 I am 自然介绍自己的名字、状态和身份...',
      useContextEn: 'Introduce yourself naturally using "I am"...',
      completionPraiseZh: '干得漂亮！“I am …”句型已经完全拿捏，继续下一关！',
      useTurns: [
        PracticeUseTurn(
          tutorEn: 'Hi! Are you ready to start today?',
          tutorZh: '嗨！今天准备好开始了吗？',
          replyEn: 'Yes, I am ready.',
          replyZh: '是的，我准备好了。',
        ),
        PracticeUseTurn(
          tutorEn: 'Awesome! How are you feeling right now?',
          tutorZh: '太棒了！你现在感觉怎么样？',
          replyEn: 'I am happy to be here.',
          replyZh: '我很高兴来到这里。',
        ),
        PracticeUseTurn(
          tutorEn: 'By the way, where are you from?',
          tutorZh: '顺便问一下，你来自哪里？',
          replyEn: 'I am from China.',
          replyZh: '我来自中国。',
        ),
      ],
    ),
    'am': PracticeConcept(
      situationPromptZh: '紧跟在 I 后面表示“我是……”时，be 动词要用...',
      targetWord: 'I am',
      targetPosZh: '我是……',
      wrongWord: 'I is',
      wrongPosZh: '错误搭配',
      patternDisplay: 'I am ...',
      patternZh: '我是……',
      fillBlankTemplate: 'I _____ fine, thank you.',
      fillBlankAnswer: 'am',
      fillBlankFullEn: 'I am fine, thank you.',
      fillBlankZh: '我很好，谢谢你。',
      altSentenceEn: 'I am a student.',
      altSentenceZh: '我是一名学生。',
      phraseEn: 'I am fine, thank you.',
      phraseZh: '我很好，谢谢你。',
      wrongPhrases: ['He is busy tonight.', 'We are going home.'],
      listenAudioEn: 'I am fine, thank you.',
      listenMeaningCorrectZh: '我很好，谢谢你。',
      listenMeaningWrongsZh: ['他今晚很忙。', '我们要回家了。'],
      dialogPromptEn: 'How are you doing today?',
      dialogReplyEn: 'I am fine, thank you.',
      dialogWrongsEn: ['My bag is blue.', 'It is Monday today.'],
      chunkMissingWords: ['I', 'am'],
      chunkSuffix: 'fine, thank you.',
      chunkTargetZh: '我很好，谢谢你。',
      useContextZh: '在日常寒暄中，用 I am 回应对方的关心和提问...',
      useContextEn: 'Respond warmly to everyday greetings with "I am"...',
      completionPraiseZh: '非常棒！I am 的日常问答已经脱口而出了，继续下一个！',
      useTurns: [
        PracticeUseTurn(
          tutorEn: 'Hey! How are you today?',
          tutorZh: '嘿！你今天好吗？',
          replyEn: 'I am fine, thank you.',
          replyZh: '我很好，谢谢你。',
        ),
        PracticeUseTurn(
          tutorEn: 'Are you tired after work?',
          tutorZh: '下班后累不累？',
          replyEn: 'No, I am good.',
          replyZh: '不累，我还好。',
        ),
        PracticeUseTurn(
          tutorEn: 'Are you hungry right now?',
          tutorZh: '你现在饿了吗？',
          replyEn: 'Yes, I am a little hungry.',
          replyZh: '是的，我有点饿了。',
        ),
      ],
    ),
    'name': PracticeConcept(
      situationPromptZh: '当聊到简单问好时，如果想表达“我的名字叫...”可以用...',
      targetWord: 'My name is ...',
      targetPosZh: '我的名字叫...',
      wrongWord: 'I am from ...',
      wrongPosZh: '我来自...',
      patternDisplay: 'My name is ...',
      patternZh: '我的名字叫...',
      fillBlankTemplate: 'My _____ is Tom.',
      fillBlankAnswer: 'name',
      fillBlankFullEn: 'My name is Tom.',
      fillBlankZh: '我的名字叫汤姆。',
      altSentenceEn: 'My name is Anna.',
      altSentenceZh: '我的名字叫安娜。',
      phraseEn: 'My name is Tom.',
      phraseZh: '我的名字叫汤姆。',
      wrongPhrases: ['I know Tom very well.', 'Tom is my brother.'],
      listenAudioEn: 'My name is Tom.',
      listenMeaningCorrectZh: '我的名字叫汤姆。',
      listenMeaningWrongsZh: ['他的名字叫汤姆。', '我认识一个叫汤姆的人。'],
      dialogPromptEn: 'What is your name?',
      dialogReplyEn: 'My name is Anna.',
      dialogWrongsEn: ['I like red apples.', 'The book is on the table.'],
      chunkMissingWords: ['My', 'name'],
      chunkSuffix: 'is David.',
      chunkTargetZh: '我的名字叫大卫。',
      useContextZh: '当你第一次见到新朋友，需要大方地自我介绍名字时...',
      useContextEn: 'When you meet new friends for the first time and need to introduce yourself...',
      completionPraiseZh: '非常棒！你已经学会了“介绍自己的名字”，趁热打铁，再练下一个！',
      useTurns: [
        PracticeUseTurn(
          tutorEn: 'Hello! What is your name?',
          tutorZh: '你好！你叫什么名字？',
          replyEn: 'My name is Tom.',
          replyZh: '我的名字叫汤姆。',
        ),
        PracticeUseTurn(
          tutorEn: 'Hi there! May I know your name?',
          tutorZh: '嗨！我可以知道你的名字吗？',
          replyEn: 'My name is Anna.',
          replyZh: '我的名字叫安娜。',
        ),
        PracticeUseTurn(
          tutorEn: 'Good morning. Who are you?',
          tutorZh: '早上好，请问你是哪位？',
          replyEn: 'My name is David.',
          replyZh: '我的名字叫大卫。',
        ),
      ],
    ),
    'from': PracticeConcept(
      situationPromptZh: '当你想告诉别人自己来自哪个国家或城市时，可以用...',
      targetWord: 'I am from ...',
      targetPosZh: '我来自...',
      wrongWord: 'My name is ...',
      wrongPosZh: '我的名字叫...',
      patternDisplay: 'I am from ...',
      patternZh: '我来自...',
      fillBlankTemplate: 'I am _____ China.',
      fillBlankAnswer: 'from',
      fillBlankFullEn: 'I am from China.',
      fillBlankZh: '我来自中国。',
      altSentenceEn: 'I come from Beijing.',
      altSentenceZh: '我来自北京。',
      phraseEn: 'I am from China.',
      phraseZh: '我来自中国。',
      wrongPhrases: ['I live near the park.', 'He works in a bank.'],
      listenAudioEn: 'I am from China.',
      listenMeaningCorrectZh: '我来自中国。',
      listenMeaningWrongsZh: ['我想去中国旅游。', '她住在公园旁边。'],
      dialogPromptEn: 'Where are you from?',
      dialogReplyEn: 'I am from China.',
      dialogWrongsEn: ['I like green tea.', 'It is seven o clock.'],
      chunkMissingWords: ['I', 'am', 'from'],
      chunkSuffix: 'China.',
      chunkTargetZh: '我来自中国。',
      useContextZh: '当你在新环境中与人初次见面，进行简单问候并介绍自己的家乡时...',
      useContextEn: 'When you meet someone new and exchange simple greetings while introducing your hometown...',
      completionPraiseZh: '非常棒！你已经学会了“介绍家乡和初次问候”，趁热打铁，再练下一个！',
      useTurns: [
        PracticeUseTurn(
          tutorEn: 'Hi! I am new here. Where are you from?',
          tutorZh: '嗨！我是新来的，你来自哪里？',
          replyEn: 'I am from China.',
          replyZh: '我来自中国。',
        ),
        PracticeUseTurn(
          tutorEn: 'Hello! Nice to meet you. Which city do you come from?',
          tutorZh: '你好！很高兴认识你。你来自哪个城市？',
          replyEn: 'I come from Beijing.',
          replyZh: '我来自北京。',
        ),
        PracticeUseTurn(
          tutorEn: 'Hey there! Your accent is interesting. Are you from the US?',
          tutorZh: '嘿！你的口音挺有意思的，你是美国人吗？',
          replyEn: 'No, I am from China.',
          replyZh: '不，我来自中国。',
        ),
      ],
    ),
    'nice': PracticeConcept(
      situationPromptZh: '初次认识新朋友想表达“很高兴认识你”，最常用的开头是...',
      targetWord: 'Nice to meet you',
      targetPosZh: '很高兴认识你',
      wrongWord: 'See you tomorrow',
      wrongPosZh: '明天见',
      patternDisplay: 'Nice to meet you',
      patternZh: '很高兴认识你',
      fillBlankTemplate: '_____ to meet you.',
      fillBlankAnswer: 'Nice',
      fillBlankFullEn: 'Nice to meet you.',
      fillBlankZh: '很高兴认识你。',
      altSentenceEn: 'Nice to see you again.',
      altSentenceZh: '很高兴再次见到你。',
      phraseEn: 'Nice to meet you.',
      phraseZh: '很高兴认识你。',
      wrongPhrases: ['Time to go home.', 'Ready to order now.'],
      listenAudioEn: 'Nice to meet you.',
      listenMeaningCorrectZh: '很高兴认识你。',
      listenMeaningWrongsZh: ['该回家吃饭了。', '请问现在几点了？'],
      dialogPromptEn: 'Hi, I am Alex. Nice to meet you!',
      dialogReplyEn: 'Nice to meet you too.',
      dialogWrongsEn: ['I have two cats.', 'The weather is cold.'],
      chunkMissingWords: ['Nice', 'to', 'meet'],
      chunkSuffix: 'you too.',
      chunkTargetZh: '我也很高兴认识你。',
      useContextZh: '当朋友或同事互相介绍认识，你要礼貌热情地回应时...',
      useContextEn: 'When someone introduces themselves and you respond warmly...',
      completionPraiseZh: '太棒了！“Nice to meet you”已经非常自然了，继续下一关！',
      useTurns: [
        PracticeUseTurn(
          tutorEn: 'Hi! My name is Emma. Nice to meet you!',
          tutorZh: '嗨！我叫艾玛，很高兴认识你！',
          replyEn: 'Nice to meet you too.',
          replyZh: '我也很高兴认识你。',
        ),
        PracticeUseTurn(
          tutorEn: 'Hey, long time no see! How have you been?',
          tutorZh: '嘿，好久不见！你最近怎么样？',
          replyEn: 'Nice to see you again.',
          replyZh: '很高兴再次见到你。',
        ),
        PracticeUseTurn(
          tutorEn: 'It was really fun talking with you today!',
          tutorZh: '今天和你聊天真开心！',
          replyEn: 'Yes, nice talking to you.',
          replyZh: '是的，和你聊天很愉快。',
        ),
      ],
    ),
    'thank': PracticeConcept(
      situationPromptZh: '别人帮了你的忙或夸奖你时，表达感谢最常用...',
      targetWord: 'Thank you',
      targetPosZh: '谢谢你',
      wrongWord: 'Excuse me',
      wrongPosZh: '打扰一下',
      patternDisplay: 'Thank you ...',
      patternZh: '谢谢你……',
      fillBlankTemplate: '_____ you very much.',
      fillBlankAnswer: 'Thank',
      fillBlankFullEn: 'Thank you very much.',
      fillBlankZh: '非常感谢你。',
      altSentenceEn: 'Thank you for your help.',
      altSentenceZh: '谢谢你的帮忙。',
      phraseEn: 'Thank you very much.',
      phraseZh: '非常感谢你。',
      wrongPhrases: ['Sorry for being late.', 'Please open the window.'],
      listenAudioEn: 'Thank you for your help.',
      listenMeaningCorrectZh: '谢谢你的帮忙。',
      listenMeaningWrongsZh: ['抱歉我来晚了。', '请把窗户打开。'],
      dialogPromptEn: 'Here is your coffee. Enjoy!',
      dialogReplyEn: 'Thank you very much.',
      dialogWrongsEn: ['I am from Shanghai.', 'My phone is dead.'],
      chunkMissingWords: ['Thank', 'you'],
      chunkSuffix: 'for your help.',
      chunkTargetZh: '谢谢你的帮忙。',
      useContextZh: '在咖啡馆、问路或朋友帮忙后，大方地道地表达感谢...',
      useContextEn: 'Express sincere thanks in everyday moments...',
      completionPraiseZh: '非常棒！各种场景的致谢表达你已经掌握了，继续下一个！',
      useTurns: [
        PracticeUseTurn(
          tutorEn: 'Here is your menu. Let me know when you are ready.',
          tutorZh: '这是您的菜单，点好了叫我。',
          replyEn: 'Thank you very much.',
          replyZh: '非常感谢你。',
        ),
        PracticeUseTurn(
          tutorEn: 'I carried your bag upstairs for you.',
          tutorZh: '我帮你把包拎上楼了。',
          replyEn: 'Thank you for your help.',
          replyZh: '谢谢你的帮忙。',
        ),
        PracticeUseTurn(
          tutorEn: 'Your English sounds really good today!',
          tutorZh: '你今天的英语听起来真不错！',
          replyEn: 'Thank you, that is very kind.',
          replyZh: '谢谢，你真友善。',
        ),
      ],
    ),
    'sorry': PracticeConcept(
      situationPromptZh: '没听清对方说话或不小心碰到别人时，礼貌致歉要说...',
      targetWord: 'Sorry',
      targetPosZh: '对不起 / 不好意思',
      wrongWord: 'Welcome',
      wrongPosZh: '欢迎',
      patternDisplay: 'I am sorry ...',
      patternZh: '不好意思……',
      fillBlankTemplate: 'I am _____, I am late.',
      fillBlankAnswer: 'sorry',
      fillBlankFullEn: 'I am sorry, I am late.',
      fillBlankZh: '对不起，我迟到了。',
      altSentenceEn: 'Sorry, could you say that again?',
      altSentenceZh: '不好意思，能再说一遍吗？',
      phraseEn: 'I am sorry, I am late.',
      phraseZh: '对不起，我迟到了。',
      wrongPhrases: ['I am ready to go.', 'You are very welcome.'],
      listenAudioEn: 'Sorry, could you say that again?',
      listenMeaningCorrectZh: '不好意思，能再说一遍吗？',
      listenMeaningWrongsZh: ['没关系，不客气。', '我明天要去机场。'],
      dialogPromptEn: 'Wait, you missed the first part!',
      dialogReplyEn: 'Sorry, could you say that again?',
      dialogWrongsEn: ['I love chocolate cake.', 'The bus is coming now.'],
      chunkMissingWords: ['I', 'am', 'sorry,'],
      chunkSuffix: 'I am late.',
      chunkTargetZh: '对不起，我迟到了。',
      useContextZh: '在迟到、没听清或需要礼貌致歉的生活场景中...',
      useContextEn: 'Apologize politely when you are late or missed what someone said...',
      completionPraiseZh: '非常棒！礼貌致歉和请人重复已经稳稳掌握，继续下一关！',
      useTurns: [
        PracticeUseTurn(
          tutorEn: 'Oh, we started five minutes ago.',
          tutorZh: '哦，我们五分钟前已经开始了。',
          replyEn: 'I am sorry, I am late.',
          replyZh: '对不起，我迟到了。',
        ),
        PracticeUseTurn(
          tutorEn: 'The meeting room is on the third floor near the stairs.',
          tutorZh: '会议室在三楼楼梯旁边。',
          replyEn: 'Sorry, could you say that again?',
          replyZh: '不好意思，能再说一遍吗？',
        ),
        PracticeUseTurn(
          tutorEn: 'Oops, I think you took my cup by mistake.',
          tutorZh: '哎呀，你好像拿错我的杯子了。',
          replyEn: 'Oh, I am so sorry!',
          replyZh: '哦，实在不好意思！',
        ),
      ],
    ),
    'please': PracticeConcept(
      situationPromptZh: '点餐、求助或请别人帮忙时，加上哪个词最礼貌地道？',
      targetWord: 'Please',
      targetPosZh: '请',
      wrongWord: 'Never',
      wrongPosZh: '从不',
      patternDisplay: '..., please.',
      patternZh: '请给我……',
      fillBlankTemplate: 'Water, _____.',
      fillBlankAnswer: 'please',
      fillBlankFullEn: 'Water, please.',
      fillBlankZh: '请给我一杯水。',
      altSentenceEn: 'Please speak slowly.',
      altSentenceZh: '请说慢一点。',
      phraseEn: 'Water, please.',
      phraseZh: '请给我一杯水。',
      wrongPhrases: ['Open the book now.', 'Wait outside the door.'],
      listenAudioEn: 'Please speak slowly.',
      listenMeaningCorrectZh: '请说慢一点。',
      listenMeaningWrongsZh: ['请把灯关掉。', '我现在很忙。'],
      dialogPromptEn: 'What would you like to drink?',
      dialogReplyEn: 'Water, please.',
      dialogWrongsEn: ['My name is David.', 'It is sunny today.'],
      chunkMissingWords: ['Please', 'speak'],
      chunkSuffix: 'slowly.',
      chunkTargetZh: '请说慢一点。',
      useContextZh: '在餐厅点单或请对方放慢语速时，自然使用 please...',
      useContextEn: 'Use "please" politely when ordering or asking for help...',
      completionPraiseZh: '太棒了！用 please 礼貌点单和求助已经很顺口啦！',
      useTurns: [
        PracticeUseTurn(
          tutorEn: 'Welcome! What would you like to drink?',
          tutorZh: '欢迎！请问您想喝点什么？',
          replyEn: 'Water, please.',
          replyZh: '请给我水。',
        ),
        PracticeUseTurn(
          tutorEn: 'Would you like a hot coffee or iced coffee?',
          tutorZh: '您想要热咖啡还是冰咖啡？',
          replyEn: 'Iced coffee, please.',
          replyZh: '请给我冰咖啡。',
        ),
        PracticeUseTurn(
          tutorEn: 'Do you want me to explain the rules quickly?',
          tutorZh: '需要我快速给你讲一下规则吗？',
          replyEn: 'Please speak slowly.',
          replyZh: '请说慢一点。',
        ),
      ],
    ),
  };

  static List<CourseBook> buildSystemBooks({
    required List<Lesson> legacyLessons,
    required Map<int, LessonStage> curatedStages180,
    Map<String, List<CourseUnit>> appendedUnitsByBook = const {},
  }) {
    final rawBooks = <CourseBook>[
      _buildMain180SnowballBook(legacyLessons, curatedStages180),
      _buildCefrA0StarterBook(),
      _buildCefrA2ConnectorBook(),
      _buildOverseasLivingBook(),
      _buildDailyShoppingDiningBook(),
      _buildSmallTalkSocialBook(),
      _buildGlobalTravelBook(),
      _buildWorkplaceOfficeBook(),
      _buildJobInterviewBook(),
      _buildSentenceBlocksBook(),
      _buildAmericanLinkingBook(),
    ];

    return rawBooks.map((b) {
      final extra = appendedUnitsByBook[b.id] ?? const [];
      if (extra.isEmpty) return b;
      return CourseBook(
        id: b.id,
        title: b.title,
        subtitle: b.subtitle,
        category: b.category,
        industryGroup: b.industryGroup,
        levelTag: b.levelTag,
        coverEmoji: b.coverEmoji,
        primaryColorValue: b.primaryColorValue,
        secondaryColorValue: b.secondaryColorValue,
        isCustom: b.isCustom,
        units: [...b.units, ...extra],
      );
    }).toList();
  }

  /// #1 Default Main Curriculum: Complete 180-Day (6-Month, A0 -> B2) Progressive Snowball Plan!
  static CourseBook _buildMain180SnowballBook(
    List<Lesson> legacyLessons,
    Map<int, LessonStage> curatedStages180,
  ) {
    final units = <CourseUnit>[];
    const unitColors = [
      0xFF28C76F,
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
            .map((s) => PatternItem(
                  patternEn: s.en,
                  patternZh: s.zh,
                  exampleEn: s.swapEn.isNotEmpty ? s.swapEn : s.en,
                  exampleZh: s.swapZh.isNotEmpty ? s.swapZh : s.zh,
                  tip: s.tip,
                ))
            .toList();

        // Build Dialogue 1 (Clean progressive dialogue from curated sentences — NEVER inject long legacy chat opening!)
        final dlg1Lines = <DialogueLine>[
          for (int i = 0; i < st.sentences.length; i++)
            DialogueLine(
              speaker: i.isEven ? 'A' : 'B',
              speakerName: i.isEven ? 'Emma' : 'You',
              en: st.sentences[i].en,
              zh: st.sentences[i].zh,
            ),
        ];

        final seenDlg1 =
            dlg1Lines.map((e) => e.en.trim().toLowerCase()).toSet();
        final dlg2Lines = <DialogueLine>[];
        for (int i = 0; i < st.sentences.length; i++) {
          final s = st.sentences[i];
          final swapClean = s.swapEn.trim();
          if (swapClean.isNotEmpty && !seenDlg1.contains(swapClean.toLowerCase())) {
            seenDlg1.add(swapClean.toLowerCase());
            dlg2Lines.add(DialogueLine(
              speaker: dlg2Lines.length.isEven ? 'A' : 'B',
              speakerName: dlg2Lines.length.isEven ? 'Jake' : 'You',
              en: swapClean,
              zh: s.swapZh.isNotEmpty ? s.swapZh : s.zh,
            ));
          }
        }
        if (dlg2Lines.isEmpty && l.chunks.isNotEmpty) {
          for (int i = 0; i < l.chunks.length; i++) {
            final exClean = l.chunks[i].exampleEn.trim();
            if (exClean.isNotEmpty && !seenDlg1.contains(exClean.toLowerCase())) {
              seenDlg1.add(exClean.toLowerCase());
              dlg2Lines.add(DialogueLine(
                speaker: dlg2Lines.length.isEven ? 'A' : 'B',
                speakerName: dlg2Lines.length.isEven ? 'Jake' : 'You',
                en: exClean,
                zh: l.chunks[i].exampleZh,
              ));
            }
          }
        }

        return CourseLesson(
          id: 'r180_d${l.day}',
          lessonIndex: l.day,
          title: 'Day ${l.day} · ${l.title}',
          subtitleEn: l.subtitle,
          goalZh: l.goalZh,
          legacyDay: l.day,
          words: st.words,
          patterns: patterns,
          dialogues: [
            DialogueScript(
              title: '对话 1 · ${l.scenarioTitle}',
              subtitleEn: 'Dialogue 1',
              lines: dlg1Lines,
            ),
            if (dlg2Lines.isNotEmpty)
              DialogueScript(
                title: '对话 2 · 滚雪球换词拓展',
                subtitleEn: 'Dialogue 2',
                lines: dlg2Lines.take(4).toList(),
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
      title: '180天零基础到流利主线',
      subtitle: '6 个月从 A0 破冰到 B2 自由交流，含每 3/10/30 天螺旋交叉复习',
      category: '分级进阶',
      levelTag: 'A0 → B2 核心总计划',
      coverEmoji: '🏆',
      primaryColorValue: 0xFF28C76F,
      secondaryColorValue: 0xFF7CE8A8,
      units: units,
    );
  }

  static CourseBook _buildCefrA0StarterBook() {
    return const CourseBook(
      id: 'cefr_a0_starter',
      title: 'A0 零基础破冰起步专训',
      subtitle: '最基础人称、高频生存动词与三词短句滚雪球开口',
      category: '分级进阶',
      levelTag: 'CEFR A0 入门',
      coverEmoji: '🌱',
      primaryColorValue: 0xFF10B981,
      secondaryColorValue: 0xFF6EE7B7,
      units: [
        CourseUnit(
          unitIndex: 1,
          title: 'Unit 1 万能生存短句起步',
          bannerColorValue: 0xFF10B981,
          lessons: [
            CourseLesson(
              id: 'a0_u1_l1',
              lessonIndex: 1,
              title: '第 1 课 表达需求与礼貌请求',
              subtitleEn: 'Polite Needs & Requests',
              goalZh: '学会用 need / want / please 礼貌说出自己的基本需求',
              legacyDay: 1,
              words: [
                StageWord(word: 'need', phonetic: '/niːd/', zh: 'v. 需要', distractors: ['read', 'feed', 'meet']),
                StageWord(word: 'help', phonetic: '/help/', zh: 'n./v. 帮忙，帮助', distractors: ['hope', 'keep', 'step']),
                StageWord(word: 'water', phonetic: '/ˈwɔːtər/', zh: 'n. 水', distractors: ['waiter', 'winter', 'letter']),
                StageWord(word: 'please', phonetic: '/pliːz/', zh: 'excl. 请，麻烦了', distractors: ['place', 'piece', 'peace']),
                StageWord(word: 'wait', phonetic: '/weɪt/', zh: 'v. 等待', distractors: ['want', 'walk', 'warm']),
                StageWord(word: 'minute', phonetic: '/ˈmɪnɪt/', zh: 'n. 分钟；一会儿', distractors: ['month', 'morning', 'market']),
                StageWord(word: 'sure', phonetic: '/ʃʊr/', zh: 'adv. 当然，没问题', distractors: ['soon', 'some', 'same']),
                StageWord(word: 'time', phonetic: '/taɪm/', zh: 'n. 时间', distractors: ['team', 'item', 'name']),
              ],
              patterns: [
                PatternItem(
                  patternEn: 'I need ... , please.',
                  patternZh: '我需要……，麻烦了。',
                  exampleEn: 'I need some water, please.',
                  exampleZh: '麻烦给我一点水。',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 请求小帮忙',
                  lines: [
                    DialogueLine(speaker: 'A', speakerName: 'Emma', en: 'Hi! Do you need any help?', zh: '嗨！你需要帮忙吗？'),
                    DialogueLine(speaker: 'B', speakerName: 'You', en: 'Yes, please! Wait a minute.', zh: '是的麻烦了！请等一下。'),
                    DialogueLine(speaker: 'A', speakerName: 'Emma', en: 'Sure, take your time!', zh: '好的，不着急！'),
                  ],
                ),
              ],
            ),
            CourseLesson(
              id: 'a0_u1_l2',
              lessonIndex: 2,
              title: '第 2 课 听不懂时礼貌救场',
              subtitleEn: 'Asking to Repeat Slowly',
              goalZh: '老外语速太快时，自信请对方慢一点再说一遍',
              legacyDay: 2,
              words: [
                StageWord(word: 'sorry', phonetic: '/ˈsɑːri/', zh: 'adj. 不好意思，抱歉', distractors: ['story', 'worry', 'hurry']),
                StageWord(word: 'could', phonetic: '/kʊd/', zh: 'aux. 能，可以（礼貌）', distractors: ['cold', 'good', 'should']),
                StageWord(word: 'speak', phonetic: '/spiːk/', zh: 'v. 说，讲', distractors: ['sleep', 'spend', 'sweet']),
                StageWord(word: 'slowly', phonetic: '/ˈsloʊli/', zh: 'adv. 慢一点地', distractors: ['early', 'only', 'really']),
                StageWord(word: 'again', phonetic: '/əˈɡen/', zh: 'adv. 再一次', distractors: ['agree', 'alone', 'ahead']),
                StageWord(word: 'mean', phonetic: '/miːn/', zh: 'v. 意思是', distractors: ['main', 'mine', 'moon']),
                StageWord(word: 'receipt', phonetic: '/rɪˈsiːt/', zh: 'n. 小票，收据', distractors: ['repeat', 'recipe', 'return']),
                StageWord(word: 'bag', phonetic: '/bæɡ/', zh: 'n. 袋子，包', distractors: ['big', 'bus', 'buy']),
              ],
              patterns: [
                PatternItem(
                  patternEn: 'Could you speak slowly, please?',
                  patternZh: '请问您能说慢一点吗？',
                  exampleEn: 'Sorry, could you speak slowly, please?',
                  exampleZh: '不好意思，请问您能讲慢一点吗？',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 没听清请对方重说',
                  lines: [
                    DialogueLine(speaker: 'A', speakerName: 'Jake', en: 'Your receipt is right inside the bag.', zh: '您的小票就在袋子里面。'),
                    DialogueLine(speaker: 'B', speakerName: 'You', en: 'Sorry, could you say that again slowly?', zh: '不好意思，能慢一点再说一遍吗？'),
                    DialogueLine(speaker: 'A', speakerName: 'Jake', en: 'Of course! Your receipt is in the bag.', zh: '当然！您的小票在袋子里。'),
                    DialogueLine(speaker: 'B', speakerName: 'You', en: 'Got it, thank you!', zh: '明白啦，谢谢！'),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  static CourseBook _buildCefrA2ConnectorBook() {
    return const CourseBook(
      id: 'cefr_a2_connector',
      title: 'A2 长句连词与日常叙事',
      subtitle: '用 because / although / when / so 把短句串成地道长句',
      category: '分级进阶',
      levelTag: 'CEFR A2 进阶',
      coverEmoji: '🔗',
      primaryColorValue: 0xFF6366F1,
      secondaryColorValue: 0xFFA5B4FC,
      units: [
        CourseUnit(
          unitIndex: 1,
          title: 'Unit 1 讲清原因、转折与经历',
          bannerColorValue: 0xFF6366F1,
          lessons: [
            CourseLesson(
              id: 'a2_u1_l1',
              lessonIndex: 1,
              title: '第 1 课 用 because 和 although 说完整话',
              subtitleEn: 'Reasons & Contrasts',
              goalZh: '摆脱三词蹦字，自然解释前因后果与转折',
              legacyDay: 64,
              words: [
                StageWord(word: 'because', phonetic: '/bɪˈkɔːz/', zh: 'conj. 因为', distractors: ['before', 'become', 'behind']),
                StageWord(word: 'although', phonetic: '/ɔːlˈðoʊ/', zh: 'conj. 虽然，尽管', distractors: ['already', 'almost', 'always']),
                StageWord(word: 'quiet', phonetic: '/ˈkwaɪət/', zh: 'adj. 安静的', distractors: ['quick', 'quite', 'queue']),
                StageWord(word: 'pricey', phonetic: '/ˈpraɪsi/', zh: 'adj. 有点贵的', distractors: ['pretty', 'private', 'polite']),
                StageWord(word: 'place', phonetic: '/pleɪs/', zh: 'n. 地方，店铺', distractors: ['please', 'plate', 'plane']),
                StageWord(word: 'often', phonetic: '/ˈɔːfn/', zh: 'adv. 经常，时常', distractors: ['open', 'other', 'offer']),
                StageWord(word: 'menu', phonetic: '/ˈmenjuː/', zh: 'n. 菜单', distractors: ['many', 'money', 'minute']),
                StageWord(word: 'worth', phonetic: '/wɜːrθ/', zh: 'adj. 值得的', distractors: ['work', 'world', 'word']),
              ],
              patterns: [
                PatternItem(
                  patternEn: 'Although ... , I still ... .',
                  patternZh: '虽然……，但我还是……',
                  exampleEn: 'Although it is a bit pricey, the food is great.',
                  exampleZh: '虽然稍微有点贵，但菜品真的很棒。',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 评价常去的餐厅',
                  lines: [
                    DialogueLine(speaker: 'A', speakerName: 'Sophia', en: 'Why do you like this place so much?', zh: '你为什么这么喜欢这家店？'),
                    DialogueLine(speaker: 'B', speakerName: 'You', en: 'I come here often because it is super quiet.', zh: '我常来这儿是因为特别安静。'),
                    DialogueLine(speaker: 'A', speakerName: 'Sophia', en: 'Is the menu expensive?', zh: '菜单贵不贵？'),
                    DialogueLine(speaker: 'B', speakerName: 'You', en: 'Although it is a bit pricey, it is worth it!', zh: '虽然稍微有点贵，但很值！'),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  static CourseBook _buildOverseasLivingBook() {
    return const CourseBook(
      id: 'overseas_living',
      title: '海外安家与生活办事指南',
      subtitle: '租房看房签约、水电物业报修、银行开户与诊所看病买药',
      category: '海外生活',
      levelTag: '海外定居刚需',
      coverEmoji: '🏡',
      primaryColorValue: 0xFF0EA5E9,
      secondaryColorValue: 0xFF7DD3FC,
      units: [
        CourseUnit(
          unitIndex: 1,
          title: 'Unit 1 租房报修与看病买药',
          bannerColorValue: 0xFF0EA5E9,
          lessons: [
            CourseLesson(
              id: 'live_u1_l1',
              lessonIndex: 1,
              title: '第 1 课 看房询问租金与水电网',
              subtitleEn: 'Renting an Apartment',
              goalZh: '问清房租是否包含水电网暖气、押金及起租时间',
              legacyDay: 31,
              words: [
                StageWord(word: 'rent', phonetic: '/rent/', zh: 'n./v. 房租；租用', distractors: ['rest', 'rate', 'road']),
                StageWord(word: 'monthly', phonetic: '/ˈmʌnθli/', zh: 'adj. 每月的', distractors: ['morning', 'monday', 'money']),
                StageWord(word: 'include', phonetic: '/ɪnˈkluːd/', zh: 'v. 包含，包括', distractors: ['inside', 'invite', 'improve']),
                StageWord(word: 'internet', phonetic: '/ˈɪntərnet/', zh: 'n. 网络，宽带', distractors: ['interest', 'inside', 'instead']),
                StageWord(word: 'deposit', phonetic: '/dɪˈpɑːzɪt/', zh: 'n. 押金；定金', distractors: ['delivery', 'discount', 'decision']),
                StageWord(word: 'lease', phonetic: '/liːs/', zh: 'n. 租约，租期', distractors: ['leave', 'least', 'light']),
                StageWord(word: 'security', phonetic: '/sɪˈkjʊrəti/', zh: 'n. 安全；保证金', distractors: ['second', 'service', 'section']),
                StageWord(word: 'year', phonetic: '/jɪr/', zh: 'n. 年', distractors: ['near', 'hear', 'here']),
              ],
              patterns: [
                PatternItem(
                  patternEn: 'Does the rent include ... ?',
                  patternZh: '请问房租包含……吗？',
                  exampleEn: 'Does the rent include water and internet?',
                  exampleZh: '请问房租包含水费和网费吗？',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 与房东现场看房',
                  lines: [
                    DialogueLine(speaker: 'A', speakerName: 'You', en: 'Hi! Does the monthly rent include internet?', zh: '您好！请问月租包含宽带网络吗？'),
                    DialogueLine(speaker: 'B', speakerName: 'Oliver', en: 'Yes, water and internet are included.', zh: '包的，水费和网络都包含在内。'),
                    DialogueLine(speaker: 'A', speakerName: 'You', en: 'Great! How much is the security deposit?', zh: '太好了！请问押金是多少？'),
                    DialogueLine(speaker: 'B', speakerName: 'Oliver', en: 'One month of rent for a one-year lease.', zh: '签一年租约的话是一个月房租。'),
                  ],
                ),
              ],
            ),
            CourseLesson(
              id: 'live_u1_l2',
              lessonIndex: 2,
              title: '第 2 课 药房买药与描述感冒发烧',
              subtitleEn: 'At the Pharmacy & Clinic',
              goalZh: '在国外药房准确说出喉咙痛、发烧、过敏等症状',
              legacyDay: 42,
              words: [
                StageWord(word: 'fever', phonetic: '/ˈfiːvər/', zh: 'n. 发烧', distractors: ['favor', 'flavor', 'river']),
                StageWord(word: 'sore', phonetic: '/sɔːr/', zh: 'adj. 痛的，酸痛的', distractors: ['sure', 'more', 'store']),
                StageWord(word: 'throat', phonetic: '/θroʊt/', zh: 'n. 喉咙，嗓子', distractors: ['throw', 'three', 'coat']),
                StageWord(word: 'medicine', phonetic: '/ˈmedɪsn/', zh: 'n. 药，药物', distractors: ['machine', 'message', 'morning']),
                StageWord(word: 'allergy', phonetic: '/ˈælərdʒi/', zh: 'n. 过敏', distractors: ['energy', 'agency', 'average']),
                StageWord(word: 'drug', phonetic: '/drʌɡ/', zh: 'n. 药品，药物', distractors: ['drop', 'drink', 'drive']),
                StageWord(word: 'try', phonetic: '/traɪ/', zh: 'v. 尝试，试试', distractors: ['dry', 'fly', 'cry']),
                StageWord(word: 'take', phonetic: '/teɪk/', zh: 'v. 服用（药）；拿', distractors: ['make', 'talk', 'cake']),
              ],
              patterns: [
                PatternItem(
                  patternEn: 'Do you have anything for ... ?',
                  patternZh: '请问有治……的药吗？',
                  exampleEn: 'Do you have anything for a sore throat?',
                  exampleZh: '请问有缓解喉咙痛的药吗？',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 药房咨询药剂师',
                  lines: [
                    DialogueLine(speaker: 'A', speakerName: 'You', en: 'Excuse me, do you have anything for a fever and sore throat?', zh: '打扰一下，请问有治发烧和喉咙痛的药吗？'),
                    DialogueLine(speaker: 'B', speakerName: 'Sophia', en: 'Try this medicine. Do you have any drug allergies?', zh: '试试这款药。您有药物过敏吗？'),
                    DialogueLine(speaker: 'A', speakerName: 'You', en: 'No allergies. How often should I take it?', zh: '没有过敏。请问多久吃一次？'),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  static CourseBook _buildDailyShoppingDiningBook() {
    return const CourseBook(
      id: 'daily_shopping_dining',
      title: '超市餐饮与日常消费实战',
      subtitle: '超市生鲜结账、西餐咖啡点单、网购退换货与理发沟通',
      category: '海外生活',
      levelTag: 'A0-A1 高频生活',
      coverEmoji: '🛒',
      primaryColorValue: 0xFFF77F00,
      secondaryColorValue: 0xFFFFBF69,
      units: [
        CourseUnit(
          unitIndex: 1,
          title: 'Unit 1 超市采买与餐厅点单',
          bannerColorValue: 0xFFF77F00,
          lessons: [
            CourseLesson(
              id: 'shop_u1_l1',
              lessonIndex: 1,
              title: '第 1 课 超市找货架与自助结账',
              subtitleEn: 'Grocery Shopping & Checkout',
              goalZh: '快速问清商品在几号货架、刷卡支付及索要购物袋',
              legacyDay: 33,
              words: [
                StageWord(word: 'aisle', phonetic: '/aɪl/', zh: 'n. 货架通道，过道', distractors: ['island', 'apple', 'area']),
                StageWord(word: 'fresh', phonetic: '/freʃ/', zh: 'adj. 新鲜的', distractors: ['flash', 'first', 'free']),
                StageWord(word: 'orange', phonetic: '/ˈɔːrɪndʒ/', zh: 'n. 橙子', distractors: ['onion', 'order', 'olive']),
                StageWord(word: 'receipt', phonetic: '/rɪˈsiːt/', zh: 'n. 收据，小票', distractors: ['recipe', 'repeat', 'return']),
                StageWord(word: 'find', phonetic: '/faɪnd/', zh: 'v. 找到', distractors: ['fine', 'five', 'kind']),
                StageWord(word: 'card', phonetic: '/kɑːrd/', zh: 'n. 银行卡', distractors: ['car', 'care', 'cart']),
                StageWord(word: 'checkout', phonetic: '/ˈtʃekaʊt/', zh: 'n. 收银台，结账处', distractors: ['check', 'outside', 'change']),
                StageWord(word: 'fruit', phonetic: '/fruːt/', zh: 'n. 水果', distractors: ['food', 'front', 'first']),
              ],
              patterns: [
                PatternItem(
                  patternEn: 'Which aisle is ... in?',
                  patternZh: '请问……在哪排货架？',
                  exampleEn: 'Excuse me, which aisle is fresh fruit in?',
                  exampleZh: '打扰一下，新鲜水果在哪排货架？',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 超市找水果与结账',
                  lines: [
                    DialogueLine(speaker: 'A', speakerName: 'You', en: 'Excuse me, where can I find fresh oranges?', zh: '打扰一下，请问哪里能找到新鲜橙子？'),
                    DialogueLine(speaker: 'B', speakerName: 'Jake', en: 'Right over there in aisle three!', zh: '就在那边三号货架通道！'),
                    DialogueLine(speaker: 'A', speakerName: 'You', en: 'Thanks! Can I pay by card at checkout?', zh: '谢谢！结账时可以刷卡吗？'),
                    DialogueLine(speaker: 'B', speakerName: 'Jake', en: 'Sure! Would you like your receipt?', zh: '当然可以！您需要小票吗？'),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  static CourseBook _buildSmallTalkSocialBook() {
    return const CourseBook(
      id: 'small_talk_social',
      title: '地道美式闲聊与朋友社交',
      subtitle: '周末计划、聊电影音乐、聚会破冰、赞美与委婉拒绝',
      category: '海外生活',
      levelTag: 'A1-A2 自然社交',
      coverEmoji: '☕',
      primaryColorValue: 0xFFEC4899,
      secondaryColorValue: 0xFFF9A8D4,
      units: [
        CourseUnit(
          unitIndex: 1,
          title: 'Unit 1 不冷场的破冰寒暄术',
          bannerColorValue: 0xFFEC4899,
          lessons: [
            CourseLesson(
              id: 'talk_u1_l1',
              lessonIndex: 1,
              title: '第 1 课 聊周末安排与轻松接话',
              subtitleEn: 'Weekend Plans Small Talk',
              goalZh: '自然开启周末话题并用反问句让聊天愉快继续',
              legacyDay: 18,
              words: [
                StageWord(word: 'weekend', phonetic: '/ˈwiːkend/', zh: 'n. 周末', distractors: ['weekday', 'weather', 'window']),
                StageWord(word: 'plan', phonetic: '/plæn/', zh: 'n./v. 计划，安排', distractors: ['play', 'place', 'plant']),
                StageWord(word: 'relax', phonetic: '/rɪˈlæks/', zh: 'v. 放松，休息', distractors: ['reach', 'ready', 'reply']),
                StageWord(word: 'join', phonetic: '/dʒɔɪn/', zh: 'v. 加入，一起去', distractors: ['jump', 'joke', 'just']),
                StageWord(word: 'fun', phonetic: '/fʌn/', zh: 'adj./n. 有趣的；乐趣', distractors: ['run', 'sun', 'fan']),
                StageWord(word: 'home', phonetic: '/hoʊm/', zh: 'n. 家', distractors: ['hope', 'hold', 'hour']),
                StageWord(word: 'hiking', phonetic: '/ˈhaɪkɪŋ/', zh: 'n. 徒步旅行', distractors: ['biking', 'liking', 'making']),
                StageWord(word: 'about', phonetic: '/əˈbaʊt/', zh: 'prep. 关于（How about 你呢）', distractors: ['above', 'around', 'again']),
              ],
              patterns: [
                PatternItem(
                  patternEn: 'Any fun plans for ... ?',
                  patternZh: '……有什么好玩的安排吗？',
                  exampleEn: 'Any fun plans for this weekend?',
                  exampleZh: '这周末有什么好玩的安排吗？',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 周五下班前闲聊',
                  lines: [
                    DialogueLine(speaker: 'A', speakerName: 'Emma', en: 'Hey! Any fun plans for this weekend?', zh: '嘿！这周末有什么有趣的打算吗？'),
                    DialogueLine(speaker: 'B', speakerName: 'You', en: 'I just want to relax at home. How about you?', zh: '我只想在家放松一下。你呢？'),
                    DialogueLine(speaker: 'A', speakerName: 'Emma', en: 'We are going hiking. Want to join us?', zh: '我们打算去徒步，想一起来吗？'),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  static CourseBook _buildGlobalTravelBook() {
    return const CourseBook(
      id: 'global_travel_pass',
      title: '国际旅行全流程通关',
      subtitle: '值机托运、海关入境问答、酒店交通与境外突发应急',
      category: '出国旅行',
      levelTag: '出行实战必练',
      coverEmoji: '✈️',
      primaryColorValue: 0xFF00B4D8,
      secondaryColorValue: 0xFF90E0EF,
      units: [
        CourseUnit(
          unitIndex: 1,
          title: 'Unit 1 机场入境与酒店交通',
          bannerColorValue: 0xFF00B4D8,
          lessons: [
            CourseLesson(
              id: 'trv_u1_l1',
              lessonIndex: 1,
              title: '第 1 课 海关入境高频三连问',
              subtitleEn: 'Immigration & Customs',
              goalZh: '从容回答入境官关于出行目的、停留天数与住宿地址的提问',
              legacyDay: 10,
              words: [
                StageWord(word: 'purpose', phonetic: '/ˈpɜːrpəs/', zh: 'n. 目的', distractors: ['person', 'pocket', 'passport']),
                StageWord(word: 'visit', phonetic: '/ˈvɪzɪt/', zh: 'n./v. 访问，到访', distractors: ['visa', 'view', 'voice']),
                StageWord(word: 'vacation', phonetic: '/veɪˈkeɪʃn/', zh: 'n. 度假，假期', distractors: ['station', 'question', 'location']),
                StageWord(word: 'stay', phonetic: '/steɪ/', zh: 'v./n. 停留，入住', distractors: ['stop', 'step', 'star']),
                StageWord(word: 'hotel', phonetic: '/hoʊˈtel/', zh: 'n. 酒店', distractors: ['hostel', 'house', 'hospital']),
                StageWord(word: 'seven', phonetic: '/ˈsevn/', zh: 'num. 七', distractors: ['six', 'second', 'several']),
                StageWord(word: 'days', phonetic: '/deɪz/', zh: 'n. 天（复数）', distractors: ['ways', 'pays', 'says']),
                StageWord(word: 'downtown', phonetic: '/ˌdaʊnˈtaʊn/', zh: 'adv./n. 市中心', distractors: ['down', 'town', 'outside']),
              ],
              patterns: [
                PatternItem(
                  patternEn: "I'm here on ... for ... days.",
                  patternZh: '我来这里……（度假/出差），待……天。',
                  exampleEn: "I'm here on vacation for seven days.",
                  exampleZh: '我来这里度假，待七天。',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 海关柜台丝滑过关',
                  lines: [
                    DialogueLine(speaker: 'A', speakerName: 'Officer', en: 'What is the purpose of your visit?', zh: '您此次到访的目的是什么？'),
                    DialogueLine(speaker: 'B', speakerName: 'You', en: "I'm here on vacation for seven days.", zh: '我来这里度假，停留七天。'),
                    DialogueLine(speaker: 'A', speakerName: 'Officer', en: 'Where will you be staying?', zh: '您住在哪里？'),
                    DialogueLine(speaker: 'B', speakerName: 'You', en: 'At the Central Hotel downtown.', zh: '住在市中心的中央酒店。'),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  static CourseBook _buildWorkplaceOfficeBook() {
    return const CourseBook(
      id: 'workplace_office',
      title: '外企日常办公与跨国会议',
      subtitle: '项目进度同步、电话会议插话、催促进度与跨团队协作',
      category: '商务职场',
      levelTag: 'A2-B1 职场通用',
      coverEmoji: '💼',
      primaryColorValue: 0xFF3B82F6,
      secondaryColorValue: 0xFF93C5FD,
      units: [
        CourseUnit(
          unitIndex: 1,
          title: 'Unit 1 高效会议与进度对齐',
          bannerColorValue: 0xFF3B82F6,
          lessons: [
            CourseLesson(
              id: 'work_u1_l1',
              lessonIndex: 1,
              title: '第 1 课 同步项目进度与时间节点',
              subtitleEn: 'Project Status Update',
              goalZh: '清晰汇报当前进展、交付截止日与需要的协助',
              legacyDay: 112,
              words: [
                StageWord(word: 'update', phonetic: '/ʌpˈdeɪt/', zh: 'n./v. 最新进展；更新', distractors: ['upload', 'urgent', 'useful']),
                StageWord(word: 'project', phonetic: '/ˈprɑːdʒekt/', zh: 'n. 项目', distractors: ['product', 'process', 'problem']),
                StageWord(word: 'schedule', phonetic: '/ˈskedʒuːl/', zh: 'n. 日程，排期进度', distractors: ['school', 'season', 'second']),
                StageWord(word: 'deadline', phonetic: '/ˈdedlaɪn/', zh: 'n. 截止时间', distractors: ['headline', 'guideline', 'decision']),
                StageWord(word: 'confirm', phonetic: '/kənˈfɜːrm/', zh: 'v. 确认', distractors: ['connect', 'compare', 'complete']),
                StageWord(word: 'quick', phonetic: '/kwɪk/', zh: 'adj. 快速的，简短的', distractors: ['quiet', 'quite', 'queue']),
                StageWord(word: 'share', phonetic: '/ʃer/', zh: 'v. 分享，同步', distractors: ['show', 'short', 'sure']),
                StageWord(word: 'Friday', phonetic: '/ˈfraɪdeɪ/', zh: 'n. 星期五', distractors: ['Monday', 'Sunday', 'today']),
              ],
              patterns: [
                PatternItem(
                  patternEn: 'Everything is on schedule for ... .',
                  patternZh: '一切按计划推进，能赶上……',
                  exampleEn: 'Everything is on schedule for Friday.',
                  exampleZh: '一切按排期正常推进，周五能按时交付。',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 周会快速对齐排期',
                  lines: [
                    DialogueLine(speaker: 'A', speakerName: 'Sophia', en: 'Could you share a quick update on the project?', zh: '能简要同步一下项目最新进展吗？'),
                    DialogueLine(speaker: 'B', speakerName: 'You', en: 'Everything is on schedule. We will meet the Friday deadline.', zh: '一切按计划进行，我们能赶上周五的截止日。'),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  static CourseBook _buildJobInterviewBook() {
    return const CourseBook(
      id: 'job_interview_pro',
      title: '英文求职面试高分通关',
      subtitle: '1 分钟自我介绍、优势案例拆解、离职原因与谈薪反问',
      category: '商务职场',
      levelTag: 'B1 求职必刷',
      coverEmoji: '🎯',
      primaryColorValue: 0xFF0F766E,
      secondaryColorValue: 0xFF5EEAD4,
      units: [
        CourseUnit(
          unitIndex: 1,
          title: 'Unit 1 破冰自我介绍与核心优势',
          bannerColorValue: 0xFF0F766E,
          lessons: [
            CourseLesson(
              id: 'int_u1_l1',
              lessonIndex: 1,
              title: '第 1 课 Tell me about yourself 高分模板',
              subtitleEn: 'Winning Self-Introduction',
              goalZh: '三句话讲清专业背景、代表成果与应聘动机',
              legacyDay: 111,
              words: [
                StageWord(word: 'experience', phonetic: '/ɪkˈspɪriəns/', zh: 'n. 经验，经历', distractors: ['experiment', 'expression', 'education']),
                StageWord(word: 'focus', phonetic: '/ˈfoʊkəs/', zh: 'v./n. 专注于；重心', distractors: ['follow', 'future', 'figure']),
                StageWord(word: 'solve', phonetic: '/sɑːlv/', zh: 'v. 解决', distractors: ['serve', 'save', 'share']),
                StageWord(word: 'role', phonetic: '/roʊl/', zh: 'n. 岗位，职责角色', distractors: ['rule', 'road', 'room']),
                StageWord(word: 'welcome', phonetic: '/ˈwelkəm/', zh: 'excl. 欢迎', distractors: ['well', 'week', 'work']),
                StageWord(word: 'yourself', phonetic: '/jʊrˈself/', zh: 'pron. 你自己', distractors: ['myself', 'yours', 'yellow']),
                StageWord(word: 'user', phonetic: '/ˈjuːzər/', zh: 'n. 用户', distractors: ['use', 'usual', 'useful']),
                StageWord(word: 'problem', phonetic: '/ˈprɑːbləm/', zh: 'n. 问题，难题', distractors: ['project', 'product', 'program']),
              ],
              patterns: [
                PatternItem(
                  patternEn: 'I have ... years of experience in ... .',
                  patternZh: '我在……领域有……年经验。',
                  exampleEn: 'I have three years of experience in product design.',
                  exampleZh: '我在产品设计领域有三年经验。',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 面试开场第一问',
                  lines: [
                    DialogueLine(speaker: 'A', speakerName: 'Oliver', en: 'Welcome! Could you tell me a bit about yourself?', zh: '欢迎！能先简单介绍一下你自己吗？'),
                    DialogueLine(speaker: 'B', speakerName: 'You', en: 'Sure! I have three years of experience, focusing on solving user problems.', zh: '当然！我有三年相关经验，专注于解决用户实际问题。'),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  static CourseBook _buildSentenceBlocksBook() {
    return const CourseBook(
      id: 'sentence_blocks_50',
      title: '万能开口母句积木特训',
      subtitle: '不用死背语法，掌握高频开口母句公式，换词一秒造十句',
      category: '口语专项',
      levelTag: 'A0-A2 造句神器',
      coverEmoji: '🧱',
      primaryColorValue: 0xFFD97706,
      secondaryColorValue: 0xFFFCD34D,
      units: [
        CourseUnit(
          unitIndex: 1,
          title: 'Unit 1 请求、建议与询问三大母句',
          bannerColorValue: 0xFFD97706,
          lessons: [
            CourseLesson(
              id: 'blk_u1_l1',
              lessonIndex: 1,
              title: '第 1 课 Do you happen to know... 万能打听句',
              subtitleEn: 'Polite Inquiry Formula',
              goalZh: '比直接问 Where/What 礼貌十倍的欧美高频打听公式',
              legacyDay: 25,
              words: [
                StageWord(word: 'happen', phonetic: '/ˈhæpən/', zh: 'v. 碰巧；发生', distractors: ['happy', 'handle', 'hurry']),
                StageWord(word: 'know', phonetic: '/noʊ/', zh: 'v. 知道', distractors: ['now', 'new', 'no']),
                StageWord(word: 'restroom', phonetic: '/ˈrestruːm/', zh: 'n. 洗手间', distractors: ['bedroom', 'classroom', 'restaurant']),
                StageWord(word: 'close', phonetic: '/kloʊz/', zh: 'v. 关门，打烊', distractors: ['clean', 'clear', 'clock']),
                StageWord(word: 'nearby', phonetic: '/ˌnɪrˈbaɪ/', zh: 'adv./adj. 在附近', distractors: ['nearly', 'nobody', 'normal']),
                StageWord(word: 'around', phonetic: '/əˈraʊnd/', zh: 'prep. 在周围，拐过', distractors: ['about', 'along', 'across']),
                StageWord(word: 'corner', phonetic: '/ˈkɔːrnər/', zh: 'n. 拐角，角落', distractors: ['center', 'color', 'coffee']),
                StageWord(word: 'right', phonetic: '/raɪt/', zh: 'n./adj. 右边；正确的', distractors: ['left', 'light', 'night']),
              ],
              patterns: [
                PatternItem(
                  patternEn: 'Do you happen to know ... ?',
                  patternZh: '请问你碰巧知道……吗？',
                  exampleEn: 'Do you happen to know when the store closes?',
                  exampleZh: '请问你碰巧知道这家店几点打烊吗？',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 商场礼貌问路问时间',
                  lines: [
                    DialogueLine(speaker: 'A', speakerName: 'You', en: 'Excuse me, do you happen to know if there is a restroom nearby?', zh: '打扰一下，请问您知道附近有洗手间吗？'),
                    DialogueLine(speaker: 'B', speakerName: 'Emma', en: 'Yes! Just around the corner on your right.', zh: '有的！就在您右手边拐角处。'),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  static CourseBook _buildAmericanLinkingBook() {
    return const CourseBook(
      id: 'american_linking',
      title: '美音连读弱读与盲听突破',
      subtitle: '攻克 wanna / gonna / 连读吞音，听懂母语者真实自然语速',
      category: '口语专项',
      levelTag: 'A2-B1 听说进阶',
      coverEmoji: '🎧',
      primaryColorValue: 0xFF7C3AED,
      secondaryColorValue: 0xFFC4B5FD,
      units: [
        CourseUnit(
          unitIndex: 1,
          title: 'Unit 1 高频口语缩读与连读',
          bannerColorValue: 0xFF7C3AED,
          lessons: [
            CourseLesson(
              id: 'lnk_u1_l1',
              lessonIndex: 1,
              title: '第 1 课 wanna / gonna / gotta 自然口语',
              subtitleEn: 'Everyday Spoken Reductions',
              goalZh: '听懂并自然说出美剧与日常对话最高频的三种缩读',
              legacyDay: 121,
              words: [
                StageWord(word: 'grab', phonetic: '/ɡræb/', zh: 'v. 随便吃点/买点；拿', distractors: ['grow', 'glad', 'give']),
                StageWord(word: 'bite', phonetic: '/baɪt/', zh: 'n. 吃一口，便餐', distractors: ['bike', 'bill', 'boat']),
                StageWord(word: 'head', phonetic: '/hed/', zh: 'v. 前往，出发走人', distractors: ['hear', 'hold', 'hand']),
                StageWord(word: 'soon', phonetic: '/suːn/', zh: 'adv. 很快，马上', distractors: ['some', 'same', 'sure']),
                StageWord(word: 'wanna', phonetic: '/ˈwɑːnə/', zh: '想要（want to 口语缩读）', distractors: ['gonna', 'gotta', 'water']),
                StageWord(word: 'gotta', phonetic: '/ˈɡɑːtə/', zh: '不得不（got to 口语缩读）', distractors: ['wanna', 'gonna', 'good']),
                StageWord(word: 'before', phonetic: '/bɪˈfɔːr/', zh: 'prep./conj. 在……之前', distractors: ['behind', 'between', 'because']),
                StageWord(word: 'love', phonetic: '/lʌv/', zh: 'v. 很喜欢，乐意', distractors: ['live', 'leave', 'look']),
              ],
              patterns: [
                PatternItem(
                  patternEn: 'Do you wanna grab a bite?',
                  patternZh: '你想不想去随便吃点东西？',
                  exampleEn: "I'm starving! Do you wanna grab a bite?",
                  exampleZh: '我饿坏了！你想去随便吃点东西吗？',
                ),
              ],
              dialogues: [
                DialogueScript(
                  title: '对话 1 · 下班约便餐',
                  lines: [
                    DialogueLine(speaker: 'A', speakerName: 'Jake', en: 'Hey, do you wanna grab a bite before we head home?', zh: '嘿，回家前想不想去随便吃点东西？'),
                    DialogueLine(speaker: 'B', speakerName: 'You', en: "I'd love to, but I gotta head out soon!", zh: '我很想去，但我马上就得走啦！'),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  // ---- Fun Mini-Dramas for Roleplay Dubbing Show (🎬 情景小短剧 · 角色配音秀) ----

  static const List<MiniDramaScript> miniDramas = [
    MiniDramaScript(
      id: 'drama_coffee_name',
      title: '咖啡馆写错名字乌龙',
      tagZh: '幽默日常 · 4 句轻松配',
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
      tagZh: '邻里破冰 · 零压力',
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
      roleB: '热心路人 You',
      lines: [
        DialogueLine(
          speaker: 'A',
          speakerName: '游客 Oliver',
          en: 'Excuse me! Am I going the right way to the subway?',
          zh: '打扰一下！我去地铁站走的方向对吗？',
        ),
        DialogueLine(
          speaker: 'B',
          speakerName: '热心路人 You',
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
          speakerName: '热心路人 You',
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
      wrongRepliesEn: ['Yes, I am a book.', 'Turn left yesterday.'],
    ),
    QuickReplyChallenge(
      promptEn: 'For here or to go?',
      promptZh: '（点餐时）堂食还是打包带走？',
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
      promptEn: 'Do you wanna grab some lunch together?',
      promptZh: '想不想一起去吃个午饭？',
      bestReplyEn: "Sounds great! Let's go.",
      bestReplyZh: '听起来太棒了！走吧。',
      wrongRepliesEn: ['My name is Alex.', 'Turn left at the bank.'],
    ),
    QuickReplyChallenge(
      promptEn: 'Would you like a window seat or an aisle seat?',
      promptZh: '您想要靠窗座位还是靠过道座位？',
      bestReplyEn: 'A window seat, please.',
      bestReplyZh: '麻烦给我靠窗的座位。',
      wrongRepliesEn: ['Two oranges, please.', 'It is raining outside.'],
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
