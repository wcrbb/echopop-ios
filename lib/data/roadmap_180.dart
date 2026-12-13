import '../models/lesson.dart';
import '../models/stage_models.dart';

class ReviewStation {
  final String id; // e.g. 'rev_1_3', 'rev_1_10', 'rev_1_30'
  final String kind; // '3day' | '10day' | '30day'
  final String title;
  final String subtitle;
  final int startDay;
  final int endDay;

  const ReviewStation({
    required this.id,
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.startDay,
    required this.endDay,
  });
}

class MonthInfo {
  final int month; // 1..6
  final String title;
  final String levelRange;
  final String subtitle;

  const MonthInfo({
    required this.month,
    required this.title,
    required this.levelRange,
    required this.subtitle,
  });
}

class Roadmap180 {
  static const List<MonthInfo> months = [
    MonthInfo(month: 1, title: '第 1 个月 · 破冰与生存表达', levelRange: 'A0 → A1', subtitle: '克服开口恐惧，拿下最高频生活与出行沟通'),
    MonthInfo(month: 2, title: '第 2 个月 · 都市生活全覆盖', levelRange: 'A1 → A2', subtitle: '租房、网购、健身、职场日常与朋友社交'),
    MonthInfo(month: 3, title: '第 3 个月 · 实用阅读与长句起步', levelRange: 'A2', subtitle: '看懂日常英文界面/短文，开始用连接词说长句'),
    MonthInfo(month: 4, title: '第 4 个月 · 深度交流与观点表达', levelRange: 'A2 → B1', subtitle: '辩论观点、影评科技、职场开会与地道俚语'),
    MonthInfo(month: 5, title: '第 5 个月 · 盲听进阶与短篇复述', levelRange: 'B1', subtitle: '听懂日常播客连读，独立复述故事与资讯'),
    MonthInfo(month: 6, title: '第 6 个月 · 自由交流与阅读实战', levelRange: 'B1 → B2', subtitle: '全英文无拐杖深聊，轻松看懂日常英文内容'),
  ];

  static MonthInfo monthForDay(int day) {
    if (day > 180) {
      final m = ((day - 1) ~/ 30) + 1;
      return MonthInfo(
        month: m,
        title: '第 $m 个月 · 自定义进阶扩展',
        levelRange: 'B2+',
        subtitle: '无限追加你的专属英语主题',
      );
    }
    final idx = ((day - 1) ~/ 30).clamp(0, 5);
    return months[idx];
  }

  /// Spiral Ebbinghaus Review Stations inserted between Days (without taking Day numbers!):
  /// - Every 3 days (dayInMonth == 3, 6, 13, 16, 23, 26): 3-day mini cross-review
  /// - Every 10 days (dayInMonth == 10, 20): 10-day major cross-review
  /// - End of month (dayInMonth == 30): 30-day monthly ultimate cross-exam
  static ReviewStation? reviewStationAfterDay(int day) {
    if (day < 1) return null;
    final monthStart = ((day - 1) ~/ 30) * 30 + 1;
    final dayInMonth = ((day - 1) % 30) + 1;
    final monthNum = ((day - 1) ~/ 30) + 1;

    if (dayInMonth == 30) {
      return ReviewStation(
        id: 'rev_m${monthNum}_30',
        kind: '30day',
        title: '🏅 第 $monthNum 个月终极交叉大复习',
        subtitle: '综合 Day $monthStart–$day 全月内容，交叉出新题验收',
        startDay: monthStart,
        endDay: day,
      );
    }
    if (dayInMonth == 10 || dayInMonth == 20) {
      final s = day - 9;
      return ReviewStation(
        id: 'rev_${s}_$day',
        kind: '10day',
        title: '🔥 10 天阶段大复习（Day $s–$day）',
        subtitle: '前 10 天词句与错题大交叉混练',
        startDay: s,
        endDay: day,
      );
    }
    if (dayInMonth == 3 ||
        dayInMonth == 6 ||
        dayInMonth == 13 ||
        dayInMonth == 16 ||
        dayInMonth == 23 ||
        dayInMonth == 26) {
      final s = day - 2;
      return ReviewStation(
        id: 'rev_${s}_$day',
        kind: '3day',
        title: '🔁 阶段小复习（Day $s–$day）',
        subtitle: '巩固前 3 天高频词句与薄弱项，防止遗忘',
        startDay: s,
        endDay: day,
      );
    }
    return null;
  }

