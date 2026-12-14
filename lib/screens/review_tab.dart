import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../models/lesson.dart';
import '../models/phrase_card.dart';
import '../models/stage_models.dart';
import '../services/dictionary_service.dart';
import '../services/storage_service.dart';
import '../services/voice_service.dart';
import 'stage_player_screen.dart';

class ReviewTab extends StatefulWidget {
  final List<Lesson> lessons;
  final List<PhraseCard> cards;
  final List<MistakeItem> mistakes;
  final AppSettings settings;
  final StorageService storage;
  final VoiceService voice;
  final DictionaryService dictionary;
  final VoidCallback onDataChanged;

  const ReviewTab({
    super.key,
    required this.lessons,
    required this.cards,
    required this.mistakes,
    required this.settings,
    required this.storage,
    required this.voice,
    required this.dictionary,
    required this.onDataChanged,
  });

  @override
  State<ReviewTab> createState() => _ReviewTabState();
}

class _ReviewTabState extends State<ReviewTab> {
  int _subTab = 0; // 0 = 错题本, 1 = 收藏语料
  int _mistakeFilter = 0; // 0 = 全部记录, 1 = 待攻克, 2 = 已攻克记录
  final Set<int> _selectedDays = {};
  final Set<int> _expandedDays = {}; // Default collapsed so the list stays super compact!

  bool _inPhraseReviewMode = false;
  bool _showAnswer = false;

  List<PhraseCard> get _dueCards => widget.cards.where((c) => c.isDue).toList();

  List<MistakeItem> get _filteredMistakes {
    if (_mistakeFilter == 1) {
      return widget.mistakes.where((m) => !m.isMastered).toList();
    }
    if (_mistakeFilter == 2) {
      return widget.mistakes.where((m) => m.isMastered).toList();
    }
    return widget.mistakes;
  }

  String _lessonTitleForDay(int day) {
    for (final l in widget.lessons) {
      if (l.day == day) return l.title;
    }
    return '自定义课程';
  }

