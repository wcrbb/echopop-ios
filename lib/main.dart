import 'package:flutter/material.dart';
import 'data/course_catalog.dart';
import 'models/app_settings.dart';
import 'models/course_models.dart';
import 'models/lesson.dart';
import 'models/phrase_card.dart';
import 'models/stage_models.dart';
import 'screens/course_library_tab.dart';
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
  int _tabIndex = 0; // Clean 3 Tabs ONLY: 0: 学习, 1: 实战, 2: 强化
  List<Lesson> _legacyLessons = [];
  List<CourseBook> _books = [];
  List<PhraseCard> _phraseCards = [];
  List<MistakeItem> _mistakes = [];
  AppSettings _settings = const AppSettings();
  CourseLesson? _activePracticeLesson;
  DateTime _sessionStart = DateTime.now();
  bool _isInForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bootstrap();
  }

  @override
  void dispose() {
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

  void _refreshLocalData() {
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
    final dates = _storage.getStreakDates();
    final streak = _storage.getCurrentStreak();
    final now = DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final cs = Theme.of(ctx).colorScheme;

    showDialog(
      context: ctx,
      builder: (dCtx) => AlertDialog(
        title: Row(
          children: [
            const Text('🔥 ', style: TextStyle(fontSize: 22)),
            Text('连续打卡 $streak 天'),
          ],
        ),
        content: SizedBox(
          width: 310,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${now.year} 年 ${now.month} 月学习记录',
                style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                ),
                itemCount: daysInMonth,
                itemBuilder: (_, i) {
                  final dayNum = i + 1;
                  final key =
                      '${now.year}-${now.month.toString().padLeft(2, '0')}-${dayNum.toString().padLeft(2, '0')}';
                  final lit = dates.contains(key);
                  return Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: lit
                          ? const Color(0xFF28C76F)
                          : cs.surfaceContainerHighest.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      lit ? '🔥' : '$dayNum',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: lit ? Colors.white : cs.onSurface,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dCtx),
            child: const Text('继续加油'),
          ),
        ],
      ),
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
                    ],
                  ),
                  bottomNavigationBar: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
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