  /// Generates Days 31..180 cleanly so the entire 6-month journey is built-in!
  static List<Lesson> buildMonths2To6() {
    final result = <Lesson>[];

    final specs = <int, List<List<String>>>{
      2: [
        ['租房看房问细节', 'Apartment Hunting', 'A1', 'I am looking for a bright apartment.', '我想找一间采光好的公寓。'],
        ['房屋报修与物业', 'Fixing Things at Home', 'A1', 'The sink in my bathroom is leaking.', '我卫生间的水槽漏水了。'],
        ['超市采购生鲜', 'Grocery Shopping', 'A1', 'Where can I find fresh fruit?', '请问新鲜水果在哪一区？'],
        ['网购与退换货', 'Online Shopping & Returns', 'A1', 'I would like to return this item.', '我想退掉这件商品。'],
        ['健身房打卡交流', 'At the Gym', 'A1', 'Are you using this machine?', '请问这台器械你正在用吗？'],
        ['理发店说清发型', 'Getting a Haircut', 'A1', 'Just a trim on the sides, please.', '两边稍微修短一点就行。'],
        ['银行开户与转账', 'At the Bank', 'A1', 'I need to open a checking account.', '我想开一个活期账户。'],
        ['寄快递与收包裹', 'Sending a Package', 'A1', 'How long does shipping take?', '寄过去大概需要多久？'],
        ['聊宠物与猫狗', 'Pets & Animals', 'A1', 'Do you have any pets at home?', '你家里养宠物了吗？'],
        ['在家做饭与食谱', 'Cooking at Home', 'A1', 'I tried making pasta last night.', '我昨晚试着做了意大利面。'],
        ['买票看演唱会', 'Concerts & Live Shows', 'A1', 'The live band was incredible!', '现场乐队太震撼了！'],
        ['预约看牙与体检', 'Doctor Appointment', 'A1', 'I want to book a checkup.', '我想预约一次体检。'],
        ['帮朋友搬家聊天', 'Helping a Friend Move', 'A1', 'Let me help you carry that box.', '我来帮你搬那个箱子吧。'],
        ['周末露营与徒步', 'Camping & Hiking', 'A2', 'The view from the top was worth it.', '山顶的风景太值了。'],
        ['聊性格与 MBTI', 'Personality & MBTI', 'A2', 'I am kind of an introvert.', '我算是个偏内向的人。'],
        ['职场请假与调休', 'Taking Time Off', 'A2', 'Could I take Friday off?', '请问我周五可以请一天假吗？'],
        ['团队聚餐破冰', 'Team Dinner Chat', 'A2', 'Cheers to a great project!', '为这个棒棒的项目干杯！'],
        ['早高峰地铁通勤', 'Daily Commute', 'A2', 'The subway was packed this morning.', '今天早上的地铁挤爆了。'],
        ['二手闲置买卖', 'Buying Second-hand', 'A2', 'Is the price still negotiable?', '这个价格还能小刀吗？'],
        ['手机电脑维修', 'Tech Repair Shop', 'A2', 'My laptop screen keeps flickering.', '我的笔记本屏幕一直在闪。'],
        ['聊熬夜与作息', 'Sleep & Night Owls', 'A2', 'I stayed up way too late.', '我昨晚熬夜熬太晚了。'],
        ['学一项新技能', 'Learning New Skills', 'A2', 'Practice makes a huge difference.', '多练真的差别很大。'],
        ['聊家乡美食', 'Hometown Food', 'A2', 'You have to try our local noodles.', '你一定要尝尝我们当地的面。'],
        ['在酒吧点特调', 'Ordering at a Bar', 'A2', 'Something light and fruity, please.', '来一杯清爽果味一点的吧。'],
        ['健身饮食与戒糖', 'Healthy Eating', 'A2', 'I am trying to cut down on sugar.', '我最近在努力戒糖。'],
        ['看展与逛博物馆', 'Art & Museums', 'A2', 'This painting really caught my eye.', '这幅画一下就吸引了我。'],
        ['聊童年游戏回忆', 'Childhood Memories', 'A2', 'I used to play that all day.', '我小时候能玩那个玩一整天。'],
        ['第 2 个月综合复盘', 'Month 2 Review', 'A2', 'Life has been super busy lately.', '最近生活过得特别充实。'],
        ['向朋友求助帮忙', 'Asking for a Favor', 'A2', 'Could you do me a quick favor?', '能帮我一个小忙吗？'],
        ['第 2 个月结业实战', 'Month 2 Graduation', 'A2', 'I feel much more confident now!', '我现在开口自信多啦！'],
      ],
      3: [
        ['看懂英文 App 界面', 'Reading App UI', 'A2', 'Tap settings to manage notifications.', '点设置可以管理通知提醒。'],
        ['读懂短视频热门评论', 'Short Video Comments', 'A2', 'This video totally made my day!', '这个视频让我开心了一整天！'],
        ['英文菜单深度拆解', 'Reading Full Menus', 'A2', 'Does this dish contain any nuts?', '请问这道菜含坚果吗？'],
        ['用 because 讲清原因', 'Explaining Reasons', 'A2', 'I love this cafe because it is quiet.', '我爱这家咖啡馆因为它很安静。'],
        ['用 although 表达转折', 'Making Contrasts', 'A2', 'Although it rained, we had fun.', '虽然下雨了，但我们玩得很开心。'],
        ['看懂旅行攻略段落', 'Reading Travel Guides', 'A2', 'Book tickets early to skip the line.', '提前订票可以免排队。'],
        ['读懂商品详情与评价', 'Product Reviews', 'A2', 'The battery lasts for two full days.', '电池能撑整整两天。'],
        ['对比两个数码产品', 'Comparing Gadgets', 'A2', 'This one is lighter and faster.', '这一款更轻也更快。'],
        ['看懂英文通知邮件', 'Reading Work Emails', 'A2', 'Please let me know if that works.', '请告诉我这个时间方不方便。'],
        ['读一则趣味短新闻', 'Short News Reading', 'A2', 'Scientists found a clever new way.', '科学家发现了一个巧妙的新办法。'],
        ['分享一本好书/文章', 'Sharing Good Reads', 'A2', 'The main idea really inspired me.', '它的核心观点特别启发我。'],
        ['看懂健身教程步骤', 'Workout Instructions', 'A2', 'Keep your back straight and breathe.', '保持背部挺直并均匀呼吸。'],
        ['用 if 聊假设情况', 'Talking About Ifs', 'A2', 'If I have time, I will join you.', '如果我有空就去找你。'],
        ['描述一个人的性格', 'Describing People', 'A2', 'She is easygoing and super funny.', '她性格随和又特别幽默。'],
        ['描述一件物品的外观', 'Describing Objects', 'A2', 'It is small, sleek, and fits in my pocket.', '它小巧精致，能装进口袋。'],
        ['看懂电影简介选片', 'Movie Synopses', 'A2', 'The plot sounds super interesting.', '这剧情听起来太有意思了。'],
        ['读懂咖啡豆风味卡', 'Reading Flavor Notes', 'A2', 'It has a smooth chocolate finish.', '它有丝滑的巧克力尾韵。'],
        ['用 so that 表达目的', 'Expressing Purpose', 'A2', 'I practice daily so that I can speak smoothly.', '我每天练就是为了说得顺畅。'],
        ['看懂软件更新日志', 'Reading Changelogs', 'A2', 'This update fixes several small bugs.', '这次更新修复了几个小问题。'],
        ['用一句话总结文章', 'Summarizing Articles', 'A2', 'Basically, the article says less is more.', '简单说，这篇文章讲的是少即是多。'],
        ['读懂活动海报信息', 'Event Posters', 'A2', 'Admission is free before 8 PM.', '晚上八点前免费入场。'],
        ['聊网课与自学心得', 'Self-Learning Tips', 'A2', 'Consistency beats perfection every time.', '坚持永远胜过追求完美。'],
        ['看懂餐厅差评与好评', 'Restaurant Reviews', 'A2', 'Great atmosphere, though a bit pricey.', '氛围超棒，就是稍微有点贵。'],
        ['用 when 串联时间线', 'Linking Timelines', 'A2', 'When I arrived, everyone was laughing.', '我到的时候大家正笑成一团。'],
        ['读懂简易菜谱步骤', 'Reading Recipes', 'A2', 'Simmer for ten minutes until soft.', '小火慢炖十分钟直到变软。'],
        ['聊社交媒体趋势', 'Social Media Trends', 'A2', 'Everyone is talking about it online.', '网上大家都在讨论这个。'],
        ['看懂租房合同关键词', 'Lease Keywords', 'A2', 'Utilities are included in the rent.', '水电杂费都包含在房租里了。'],
        ['第 3 个月阅读复盘', 'Month 3 Review', 'A2', 'I can read short English posts now!', '我现在能看懂英文短帖了！'],
        ['看图说一段完整话', 'Picture Storytelling', 'A2', 'In the picture, two friends are chatting.', '图里有两个朋友正在聊天。'],
        ['第 3 个月结业实战', 'Month 3 Graduation', 'A2', 'Reading and speaking help each other.', '阅读和口语真的相辅相成。'],
      ],
      4: [
        ['AI 工具改变生活', 'AI in Daily Life', 'B1', 'AI saves me hours of repetitive work.', 'AI 帮我省了好几个小时的重复劳动。'],
        ['远程办公深度辩论', 'Remote Work Debate', 'B1', 'Flexibility boosts my productivity.', '弹性时间大大提升了我的效率。'],
        ['职场自我介绍进阶版', 'Pro Self-Intro', 'B1', 'I focus on building user-friendly apps.', '我专注于打造好用的应用。'],
        ['开会礼貌插话与建议', 'Speaking in Meetings', 'B1', 'Can I jump in with a quick thought?', '我可以插一句简短的想法吗？'],
        ['深度聊一部好电影', 'Deep Movie Talk', 'B1', 'The ending caught me completely off guard.', '结局完全出乎我的意料。'],
        ['聊游戏与电竞体验', 'Gaming & Esports', 'B1', 'The teamwork makes this game addictive.', '团队配合让这游戏太上头了。'],
        ['年轻人的消费与理财', 'Money & Spending', 'B1', 'I prefer spending on experiences over stuff.', '比起买东西，我更愿为体验花钱。'],
        ['聊聊社交边界感', 'Personal Boundaries', 'B1', 'Saying no politely is an important skill.', '礼貌拒绝是一项很重要的技能。'],
        ['中外文化趣事对比', 'Culture Differences', 'B1', 'Small talk is a big part of the culture.', '寒暄闲聊是当地文化很大一部分。'],
        ['高频美剧地道俚语 1', 'Everyday Slang 1', 'B1', 'No way! You are pulling my leg.', '不会吧！你逗我玩呢。'],
        ['高频美剧地道俚语 2', 'Everyday Slang 2', 'B1', 'Let us play it by ear tonight.', '咱们今晚见机行事吧。'],
        ['面试高频题：优势劣势', 'Job Interview Prep', 'B1', 'I am a fast learner and stay calm.', '我上手很快，遇事也沉得住气。'],
        ['礼貌处理不同意见', 'Disagreeing Politely', 'B1', 'That makes sense, though I see it differently.', '有道理，不过我从另一个角度看。'],
        ['聊压力与情绪调节', 'Handling Stress', 'B1', 'A quick walk always clears my head.', '出去走一圈总能让我头脑清醒。'],
        ['聊聊理想的生活方式', 'Dream Lifestyle', 'B1', 'Work-life balance matters most to me.', '工作和生活平衡对我最重要。'],
        ['向别人安利一个好物', 'Recommending Stuff', 'B1', 'Trust me, it is a total game changer.', '信我，这东西真的彻底改变体验。'],
        ['复盘一次小失误', 'Learning from Mistakes', 'B1', 'Looking back, I should have double-checked.', '回头看，我当时该再核对一遍。'],
        ['聊音乐节与现场氛围', 'Music Festivals', 'B1', 'The energy in the crowd was unreal.', '现场观众的气氛简直绝了。'],
        ['聊副业与个人项目', 'Side Projects', 'B1', 'Building something of my own feels awesome.', '做个属于自己的项目感觉超棒。'],
        ['聊时间管理与专注力', 'Focus & Habits', 'B1', 'Putting my phone away helps me focus.', '把手机放远点特别帮我专注。'],
        ['聊户外运动与跑步', 'Outdoor Sports', 'B1', 'Running helps me recharge after work.', '跑步帮我在下班后重新充满电。'],
        ['聊美食探店与网红店', 'Foodie Spots', 'B1', 'Honestly, it is a bit overrated.', '老实说，有点被吹过头了。'],
        ['给朋友出谋划策', 'Giving Advice', 'B1', 'If I were you, I would give it a shot.', '换作是我，我会去试一试。'],
        ['聊隐私与数字极简', 'Digital Minimalism', 'B1', 'I muted most notifications to stay sane.', '我关了大部分通知让自己清静点。'],
        ['聊摄影与记录生活', 'Photography & Vlogs', 'B1', 'I love capturing candid everyday moments.', '我喜欢抓拍日常自然的瞬间。'],
        ['聊宠物经济与陪伴', 'Pet Companionship', 'B1', 'Coming home to a pet melts stress away.', '回家看到宠物瞬间融化所有压力。'],
        ['聊城市选择：大城小城', 'Big City vs Small Town', 'B1', 'Big cities offer more opportunities.', '大城市确实机会更多。'],
        ['第 4 个月深度复盘', 'Month 4 Review', 'B1', 'I can hold real opinionated talks now!', '我现在能聊有深度的观点了！'],
        ['即兴 2 分钟话题挑战', '2-Minute Topic Talk', 'B1', 'First of all, let me share my view.', '首先，让我分享一下我的看法。'],
        ['第 4 个月结业实战', 'Month 4 Graduation', 'B1', 'Four months in and still going strong!', '坚持四个月，状态越来越好！'],
      ],
      5: [
        ['听懂美音常见连读 1', 'Connected Speech 1', 'B1', 'Whatcha doing this weekend?', '你这周末干嘛呢？'],
        ['听懂美音常见连读 2', 'Connected Speech 2', 'B1', 'I kinda wanna grab some lunch.', '我有点想随便吃点午饭。'],
        ['精读一篇科技短资讯', 'Tech News Digest', 'B1', 'The new chip doubles battery efficiency.', '新芯片让电池能效翻倍。'],
        ['复述一篇有趣小故事', 'Retelling a Story', 'B1', 'Believe it or not, everything worked out.', '信不信由你，最后全都顺利解决了。'],
        ['盲听咖啡馆日常闲聊', 'Blind Listening: Cafe', 'B1', 'Did you catch what she said?', '你听清她刚才说什么了吗？'],
        ['精读职场效率博客', 'Productivity Blog', 'B1', 'Break big goals into tiny daily wins.', '把大目标拆成每天的小胜利。'],
        ['聊环保与可持续生活', 'Eco-Friendly Living', 'B1', 'Bringing my own cup is an easy habit.', '自带杯子是个很轻松的好习惯。'],
        ['盲听旅行问路突发状况', 'Blind Listening: Travel', 'B1', 'Our flight got delayed by two hours.', '我们的航班延误了两个小时。'],
        ['精读健康科普短文', 'Health Article', 'B1', 'Quality sleep boosts memory and mood.', '高质量睡眠能提升记忆力和心情。'],
        ['复述一部经典剧集片段', 'TV Show Recap', 'B1', 'The main character makes a bold choice.', '主角做了一个大胆的决定。'],
        ['聊播客与听音频学英文', 'Podcasts & Audio', 'B1', 'Listening while walking is effortless.', '边走路边听英文毫不费力。'],
        ['精读设计美学短评', 'Design Commentary', 'B1', 'Good design feels invisible and intuitive.', '好设计让人感觉自然又直觉。'],
        ['聊幽默感与英美冷笑话', 'Humor & Jokes', 'B1', 'I finally got the punchline!', '我终于听懂这个笑点了！'],
        ['盲听餐厅点单复杂要求', 'Blind Listening: Dining', 'B1', 'Could we get the sauce on the side?', '可以把酱料单独放一边吗？'],
        ['精读人物采访节选', 'Interview Excerpt', 'B1', 'Curiosity kept him going for decades.', '好奇心支撑他走了几十年。'],
        ['聊跨国团队协作', 'Global Teamwork', 'B1', 'Clear communication bridges time zones.', '清晰沟通能跨越时区障碍。'],
        ['精读心理学趣味短文', 'Psychology Bite', 'B1', 'Small rewards help habits stick longer.', '小奖励能让习惯坚持更久。'],
        ['盲听机场广播关键词', 'Airport Announcements', 'B1', 'Boarding starts at gate twenty-four.', '登机在 24 号登机口开始。'],
        ['聊人工智能与创意', 'AI & Creativity', 'B1', 'Tools amplify human imagination.', '工具放大了人类的想象力。'],
        ['复述一次难忘的旅行', 'Travel Story Recap', 'B1', 'The highlight was watching the sunrise.', '最难忘的是看日出那一刻。'],
        ['精读英文社区热门问答', 'Forum Q&A Reading', 'B1', 'The top comment nailed it perfectly.', '热评第一针见血地说中了。'],
        ['盲听朋友电话留言', 'Voicemail Listening', 'B1', 'Give me a ring when you are free.', '有空给我回个电话。'],
        ['聊终身学习与好奇心', 'Lifelong Learning', 'B1', 'Staying curious keeps life exciting.', '保持好奇心让生活永远精彩。'],
        ['精读英文产品发布介绍', 'Product Launch Copy', 'B1', 'Designed from the ground up for speed.', '从零设计，只为极致速度。'],
        ['聊个人成长与复盘习惯', 'Personal Reflection', 'B1', 'Weekly reviews keep me on track.', '每周复盘让我不偏航。'],
        ['盲听商店促销广播', 'Store Announcements', 'B1', 'Everything in aisle three is half off.', '三号货架全部半价。'],
        ['用英文写一段朋友圈文案', 'Social Caption Writing', 'B1', 'Good coffee, good vibes, great Sunday.', '好咖啡，好氛围，美好的周日。'],
        ['第 5 个月盲听阅读复盘', 'Month 5 Review', 'B1', 'Listening feels way clearer than before!', '听力比以前清晰太多了！'],
        ['听一篇短文并口头总结', 'Listen & Summarize', 'B1', 'To sum up, small daily steps add up.', '总结一下，每天一小步会积少成多。'],
        ['第 5 个月结业实战', 'Month 5 Graduation', 'B1', 'One month left to our 180-day goal!', '离 180 天目标只剩最后一个月！'],
      ],
      6: [
        ['无提示自由聊科技趋势', 'Free Talk: Tech', 'B2', 'What tech trend excites you the most?', '哪个科技趋势最让你兴奋？'],
        ['全英文处理旅行突发危机', 'Travel Crisis Roleplay', 'B2', 'My luggage did not arrive on this flight.', '我的行李没跟着这班飞机到。'],
        ['自由聊电影与导演风格', 'Free Talk: Cinema', 'B2', 'I love films that leave room to think.', '我喜欢留白让人回味的电影。'],
        ['英文长文速读抓重点', 'Skimming Articles', 'B2', 'Let me scan the key takeaways first.', '我先快速扫一遍核心要点。'],
        ['即兴辩论：效率 vs 慢生活', 'Debate: Speed vs Slow', 'B2', 'Slowing down actually sparks better ideas.', '慢下来反而能激发出更好的点子。'],
        ['模拟外企英文站会汇报', 'Standup Meeting', 'B2', 'Yesterday I wrapped up the core module.', '昨天我收尾了核心模块。'],
        ['自然使用填充词不冷场', 'Natural Fillers', 'B2', 'To be honest, I have not thought about it.', '老实说，我还没细想过这个。'],
        ['全英文教老外一道中国菜', 'Teaching Chinese Food', 'B2', 'Stir-fry on high heat for two minutes.', '大火快炒两分钟就好。'],
        ['看懂英文开源文档说明', 'Reading Tech Docs', 'B2', 'Follow these three steps to get started.', '按这三步就能快速上手。'],
        ['自由聊音乐如何影响心情', 'Music & Emotions', 'B2', 'This playlist instantly puts me in a good mood.', '这个歌单瞬间让我心情大好。'],
        ['模拟向外国朋友介绍家乡', 'Hometown Tour Guide', 'B2', 'You will fall in love with the night markets.', '你一定会爱上这里的夜市。'],
        ['用英文优雅表达不同立场', 'Nuanced Opinions', 'B2', 'I see both sides of the argument.', '我能理解这个争论的两面。'],
        ['全英文聊健康与运动计划', 'Fitness Goals', 'B2', 'My goal is to stay active three times a week.', '我的目标是每周保持三次运动。'],
        ['看懂英文播客完整访谈', 'Full Podcast Chat', 'B2', 'Her perspective really opened my eyes.', '她的视角真的让我大开眼界。'],
        ['自由聊阅读与信息筛选', 'Information Diet', 'B2', 'I try to read fewer but deeper pieces.', '我尽量少看杂讯，多读深度内容。'],
        ['模拟与外国客户谈需求', 'Client Communication', 'B2', 'Let us align on the timeline first.', '咱们先把时间线对齐一下。'],
        ['用英文讲一个幽默小段子', 'Telling a Funny Story', 'B2', 'Long story short, we laughed for an hour.', '长话短说，我们笑了一整小时。'],
        ['全英文聊理想中的未来', 'Future Plans', 'B2', 'I want to keep building cool products.', '我想继续做出很酷的产品。'],
        ['看懂英文新闻评论专栏', 'Opinion Columns', 'B2', 'The author makes a compelling case.', '作者的论证非常有说服力。'],
        ['自由聊旅行中的文化冲击', 'Culture Shock Stories', 'B2', 'It felt strange at first, then super fun.', '一开始觉得奇怪，后来觉得超好玩。'],
        ['模拟英文线上技术分享', 'Mini Presentation', 'B2', 'Today I will walk you through how it works.', '今天我带大家走一遍它的原理。'],
        ['自然夸人与高情商社交', 'High-EQ Networking', 'B2', 'It was genuinely inspiring talking to you.', '跟你聊天真的特别受启发。'],
        ['全英文复盘一本书的收获', 'Book Takeaway', 'B2', 'One quote from that book stuck with me.', '书里有句话一直印在我脑海里。'],
        ['自由聊生活里的小确幸', 'Little Joys in Life', 'B2', 'A quiet morning coffee is pure happiness.', '清晨一杯安静的咖啡就是纯粹的快乐。'],
        ['模拟无字幕看英文视频聊感想', 'Video Discussion', 'B2', 'I understood almost everything without subs!', '不开字幕我几乎全听懂了！'],
        ['全英文聊个人年度目标', 'Yearly Goals', 'B2', 'This year I finally broke through English!', '今年我终于突破英语大关了！'],
        ['模拟跨文化自由圆桌聊天', 'Roundtable Chat', 'B2', 'What is your take on this topic?', '你对这个话题怎么看？'],
        ['第 6 个月总复盘冲刺', 'Month 6 Sprint Review', 'B2', 'Half a year of daily habits paid off!', '半年的每日坚持全都值了！'],
        ['180 天模拟真实外国友人深聊', 'Real-World Deep Chat', 'B2', 'Feels like chatting with an old friend.', '感觉就像在和老朋友聊天。'],
        ['🎓 180 天半年毕业大典', '180-Day Graduation', 'B2', 'I can speak and read English with confidence!', '我终于能自信地说和看英文啦！'],
      ],
    };

    for (final entry in specs.entries) {
      final month = entry.key;
      final list = entry.value;
      for (int i = 0; i < list.length; i++) {
        final day = (month - 1) * 30 + i + 1;
        final item = list[i];
        final title = item[0];
        final sub = item[1];
        final level = item[2];
        final sampleEn = item[3];
        final sampleZh = item[4];
        result.add(
          Lesson(
            day: day,
            week: month,
            weekTitle: months[month - 1].title,
            title: title,
            subtitle: sub,
            level: level,
            isReviewDay: (i + 1) % 10 == 0 || i == 27 || i == 29,
            scenarioTitle: '$title 实战对话',
            scenarioRole: '友好的母语者朋友 Alex',
            scenarioPrompt:
                'Have a natural, engaging conversation with a 20-something Chinese learner about "$sub" ($title) at CEFR $level level. Encourage them to use practical spoken phrases.',
            goalZh: '围绕「$title」完成 5 轮以上自然英语交流。',
            goalEn: 'User completes 5+ natural turns discussing $sub.',
            openingLineEn: "Hey! Let's talk about $sub today. $sampleEn What about you?",
            openingLineZh: '嗨！今天咱们聊聊「$title」。$sampleZh 你呢？',
            chunks: [
              ChunkItem(
                en: sampleEn,
                zh: sampleZh,
                tip: '本课核心表达，可点「AI 追加新小节」扩展更多词汇与句型',
                exampleEn: sampleEn,
                exampleZh: sampleZh,
              ),
            ],
          ),
        );
      }
    }
    return result;
  }