  Future<void> _startMistakeRetry(List<MistakeItem> items) async {
    if (items.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => StagePlayerScreen(
          mode: StagePlayerMode.mistakes,
          mistakeItems: items,
          settings: widget.settings,
          storage: widget.storage,
          voice: widget.voice,
          dictionary: widget.dictionary,
          onFinished: widget.onDataChanged,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _gradeCard(PhraseCard card, int quality) async {
    final updated = card.review(quality);
    await widget.storage.updatePhraseCard(updated);
    widget.onDataChanged();
    setState(() {
      _showAnswer = false;
      if (_dueCards.length <= 1) {
        _inPhraseReviewMode = false;
      }
    });
  }

  Future<void> _showAddDialog() async {
    final enCtrl = TextEditingController();
    final zhCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('手动添加一句实用表达'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: enCtrl,
              decoration: const InputDecoration(
                labelText: '英文句子',
                hintText: 'e.g. Could I get an iced latte?',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: zhCtrl,
              decoration: const InputDecoration(
                labelText: '中文意思',
                hintText: '例如：麻烦给我来一杯冰拿铁',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(labelText: '备注（选填）'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('保存')),
        ],
      ),
    );

    if (saved == true && enCtrl.text.trim().isNotEmpty) {
      await widget.storage.addPhraseCard(
        enText: enCtrl.text,
        zhText: zhCtrl.text,
        tag: '手动收藏',
        note: noteCtrl.text,
      );
      widget.onDataChanged();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final due = _dueCards;

    if (_inPhraseReviewMode && due.isNotEmpty) {
      final card = due.first;
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('剩余待复习：${due.length} 张',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    TextButton(
                      onPressed: () => setState(() {
                        _inPhraseReviewMode = false;
                        _showAnswer = false;
                      }),
                      child: const Text('退出复习'),
                    ),
                  ],
                ),
                const Spacer(),
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                    side: BorderSide(color: cs.outlineVariant),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Chip(label: Text(card.tag, style: const TextStyle(fontSize: 12))),
                        const SizedBox(height: 16),
                        const Text('试着用英语说出这句话：', style: TextStyle(fontSize: 13)),
                        const SizedBox(height: 8),
                        Text(
                          card.zhText.isEmpty ? '（点下方查看原句并听发音）' : card.zhText,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                        ),
                        if (_showAnswer) ...[
                          const Divider(height: 28),
                          Text(
                            card.enText,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.bold,
                              color: cs.primary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () => widget.voice.speak(card.enText, slow: false),
                                icon: const Icon(Icons.volume_up_rounded, size: 18),
                                label: const Text('常速'),
                              ),
                              const SizedBox(width: 10),
                              OutlinedButton.icon(
                                onPressed: () => widget.voice.speak(card.enText, slow: true),
                                icon: const Icon(Icons.slow_motion_video_rounded, size: 18),
                                label: const Text('慢速'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                if (!_showAnswer)
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton(
                      onPressed: () {
                        setState(() => _showAnswer = true);
                        widget.voice.speak(card.enText, slow: false);
                      },
                      child: const Text('看答案 & 听原声', style: TextStyle(fontSize: 16)),
                    ),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _gradeCard(card, 1),
                          child: const Text('忘了\n(明天)', textAlign: TextAlign.center),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.tonal(
                          onPressed: () => _gradeCard(card, 3),
                          child: const Text('模糊\n(短期)', textAlign: TextAlign.center),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => _gradeCard(card, 5),
                          child: const Text('脱口而出\n(拉长)', textAlign: TextAlign.center),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      );
    }

    final pendingCount = widget.mistakes.where((m) => !m.isMastered).length;

    return Scaffold(
      floatingActionButton: _subTab == 1
          ? FloatingActionButton.extended(
              onPressed: _showAddDialog,
              icon: const Icon(Icons.add_rounded),
              label: const Text('加一句'),
            )
          : null,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: SegmentedButton<int>(
                  segments: [
                    ButtonSegment(
                      value: 0,
                      label: Text('📕 错题本 (待攻克 $pendingCount / 共 ${widget.mistakes.length})'),
                    ),
                    ButtonSegment(
                      value: 1,
                      label: Text('⭐ 收藏语料 (${widget.cards.length})'),
                    ),
                  ],
                  selected: {_subTab},
                  onSelectionChanged: (s) => setState(() => _subTab = s.first),
                ),
              ),
              Expanded(
                child: _subTab == 0
                    ? _buildMistakesByDay(cs)
                    : _buildPhrasesList(cs, due),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMistakesByDay(ColorScheme cs) {
    final filtered = _filteredMistakes;
    final todayItems = widget.mistakes.where((m) => m.isToday).toList();

    // Group filtered mistakes by lessonDay (descending so latest days appear first)
    final grouped = <int, List<MistakeItem>>{};
    for (final m in filtered) {
      grouped.putIfAbsent(m.lessonDay, () => []).add(m);
    }
    final sortedDays = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    final selectedItems = filtered
        .where((m) => _selectedDays.contains(m.lessonDay))
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
      children: [
        // Top Action Summary Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cs.primaryContainer.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '永久错题档案 · 可按天自由勾选重刷',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                '已攻克的错题也会永久保留记录，你可以只刷今天、只刷某一天，或勾选多天一起巩固。',
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (todayItems.isNotEmpty)
                    FilledButton.icon(
                      onPressed: () => _startMistakeRetry(todayItems),
                      icon: const Icon(Icons.today_rounded, size: 17),
                      label: Text('只刷今日错题 (${todayItems.length} 题)'),
                    ),
                  if (selectedItems.isNotEmpty) ...[
                    FilledButton.tonalIcon(
                      onPressed: () => _startMistakeRetry(selectedItems),
                      icon: const Icon(Icons.checklist_rounded, size: 17),
                      label: Text(
                          '重刷已选 ${_selectedDays.length} 天 (${selectedItems.length} 题)'),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.redAccent,
                      ),
                      onPressed: () async {
                        final ok = await _confirmClearDialog(
                          '删除已选 ${_selectedDays.length} 天错题？',
                          '将永久删除已勾选的 ${selectedItems.length} 条错题记录。',
                        );
                        if (!ok) return;
                        final remaining = widget.mistakes
                            .where((m) => !_selectedDays.contains(m.lessonDay))
                            .toList();
                        await widget.storage.saveMistakes(remaining);
                        _selectedDays.clear();
                        widget.onDataChanged();
                        if (mounted) setState(() {});
                      },
                      icon: const Icon(Icons.delete_sweep_rounded, size: 17),
                      label: const Text('删除已选天数'),
                    ),
                  ],
                  if (widget.mistakes.isNotEmpty)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.redAccent,
                      ),
                      onPressed: () async {
                        final ok = await _confirmClearDialog(
                          '清空全部错题本？',
                          '确定要清空全部 ${widget.mistakes.length} 条旧错题记录吗？清空后无法恢复。',
                        );
                        if (!ok) return;
                        await widget.storage.saveMistakes([]);
                        _selectedDays.clear();
                        widget.onDataChanged();
                        if (mounted) setState(() {});
                      },
                      icon: const Icon(Icons.delete_forever_rounded, size: 17),
                      label: const Text('一键清空全部'),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Filter Chips: 全部 / 待攻克 / 已攻克
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: Text('全部记录 (${widget.mistakes.length})'),
              selected: _mistakeFilter == 0,
              onSelected: (_) => setState(() => _mistakeFilter = 0),
            ),
            ChoiceChip(
              label: Text(
                  '待攻克 (${widget.mistakes.where((m) => !m.isMastered).length})'),
              selected: _mistakeFilter == 1,
              onSelected: (_) => setState(() => _mistakeFilter = 1),
            ),
            ChoiceChip(
              label: Text(
                  '✅ 已攻克 (${widget.mistakes.where((m) => m.isMastered).length})'),
              selected: _mistakeFilter == 2,
              onSelected: (_) => setState(() => _mistakeFilter = 2),
            ),
          ],
        ),
        const SizedBox(height: 12),

        if (sortedDays.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 48),
            child: Center(
              child: Text(
                '该分类下暂无错题记录',
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
            ),
          )
        else
          for (final day in sortedDays) ...[
            _buildDayMistakeGroupCard(cs, day, grouped[day]!),
            const SizedBox(height: 12),
          ],
      ],
    );
  }

  Widget _buildDayMistakeGroupCard(
    ColorScheme cs,
    int day,
    List<MistakeItem> items,
  ) {
    final checked = _selectedDays.contains(day);
    final expanded = _expandedDays.contains(day);
    final pendingInDay = items.where((m) => !m.isMastered).length;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: checked ? cs.primary : cs.outlineVariant.withValues(alpha: 0.7),
          width: checked ? 1.8 : 1,
        ),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() {
              if (expanded) {
                _expandedDays.remove(day);
              } else {
                _expandedDays.add(day);
              }
            }),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: Row(
                children: [
                  Checkbox(
                    value: checked,
                    onChanged: (v) => setState(() {
                      if (v == true) {
                        _selectedDays.add(day);
                      } else {
                        _selectedDays.remove(day);
                      }
                    }),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Day $day · ${_lessonTitleForDay(day)}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
                        ),
                        Text(
                          '共 ${items.length} 道错题记录 · 待攻克 $pendingInDay 道',
                          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    onPressed: () => _startMistakeRetry(items),
                    child: const Text('重刷本日'),
                  ),
                  IconButton(
                    tooltip: '删除本日全部错题',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 20,
                      color: Colors.redAccent,
                    ),
                    onPressed: () async {
                      final ok = await _confirmClearDialog(
                        '删除 Day $day 全部错题？',
                        '将清除 Day $day 共 ${items.length} 条错题记录。',
                      );
                      if (!ok) return;
                      final remaining = widget.mistakes
                          .where((m) => m.lessonDay != day)
                          .toList();
                      await widget.storage.saveMistakes(remaining);
                      _selectedDays.remove(day);
                      widget.onDataChanged();
                      if (mounted) setState(() {});
                    },
                  ),
                  Icon(
                    expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                    color: cs.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
              child: Column(
                children: [
                  for (final m in items)
                    ListTile(
                      dense: true,
                      onTap: () => widget.voice.speak(m.targetEn),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              m.targetEn,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600, fontSize: 14),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: m.isMastered
                                  ? Colors.green.withValues(alpha: 0.15)
                                  : Colors.orange.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              m.isMastered
                                  ? '✅ 已攻克'
                                  : '待攻克 ${m.consecutiveCorrect}/2',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: m.isMastered
                                    ? Colors.green.shade800
                                    : Colors.orange.shade800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      subtitle: Text(
                        '${m.promptZh} · 累计错 ${m.wrongCount} 次 · 最近 ${m.lastWrongDate}',
                        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.volume_up_rounded, size: 19),
                            onPressed: () => widget.voice.speak(m.targetEn),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.play_arrow_rounded, size: 20),
                            onPressed: () => _startMistakeRetry([m]),
                          ),
                          IconButton(
                            tooltip: '删除此条错题',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 19,
                              color: Colors.redAccent,
                            ),
                            onPressed: () async {
                              await widget.storage.deleteMistake(m.id);
                              widget.onDataChanged();
                              if (mounted) setState(() {});
                            },
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<bool> _confirmClearDialog(String title, String content) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确定清除'),
          ),
        ],
      ),
    );
    return res == true;
  }

  Widget _buildPhrasesList(ColorScheme cs, List<PhraseCard> due) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 88),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: cs.secondaryContainer.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      due.isEmpty ? '今日语料复习已清空！' : '今日待复习 ${due.length} 句',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '共收藏 ${widget.cards.length} 句实用口语表达',
                      style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              if (due.isNotEmpty)
                FilledButton(
                  onPressed: () => setState(() {
                    _inPhraseReviewMode = true;
                    _showAnswer = false;
                  }),
                  child: const Text('开始复习'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (final card in widget.cards)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.6)),
            ),
            child: ListTile(
              onTap: () => widget.voice.speak(card.enText),
              title: Text(card.enText, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                '${card.zhText} · ${card.isDue ? "待复习" : "${card.intervalDays}天后复习"}',
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.volume_up_rounded, size: 20),
                    onPressed: () => widget.voice.speak(card.enText),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, size: 20),
                    onPressed: () async {
                      await widget.storage.deletePhraseCard(card.id);
                      widget.onDataChanged();
                    },
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
