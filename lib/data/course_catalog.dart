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

  /// Dynamically builds genuine progressive snowball [学 -> 练 -> 用] steps
  /// directly from ANY lesson's own vocabulary, sentence patterns, and dialogues!
  static List<FreeTalkConcept> resolveFreeTalkConcepts(CourseLesson lesson) {
    if (lesson.freeTalkConcepts.isNotEmpty) return lesson.freeTalkConcepts;
    final concepts = <FreeTalkConcept>[];
    final words = lesson.words.take(3).toList();
    const fallbackWrongs = ['yesterday', 'umbrella', 'hospital', 'library'];

    for (int i = 0; i < words.length; i++) {
      final w = words[i];
      final pat = i < lesson.patterns.length
          ? lesson.patterns[i]
          : (lesson.patterns.isNotEmpty ? lesson.patterns.first : null);
      final dlgLines = lesson.dialogues.isNotEmpty
          ? lesson.dialogues.first.lines
          : const <DialogueLine>[];

      // Snowball: find the real sentence in this lesson that uses `w.word`
      String fullSent = '';
      String fullZh = '';
      for (final line in dlgLines) {
        if (line.en.toLowerCase().contains(w.word.toLowerCase())) {
          fullSent = line.en;
          fullZh = line.zh;
          break;
        }
      }
      if (fullSent.isEmpty && pat != null) {
        fullSent = pat.exampleEn;
        fullZh = pat.exampleZh;
      }
      if (fullSent.isEmpty) {
        fullSent = w.word;
        fullZh = w.zh;
      }

      final reg = RegExp(RegExp.escape(w.word), caseSensitive: false);
      final blanked = reg.hasMatch(fullSent)
          ? fullSent.replaceFirst(reg, '_____')
          : '_____ (${w.zh})';

      // Extract a 2-3 word snowball phrase chunk around the target word!
      final cleanTokens = fullSent
          .replaceAll(RegExp(r'[.?!,"]'), '')
          .split(RegExp(r'\s+'))
          .where((t) => t.isNotEmpty)
          .toList();
      final hitIdx = cleanTokens
          .indexWhere((t) => t.toLowerCase() == w.word.toLowerCase());
      String phraseChunk = fullSent;
      if (hitIdx != -1 && cleanTokens.length >= 2) {
        final start = hitIdx > 0 ? hitIdx - 1 : 0;
        final end = (start + 3).clamp(1, cleanTokens.length);
        phraseChunk = cleanTokens.sublist(start, end).join(' ');
      }

      final wrongWord = w.distractors.isNotEmpty
          ? w.distractors.first
          : fallbackWrongs[i % fallbackWrongs.length];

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
          tutorEn: "Let's practice this expression in our scenario!",
          tutorZh: '咱们在当前情境里把这句说出口吧！',
          replyEn: fullSent,
          replyZh: fullZh,
        ));
      }

      concepts.add(FreeTalkConcept(
        situationPromptZh: '在「${lesson.title}」场景中，想表达“${w.zh}”的核心词是...',
        targetWord: w.word,
        targetPosZh: w.zh,
        wrongWord: wrongWord,
        wrongPosZh: '非本意干扰项',
        fillBlankTemplate: blanked,
        fillBlankAnswer: w.word,
        fillBlankFullEn: fullSent,
        fillBlankZh: fullZh,
        phraseEn: phraseChunk,
        phraseZh: '含「${w.word}」的核心词块（句意：$fullZh）',
        wrongPhrases: const ['wrong place yesterday', 'closed last winter'],
        listenAudioEn: fullSent,
        listenMeaningCorrectZh: fullZh,
        listenMeaningWrongsZh: const ['抱歉，航班已经取消了', '这件外套没有大号了'],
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

        final dlg2Lines = <DialogueLine>[];
        for (int i = 0; i < st.sentences.length; i++) {
          final s = st.sentences[i];
          if (s.swapEn.isNotEmpty && s.swapEn != s.en) {
            dlg2Lines.add(DialogueLine(
              speaker: dlg2Lines.length.isEven ? 'A' : 'B',
              speakerName: dlg2Lines.length.isEven ? 'Jake' : 'You',
              en: s.en,
              zh: s.zh,
            ));
            dlg2Lines.add(DialogueLine(
              speaker: dlg2Lines.length.isEven ? 'A' : 'B',
              speakerName: dlg2Lines.length.isEven ? 'Jake' : 'You',
              en: s.swapEn,
              zh: s.swapZh.isNotEmpty ? s.swapZh : s.zh,
            ));
          }
        }
        if (dlg2Lines.isEmpty && l.chunks.isNotEmpty) {
          for (int i = 0; i < l.chunks.length; i++) {
            dlg2Lines.add(DialogueLine(
              speaker: i.isEven ? 'A' : 'B',
              speakerName: i.isEven ? 'Jake' : 'You',
              en: l.chunks[i].exampleEn,
              zh: l.chunks[i].exampleZh,
            ));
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
