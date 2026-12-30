import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../exam_models.dart';
import '../theme.dart';
import 'exam_practice_page.dart';

class ExamPage extends StatefulWidget {
  const ExamPage({super.key});

  @override
  State<ExamPage> createState() => _ExamPageState();
}

class _ExamPageState extends State<ExamPage> {
  String? _bankId;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final banks = state.examBanks;
    if (banks.isEmpty) {
      return const Scaffold(body: Center(child: Text('暂无考试题库')));
    }
    final bank = banks.firstWhere(
      (b) => b.id == (_bankId ?? banks.first.id),
      orElse: () => banks.first,
    );

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          children: [
            _buildTopBar(bank, banks),
            const SizedBox(height: 10),
            _buildTitle(bank),
            const SizedBox(height: 6),
            Text(
              '${bank.date}   ·   ${bank.total} 道题',
              style: const TextStyle(fontSize: 12.5, color: AppColors.ink2),
            ),
            const SizedBox(height: 12),
            _buildMainCard(bank),
            const SizedBox(height: 14),
            _buildBanner(),
            const SizedBox(height: 14),
            _buildMaterials(),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(ExamBank bank, List<ExamBank> banks) {
    return Row(
      children: [
        InkWell(
          onTap: () => _showBankPicker(banks, bank.id),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                const Text(
                  '切换题库',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(width: 2),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 24,
                  color: AppColors.ink2,
                ),
              ],
            ),
          ),
        ),
        const Spacer(),
        _topIcon(Icons.search_rounded, () => _showSearchSheet(bank)),
        const SizedBox(width: 8),
        _topIcon(Icons.more_horiz_rounded, () => _showMoreMenu(bank)),
      ],
    );
  }

  Widget _topIcon(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(13),
      child: Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: AppColors.line),
        ),
        child: Icon(icon, size: 19, color: AppColors.ink),
      ),
    );
  }

  Widget _buildTitle(ExamBank bank) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            bank.title,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
              height: 1.25,
            ),
          ),
        ),
        const SizedBox(width: 8),
        InkWell(
          onTap: () => _toast('题库已内置，可离线练习'),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.blueSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.download_outlined, size: 14, color: AppColors.blue),
                SizedBox(width: 4),
                Text(
                  '离线练习',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.blue,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMainCard(ExamBank bank) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 16, 10, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.line),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              _shortcut(
                icon: Icons.bookmark_added_outlined,
                color: AppColors.danger,
                label: '错题·收藏',
                badge: bank.badgeCount,
                onTap: () => _showWrongFavoriteSheet(bank),
              ),
              _shortcut(
                icon: Icons.edit_outlined,
                label: '我的斩题',
                onTap: () => _toast('我的斩题功能即将上线'),
              ),
              _shortcut(
                icon: Icons.sticky_note_2_outlined,
                label: '我的笔记',
                onTap: () => _toast('我的笔记功能即将上线'),
              ),
              _shortcut(
                icon: Icons.share_outlined,
                label: '分享',
                onTap: () => _toast('分享功能即将上线'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 446,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      _smallTile('👑', '会员中心', () => _toast('会员中心即将上线')),
                      const SizedBox(height: 10),
                      _smallTile('🔀', '随机练习', () => _start(bank, 'random')),
                      const SizedBox(height: 10),
                      _smallTile('🗂️', '章节练习', () => _toast('章节练习即将上线')),
                      const SizedBox(height: 10),
                      _smallTile('📝', '题型练习', () => _showTypeSheet(bank)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    children: [
                      _bigTile(
                        emoji: '📗',
                        title: '顺序练习',
                        subtitle: '${bank.doneIds.length}/${bank.total}',
                        bg: const Color(0xFFD9F7E8),
                        fg: const Color(0xFF157A52),
                        onTap: () => _start(bank, 'sequential'),
                      ),
                      const SizedBox(height: 10),
                      _bigTile(
                        emoji: '📘',
                        title: '模拟考试',
                        subtitle: '去考试',
                        bg: const Color(0xFFE3EDFF),
                        fg: const Color(0xFF2F5FC4),
                        onTap: () => _showMockConfig(bank),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    children: [
                      _smallTile('📘', '精简题', () => _toast('精简题即将上线')),
                      const SizedBox(height: 10),
                      _smallTile('❌', '易错题', () => _start(bank, 'wrong')),
                      const SizedBox(height: 10),
                      _smallTile('⚡', '考点速记', () => _toast('考点速记即将上线')),
                      const SizedBox(height: 10),
                      _smallTile('🗃️', '试题闪卡', () => _toast('试题闪卡即将上线')),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _shortcut({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color? color,
    int badge = 0,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(icon, size: 26, color: color ?? AppColors.ink),
                  if (badge > 0)
                    Positioned(
                      top: -7,
                      right: -16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE84C4C),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$badge',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                label,
                style: const TextStyle(fontSize: 12, color: AppColors.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _smallTile(String emoji, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: 104,
        width: double.infinity,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFF3F6FB),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(emoji, style: const TextStyle(fontSize: 27)),
            ),
            const SizedBox(height: 7),
            Text(
              label,
              style: const TextStyle(fontSize: 13, color: AppColors.ink),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bigTile({
    required String emoji,
    required String title,
    required String subtitle,
    required Color bg,
    required Color fg,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        height: 218,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [bg, Color.lerp(bg, Colors.white, 0.35)!],
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: fg.withValues(alpha: 0.08),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 40)),
            const SizedBox(height: 6),
            Text(
              title,
              style: TextStyle(
                fontSize: 17.5,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: fg.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          colors: [Color(0xFFECEFFF), Color(0xFFE1F3FF)],
        ),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              '填分类，上发现页  赢更多流量',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: Color(0xFF25306B),
              ),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF4C5BD4),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: StadiumBorder(),
            ),
            onPressed: () => _toast('活动功能即将上线'),
            child: const Text(
              '点击了解',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMaterials() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Text(
                '学习资料',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.accentDark,
                ),
                onPressed: () => _toast('资料上传功能即将上线'),
                icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                label: const Text('上传资料'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Container(
            height: 72,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFF7F8FA),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Text(
              '可上传文档 / 讲义 / 音视频',
              style: TextStyle(fontSize: 13.5, color: AppColors.ink3),
            ),
          ),
        ],
      ),
    );
  }

  // -- actions ------------------------------------------------------------

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _start(ExamBank bank, String mode, {String? type, MockConfig? config}) {
    if (bank.questions.isEmpty) {
      _toast('题库暂无题目');
      return;
    }
    if (mode == 'wrong' && bank.wrongIds.isEmpty) {
      _toast('暂无错题，先去做题吧');
      return;
    }
    if (mode == 'favorite' && bank.favoriteIds.isEmpty) {
      _toast('暂无收藏题目');
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) => ExamPracticePage(
              bankId: bank.id,
              mode: mode,
              typeFilter: type,
              mockConfig: config,
            ),
      ),
    );
  }

  void _showBankPicker(List<ExamBank> banks, String currentId) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder:
          (ctx) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    '切换题库',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                for (final b in banks)
                  ListTile(
                    title: Text(b.title),
                    subtitle: Text('${b.date}  ${b.total}道'),
                    trailing:
                        b.id == currentId
                            ? const Icon(Icons.check, color: AppColors.accent)
                            : null,
                    onTap: () {
                      Navigator.pop(ctx);
                      setState(() => _bankId = b.id);
                    },
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
    );
  }

  void _showMoreMenu(ExamBank bank) {
    final state = context.read<AppState>();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder:
          (ctx) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.replay),
                  title: const Text('重置练习进度'),
                  subtitle: Text('已练 ${bank.doneIds.length}/${bank.total} 题'),
                  onTap: () {
                    Navigator.pop(ctx);
                    state.resetExamProgress(bank.id);
                    _toast('已重置练习进度');
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.cleaning_services_outlined),
                  title: const Text('清空错题本'),
                  subtitle: Text('当前 ${bank.wrongCount} 题'),
                  onTap: () {
                    Navigator.pop(ctx);
                    state.clearExamWrong(bank.id);
                    _toast('已清空错题本');
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: const Text('题库说明'),
                  subtitle: Text(
                    '${bank.title} · 共 ${bank.total} 题 · 独立题库，不影响卡片学习进度',
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
    );
  }

  void _showWrongFavoriteSheet(ExamBank bank) {
    final state = context.read<AppState>();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder:
          (ctx) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    '错题 · 收藏',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                ListTile(
                  leading: const Icon(
                    Icons.error_outline,
                    color: AppColors.danger,
                  ),
                  title: const Text('错题练习'),
                  subtitle: Text('${bank.wrongCount} 题'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.pop(ctx);
                    _start(bank, 'wrong');
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.star_border, color: Colors.amber),
                  title: const Text('收藏练习'),
                  subtitle: Text('${bank.favoriteCount} 题'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.pop(ctx);
                    _start(bank, 'favorite');
                  },
                ),
                if (bank.wrongCount > 0)
                  ListTile(
                    leading: const Icon(Icons.delete_sweep_outlined),
                    title: const Text('清空错题本'),
                    onTap: () {
                      Navigator.pop(ctx);
                      state.clearExamWrong(bank.id);
                      _toast('已清空错题本');
                    },
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
    );
  }

  void _showTypeSheet(ExamBank bank) {
    final types = <(String?, String)>[
      (null, '全部题型'),
      ('single', '单选题'),
      ('multiple', '多选题'),
      ('judge', '判断题'),
      ('fill', '填空题'),
    ];
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder:
          (ctx) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    '选择题型',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                for (final t in types)
                  Builder(
                    builder: (itemCtx) {
                      final count =
                          t.$1 == null
                              ? bank.questions.length
                              : bank.countType(t.$1!);
                      return ListTile(
                        title: Text(t.$2),
                        subtitle: Text('$count 题'),
                        trailing: const Icon(Icons.chevron_right),
                        enabled: count > 0,
                        onTap:
                            count == 0
                                ? null
                                : () {
                                  Navigator.pop(ctx);
                                  _start(bank, 'byType', type: t.$1);
                                },
                      );
                    },
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
    );
  }

  void _showMockConfig(ExamBank bank) {
    final total = bank.questions.length;
    final counts = <int>[];
    for (final n in [10, 20, 30, 50, 100]) {
      if (n < total) counts.add(n);
    }
    if (total > 0) counts.add(total);
    if (counts.isEmpty) counts.add(total);

    var selectedCount = counts.firstWhere(
      (n) => n >= 20,
      orElse: () => counts.last,
    );
    var selectedMinutes = 15;
    var selectedPass = 60;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setSheet) => SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '模拟考试设置',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '从题库随机抽题，交卷后统一判分并查看解析。',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.ink2,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _configLabel('题量'),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final n in counts)
                              ChoiceChip(
                                label: Text('$n 题'),
                                selected: selectedCount == n,
                                onSelected:
                                    (_) => setSheet(() => selectedCount = n),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _configLabel('时长'),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final m in [5, 15, 30, 60])
                              ChoiceChip(
                                label: Text('$m 分钟'),
                                selected: selectedMinutes == m,
                                onSelected:
                                    (_) => setSheet(() => selectedMinutes = m),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _configLabel('及格线'),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final p in [60, 70, 80, 90])
                              ChoiceChip(
                                label: Text('$p%'),
                                selected: selectedPass == p,
                                onSelected:
                                    (_) => setSheet(() => selectedPass = p),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '共 ${bank.total} 题，随机抽取 $selectedCount 题，限时 $selectedMinutes 分钟，正确率 ≥ $selectedPass% 及格（满分 100 分）。',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.ink2,
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF3B6BD6),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            onPressed: () {
                              Navigator.pop(ctx);
                              _start(
                                bank,
                                'mock',
                                config: MockConfig(
                                  questionCount: selectedCount,
                                  minutes: selectedMinutes,
                                  passPercent: selectedPass,
                                ),
                              );
                            },
                            child: const Text('开始考试'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ),
    );
  }

  Widget _configLabel(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
    ),
  );

  void _showSearchSheet(ExamBank bank) {
    var query = '';
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder:
          (ctx) => StatefulBuilder(
            builder: (ctx, setSheet) {
              final results =
                  query.trim().isEmpty
                      ? <ExamQuestion>[]
                      : bank.questions
                          .where(
                            (q) =>
                                q.stem.contains(query.trim()) ||
                                q.explanation.contains(query.trim()) ||
                                q.category.contains(query.trim()),
                          )
                          .take(30)
                          .toList();
              return Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  16,
                  16,
                  MediaQuery.of(ctx).viewInsets.bottom + 16,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      autofocus: true,
                      decoration: InputDecoration(
                        hintText: '搜索题目 / 解析 / 分类',
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onChanged: (v) => setSheet(() => query = v),
                    ),
                    const SizedBox(height: 10),
                    if (query.trim().isNotEmpty && results.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(20),
                        child: Text(
                          '没有匹配的题目',
                          style: TextStyle(color: AppColors.ink2),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView(
                          shrinkWrap: true,
                          children: [
                            for (final q in results)
                              ListTile(
                                dense: true,
                                title: Text(
                                  q.stem.replaceAll('\n', ' '),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  '${q.typeLabel} · ${q.category}',
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
    );
  }
}
