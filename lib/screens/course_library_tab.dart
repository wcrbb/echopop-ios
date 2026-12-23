import 'package:flutter/material.dart';
import '../data/course_catalog.dart';
import '../models/app_settings.dart';
import '../models/course_models.dart';
import '../services/ai_chat_service.dart';
import '../services/feedback_service.dart';
import '../services/storage_service.dart';

/// 教材切换与 AI 岗位定制中心：
/// 支持 [系统教材 | 各行各业 | 我的定制 | 我的收藏]，选定任意教材一键切换主线学习内容！
class CourseLibraryTab extends StatefulWidget {
  final List<CourseBook> books;
  final String activeBookId;
  final AppSettings settings;
  final StorageService storage;
  final Future<void> Function(CourseBook selected) onSelectBook;
  final Future<void> Function(CourseBook newCustomBook) onCustomBookCreated;

  const CourseLibraryTab({
    super.key,
    required this.books,
    required this.activeBookId,
    required this.settings,
    required this.storage,
    required this.onSelectBook,
    required this.onCustomBookCreated,
  });

  @override
  State<CourseLibraryTab> createState() => _CourseLibraryTabState();
}

class _CourseLibraryTabState extends State<CourseLibraryTab> {
  final AiChatService _ai = AiChatService();
  final TextEditingController _roleSearchCtrl = TextEditingController();

  int _topSection = 2; // 0: 我的收藏, 1: 我的定制, 2: 系统教材 (default), 3: 各行各业
  String _subFilter = '全部';
  int _selectedIndustryIdx = 0;
  String _roleSearchQuery = '';
  final Set<String> _favoriteBookIds = {'roadmap_180', 'overseas_living'};
  bool _generatingBook = false;

