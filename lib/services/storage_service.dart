import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/roadmap_180.dart';
import '../models/app_settings.dart';
import '../models/chat_message.dart';
import '../models/course_models.dart';
import '../models/lesson.dart';
import '../models/memory_card.dart';
import '../models/phrase_card.dart';
import '../models/stage_models.dart';

class StorageService {
  static const _keyCompletedDays = 'completed_days';
  static const _keyBossDays = 'boss_passed_days';
  static const _keyReviewStationsDone = 'review_stations_done';
  static const _keyReviewStationStagesPrefix = 'review_station_stages_';
  static const _keyChatHistoryPrefix = 'chat_history_';
  static const _keyPhraseCards = 'phrase_cards';
  static const _keySettings = 'app_settings';
  static const _keyCustomLessons = 'custom_lessons';
  static const _keyStagesPrefix = 'stages_day_';
  static const _keyMistakes = 'mistake_items';
  static const _keyConsolidations = 'consolidations_v43';
  static const _keyExtraPacksPrefix = 'extra_packs_v43_';
  static const _keyStreakDates = 'streak_dates';
  static const _keyStageDictVer = 'stage_dict_ver';
  static const _keyLearnedWords = 'learned_words';
  static const _keyCompletedNodesV4 = 'completed_nodes_v4';
  static const _keyCustomBooksV4 = 'custom_books_v4';
  static const _keyExtraDialoguesPrefix = 'extra_dialogues_';
  static const _keyExtraWordsPrefix = 'extra_words_';
  static const _keyRecentBooksV4 = 'recent_books_v4';
  static const _keyFlashcardMasteredV4 = 'flashcard_mastered_v4';
  static const _keyAppendedUnitsPrefix = 'appended_units_v41_';
  static const _keyMemoryCardsV5 = 'memory_cards_srs_v5';
  static const _keyDailyLogsV6 = 'daily_study_logs_v6';
  static const _keyDailyWordsV61 = 'daily_studied_words_v61';

  SharedPreferences? _prefs;
  Map<int, LessonStage> _curatedStages = {};

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
    await _loadCuratedStages180();

    // Refresh Stage 1 from expanded 180-day stages_180.json (keeps appended Stage 2+ intact!)
    if ((_prefs?.getInt(_keyStageDictVer) ?? 0) < 4) {
      for (final k in (_prefs?.getKeys() ?? <String>{}).toList()) {
        if (k.startsWith(_keyStagesPrefix)) {
          final day = int.tryParse(k.replaceFirst(_keyStagesPrefix, ''));
          final curated = day != null ? _curatedStages[day] : null;
          if (curated != null) {
            final raw = _prefs?.getString(k);
            if (raw != null && raw.isNotEmpty) {
              try {
                final list = (jsonDecode(raw) as List<dynamic>)
                    .map((e) => LessonStage.fromJson(e as Map<String, dynamic>))
                    .toList();
                final stage1Completed =
                    list.isNotEmpty ? list.first.completed : false;
                final extraStages =
                    list.where((s) => s.stageIndex > 1).toList();
                final merged = [
                  curated.copyWith(completed: stage1Completed),
                  ...extraStages,
                ];
                await saveStagesForDay(day!, merged);
              } catch (_) {
                await _prefs?.remove(k);
              }
            }
          }
        }
      }
      await _prefs?.setInt(_keyStageDictVer, 4);
    }
    await _seedMemoryCardsFromExistingProgress();

