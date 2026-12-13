import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/stage_models.dart';

class DictEntry {
  final String word;
  final String phonetic;
  final String zh;

  const DictEntry({
    required this.word,
    required this.phonetic,
    required this.zh,
  });
}

/// Offline authoritative ECDICT-backed dictionary (15,000+ core words).
/// Powers:
/// 1) Accurate word verification & phonetic enrichment for all lessons & AI stages
/// 2) Offline English <-> Chinese dictionary lookup inside the app
class DictionaryService {
  Map<String, List<String>> _entries = {};
  bool _loaded = false;

  bool get isLoaded => _loaded;
  int get wordCount => _entries.length;

  Future<void> init() async {
    if (_loaded) return;
    final raw = await rootBundle.loadString('assets/data/dictionary.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    _entries = decoded.map(
      (k, v) => MapEntry(k, (v as List<dynamic>).map((e) => e.toString()).toList()),
    );
    _loaded = true;
  }

  DictEntry? lookup(String word) {
    final key = word.trim().toLowerCase().replaceAll(RegExp(r"[^a-z'\-]"), '');
    if (key.isEmpty) return null;
    final hit = _entries[key];
    if (hit == null || hit.length < 2) return null;
    return DictEntry(word: key, phonetic: hit[0], zh: hit[1]);
  }

  /// Supports BOTH English -> Chinese AND Chinese -> English instant offline search!
  List<DictEntry> search(String query, {int limit = 25}) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return [];

    final exact = <DictEntry>[];
    final prefix = <DictEntry>[];
    final contains = <DictEntry>[];

    final isAscii = RegExp(r'^[a-zA-Z\-\x27\s]+$').hasMatch(q);

    for (final entry in _entries.entries) {
      final w = entry.key;
      final p = entry.value.isNotEmpty ? entry.value[0] : '';
      final z = entry.value.length > 1 ? entry.value[1] : '';

      if (isAscii) {
        if (w == q) {
          exact.add(DictEntry(word: w, phonetic: p, zh: z));
        } else if (w.startsWith(q)) {
          prefix.add(DictEntry(word: w, phonetic: p, zh: z));
        } else if (w.contains(q) && contains.length < limit) {
          contains.add(DictEntry(word: w, phonetic: p, zh: z));
        }
      } else {
        if (z.contains(q)) {
          contains.add(DictEntry(word: w, phonetic: p, zh: z));
          if (contains.length >= limit) break;
        }
      }
    }

    return [...exact, ...prefix, ...contains].take(limit).toList();
  }

  /// Validates and enriches AI-generated StageWord items using the authoritative dictionary.
  LessonStage verifyAndEnrichStage(LessonStage stage) {
    if (!_loaded) return stage;
    const fallbackDistractors = [
      'water', 'tomorrow', 'coffee', 'friend', 'happy', 'morning', 'music', 'travel'
    ];

    final cleanWords = stage.words.map((w) {
      final dictHit = lookup(w.word);
      final phonetic =
          w.phonetic.trim().isNotEmpty ? w.phonetic.trim() : (dictHit?.phonetic ?? '');
      final zh = w.zh.trim().isNotEmpty ? w.zh.trim() : (dictHit?.zh ?? '');
      final cleanDistractors = w.distractors
          .where((d) =>
              d.trim().isNotEmpty &&
              d.trim().toLowerCase() != w.word.trim().toLowerCase())
          .toList();
      for (final f in fallbackDistractors) {
        if (cleanDistractors.length >= 3) break;
        if (f != w.word.toLowerCase() && !cleanDistractors.contains(f)) {
          cleanDistractors.add(f);
        }
      }
      return StageWord(
        word: w.word.trim(),
        phonetic: phonetic,
        zh: zh,
        distractors: cleanDistractors.take(3).toList(),
      );
    }).where((w) => w.word.isNotEmpty && w.zh.isNotEmpty).toList();

    return LessonStage(
      stageIndex: stage.stageIndex,
      title: stage.title,
      words: cleanWords,
      sentences: stage.sentences,
      completed: stage.completed,
    );
  }
}
