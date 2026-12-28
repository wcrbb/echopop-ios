import 'dart:async';
import 'package:flutter/material.dart';
import 'data/course_catalog.dart';
import 'models/app_settings.dart';
import 'models/course_models.dart';
import 'models/lesson.dart';
import 'models/phrase_card.dart';
import 'models/stage_models.dart';
import 'screens/course_library_tab.dart';
import 'screens/games_hub_tab.dart';
import 'screens/practice_tab.dart';
import 'screens/learn_tab.dart';
import 'screens/reinforce_tab.dart';
import 'screens/settings_screen.dart';
import 'services/dictionary_service.dart';
import 'services/feedback_service.dart';
import 'services/lan_sync_service.dart';
import 'services/reminder_service.dart';
import 'services/storage_service.dart';
import 'services/voice_service.dart';
import 'theme/app_themes.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SpeakEasyApp());
}

class SpeakEasyApp extends StatefulWidget {
  const SpeakEasyApp({super.key});

  @override
  State<SpeakEasyApp> createState() => _SpeakEasyAppState();
}

class _SpeakEasyAppState extends State<SpeakEasyApp>
    with WidgetsBindingObserver {
  final StorageService _storage = StorageService();
  final VoiceService _voice = VoiceService();
  final ReminderService _reminders = ReminderService();
  final DictionaryService _dictionary = DictionaryService();
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  bool _loading = true;
  int _tabIndex = 0; // V6.1 4 Tabs: 0: 学习, 1: 实战, 2: 强化, 3: 游戏
  List<Lesson> _legacyLessons = [];
  List<CourseBook> _books = [];
  List<PhraseCard> _phraseCards = [];
  List<MistakeItem> _mistakes = [];
  AppSettings _settings = const AppSettings();
  CourseLesson? _activePracticeLesson;
  DateTime _sessionStart = DateTime.now();
  bool _isInForeground = true;
  Timer? _liveStudyTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bootstrap();
    _startLiveStudyTicker();
  }

  void _startLiveStudyTicker() {
    _liveStudyTimer?.cancel();
    _liveStudyTimer = Timer.periodic(const Duration(seconds: 15), (_) async {
      if (_loading || !_isInForeground || !mounted) return;
      await _flushStudySessionSeconds();
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _liveStudyTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    LanSyncService.instance.stopHosting();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_loading) return;
    if (state == AppLifecycleState.resumed) {
      _isInForeground = true;
      _sessionStart = DateTime.now();
      _syncReminders();
      _triggerAutoWifiSync();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _flushStudySessionSeconds();
      _isInForeground = false;
      _syncReminders();
      LanSyncService.instance.stopHosting();
    }
  }

  Future<void> _flushStudySessionSeconds() async {
    final now = DateTime.now();
    final delta = now.difference(_sessionStart).inSeconds;
    _sessionStart = now;
    if (delta >= 5 && delta <= 7200) {
      await _storage.recordDailyActivity(addSeconds: delta);
    }
  }

  Future<void> _triggerAutoWifiSync({bool force = false}) async {
    final peer = await LanSyncService.instance.autoSyncOnSameWifi(
      storage: _storage,
      force: force,
      onSyncedCallback: () async {
        await _reloadAll();
      },
    );
    if (peer != null && mounted) {
      _messengerKey.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('🔄 已在同一 Wi-Fi 下与「${peer.deviceName}」自动同步进度'),
            duration: const Duration(seconds: 3),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  CourseBook get _activeBook {
    return _books.firstWhere(
      (b) => b.id == _settings.activeBookId,
      orElse: () => _books.first,
    );
  }

  List<CourseBook> _assembleAllBooks(List<Lesson> legacyLessons) {
    final customRaw = _storage.getCustomCourseBooks();
    final customWithAppended = customRaw.map((b) {
      final extra = _storage.getAppendedUnitsForBook(b.id);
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

    final systemIds = [
      'roadmap_180',
      'cefr_a0_starter',
      'cefr_a2_connector',
      'overseas_living',
      'daily_shopping_dining',
      'small_talk_social',
      'global_travel_pass',
      'workplace_office',
      'job_interview_pro',
      'sentence_blocks_50',
      'american_linking',
    ];
    final appendedMap = {
      for (final id in systemIds) id: _storage.getAppendedUnitsForBook(id),
    };
    final systemBooks = CourseCatalog.buildSystemBooks(
      legacyLessons: legacyLessons,
      curatedStages180: _storage.curatedStages180,
      appendedUnitsByBook: appendedMap,
    );
    return [...customWithAppended, ...systemBooks];
  }

  CourseLesson? _findActiveLessonInBook(CourseBook book) {
    final done = _storage.getCompletedNodes();
    for (final l in book.allLessons) {
      if (!done.contains('${l.id}_words')) return l;
    }
    return book.allLessons.firstOrNull;
  }

  Future<void> _bootstrap() async {
    await _storage.init();
    final settings = _storage.getSettings();
    _voice.updateSettings(settings);
    FeedbackService.instance.updateSettings(settings);
    await _voice.init();
    await _dictionary.init();
    final legacyLessons = await _storage.loadCurriculum();
    final allBooks = _assembleAllBooks(legacyLessons);
    final activeBook = allBooks.firstWhere(
      (b) => b.id == settings.activeBookId,
      orElse: () => allBooks.first,
    );

    setState(() {
      _legacyLessons = legacyLessons;
      _books = allBooks;
      _phraseCards = _storage.getPhraseCards();
      _mistakes = _storage.getMistakes();
      _settings = settings;
      _activePracticeLesson = _findActiveLessonInBook(activeBook);
      _loading = false;
    });
    _syncReminders();
    _triggerAutoWifiSync(force: true);
  }

  Future<void> _syncReminders() async {
    final metGoal =
        _storage.getTodayStudyMinutes() >= _settings.dailyGoalMinutes;
    await _reminders.syncReminders(
      _settings,
      studiedToday: _storage.studiedToday || metGoal,
      currentStreak: _storage.getCurrentStreak(),
      isAppInForeground: _isInForeground,
    );
  }

  Future<void> _reloadAll() async {
    final legacyLessons = await _storage.loadCurriculum();
    final settings = _storage.getSettings();
    final allBooks = _assembleAllBooks(legacyLessons);
    final activeBook = allBooks.firstWhere(
      (b) => b.id == settings.activeBookId,
      orElse: () => allBooks.first,
    );

    setState(() {
      _legacyLessons = legacyLessons;
      _books = allBooks;
      _phraseCards = _storage.getPhraseCards();
      _mistakes = _storage.getMistakes();
      _settings = settings;
      _activePracticeLesson = _findActiveLessonInBook(activeBook);
    });
    _voice.updateSettings(_settings);
    FeedbackService.instance.updateSettings(_settings);
    _syncReminders();
  }

  void _refreshLocalData() async {
    await _flushStudySessionSeconds();
    if (!mounted) return;
    setState(() {
      _phraseCards = _storage.getPhraseCards();
      _mistakes = _storage.getMistakes();
    });
    _syncReminders();
    _triggerAutoWifiSync();
  }

  void _openCourseSwitcherModal(BuildContext ctx) {
    Navigator.of(ctx).push(
      MaterialPageRoute(
        builder: (mCtx) => Scaffold(
          appBar: AppBar(title: const Text('切换系统课程与职业方向')),
          body: CourseLibraryTab(
            books: _books,
            activeBookId: _activeBook.id,
            settings: _settings,
            storage: _storage,
            onSelectBook: (book) async {
              await _storage.recordRecentBook(book.id);
              final updated = _settings.copyWith(activeBookId: book.id);
              await _storage.saveSettings(updated);
              setState(() {
                _settings = updated;
                _activePracticeLesson = _findActiveLessonInBook(book);
              });
              if (mCtx.mounted) Navigator.of(mCtx).pop();
            },
            onCustomBookCreated: (newBook) async {
              await _storage.addCustomCourseBook(newBook);
              await _storage.recordRecentBook(newBook.id);
              final updated = _settings.copyWith(activeBookId: newBook.id);
              await _storage.saveSettings(updated);
              setState(() {
                _books = [
                  newBook,
                  ..._books.where((b) => b.id != newBook.id),
                ];
                _settings = updated;
                _activePracticeLesson = newBook.allLessons.firstOrNull;
              });
            },
          ),
        ),
      ),
    );
  }

  Future<void> _cycleTheme(BuildContext ctx) async {
    FeedbackService.instance.tap();
    final next = AppThemes.nextAfter(_settings.themeId);
    final updated = _settings.copyWith(themeId: next.id);
    await _storage.saveSettings(updated);
    setState(() => _settings = updated);
    if (!ctx.mounted) return;
    ScaffoldMessenger.of(ctx)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('🎨 已切换主题：${next.name}'),
          duration: const Duration(milliseconds: 1000),
        ),
      );
  }

  void _showDictionaryModal(BuildContext ctx) {
    final ctrl = TextEditingController();
    var results = <DictEntry>[];

    showModalBottomSheet(
      context: ctx,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sCtx) => StatefulBuilder(
        builder: (sCtx, setModalState) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              4,
              18,
              MediaQuery.of(sCtx).viewInsets.bottom + 18,
            ),
            child: SizedBox(
              height: 430,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '📖 权威离线词典（内置 ${_dictionary.wordCount} 词）',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: ctrl,
                    autofocus: true,
                    decoration: const InputDecoration(
                      hintText: '输入英文查中文，或输入中文反查英文（如：orange / 橙子）',
                      prefixIcon: Icon(Icons.search_rounded),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (q) => setModalState(
                      () => results = _dictionary.search(q, limit: 25),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: results.isEmpty
                        ? Center(
                            child: Text(
                              ctrl.text.trim().isEmpty
                                  ? '支持英汉 / 汉英毫秒级离线查词'
                                  : '未找到匹配的词条',
                            ),
                          )
                        : ListView.separated(
                            itemCount: results.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),
                            itemBuilder: (_, i) {
                              final item = results[i];
                              return ListTile(
                                dense: true,
                                title: Text(
                                  '${item.word}  ${item.phonetic}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                subtitle: Text(item.zh),
                                trailing: IconButton(
                                  icon: const Icon(
                                    Icons.volume_up_rounded,
                                    size: 20,
                                  ),
                                  onPressed: () => _voice.speak(item.word),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showStreakCalendarDialog(BuildContext ctx) {
    final streakDates = _storage.getStreakDates();
    final allLogs = _storage.getAllDailyLogs();
    final now = DateTime.now();
    DateTime viewMonth = DateTime(now.year, now.month, 1);
    String selectedKey = StorageService.formatDateKey(now);

    showModalBottomSheet(
      context: ctx,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sCtx) {
        return StatefulBuilder(
          builder: (sCtx, setSheetState) {
            final cs = Theme.of(sCtx).colorScheme;
            final daysInMonth =
                DateTime(viewMonth.year, viewMonth.month + 1, 0).day;
            final firstWeekday =
                DateTime(viewMonth.year, viewMonth.month, 1).weekday;
            final leadingEmpty = firstWeekday - 1;
            final totalCells = leadingEmpty + daysInMonth;
            final selectedLog =
                allLogs[selectedKey] ?? DailyStudyLog(dateKey: selectedKey);
            final selectedChecked = streakDates.contains(selectedKey) ||
                selectedLog.studySeconds >= 60 ||
                selectedLog.lessonsCompleted > 0 ||
                selectedLog.gamesPlayed > 0;

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Text(
                          '🔥 连续学习打卡',
                          style: TextStyle(
                            fontSize: 17.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF3E0),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '连续 ${_storage.getCurrentStreak()} 天 · 累计 ${_storage.getTotalStudiedDays()} 天',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFE65100),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left_rounded),
                          onPressed: () {
                            FeedbackService.instance.tap();
                            setSheetState(() {
                              viewMonth = DateTime(
                                viewMonth.year,
                                viewMonth.month - 1,
                                1,
                              );
                            });
                          },
                        ),
                        Text(
                          '${viewMonth.year}年${viewMonth.month}月',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.chevron_right_rounded),
                          onPressed: () {
                            FeedbackService.instance.tap();
                            setSheetState(() {
                              viewMonth = DateTime(
                                viewMonth.year,
                                viewMonth.month + 1,
                                1,
                              );
                            });
                          },
                        ),
                      ],
                    ),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Text('一', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        Text('二', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        Text('三', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        Text('四', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        Text('五', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        Text('六', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        Text('日', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 7,
                        mainAxisSpacing: 6,
                        crossAxisSpacing: 6,
                      ),
                      itemCount: totalCells,
                      itemBuilder: (_, idx) {
                        if (idx < leadingEmpty) return const SizedBox.shrink();
                        final dayNum = idx - leadingEmpty + 1;
                        final d = DateTime(
                          viewMonth.year,
                          viewMonth.month,
                          dayNum,
                        );
                        final key = StorageService.formatDateKey(d);
                        final isSelected = key == selectedKey;
                        final checked = streakDates.contains(key) ||
                            (allLogs[key]?.studySeconds ?? 0) >= 60;
                        final isToday =
                            key == StorageService.formatDateKey(now);

                        return InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            FeedbackService.instance.tap();
                            setSheetState(() => selectedKey = key);
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? const Color(0xFF28C76F)
                                  : checked
                                      ? const Color(0xFF28C76F)
                                          .withValues(alpha: 0.18)
                                      : cs.surfaceContainerHighest
                                          .withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(12),
                              border: isToday && !isSelected
                                  ? Border.all(
                                      color: const Color(0xFF28C76F),
                                      width: 1.5,
                                    )
                                  : null,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '$dayNum',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: isSelected
                                        ? Colors.white
                                        : cs.onSurface,
                                  ),
                                ),
                                if (checked)
                                  const Text('🔥', style: TextStyle(fontSize: 8.5)),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: cs.outlineVariant.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                '📅 $selectedKey 学习记录',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14.5,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                selectedChecked ? '✅ 已打卡' : '未打卡',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                  color: selectedChecked
                                      ? const Color(0xFF1B8A4B)
                                      : cs.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _calStat('⏱️ 学习时长', '${selectedLog.studyMinutes} 分钟'),
                              _calStat('📘 新学单词', '${selectedLog.newWordsCount} 词'),
                              _calStat('🔄 复习巩固', '${selectedLog.reviewedWordsCount} 词'),
                              _calStat('🎮 闯关游戏', '${selectedLog.gamesPlayed} 局'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _calStat(String label, String value) {
    return Column(
      children: [
        Text(value,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeData = AppThemes.byId(_settings.themeId).toThemeData();

    return MaterialApp(
      scaffoldMessengerKey: _messengerKey,
      title: '开口说',
      debugShowCheckedModeBanner: false,
      theme: themeData,
      home: _loading
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : Builder(
              builder: (ctx) {
                final cs = Theme.of(ctx).colorScheme;
                final streak = _storage.getCurrentStreak();
                final pendingMistakes =
                    _mistakes.where((m) => !m.isMastered).length;

                return Scaffold(
                  appBar: AppBar(
                    titleSpacing: 12,
                    title: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.asset(
                            'assets/images/mascot_panda.png',
                            width: 30,
                            height: 30,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          '开口说',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 18,
                          ),
                        ),
                      ],
                    ),
                    actions: [
                      IconButton(
                        tooltip: '离线英汉/汉英查词',
                        onPressed: () => _showDictionaryModal(ctx),
                        icon: const Icon(Icons.search_rounded),
                      ),
                      InkWell(
                        onTap: () => _showStreakCalendarDialog(ctx),
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: cs.primaryContainer,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '🔥 $streak',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                              color: cs.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: '一键切换主题',
                        onPressed: () => _cycleTheme(ctx),
                        icon: const Icon(Icons.palette_outlined),
                      ),
                      IconButton(
                        tooltip: '真人语音包、Wi-Fi双端同步与设置',
                        onPressed: () async {
                          await Navigator.of(ctx).push(
                            MaterialPageRoute(
                              builder: (_) => SettingsScreen(
                                settings: _settings,
                                storage: _storage,
                                voice: _voice,
                                onSave: (updated) async {
                                  await _storage.saveSettings(updated);
                                  _voice.updateSettings(updated);
                                  FeedbackService.instance
                                      .updateSettings(updated);
                                  setState(() => _settings = updated);
                                  _syncReminders();
                                },
                                onBackupRestored: _reloadAll,
                              ),
                            ),
                          );
                          if (mounted) setState(() {});
                        },
                        icon: const Icon(Icons.tune_rounded),
                      ),
                    ],
                  ),
                  body: IndexedStack(
                    index: _tabIndex,
                    children: [
                      LearnTab(
                        activeBook: _activeBook,
                        legacyLessons: _legacyLessons,
                        settings: _settings,
                        storage: _storage,
                        voice: _voice,
                        dictionary: _dictionary,
                        onDataChanged: _refreshLocalData,
                        onOpenCourseSwitcher: () =>
                            _openCourseSwitcherModal(ctx),
                        onOpenCheckInCalendar: () =>
                            _showStreakCalendarDialog(ctx),
                        onOpenFreeReview: () {
                          setState(() => _tabIndex = 2);
                        },
                        onLessonStudied: (studied) {
                          setState(() => _activePracticeLesson = studied);
                        },
                        onNextUnitGenerated: (newUnit) async {
                          await _storage.appendUnitToBook(
                            _activeBook.id,
                            newUnit,
                          );
                          await _reloadAll();
                        },
                      ),
                      PracticeTab(
                        activeBook: _activeBook,
                        activeLesson: _activePracticeLesson,
                        settings: _settings,
                        storage: _storage,
                        voice: _voice,
                        onChangeTutor: (tutorId) async {
                          final updated =
                              _settings.copyWith(activeTutorId: tutorId);
                          await _storage.saveSettings(updated);
                          _voice.updateSettings(updated);
                          setState(() => _settings = updated);
                        },
                        onSelectLesson: (lesson) {
                          setState(() => _activePracticeLesson = lesson);
                        },
                        onDataChanged: _refreshLocalData,
                      ),
                      ReinforceTab(
                        activeBook: _activeBook,
                        activeLesson: _activePracticeLesson,
                        legacyLessons: _legacyLessons,
                        phraseCards: _phraseCards,
                        mistakes: _mistakes,
                        settings: _settings,
                        storage: _storage,
                        voice: _voice,
                        dictionary: _dictionary,
                        onSelectLesson: (lesson) {
                          setState(() => _activePracticeLesson = lesson);
                        },
                        onDataChanged: _refreshLocalData,
                      ),
                      GamesHubTab(
                        activeBook: _activeBook,
                        activeLesson: _activePracticeLesson,
                        settings: _settings,
                        storage: _storage,
                        voice: _voice,
                        onDataChanged: _refreshLocalData,
                      ),
                    ],
                  ),
                  bottomNavigationBar: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(28),
                        child: NavigationBar(
                          height: 62,
                          selectedIndex: _tabIndex,
                          onDestinationSelected: (i) {
                            FeedbackService.instance.select();
                            setState(() => _tabIndex = i);
                          },
                          destinations: [
                            const NavigationDestination(
                              icon: Icon(Icons.home_outlined),
                              selectedIcon: Icon(Icons.home_rounded),
                              label: '学习',
                            ),
                            const NavigationDestination(
                              icon: Icon(Icons.record_voice_over_outlined),
                              selectedIcon: Icon(Icons.record_voice_over_rounded),
                              label: '实战',
                            ),
                            NavigationDestination(
                              icon: Badge(
                                isLabelVisible: pendingMistakes > 0,
                                label: Text('$pendingMistakes'),
                                child: const Icon(Icons.bolt_outlined),
                              ),
                              selectedIcon: Badge(
                                isLabelVisible: pendingMistakes > 0,
                                label: Text('$pendingMistakes'),
                                child: const Icon(Icons.bolt_rounded),
                              ),
                              label: '强化',
                            ),
                            const NavigationDestination(
                              icon: Icon(Icons.sports_esports_outlined),
                              selectedIcon: Icon(Icons.sports_esports_rounded),
                              label: '游戏',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