    // Seed persistent learned words from any previously completed stages on first upgrade
    if (_prefs?.getStringList(_keyLearnedWords) == null) {
      final seeded = <String>{};
      for (final k in (_prefs?.getKeys() ?? <String>{}).toList()) {
        if (k.startsWith(_keyStagesPrefix)) {
          final raw = _prefs?.getString(k);
          if (raw == null || raw.isEmpty) continue;
          try {
            final list = (jsonDecode(raw) as List<dynamic>)
                .map((e) => LessonStage.fromJson(e as Map<String, dynamic>));
            for (final st in list) {
              if (!st.completed) continue;
              for (final w in st.words) {
                for (final tok in extractWords(w.word)) {
                  seeded.add(tok);
                }
              }
              for (final s in st.sentences) {
                for (final tok in extractWords(s.en)) {
                  seeded.add(tok);
                }
              }
            }
          } catch (_) {}
        }
      }
      if (seeded.isNotEmpty) {
        await _prefs?.setStringList(_keyLearnedWords, seeded.toList()..sort());
      }
    }
  }

  static List<String> extractWords(String text) {
    return text
        .split(RegExp(r'\s+'))
        .map((w) => w.trim().toLowerCase().replaceAll(RegExp(r"[^a-z'\-]"), ''))
        .where((w) => w.isNotEmpty)
        .toList();
  }

  Set<String> getLearnedWords() {
    return (_prefs?.getStringList(_keyLearnedWords) ?? []).toSet();
  }

  Future<void> addLearnedWords(Iterable<String> words) async {
    final current = getLearnedWords();
    bool changed = false;
    for (final raw in words) {
      for (final tok in extractWords(raw)) {
        if (current.add(tok)) changed = true;
      }
    }
    if (changed) {
      await _prefs?.setStringList(_keyLearnedWords, current.toList()..sort());
    }
  }

  Future<void> _loadCuratedStages180() async {
    if (_curatedStages.isNotEmpty) return;
    final raw = await rootBundle.loadString('assets/data/stages_180.json');
    final map = jsonDecode(raw) as Map<String, dynamic>;
    _curatedStages = {
      for (final e in map.entries)
        int.parse(e.key): LessonStage.fromJson(e.value as Map<String, dynamic>),
    };
  }

  Future<List<Lesson>> loadCurriculum() async {
    final raw = await rootBundle.loadString('assets/data/curriculum.json');
    final list = jsonDecode(raw) as List<dynamic>;
    final month1 =
        list.map((e) => Lesson.fromJson(e as Map<String, dynamic>)).toList();
    final months2To6 = Roadmap180.buildMonths2To6();
    final custom = getCustomLessons();
    return [...month1, ...months2To6, ...custom];
  }

  LessonStage _defaultStageFor(Lesson lesson) {
    return _curatedStages[lesson.day] ?? Roadmap180.buildDefaultStage1(lesson);
  }

  // ---- Stages per Day (APPEND forever, NEVER overwrite old stages!) ----

  List<LessonStage> getStagesForLesson(Lesson lesson) {
    final raw = _prefs?.getString('$_keyStagesPrefix${lesson.day}');
    if (raw == null || raw.isEmpty) {
      return [_defaultStageFor(lesson)];
    }
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      final parsed = list
          .map((e) => LessonStage.fromJson(e as Map<String, dynamic>))
          .toList();
      return parsed.isEmpty ? [_defaultStageFor(lesson)] : parsed;
    } catch (_) {
      return [_defaultStageFor(lesson)];
    }
  }

  Future<void> saveStagesForDay(int day, List<LessonStage> stages) async {
    final raw = jsonEncode(stages.map((e) => e.toJson()).toList());
    await _prefs?.setString('$_keyStagesPrefix$day', raw);
  }

  Future<List<LessonStage>> appendStageForLesson(
    Lesson lesson,
    LessonStage newStage,
  ) async {
    final existing = getStagesForLesson(lesson);
    final updated = [...existing, newStage];
    await saveStagesForDay(lesson.day, updated);
    return updated;
  }

  Future<void> markStageCompleted(Lesson lesson, int stageIndex) async {
    final stages = getStagesForLesson(lesson);
    final updated = stages
        .map((s) => s.stageIndex == stageIndex ? s.copyWith(completed: true) : s)
        .toList();
    await saveStagesForDay(lesson.day, updated);
    await recordStudyToday();
    await markDayCompleted(lesson.day);
  }

  // ---- Boss Challenge (今日大通关) ----

  Set<int> getBossPassedDays() {
    final list = _prefs?.getStringList(_keyBossDays) ?? [];
    return list.map((e) => int.tryParse(e) ?? 0).where((e) => e > 0).toSet();
  }

  Future<void> markBossPassed(int day) async {
    final set = getBossPassedDays()..add(day);
    await _prefs?.setStringList(
      _keyBossDays,
      set.map((e) => e.toString()).toList(),
    );
    await markDayCompleted(day);
    await recordStudyToday();
  }

  // ---- Spiral Review Stations (3-day / 10-day / 30-day) ----

  Set<String> getCompletedReviewStations() {
    return (_prefs?.getStringList(_keyReviewStationsDone) ?? []).toSet();
  }

  Future<void> markReviewStationCompleted(String stationId) async {
    final set = getCompletedReviewStations()..add(stationId);
    await _prefs?.setStringList(_keyReviewStationsDone, set.toList());
    await recordStudyToday();
  }

  List<LessonStage> getReviewStationAiStages(String stationId) {
    final raw = _prefs?.getString('$_keyReviewStationStagesPrefix$stationId');
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => LessonStage.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> appendReviewStationAiStage(
      String stationId, LessonStage stage) async {
    final list = getReviewStationAiStages(stationId)..add(stage);
    await _prefs?.setString(
      '$_keyReviewStationStagesPrefix$stationId',
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
  }

  // ---- Persistent AI Chat History per Day / Free Chat ----

  List<ChatMessage> getChatHistory(String sessionKey) {
    final raw = _prefs?.getString('$_keyChatHistoryPrefix$sessionKey');
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveChatHistory(
      String sessionKey, List<ChatMessage> messages) async {
    final trimmed = messages.length > 60
        ? messages.sublist(messages.length - 60)
        : messages;
    await _prefs?.setString(
      '$_keyChatHistoryPrefix$sessionKey',
      jsonEncode(trimmed.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> clearChatHistory(String sessionKey) async {
    await _prefs?.remove('$_keyChatHistoryPrefix$sessionKey');
  }

  // ---- Streak Calendar ----

  String _dateKey(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  Set<String> getStreakDates() {
    return (_prefs?.getStringList(_keyStreakDates) ?? []).toSet();
  }

  bool get studiedToday => getStreakDates().contains(_dateKey(DateTime.now()));

  Future<void> recordStudyToday() async {
    final set = getStreakDates()..add(_dateKey(DateTime.now()));
    await _prefs?.setStringList(_keyStreakDates, set.toList()..sort());
  }

  int getCurrentStreak() {
    final dates = getStreakDates();
    if (dates.isEmpty) return 0;
    var cursor = DateTime.now();
    if (!dates.contains(_dateKey(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
      if (!dates.contains(_dateKey(cursor))) return 0;
    }
    int count = 0;
    while (dates.contains(_dateKey(cursor))) {
      count++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return count;
  }

  // ---- Mistake Book (永久留痕，按天记录) ----

  List<MistakeItem> getMistakes() {
    final raw = _prefs?.getString(_keyMistakes);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => MistakeItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveMistakes(List<MistakeItem> items) async {
    await _prefs?.setString(
      _keyMistakes,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> addMistake({
    required int lessonDay,
    required String type,
    required String promptZh,
    required String targetEn,
    List<String> options = const [],
  }) async {
    final cleanTarget = targetEn.trim();
    if (cleanTarget.isEmpty) return;
    final list = getMistakes();
    final today = _dateKey(DateTime.now());
    final idx = list.indexWhere(
      (m) =>
          m.lessonDay == lessonDay &&
          m.type == type &&
          m.targetEn.toLowerCase() == cleanTarget.toLowerCase(),
    );
    if (idx != -1) {
      list[idx] = list[idx].copyWith(
        consecutiveCorrect: 0,
        wrongCount: list[idx].wrongCount + 1,
        lastWrongDate: today,
      );
    } else {
      list.insert(
        0,
        MistakeItem(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          lessonDay: lessonDay,
          type: type,
          promptZh: promptZh,
          targetEn: cleanTarget,
          options: options,
          consecutiveCorrect: 0,
          wrongCount: 1,
          lastWrongDate: today,
          createdAt: DateTime.now(),
        ),
      );
    }
    await saveMistakes(list);
  }

  Future<void> recordMistakeAttempt(String id, bool correct) async {
    final list = getMistakes();
    final idx = list.indexWhere((m) => m.id == id);
    if (idx != -1) {
      final today = _dateKey(DateTime.now());
      list[idx] = list[idx].copyWith(
        consecutiveCorrect: correct ? list[idx].consecutiveCorrect + 1 : 0,
        wrongCount: correct ? list[idx].wrongCount : list[idx].wrongCount + 1,
        lastWrongDate: correct ? list[idx].lastWrongDate : today,
      );
      await saveMistakes(list);
    }
  }

  Future<void> deleteMistake(String id) async {
    final list = getMistakes()..removeWhere((m) => m.id == id);
    await saveMistakes(list);
  }

  // ---- Consolidation Archive (🟢 待巩固：40~68分小瑕疵，与真正错题独立分离，按天折叠管理) ----

  List<MistakeItem> getConsolidations() {
    final raw = _prefs?.getString(_keyConsolidations);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => MistakeItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveConsolidations(List<MistakeItem> items) async {
    await _prefs?.setString(
      _keyConsolidations,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> addConsolidation({
    required int lessonDay,
    required String type,
    required String promptZh,
    required String targetEn,
    List<String> options = const [],
  }) async {
    final cleanTarget = targetEn.trim();
    if (cleanTarget.isEmpty) return;
    final list = getConsolidations();
    final today = _dateKey(DateTime.now());
    final idx = list.indexWhere(
      (m) =>
          m.lessonDay == lessonDay &&
          m.targetEn.toLowerCase() == cleanTarget.toLowerCase(),
    );
    if (idx != -1) {
      list[idx] = list[idx].copyWith(
        consecutiveCorrect: 0,
        wrongCount: list[idx].wrongCount + 1,
        lastWrongDate: today,
      );
    } else {
      list.insert(
        0,
        MistakeItem(
          id: 'c_${DateTime.now().microsecondsSinceEpoch}',
          lessonDay: lessonDay,
          type: type,
          promptZh: promptZh,
          targetEn: cleanTarget,
          options: options,
          consecutiveCorrect: 0,
          wrongCount: 1,
          lastWrongDate: today,
          createdAt: DateTime.now(),
        ),
      );
    }
    await saveConsolidations(list);
  }

  Future<void> recordConsolidationAttempt(String id, bool correct) async {
    final list = getConsolidations();
    final idx = list.indexWhere((m) => m.id == id);
    if (idx != -1) {
      final today = _dateKey(DateTime.now());
      list[idx] = list[idx].copyWith(
        consecutiveCorrect: correct ? list[idx].consecutiveCorrect + 1 : 0,
        wrongCount: correct ? list[idx].wrongCount : list[idx].wrongCount + 1,
        lastWrongDate: correct ? list[idx].lastWrongDate : today,
      );
      await saveConsolidations(list);
    }
  }

  Future<void> deleteConsolidation(String id) async {
    final list = getConsolidations()..removeWhere((m) => m.id == id);
    await saveConsolidations(list);
  }

  // ---- Standalone AI Appended Consolidation Packs per Lesson (Never mixed into main lesson!) ----

  List<({String title, List<StageWord> words, DialogueScript dialogue})>
      getExtraPacksForLesson(String lessonId) {
    final raw = _prefs?.getString('$_keyExtraPacksPrefix$lessonId');
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = jsonDecode(raw) as List<dynamic>;
        return list.map((e) {
          final m = e as Map<String, dynamic>;
          return (
            title: m['title'] as String? ?? 'AI 拓展巩固',
            words: (m['words'] as List<dynamic>? ?? [])
                .map((w) => StageWord.fromJson(w as Map<String, dynamic>))
                .toList(),
            dialogue: DialogueScript.fromJson(
              (m['dialogue'] as Map<String, dynamic>? ?? {}),
            ),
          );
        }).toList();
      } catch (_) {}
    }
    // Backward compatibility with any previously appended extra dialogues
    final legacyDlgs = getExtraDialoguesForLesson(lessonId);
    final legacyWords = getExtraWordsForLesson(lessonId);
    if (legacyDlgs.isEmpty) return [];
    final perPack = legacyWords.isEmpty
        ? 0
        : (legacyWords.length / legacyDlgs.length).ceil();
    final out = <({String title, List<StageWord> words, DialogueScript dialogue})>[];
    for (int i = 0; i < legacyDlgs.length; i++) {
      final start = i * perPack;
      final end = (start + perPack).clamp(0, legacyWords.length);
      out.add((
        title: legacyDlgs[i].title,
        words: start < legacyWords.length ? legacyWords.sublist(start, end) : [],
        dialogue: legacyDlgs[i],
      ));
    }
    return out;
  }

  Future<void> saveExtraPackForLesson({
    required String lessonId,
    required List<StageWord> words,
    required DialogueScript dialogue,
  }) async {
    final existing = getExtraPacksForLesson(lessonId);
    final updated = [
      ...existing,
      (title: dialogue.title, words: words, dialogue: dialogue),
    ];
    await _prefs?.setString(
      '$_keyExtraPacksPrefix$lessonId',
      jsonEncode(updated
          .map((p) => {
                'title': p.title,
                'words': p.words.map((w) => w.toJson()).toList(),
                'dialogue': p.dialogue.toJson(),
              })
          .toList()),
    );
    await appendExtraWordsForLesson(lessonId, words);
    await appendExtraDialogueForLesson(lessonId, dialogue);
  }

  // ---- V5.0 Spaced-Repetition (SRS) Memory Curve Engine ----

  List<MemoryWordCard> getMemoryCards() {
    final raw = _prefs?.getString(_keyMemoryCardsV5);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(MemoryWordCard.fromJson)
          .where((c) => c.word.trim().isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveMemoryCards(List<MemoryWordCard> cards) async {
    await _prefs?.setString(
      _keyMemoryCardsV5,
      jsonEncode(cards.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> _seedMemoryCardsFromExistingProgress() async {
    final existing = getMemoryCards();
    final byLower = {for (final c in existing) c.word.toLowerCase(): c};
    final learned = getLearnedWords();
    if (learned.isEmpty) return;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    bool changed = false;

    for (final entry in _curatedStages.entries) {
      final day = entry.key;
      for (final sw in entry.value.words) {
        final lw = sw.word.trim().toLowerCase();
        if (lw.isEmpty || !learned.contains(lw) || byLower.containsKey(lw)) {
          continue;
        }
        byLower[lw] = MemoryWordCard(
          word: sw.word.trim(),
          zh: sw.zh,
          phonetic: sw.phonetic,
          lessonDay: day,
          level: 0,
          nextReviewMs: nowMs,
          lastReviewedMs: nowMs - const Duration(days: 2).inMilliseconds,
        );
        changed = true;
      }
    }
    if (changed) {
      await saveMemoryCards(byLower.values.toList());
    }
  }

  Future<void> registerLearnedWordsToMemory({
    required List<StageWord> words,
    required int lessonDay,
  }) async {
    if (words.isEmpty) return;
    final list = getMemoryCards();
    final byLower = {for (final c in list) c.word.toLowerCase(): c};
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final next1d = nowMs + const Duration(days: 1).inMilliseconds;
    bool changed = false;

    for (final sw in words) {
      final clean = sw.word.trim();
      final lw = clean.toLowerCase();
      if (clean.isEmpty) continue;
      if (!byLower.containsKey(lw)) {
        byLower[lw] = MemoryWordCard(
          word: clean,
          zh: sw.zh,
          phonetic: sw.phonetic,
          lessonDay: lessonDay,
          level: 1,
          nextReviewMs: next1d,
          lastReviewedMs: nowMs,
        );
        changed = true;
      }
    }
    if (changed) {
      await saveMemoryCards(byLower.values.toList());
    }
  }

  Future<void> recordMemoryReviewResult({
    required String word,
    required bool remembered,
    String? zh,
    String? phonetic,
    int lessonDay = 1,
  }) async {
    final clean = word.trim();
    if (clean.isEmpty) return;
    final lw = clean.toLowerCase();
    final list = getMemoryCards();
    final byLower = {for (final c in list) c.word.toLowerCase(): c};
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final cur = byLower[lw];

    if (remembered) {
      final nextLevel = ((cur?.level ?? 0) + 1).clamp(1, 5);
      final waitDays = MemoryWordCard.intervalDaysByLevel[nextLevel];
      byLower[lw] = MemoryWordCard(
        word: cur?.word ?? clean,
        zh: (zh != null && zh.isNotEmpty) ? zh : (cur?.zh ?? ''),
        phonetic: (phonetic != null && phonetic.isNotEmpty)
            ? phonetic
            : (cur?.phonetic ?? ''),
        lessonDay: cur?.lessonDay ?? lessonDay,
        level: nextLevel,
        nextReviewMs: nowMs + Duration(days: waitDays).inMilliseconds,
        lastReviewedMs: nowMs,
        reviewCount: (cur?.reviewCount ?? 0) + 1,
        lapses: cur?.lapses ?? 0,
      );
    } else {
      byLower[lw] = MemoryWordCard(
        word: cur?.word ?? clean,
        zh: (zh != null && zh.isNotEmpty) ? zh : (cur?.zh ?? ''),
        phonetic: (phonetic != null && phonetic.isNotEmpty)
            ? phonetic
            : (cur?.phonetic ?? ''),
        lessonDay: cur?.lessonDay ?? lessonDay,
        level: 0,
        nextReviewMs: nowMs + const Duration(hours: 12).inMilliseconds,
        lastReviewedMs: nowMs,
        reviewCount: (cur?.reviewCount ?? 0) + 1,
        lapses: (cur?.lapses ?? 0) + 1,
      );
    }
    await saveMemoryCards(byLower.values.toList());
  }

  List<MemoryWordCard> getDueMemoryCards({
    int limit = 10,
    Set<String> excludeWordsLower = const {},
    bool fillWithLowestLevel = true,
  }) {
    final all = getMemoryCards()
        .where((c) =>
            c.zh.trim().isNotEmpty &&
            !excludeWordsLower.contains(c.word.toLowerCase()))
        .toList();
    if (all.isEmpty) return [];

    final due = all.where((c) => c.isDue).toList()
      ..sort((a, b) {
        final lv = a.level.compareTo(b.level);
        if (lv != 0) return lv;
        return a.nextReviewMs.compareTo(b.nextReviewMs);
      });

    if (due.length >= limit || !fillWithLowestLevel) {
      return due.take(limit).toList();
    }

    final taken = due.map((e) => e.word.toLowerCase()).toSet();
    final rest = all
        .where((c) => !taken.contains(c.word.toLowerCase()) && !c.isMastered)
        .toList()
      ..sort((a, b) {
        final lv = a.level.compareTo(b.level);
        if (lv != 0) return lv;
        return a.nextReviewMs.compareTo(b.nextReviewMs);
      });

    return [...due, ...rest].take(limit).toList();
  }

  List<MemoryWordCard> getWeakestMemoryWords({int limit = 10}) {
    final all = getMemoryCards().where((c) => c.zh.trim().isNotEmpty).toList()
      ..sort((a, b) {
        final lv = a.level.compareTo(b.level);
        if (lv != 0) return lv;
        final lp = b.lapses.compareTo(a.lapses);
        if (lp != 0) return lp;
        return a.nextReviewMs.compareTo(b.nextReviewMs);
      });
    return all.take(limit).toList();
  }

  // ---- Custom Lessons ----

  List<Lesson> getCustomLessons() {
    final raw = _prefs?.getString(_keyCustomLessons);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => Lesson.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> addCustomLesson(Lesson lesson) async {
    final current = getCustomLessons()..add(lesson);
    final raw = jsonEncode(current
        .map((l) => {
              'day': l.day,
              'week': l.week,
              'weekTitle': l.weekTitle,
              'title': l.title,
              'subtitle': l.subtitle,
              'level': l.level,
              'isReviewDay': l.isReviewDay,
              'scenarioTitle': l.scenarioTitle,
              'scenarioRole': l.scenarioRole,
              'scenarioPrompt': l.scenarioPrompt,
              'goalZh': l.goalZh,
              'goalEn': l.goalEn,
              'openingLineEn': l.openingLineEn,
              'openingLineZh': l.openingLineZh,
              'chunks': l.chunks
                  .map((c) => {
                        'en': c.en,
                        'zh': c.zh,
                        'tip': c.tip,
                        'exampleEn': c.exampleEn,
                        'exampleZh': c.exampleZh,
                      })
                  .toList(),
            })
        .toList());
    await _prefs?.setString(_keyCustomLessons, raw);
  }

  // ---- Completed Days & Phrase Cards & Settings ----

  Set<int> getCompletedDays() {
    final list = _prefs?.getStringList(_keyCompletedDays) ?? [];
    return list.map((e) => int.tryParse(e) ?? 0).where((e) => e > 0).toSet();
  }

  Future<void> markDayCompleted(int day) async {
    final set = getCompletedDays()..add(day);
    await _prefs?.setStringList(
      _keyCompletedDays,
      set.map((e) => e.toString()).toList(),
    );
  }

  List<PhraseCard> getPhraseCards() {
    final raw = _prefs?.getString(_keyPhraseCards);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => PhraseCard.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> savePhraseCards(List<PhraseCard> cards) async {
    final raw = jsonEncode(cards.map((e) => e.toJson()).toList());
    await _prefs?.setString(_keyPhraseCards, raw);
  }

  Future<bool> addPhraseCard({
    required String enText,
    required String zhText,
    required String tag,
    String note = '',
  }) async {
    final cleanEn = enText.trim();
    if (cleanEn.isEmpty) return false;
    final cards = getPhraseCards();
    final exists =
        cards.any((c) => c.enText.toLowerCase() == cleanEn.toLowerCase());
    if (exists) return false;

    final now = DateTime.now();
    cards.insert(
      0,
      PhraseCard(
        id: now.microsecondsSinceEpoch.toString(),
        enText: cleanEn,
        zhText: zhText.trim(),
        tag: tag,
        note: note.trim(),
        nextReviewAt: now,
        createdAt: now,
      ),
    );
    await savePhraseCards(cards);
    return true;
  }

  Future<void> updatePhraseCard(PhraseCard updated) async {
    final cards = getPhraseCards();
    final idx = cards.indexWhere((c) => c.id == updated.id);
    if (idx != -1) {
      cards[idx] = updated;
      await savePhraseCards(cards);
    }
  }

  Future<void> deletePhraseCard(String id) async {
    final cards = getPhraseCards()..removeWhere((c) => c.id == id);
    await savePhraseCards(cards);
  }

  AppSettings getSettings() {
    final raw = _prefs?.getString(_keySettings);
    if (raw == null || raw.isEmpty) return const AppSettings();
    try {
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    await _prefs?.setString(_keySettings, jsonEncode(settings.toJson()));
  }

  // ---- V4.0 Multi-Book Progress, Custom Courses, Flashcards & 1-Tap Cross-Device Sync ----

  Set<String> getCompletedNodes() {
    return (_prefs?.getStringList(_keyCompletedNodesV4) ?? []).toSet();
  }

  Future<void> markNodeCompleted(String nodeId, {Iterable<String> words = const []}) async {
    final set = getCompletedNodes()..add(nodeId);
    await _prefs?.setStringList(_keyCompletedNodesV4, set.toList());
    if (words.isNotEmpty) {
      await addLearnedWords(words);
    }
    await recordStudyToday();
  }

  List<String> getRecentBookIds() {
    return _prefs?.getStringList(_keyRecentBooksV4) ?? ['roadmap_180'];
  }

  List<CourseUnit> getAppendedUnitsForBook(String bookId) {
    final raw = _prefs?.getString('$_keyAppendedUnitsPrefix$bookId');
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List<dynamic>)
          .map((e) => CourseUnit.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> appendUnitToBook(String bookId, CourseUnit unit) async {
    final all = [...getAppendedUnitsForBook(bookId), unit];
    await _prefs?.setString(
      '$_keyAppendedUnitsPrefix$bookId',
      jsonEncode(all.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> recordRecentBook(String bookId) async {
    final list = getRecentBookIds()..remove(bookId);
    list.insert(0, bookId);
    await _prefs?.setStringList(_keyRecentBooksV4, list.take(12).toList());
  }

  List<CourseBook> getCustomCourseBooks() {
    final raw = _prefs?.getString(_keyCustomBooksV4);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => CourseBook.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> addCustomCourseBook(CourseBook book) async {
    final list = getCustomCourseBooks()..removeWhere((b) => b.id == book.id);
    list.insert(0, book);
    await _prefs?.setString(
      _keyCustomBooksV4,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
  }

  List<StageWord> getExtraWordsForLesson(String lessonId) {
    final raw = _prefs?.getString('$_keyExtraWordsPrefix$lessonId');
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List<dynamic>)
          .map((e) => StageWord.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> appendExtraWordsForLesson(
      String lessonId, List<StageWord> words) async {
    final all = [...getExtraWordsForLesson(lessonId), ...words];
    await _prefs?.setString(
      '$_keyExtraWordsPrefix$lessonId',
      jsonEncode(all.map((e) => e.toJson()).toList()),
    );
  }

  List<DialogueScript> getExtraDialoguesForLesson(String lessonId) {
    final raw = _prefs?.getString('$_keyExtraDialoguesPrefix$lessonId');
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List<dynamic>)
          .map((e) => DialogueScript.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> appendExtraDialogueForLesson(
      String lessonId, DialogueScript script) async {
    final all = [...getExtraDialoguesForLesson(lessonId), script];
    await _prefs?.setString(
      '$_keyExtraDialoguesPrefix$lessonId',
      jsonEncode(all.map((e) => e.toJson()).toList()),
    );
  }

  Set<String> getMasteredFlashcards() {
    return (_prefs?.getStringList(_keyFlashcardMasteredV4) ?? []).toSet();
  }

  Future<void> toggleFlashcardMastered(String word, bool mastered) async {
    final set = getMasteredFlashcards();
    final key = word.trim().toLowerCase();
    if (mastered) {
      set.add(key);
    } else {
      set.remove(key);
    }
    await _prefs?.setStringList(_keyFlashcardMasteredV4, set.toList());
  }

  /// Generates a 1-tap copy-paste string token containing API keys + settings + core progress
  /// so moving between Android Tablet and iPhone takes 1 second via WeChat/clipboard!
  String exportQuickSyncToken() {
    final payload = {
      't': 'echopop_v4_sync',
      'settings': getSettings().toJson(includeKeys: true),
      'completedNodes': getCompletedNodes().toList(),
      'learnedWords': getLearnedWords().toList(),
      'streakDates': getStreakDates().toList(),
    };
    final bytes = utf8.encode(jsonEncode(payload));
    return 'ECHOPOP4:${base64UrlEncode(bytes)}';
  }

  Map<int, LessonStage> get curatedStages180 => _curatedStages;

  Future<bool> importQuickSyncToken(String rawToken) async {
    var clean = rawToken.trim();
    final idx = clean.indexOf('ECHOPOP4:');
    if (idx == -1) return false;
    clean = clean.substring(idx + 'ECHOPOP4:'.length).trim();
    final spaceIdx = clean.indexOf(RegExp(r'\s'));
    if (spaceIdx != -1) clean = clean.substring(0, spaceIdx);
    final decoded = jsonDecode(utf8.decode(base64Url.decode(clean)))
        as Map<String, dynamic>;
    if (decoded['t'] != 'echopop_v4_sync') return false;
    await importSmartMergedData(decoded);
    return true;
  }

  /// Smart Bidirectional Union Merge for Wi-Fi LAN Sync (Tablet <-> iPhone):
  /// Combines progress from BOTH devices without losing either side's study records or API keys!
  Future<void> importSmartMergedData(Map<String, dynamic> remote) async {
    final localSettings = getSettings();
    if (remote['settings'] is Map<String, dynamic>) {
      final remSet =
          AppSettings.fromJson(remote['settings'] as Map<String, dynamic>);
      final mergedSettings = localSettings.copyWith(
        apiKey: localSettings.apiKey.isNotEmpty
            ? localSettings.apiKey
            : remSet.apiKey,
        sttApiKey: localSettings.sttApiKey.isNotEmpty
            ? localSettings.sttApiKey
            : remSet.sttApiKey,
        sttApiUrl: localSettings.hasSttKey
            ? localSettings.sttApiUrl
            : remSet.sttApiUrl,
        sttModel: localSettings.hasSttKey
            ? localSettings.sttModel
            : remSet.sttModel,
      );
      await saveSettings(mergedSettings);
    }

    Future<void> unionStringSet(String prefKey, dynamic remoteList,
        Iterable<String> localValues) async {
      if (remoteList is! List) return;
      final merged = <String>{
        ...localValues,
        ...remoteList.map((e) => e.toString()),
      };
      await _prefs?.setStringList(prefKey, merged.toList()..sort());
    }

    await unionStringSet(
      _keyCompletedDays,
      remote['completedDays'],
      getCompletedDays().map((e) => e.toString()),
    );
    await unionStringSet(
      _keyBossDays,
      remote['bossDays'],
      getBossPassedDays().map((e) => e.toString()),
    );
    await unionStringSet(
      _keyReviewStationsDone,
      remote['reviewStationsDone'],
      getCompletedReviewStations(),
    );
    await unionStringSet(
      _keyStreakDates,
      remote['streakDates'],
      getStreakDates(),
    );
    await unionStringSet(
      _keyLearnedWords,
      remote['learnedWords'],
      getLearnedWords(),
    );
    await unionStringSet(
      _keyCompletedNodesV4,
      remote['completedNodes'],
      getCompletedNodes(),
    );
    await unionStringSet(
      _keyFlashcardMasteredV4,
      remote['flashcardMastered'],
      getMasteredFlashcards(),
    );

    if (remote['customBooksV4'] is List) {
      final existing = getCustomCourseBooks();
      final byId = {for (final b in existing) b.id: b};
      for (final raw in (remote['customBooksV4'] as List)) {
        if (raw is Map<String, dynamic>) {
          final book = CourseBook.fromJson(raw);
          byId[book.id] = book;
        }
      }
      await _prefs?.setString(
        _keyCustomBooksV4,
        jsonEncode(byId.values.map((e) => e.toJson()).toList()),
      );
    }

    if (remote['mistakes'] is List) {
      final localMistakes = getMistakes();
      final map = {
        for (final m in localMistakes)
          '${m.lessonDay}_${m.type}_${m.targetEn.toLowerCase()}': m,
      };
      for (final raw in (remote['mistakes'] as List)) {
        if (raw is Map<String, dynamic>) {
          final remM = MistakeItem.fromJson(raw);
          final k =
              '${remM.lessonDay}_${remM.type}_${remM.targetEn.toLowerCase()}';
          final cur = map[k];
          if (cur == null) {
            map[k] = remM;
          } else {
            map[k] = cur.copyWith(
              consecutiveCorrect: cur.consecutiveCorrect > remM.consecutiveCorrect
                  ? cur.consecutiveCorrect
                  : remM.consecutiveCorrect,
              wrongCount: cur.wrongCount > remM.wrongCount
                  ? cur.wrongCount
                  : remM.wrongCount,
            );
          }
        }
      }
      await saveMistakes(map.values.toList());
    }

    if (remote['memoryCardsV5'] is List) {
      final localMem = getMemoryCards();
      final byWord = {for (final c in localMem) c.word.toLowerCase(): c};
      for (final raw in (remote['memoryCardsV5'] as List)) {
        if (raw is Map<String, dynamic>) {
          final rem = MemoryWordCard.fromJson(raw);
          final k = rem.word.toLowerCase();
          final cur = byWord[k];
          if (cur == null || rem.lastReviewedMs > cur.lastReviewedMs) {
            byWord[k] = rem;
          }
        }
      }
      await saveMemoryCards(byWord.values.toList());
    }

    if (remote['phraseCards'] is List) {
      final localCards = getPhraseCards();
      final byEn = {
        for (final c in localCards) c.enText.toLowerCase(): c,
      };
      for (final raw in (remote['phraseCards'] as List)) {
        if (raw is Map<String, dynamic>) {
          final remC = PhraseCard.fromJson(raw);
          byEn.putIfAbsent(remC.enText.toLowerCase(), () => remC);
        }
      }
      await savePhraseCards(byEn.values.toList());
    }

    if (remote['dailyLogsV6'] is Map) {
      final localLogs = getAllDailyLogs();
      final remMap = remote['dailyLogsV6'] as Map;
      for (final entry in remMap.entries) {
        if (entry.value is Map<String, dynamic>) {
          final remLog =
              DailyStudyLog.fromJson(entry.value as Map<String, dynamic>);
          final cur = localLogs[entry.key.toString()];
          if (cur == null) {
            localLogs[entry.key.toString()] = remLog;
          } else {
            localLogs[entry.key.toString()] = DailyStudyLog(
              dateKey: cur.dateKey,
              studySeconds: cur.studySeconds > remLog.studySeconds
                  ? cur.studySeconds
                  : remLog.studySeconds,
              newWordsCount: cur.newWordsCount > remLog.newWordsCount
                  ? cur.newWordsCount
                  : remLog.newWordsCount,
              reviewedWordsCount:
                  cur.reviewedWordsCount > remLog.reviewedWordsCount
                      ? cur.reviewedWordsCount
                      : remLog.reviewedWordsCount,
              lessonsCompleted: cur.lessonsCompleted > remLog.lessonsCompleted
                  ? cur.lessonsCompleted
                  : remLog.lessonsCompleted,
              gamesPlayed: cur.gamesPlayed > remLog.gamesPlayed
                  ? cur.gamesPlayed
                  : remLog.gamesPlayed,
            );
          }
        }
      }
      await _saveAllDailyLogs(localLogs);
    }
  }

  // ---- V6.0 Daily Study Logs (Duration & Activity for Check-In Calendar) ----

  static String formatDateKey(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  Map<String, DailyStudyLog> getAllDailyLogs() {
    final raw = _prefs?.getString(_keyDailyLogsV6);
    if (raw == null || raw.isEmpty) return {};
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final e in map.entries)
          if (e.value is Map<String, dynamic>)
            e.key: DailyStudyLog.fromJson(e.value as Map<String, dynamic>),
      };
    } catch (_) {
      return {};
    }
  }

  Future<void> _saveAllDailyLogs(Map<String, DailyStudyLog> logs) async {
    await _prefs?.setString(
      _keyDailyLogsV6,
      jsonEncode({for (final e in logs.entries) e.key: e.value.toJson()}),
    );
  }

  DailyStudyLog getDailyLog(String dateKey) {
    final all = getAllDailyLogs();
    return all[dateKey] ?? DailyStudyLog(dateKey: dateKey);
  }

  int getTodayStudyMinutes() {
    final todayKey = formatDateKey(DateTime.now());
    final sec = getDailyLog(todayKey).studySeconds;
    return (sec / 60).floor();
  }

  int getTotalStudiedDays() {
    final allDates = <String>{...getStreakDates()};
    for (final e in getAllDailyLogs().entries) {
      if (e.value.studySeconds >= 30 ||
          e.value.newWordsCount > 0 ||
          e.value.reviewedWordsCount > 0 ||
          e.value.lessonsCompleted > 0 ||
          e.value.gamesPlayed > 0) {
        allDates.add(e.key);
      }
    }
    return allDates.length;
  }

  Map<String, List<String>> getDailyStudiedWordsMap() {
    final raw = _prefs?.getString(_keyDailyWordsV61);
    if (raw == null || raw.isEmpty) return {};
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final e in map.entries)
          if (e.value is List)
            e.key: (e.value as List).map((x) => x.toString()).toList(),
      };
    } catch (_) {
      return {};
    }
  }

  Future<void> recordWordsStudiedToday(Iterable<String> words) async {
    final todayKey = formatDateKey(DateTime.now());
    final map = getDailyStudiedWordsMap();
    final set = <String>{...(map[todayKey] ?? const [])};
    bool changed = false;
    for (final w in words) {
      final clean = w.trim().toLowerCase();
      if (clean.isNotEmpty && set.add(clean)) changed = true;
    }
    if (changed) {
      map[todayKey] = set.toList();
      await _prefs?.setString(_keyDailyWordsV61, jsonEncode(map));
    }
  }

  List<String> getWordsStudiedOnDate(DateTime date) {
    final key = formatDateKey(date);
    return getDailyStudiedWordsMap()[key] ?? const [];
  }

  Future<void> recordDailyActivity({
    int addSeconds = 0,
    int addNewWords = 0,
    int addReviewedWords = 0,
    int addLessons = 0,
    int addGames = 0,
  }) async {
    final todayKey = formatDateKey(DateTime.now());
    final all = getAllDailyLogs();
    final cur = all[todayKey] ?? DailyStudyLog(dateKey: todayKey);
    final updatedSeconds = cur.studySeconds + addSeconds;
    all[todayKey] = DailyStudyLog(
      dateKey: todayKey,
      studySeconds: updatedSeconds,
      newWordsCount: cur.newWordsCount + addNewWords,
      reviewedWordsCount: cur.reviewedWordsCount + addReviewedWords,
      lessonsCompleted: cur.lessonsCompleted + addLessons,
      gamesPlayed: cur.gamesPlayed + addGames,
    );
    await _saveAllDailyLogs(all);
    if (updatedSeconds >= 60 ||
        addNewWords > 0 ||
        addReviewedWords > 0 ||
        addLessons > 0 ||
        addGames > 0) {
      await recordStudyToday();
    }
  }

  // ---- Full Export / Import for ZIP Backup ----

  Map<String, dynamic> exportAllData({bool includeApiKeys = false}) {
    final stagesMap = <String, dynamic>{};
    final chatsMap = <String, dynamic>{};
    final revStagesMap = <String, dynamic>{};
    for (final k in _prefs?.getKeys() ?? <String>{}) {
      if (k.startsWith(_keyStagesPrefix)) {
        final raw = _prefs?.getString(k);
        if (raw != null) stagesMap[k] = jsonDecode(raw);
      } else if (k.startsWith(_keyChatHistoryPrefix)) {
        final raw = _prefs?.getString(k);
        if (raw != null) chatsMap[k] = jsonDecode(raw);
      } else if (k.startsWith(_keyReviewStationStagesPrefix)) {
        final raw = _prefs?.getString(k);
        if (raw != null) revStagesMap[k] = jsonDecode(raw);
      }
    }

    return {
      'version': 4,
      'exportedAt': DateTime.now().toIso8601String(),
      'settings': getSettings().toJson(includeKeys: includeApiKeys),
      'completedDays': getCompletedDays().toList(),
      'bossDays': getBossPassedDays().toList(),
      'reviewStationsDone': getCompletedReviewStations().toList(),
      'streakDates': getStreakDates().toList(),
      'learnedWords': getLearnedWords().toList(),
      'completedNodes': getCompletedNodes().toList(),
      'customBooksV4': getCustomCourseBooks().map((e) => e.toJson()).toList(),
      'flashcardMastered': getMasteredFlashcards().toList(),
      'mistakes': getMistakes().map((e) => e.toJson()).toList(),
      'memoryCardsV5': getMemoryCards().map((e) => e.toJson()).toList(),
      'dailyLogsV6': {
        for (final e in getAllDailyLogs().entries) e.key: e.value.toJson(),
      },
      'phraseCards': getPhraseCards().map((e) => e.toJson()).toList(),
      'customLessons': _prefs?.getString(_keyCustomLessons),
      'stages': stagesMap,
      'chats': chatsMap,
      'reviewStages': revStagesMap,
    };
  }

  Future<void> importAllData(Map<String, dynamic> data) async {
    final currentSettings = getSettings();
    if (data['settings'] is Map<String, dynamic>) {
      var imported = AppSettings.fromJson(data['settings'] as Map<String, dynamic>);
      if (imported.apiKey.isEmpty && currentSettings.apiKey.isNotEmpty) {
        imported = imported.copyWith(apiKey: currentSettings.apiKey);
      }
      if (imported.sttApiKey.isEmpty && currentSettings.sttApiKey.isNotEmpty) {
        imported = imported.copyWith(sttApiKey: currentSettings.sttApiKey);
      }
      await saveSettings(imported);
    }

    if (data['completedDays'] is List) {
      await _prefs?.setStringList(
        _keyCompletedDays,
        (data['completedDays'] as List).map((e) => e.toString()).toList(),
      );
    }
    if (data['bossDays'] is List) {
      await _prefs?.setStringList(
        _keyBossDays,
        (data['bossDays'] as List).map((e) => e.toString()).toList(),
      );
    }
    if (data['streakDates'] is List) {
      await _prefs?.setStringList(
        _keyStreakDates,
        (data['streakDates'] as List).map((e) => e.toString()).toList(),
      );
    }
    if (data['learnedWords'] is List) {
      await _prefs?.setStringList(
        _keyLearnedWords,
        (data['learnedWords'] as List).map((e) => e.toString()).toList(),
      );
    }
    if (data['completedNodes'] is List) {
      final merged = {
        ...getCompletedNodes(),
        ...(data['completedNodes'] as List).map((e) => e.toString()),
      };
      await _prefs?.setStringList(_keyCompletedNodesV4, merged.toList());
    }
    if (data['customBooksV4'] is List) {
      await _prefs?.setString(_keyCustomBooksV4, jsonEncode(data['customBooksV4']));
    }
    if (data['flashcardMastered'] is List) {
      await _prefs?.setStringList(
        _keyFlashcardMasteredV4,
        (data['flashcardMastered'] as List).map((e) => e.toString()).toList(),
      );
    }
    if (data['mistakes'] is List) {
      await _prefs?.setString(_keyMistakes, jsonEncode(data['mistakes']));
    }
    if (data['phraseCards'] is List) {
      await _prefs?.setString(_keyPhraseCards, jsonEncode(data['phraseCards']));
    }
    if (data['customLessons'] is String) {
      await _prefs?.setString(_keyCustomLessons, data['customLessons'] as String);
    }
    if (data['stages'] is Map) {
      final map = data['stages'] as Map;
      for (final entry in map.entries) {
        await _prefs?.setString(entry.key.toString(), jsonEncode(entry.value));
      }
    }
    if (data['reviewStationsDone'] is List) {
      await _prefs?.setStringList(
        _keyReviewStationsDone,
        (data['reviewStationsDone'] as List).map((e) => e.toString()).toList(),
      );
    }
    if (data['chats'] is Map) {
      final map = data['chats'] as Map;
      for (final entry in map.entries) {
        await _prefs?.setString(entry.key.toString(), jsonEncode(entry.value));
      }
    }
    if (data['reviewStages'] is Map) {
      final map = data['reviewStages'] as Map;
      for (final entry in map.entries) {
        await _prefs?.setString(entry.key.toString(), jsonEncode(entry.value));
      }
    }
    if (data['dailyLogsV6'] is Map) {
      await _prefs?.setString(_keyDailyLogsV6, jsonEncode(data['dailyLogsV6']));
    }
  }
}

class DailyStudyLog {
  final String dateKey; // YYYY-MM-DD
  final int studySeconds;
  final int newWordsCount;
  final int reviewedWordsCount;
  final int lessonsCompleted;
  final int gamesPlayed;

  const DailyStudyLog({
    required this.dateKey,
    this.studySeconds = 0,
    this.newWordsCount = 0,
    this.reviewedWordsCount = 0,
    this.lessonsCompleted = 0,
    this.gamesPlayed = 0,
  });

  int get studyMinutes => (studySeconds / 60).round();

  Map<String, dynamic> toJson() => {
        'dateKey': dateKey,
        'studySeconds': studySeconds,
        'newWordsCount': newWordsCount,
        'reviewedWordsCount': reviewedWordsCount,
        'lessonsCompleted': lessonsCompleted,
        'gamesPlayed': gamesPlayed,
      };

  factory DailyStudyLog.fromJson(Map<String, dynamic> json) => DailyStudyLog(
        dateKey: json['dateKey'] as String? ?? '',
        studySeconds: json['studySeconds'] as int? ?? 0,
        newWordsCount: json['newWordsCount'] as int? ?? 0,
        reviewedWordsCount: json['reviewedWordsCount'] as int? ?? 0,
        lessonsCompleted: json['lessonsCompleted'] as int? ?? 0,
        gamesPlayed: json['gamesPlayed'] as int? ?? 0,
      );
}