  @override
  void dispose() {
    _roleSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _promptCustomCourse([String? prefilledTopic]) async {
    final ctrl = TextEditingController(text: prefilledTopic ?? '');
    final topic = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('✨ AI 定制专属主线教材'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '输入任何你想学的行业、工作岗位或生活场景，DeepSeek 将为你编排「基本词汇 → 核心句式 → 情景对话」完整主线教材：',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: '定制方向 / 岗位名称',
                hintText: '如：跨境电商运营、国外看病买药、NBA篮球闲聊',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            icon: const Icon(Icons.auto_awesome_rounded, size: 18),
            label: const Text('立即生成教材'),
          ),
        ],
      ),
    );

    if (topic == null || topic.isEmpty) return;

    setState(() => _generatingBook = true);
    try {
      final created = await _ai.generateCustomCourseBook(
        settings: widget.settings,
        topicOrRole: topic,
      );
      await widget.onCustomBookCreated(created);
      if (!mounted) return;
      setState(() {
        _generatingBook = false;
        _topSection = 1;
      });
      _showBookPreviewSheet(created);
    } catch (e) {
      if (!mounted) return;
      setState(() => _generatingBook = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
  }

  /// 开口说截图6同款：教材详情预览页（显示学习目标 + 1 基本词汇 / 2 对话1 / 3 对话2 + 底部绿色大按钮切换主线）
  void _showBookPreviewSheet(CourseBook book) {
    FeedbackService.instance.select();
    final completedNodes = widget.storage.getCompletedNodes();
    final firstLesson =
        book.allLessons.isNotEmpty ? book.allLessons.first : null;
    final isCurrent = book.id == widget.activeBookId;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 82,
                      height: 104,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Color(book.primaryColorValue),
                            Color(book.secondaryColorValue),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        book.coverEmoji,
                        style: const TextStyle(fontSize: 40),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            book.title,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '学习目标：${book.subtitle}',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: cs.onSurfaceVariant,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${book.levelTag} · 共 ${book.units.length} 单元 ${book.allLessons.length} 课',
                            style: TextStyle(
                              fontSize: 12,
                              color: cs.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                if (firstLesson != null) ...[
                  Text(
                    '首课结构预览（${firstLesson.title}）',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _previewStepRow(
                    1,
                    '基本词汇',
                    'Basic Words（${firstLesson.words.length} 个核心词）',
                    completedNodes.contains('${firstLesson.id}_words'),
                  ),
                  for (int i = 0; i < firstLesson.dialogues.length; i++)
                    _previewStepRow(
                      2 + i,
                      '对话 ${i + 1}',
                      'Dialogue ${i + 1}（滚雪球双人对话）',
                      completedNodes.contains('${firstLesson.id}_dlg_$i'),
                    ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF28C76F),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(26),
                      ),
                    ),
                    onPressed: () async {
                      FeedbackService.instance.tap();
                      Navigator.pop(ctx);
                      await widget.onSelectBook(book);
                    },
                    child: Text(
                      isCurrent
                          ? '正在学习本教材 · 回到主线继续 ⚡'
                          : '切换为主线课程 · 开始学习 +20经验 ⚡',
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _previewStepRow(int num, String title, String sub, bool done) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: done
                ? const Color(0xFF28C76F)
                : const Color(0xFF28C76F).withValues(alpha: 0.16),
            child: done
                ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                : Text(
                    '$num',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E9E54),
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
                Text(
                  sub,
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final topLabels = ['我的收藏', '我的定制', '系统教材', '各行各业'];

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920),
        child: Column(
          children: [
            // 开口说原创顶部四栏切换
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: List.generate(topLabels.length, (i) {
                  final active = _topSection == i;
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      FeedbackService.instance.select();
                      setState(() => _topSection = i);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Column(
                        children: [
                          Text(
                            topLabels[i],
                            style: TextStyle(
                              fontSize: active ? 17 : 15,
                              fontWeight:
                                  active ? FontWeight.w800 : FontWeight.w500,
                              color: active ? cs.onSurface : cs.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 4),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: active ? 22 : 0,
                            height: 4,
                            decoration: BoxDecoration(
                              color: const Color(0xFF28C76F),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),

            if (_generatingBook)
              const LinearProgressIndicator(minHeight: 3),

            Expanded(
              child: _topSection == 3
                  ? _buildIndustriesView(cs)
                  : _buildBookshelfView(cs),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBookshelfView(ColorScheme cs) {
    List<CourseBook> filtered = widget.books;
    if (_topSection == 0) {
      filtered = widget.books
          .where((b) => _favoriteBookIds.contains(b.id) || b.id == widget.activeBookId)
          .toList();
    } else if (_topSection == 1) {
      filtered = widget.books.where((b) => b.isCustom).toList();
    } else if (_topSection == 2) {
      filtered = widget.books.where((b) => !b.isCustom).toList();
      if (_subFilter != '全部') {
        filtered = filtered.where((b) => b.category == _subFilter).toList();
      }
    }

    final completedNodes = widget.storage.getCompletedNodes();
    final recentIds = widget.storage.getRecentBookIds();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      children: [
        if (_topSection == 2) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: CourseCatalog.systemCategories.map((cat) {
                final sel = _subFilter == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    selected: sel,
                    label: Text(cat),
                    onSelected: (_) {
                      FeedbackService.instance.select();
                      setState(() => _subFilter = cat);
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // AI Custom Course Banner
        InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: _generatingBook ? null : () => _promptCustomCourse(),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1F9D6B), Color(0xFF38C985)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                const Text('✨', style: TextStyle(fontSize: 30)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'AI 自由定制专属主线课程',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        _generatingBook
                            ? 'DeepSeek 正在为你编写词汇、句式与情景对话...'
                            : '想学任何岗位/兴趣/出国场景？点此一键生成整本课本',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.92),
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _generatingBook ? '生成中...' : '去定制',
                    style: const TextStyle(
                      color: Color(0xFF1F9D6B),
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(
                _topSection == 1
                    ? '还没有定制课本，点上方绿色卡片 10 秒定制第一本吧！'
                    : '暂无收藏课本，点击课本右上角星标即可收藏',
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 640 ? 4 : 3;
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 14,
                  childAspectRatio: 0.72,
                ),
                itemCount: filtered.length,
                itemBuilder: (context, idx) {
                  final book = filtered[idx];
                  final isCurrent = book.id == widget.activeBookId;
                  final isRecent = !isCurrent &&
                      recentIds.length > 1 &&
                      recentIds[1] == book.id;
                  final fav = _favoriteBookIds.contains(book.id);

                  final totalLessons = book.allLessons.length;
                  final doneLessons = book.allLessons
                      .where((l) => completedNodes.contains('${l.id}_words'))
                      .length;
                  final progress = totalLessons == 0
                      ? 0.0
                      : (doneLessons / totalLessons).clamp(0.0, 1.0);

                  return InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _showBookPreviewSheet(book),
                    child: Container(
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isCurrent
                              ? const Color(0xFF28C76F)
                              : cs.outlineVariant.withValues(alpha: 0.6),
                          width: isCurrent ? 2.2 : 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Book top header & badge
                          Stack(
                            children: [
                              Container(
                                width: double.infinity,
                                padding:
                                    const EdgeInsets.fromLTRB(10, 10, 28, 8),
                                decoration: BoxDecoration(
                                  color: Color(book.primaryColorValue)
                                      .withValues(alpha: 0.13),
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(15),
                                  ),
                                ),
                                child: Text(
                                  book.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    height: 1.25,
                                  ),
                                ),
                              ),
                              if (isCurrent || isRecent)
                                Positioned(
                                  left: 0,
                                  top: 0,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isCurrent
                                          ? const Color(0xFF28C76F)
                                          : const Color(0xFFFFD166),
                                      borderRadius: const BorderRadius.only(
                                        topLeft: Radius.circular(14),
                                        bottomRight: Radius.circular(8),
                                      ),
                                    ),
                                    child: Text(
                                      isCurrent ? '当前主线' : '上次',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: isCurrent
                                            ? Colors.white
                                            : Colors.black87,
                                      ),
                                    ),
                                  ),
                                ),
                              Positioned(
                                right: 2,
                                top: 2,
                                child: InkWell(
                                  onTap: () {
                                    FeedbackService.instance.select();
                                    setState(() {
                                      if (fav) {
                                        _favoriteBookIds.remove(book.id);
                                      } else {
                                        _favoriteBookIds.add(book.id);
                                      }
                                    });
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: Icon(
                                      fav
                                          ? Icons.star_rounded
                                          : Icons.star_border_rounded,
                                      size: 18,
                                      color: fav
                                          ? Colors.amber
                                          : cs.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          // Vivid Cover Illustration Area
                          Expanded(
                            child: Container(
                              width: double.infinity,
                              margin: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Color(book.primaryColorValue),
                                    Color(book.secondaryColorValue),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    book.coverEmoji,
                                    style: const TextStyle(fontSize: 34),
                                  ),
                                  const SizedBox(height: 4),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6),
                                    child: Text(
                                      book.levelTag,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          // Bottom book spine progress bar
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: progress,
                                minHeight: 5,
                                backgroundColor:
                                    cs.surfaceContainerHighest,
                                color: const Color(0xFF28C76F),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
      ],
    );
  }

  /// 招聘软件级全行业全岗位（15 大行业 × 125+ 具体岗位 + 实时岗位搜索）
  Widget _buildIndustriesView(ColorScheme cs) {
    final activeGroup = CourseCatalog.industries[_selectedIndustryIdx];
    final q = _roleSearchQuery.trim().toLowerCase();

    final searchHits = <({String group, String role})>[];
    if (q.isNotEmpty) {
      for (final g in CourseCatalog.industries) {
        for (final r in g.roles) {
          if (r.toLowerCase().contains(q) ||
              g.groupName.toLowerCase().contains(q)) {
            searchHits.add((group: g.groupName, role: r));
          }
        }
      }
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _roleSearchCtrl,
                  decoration: InputDecoration(
                    hintText: '搜索 15 大行业 125+ 岗位（如：前端、护士、外贸、空乘）',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: q.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            onPressed: () {
                              _roleSearchCtrl.clear();
                              setState(() => _roleSearchQuery = '');
                            },
                          )
                        : null,
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                    ),
                  ),
                  onChanged: (v) => setState(() => _roleSearchQuery = v),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                onPressed: _generatingBook
                    ? null
                    : () => _promptCustomCourse(q.isNotEmpty ? _roleSearchCtrl.text : null),
                icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                label: const Text('自定义岗位'),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: q.isNotEmpty
              ? ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    if (searchHits.isEmpty)
                      ListTile(
                        leading: const Icon(Icons.auto_awesome_rounded,
                            color: Color(0xFF28C76F)),
                        title: Text('未找到现成词条，点击直接为「${_roleSearchCtrl.text}」生成专属岗位课程'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _promptCustomCourse(_roleSearchCtrl.text),
                      )
                    else
                      for (final hit in searchHits)
                        Card(
                          elevation: 0,
                          margin: const EdgeInsets.only(bottom: 8),
                          color: cs.surfaceContainerLow,
                          child: ListTile(
                            title: Text(hit.role,
                                style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text('所属行业：${hit.group}'),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => _promptCustomCourse(hit.role),
                          ),
                        ),
                  ],
                )
              : Row(
                  children: [
                    SizedBox(
                      width: 144,
                      child: ListView.builder(
                        itemCount: CourseCatalog.industries.length,
                        itemBuilder: (context, i) {
                          final cat = CourseCatalog.industries[i];
                          final sel = i == _selectedIndustryIdx;
                          return InkWell(
                            onTap: () {
                              FeedbackService.instance.select();
                              setState(() => _selectedIndustryIdx = i);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 13,
                              ),
                              color: sel
                                  ? cs.primaryContainer.withValues(alpha: 0.45)
                                  : Colors.transparent,
                              child: Row(
                                children: [
                                  if (sel)
                                    Container(
                                      width: 4,
                                      height: 16,
                                      margin: const EdgeInsets.only(right: 7),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF28C76F),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  Expanded(
                                    child: Text(
                                      cat.groupName,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: sel
                                            ? FontWeight.bold
                                            : FontWeight.normal,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.all(14),
                        children: [
                          Text(
                            '${activeGroup.groupName}（共 ${activeGroup.roles.length} 个热门岗位）',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: cs.onSurfaceVariant,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 10),
                          for (final role in activeGroup.roles)
                            Card(
                              elevation: 0,
                              margin: const EdgeInsets.only(bottom: 9),
                              color: cs.surfaceContainerLow,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: BorderSide(
                                  color:
                                      cs.outlineVariant.withValues(alpha: 0.5),
                                ),
                              ),
                              child: ListTile(
                                dense: true,
                                title: Text(
                                  role,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                subtitle: const Text(
                                  '按该岗位真实工作场景滚雪球定制主线课程',
                                  style: TextStyle(fontSize: 11.5),
                                ),
                                trailing:
                                    const Icon(Icons.chevron_right_rounded),
                                onTap: () => _promptCustomCourse(role),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}