  /// Verified word-level dictionary (exact IPA + exact Chinese meaning).
  /// Prevents ever attaching a full sentence translation to an individual word!
  static const Map<String, List<String>> _verifiedWordDict = {
    'hi': ['/haɪ/', '嗨、你好'],
    'hello': ['/həˈloʊ/', '你好'],
    'hey': ['/heɪ/', '嘿、嗨'],
    "i'm": ['/aɪm/', '我是（I am 的缩写）'],
    'nice': ['/naɪs/', '好的、愉快的'],
    'meet': ['/miːt/', '遇见、认识'],
    'from': ['/frʌm/', '来自'],
    'call': ['/kɔːl/', '叫、称呼'],
    'sorry': ['/ˈsɒri/', '对不起、不好意思'],
    'again': ['/əˈɡen/', '再一次'],
    'speak': ['/spiːk/', '说、讲'],
    'slower': ['/ˈsloʊər/', '更慢一点'],
    'mean': ['/miːn/', '意思是'],
    'learning': ['/ˈlɜːrnɪŋ/', '正在学习'],
    'english': ['/ˈɪŋɡlɪʃ/', '英语'],
    'could': ['/kʊd/', '可以、能（礼貌用法）'],
    'iced': ['/aɪst/', '冰的、加冰的'],
    'hot': ['/hɒt/', '热的'],
    'coffee': ['/ˈkɒfi/', '咖啡'],
    'latte': ['/ˈlɑːteɪ/', '拿铁咖啡'],
    'americano': ['/əˌmerɪˈkɑːnoʊ/', '美式咖啡'],
    'please': ['/pliːz/', '请、麻烦'],
    'less': ['/les/', '更少、少一点'],
    'ice': ['/aɪs/', '冰块'],
    'size': ['/saɪz/', '尺码、杯型'],
    'medium': ['/ˈmiːdiəm/', '中号、中杯'],
    'table': ['/ˈteɪbəl/', '餐桌'],
    'recommend': ['/ˌrekəˈmend/', '推荐'],
    'check': ['/tʃek/', '账单、买单'],
    'excuse': ['/ɪkˈskjuːz/', '打扰、原谅'],
    'where': ['/wer/', '在哪里'],
    'subway': ['/ˈsʌbweɪ/', '地铁'],
    'station': ['/ˈsteɪʃən/', '车站'],
    'bookstore': ['/ˈbʊkstɔːr/', '书店'],
    'far': ['/fɑːr/', '远的'],
    'straight': ['/streɪt/', '笔直地、直走'],
    'turn': ['/tɜːrn/', '转弯'],
    'left': ['/left/', '左边'],
    'right': ['/raɪt/', '右边'],
    'much': ['/mʌtʃ/', '多少'],
    'water': ['/ˈwɔːtər/', '水'],
    'pay': ['/peɪ/', '支付、付钱'],
    'card': ['/kɑːrd/', '银行卡'],
    'around': ['/əˈraʊnd/', '大约、在……左右'],
    'receipt': ['/rɪˈsiːt/', '小票、收据'],
    'pretty': ['/ˈprɪti/', '相当、挺'],
    'good': ['/ɡʊd/', '好的'],
    'thanks': ['/θæŋks/', '谢谢'],
    'busy': ['/ˈbɪzi/', '忙碌的'],
    'freezing': ['/ˈfriːzɪŋ/', '极冷的、冻僵的'],
    'jacket': ['/ˈdʒækɪt/', '外套、夹克'],
    'rain': ['/reɪn/', '下雨'],
    'later': ['/ˈleɪtər/', '稍后、待会儿'],
    'humid': ['/ˈhjuːmɪd/', '潮湿的'],
    'fan': ['/fæn/', '粉丝、爱好者'],
    'craving': ['/ˈkreɪvɪŋ/', '嘴馋、极想吃'],
    'spicy': ['/ˈspaɪsi/', '辣的'],
    'food': ['/fuːd/', '食物'],
    'tastes': ['/teɪsts/', '尝起来'],
    'amazing': ['/əˈmeɪzɪŋ/', '很棒的、惊艳的'],
    'looking': ['/ˈlʊkɪŋ/', '看、逛'],
    'try': ['/traɪ/', '尝试、试穿'],
    'fits': ['/fɪts/', '合身'],
    'watched': ['/wɒtʃt/', '看过（watch过去式）'],
    'movies': ['/ˈmuːviz/', '电影'],
    'worth': ['/wɜːrθ/', '值得的'],
    'music': ['/ˈmjuːzɪk/', '音乐'],
    'plans': ['/plænz/', '计划、安排'],
    'weekend': ['/ˌwiːkˈend/', '周末'],
    'chill': ['/tʃɪl/', '放松、躺平'],
    'home': ['/hoʊm/', '家'],
    'gym': ['/dʒɪm/', '健身房'],
    'awesome': ['/ˈɔːsəm/', '太棒了'],
    'living': ['/ˈlɪvɪŋ/', '生计、谋生'],
    'work': ['/wɜːrk/', '工作'],
    'tech': ['/tek/', '科技、互联网行业'],
    'project': ['/ˈprɒdʒekt/', '项目'],
    'exhausted': ['/ɪɡˈzɔːstɪd/', '精疲力竭的、累瘫的'],
    'rough': ['/rʌf/', '艰难的、难熬的'],
    'annoying': ['/əˈnɔɪɪŋ/', '烦人的'],
    'better': ['/ˈbetər/', '更好的'],
    'opinion': ['/əˈpɪnjən/', '观点、看法'],
    'agree': ['/əˈɡriː/', '同意'],
    'depends': ['/dɪˈpendz/', '取决于、看情况'],
    'free': ['/friː/', '有空的、免费的'],
    'grab': ['/ɡræb/', '顺手拿、约着吃/喝'],
    'yesterday': ['/ˈjestərdeɪ/', '昨天'],
    'went': ['/went/', '去了（go过去式）'],
    'expected': ['/ɪkˈspektɪd/', '预期的'],
    'haircut': ['/ˈherkʌt/', '发型、理发'],
    'kind': ['/kaɪnd/', '友善的、客气的'],
    'reservation': ['/ˌrezərˈveɪʃən/', '预订'],
    'checkout': ['/ˈtʃekaʊt/', '退房、结账'],
    'vacation': ['/veɪˈkeɪʃən/', '度假'],
    'staying': ['/ˈsteɪɪŋ/', '停留、居住'],
    'headache': ['/ˈhedeɪk/', '头疼'],
    'fever': ['/ˈfiːvər/', '发烧'],
    'cold': ['/koʊld/', '感冒、冷的'],
    'addicted': ['/əˈdɪktɪd/', '上瘾的'],
    'battery': ['/ˈbætəri/', '电池、电量'],
    'vibe': ['/vaɪb/', '氛围感、感觉'],
    'prefer': ['/prɪˈfɜːr/', '更喜欢'],
    'late': ['/leɪt/', '迟到的、晚的'],
    'waiting': ['/ˈweɪtɪŋ/', '等待'],
    'worries': ['/ˈwɜːriz/', '担心'],
    'basically': ['/ˈbeɪsɪkli/', '基本上、简单来说'],
    'touch': ['/tʌtʃ/', '联系'],
    'apartment': ['/əˈpɑːrtmənt/', '公寓'],
    'leaking': ['/ˈliːkɪŋ/', '漏水'],
    'fresh': ['/freʃ/', '新鲜的'],
    'return': ['/rɪˈtɜːrn/', '退货、归还'],
    'machine': ['/məˈʃiːn/', '机器、器械'],
    'shipping': ['/ˈʃɪpɪŋ/', '快递、运费'],
    'pets': ['/pets/', '宠物'],
    'pasta': ['/ˈpɑːstə/', '意大利面'],
    'checkup': ['/ˈtʃekʌp/', '体检'],
    'view': ['/vjuː/', '风景、视野'],
    'introvert': ['/ˈɪntrəvɜːrt/', '内向的人'],
    'packed': ['/pækt/', '挤满人的'],
    'negotiable': ['/nɪˈɡoʊʃəbəl/', '可议价的'],
    'sugar': ['/ˈʃʊɡər/', '糖'],
    'favor': ['/ˈfeɪvər/', '帮忙、恩惠'],
    'confident': ['/ˈkɒnfɪdənt/', '自信的'],
    'settings': ['/ˈsetɪŋz/', '设置'],
    'quiet': ['/ˈkwaɪət/', '安静的'],
    'lighter': ['/ˈlaɪtər/', '更轻的'],
    'faster': ['/ˈfæstər/', '更快的'],
    'article': ['/ˈɑːrtɪkəl/', '文章'],
    'habit': ['/ˈhæbɪt/', '习惯'],
    'flexible': ['/ˈfleksəbəl/', '灵活的'],
    'focus': ['/ˈfoʊkəs/', '专注'],
    'stress': ['/stres/', '压力'],
    'balance': ['/ˈbæləns/', '平衡'],
    'podcast': ['/ˈpɒdkæst/', '播客'],
    'delayed': ['/dɪˈleɪd/', '延误的'],
    'luggage': ['/ˈlʌɡɪdʒ/', '行李'],
  };

  /// Converts any Lesson's built-in chunks into a playable Stage 1 (7-step loop!)
  /// ONLY selects words with 100% verified dictionary meanings & IPA phonetics!
  static LessonStage buildDefaultStage1(Lesson lesson) {
    final words = <StageWord>[];
    final sentences = <StageSentence>[];
    final seenWords = <String>{};

    const commonDistractors = [
      'water', 'tomorrow', 'happy', 'coffee', 'friend', 'today', 'please', 'great'
    ];

    for (final c in lesson.chunks) {
      final cleanWords = c.exampleEn
          .replaceAll(RegExp(r"[^a-zA-Z'\s]"), ' ')
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .toList();

      final highlights = <String>[];
      for (final w in cleanWords) {
        final low = w.toLowerCase();
        final entry = _verifiedWordDict[low];
        if (entry != null) {
          highlights.add(w);
          if (words.length < 4 && !seenWords.contains(low)) {
            seenWords.add(low);
            words.add(
              StageWord(
                word: w,
                phonetic: entry[0],
                zh: entry[1],
                distractors: commonDistractors
                    .where((d) => d.toLowerCase() != low)
                    .take(3)
                    .toList(),
              ),
            );
          }
        }
      }

      sentences.add(
        StageSentence(
          en: c.exampleEn,
          zh: c.exampleZh.isNotEmpty ? c.exampleZh : c.zh,
          tip: c.tip,
          swapEn: c.en.contains('[') ? c.exampleEn : '',
          swapZh: c.zh,
          highlightWords: highlights,
          distractorWords: const ['very', 'yesterday', 'maybe'],
        ),
      );
    }

    if (words.length < 3) {
      for (final fallbackKey in ['hello', 'please', 'thanks', 'good']) {
        if (words.length >= 3) break;
        if (!seenWords.contains(fallbackKey)) {
          seenWords.add(fallbackKey);
          final entry = _verifiedWordDict[fallbackKey]!;
          words.add(
            StageWord(
              word: fallbackKey,
              phonetic: entry[0],
              zh: entry[1],
              distractors: commonDistractors
                  .where((d) => d != fallbackKey)
                  .take(3)
                  .toList(),
            ),
          );
        }
      }
    }

    return LessonStage(
      stageIndex: 1,
      title: '${lesson.title} · 基础核心',
      words: words,
      sentences: sentences.isEmpty
          ? [
              StageSentence(
                en: lesson.openingLineEn,
                zh: lesson.openingLineZh,
                highlightWords: [words.first.word],
                distractorWords: const ['very', 'maybe'],
              ),
            ]
          : sentences,
    );
  }
}
