import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import 'deck_detail_page.dart';
import 'import_page.dart';

class DeckBoxPage extends StatelessWidget {
  const DeckBoxPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (context, state, _) {
        final decks = state.decks;
        return Scaffold(
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _Header(),
                const SizedBox(height: 2),
                const _SortFilterRow(),
                const SizedBox(height: 4),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
                      for (final d in decks) _DeckCard(deck: d),
                      const SizedBox(height: 4),
                      _NewDeckCard(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 16, 6),
      child: Row(
        children: [
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '卡片盒',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                  height: 1.2,
                ),
              ),
              SizedBox(height: 4),
              Row(
                children: [
                  Icon(
                    Icons.cloud_done_outlined,
                    size: 13,
                    color: AppColors.accent,
                  ),
                  SizedBox(width: 4),
                  Text(
                    '已同步 · 本地保存',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.ink2,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const Spacer(),
          _HeaderIcon(
            icon: Icons.file_upload_outlined,
            tooltip: '导入',
            onTap:
                () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ImportPage()),
                ),
          ),
          const SizedBox(width: 8),
          _HeaderIcon(icon: Icons.search_rounded, tooltip: '搜索', onTap: () {}),
          const SizedBox(width: 8),
          _HeaderIcon(
            icon: Icons.add_rounded,
            tooltip: '新建卡片盒',
            filled: true,
            onTap: () => showDeckEditDialog(context),
          ),
        ],
      ),
    );
  }
}

class _HeaderIcon extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool filled;
  const _HeaderIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: filled ? AppColors.ink : Colors.white,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: filled ? AppColors.ink : AppColors.line),
          ),
          child: Icon(
            icon,
            size: 19,
            color: filled ? Colors.white : AppColors.ink,
          ),
        ),
      ),
    );
  }
}

class _SortFilterRow extends StatelessWidget {
  const _SortFilterRow();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          _Pill(icon: Icons.swap_vert_rounded, label: '按获取时间'),
          SizedBox(width: 8),
          _Pill(icon: Icons.filter_list_rounded, label: '正在学习'),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final String label;
  const _Pill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.chip,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppColors.ink2),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.ink2,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _DeckCard extends StatelessWidget {
  final Deck deck;
  const _DeckCard({required this.deck});

  @override
  Widget build(BuildContext context) {
    final pct = deck.masteryPercent;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap:
              () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => DeckDetailPage(deckId: deck.id),
                ),
              ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 6, 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.line),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.025),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.chip,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        deck.icon,
                        style: const TextStyle(fontSize: 23),
                      ),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            deck.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Text(
                                '${deck.cards.length} 张卡片',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.ink2,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                width: 3,
                                height: 3,
                                decoration: const BoxDecoration(
                                  color: AppColors.ink3,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                pct == 0 ? '尚未开始' : '掌握度 $pct%',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color:
                                      pct == 0
                                          ? AppColors.ink2
                                          : AppColors.accentDark,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.cloud_done_outlined,
                      size: 17,
                      color: AppColors.accent,
                    ),
                    PopupMenuButton<String>(
                      icon: const Icon(
                        Icons.more_horiz_rounded,
                        color: AppColors.ink3,
                        size: 20,
                      ),
                      padding: EdgeInsets.zero,
                      onSelected: (v) {
                        final state = context.read<AppState>();
                        if (v == 'rename') {
                          showDeckEditDialog(context, deck: deck);
                        }
                        if (v == 'reset') {
                          state.resetDeckProgress(deck.id);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('已重置「${deck.name}」学习进度')),
                          );
                        }
                        if (v == 'delete') {
                          state.deleteDeck(deck.id);
                        }
                      },
                      itemBuilder:
                          (_) => const [
                            PopupMenuItem(value: 'rename', child: Text('重命名')),
                            PopupMenuItem(
                              value: 'reset',
                              child: Text('重置学习进度'),
                            ),
                            PopupMenuItem(value: 'delete', child: Text('删除')),
                          ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: pct / 100,
                            minHeight: 4,
                            backgroundColor: AppColors.line,
                            color: AppColors.accent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 34,
                        child: Text(
                          '$pct%',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color:
                                pct == 0
                                    ? AppColors.ink3
                                    : AppColors.accentDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NewDeckCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => showDeckEditDialog(context),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: 56,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.line),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_rounded, color: AppColors.accentDark, size: 19),
            SizedBox(width: 6),
            Text(
              '新建卡片盒',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.ink2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Deck create / rename dialog --------------------------------------------

Future<void> showDeckEditDialog(BuildContext context, {Deck? deck}) async {
  final state = context.read<AppState>();
  final nameCtrl = TextEditingController(text: deck?.name ?? '');
  final descCtrl = TextEditingController(text: deck?.description ?? '');
  var icon = deck?.icon ?? '📦';
  const icons = ['📦', '🛡️', '⚙️', '🚆', '⚡', '📖', '🧰', '🔧'];

  final result = await showModalBottomSheet<_DeckForm>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      return StatefulBuilder(
        builder:
            (ctx, setState) => Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 12,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.line,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    deck == null ? '新建卡片盒' : '编辑卡片盒',
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final i in icons)
                        GestureDetector(
                          onTap: () => setState(() => icon = i),
                          child: Container(
                            width: 46,
                            height: 46,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color:
                                  icon == i
                                      ? AppColors.accentSoft
                                      : AppColors.chip,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color:
                                    icon == i
                                        ? AppColors.accent
                                        : Colors.transparent,
                                width: 1.4,
                              ),
                            ),
                            child: Text(
                              i,
                              style: const TextStyle(fontSize: 22),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: '名称',
                      hintText: '例如：安规（标记）',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: descCtrl,
                    decoration: const InputDecoration(labelText: '描述（可选）'),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        if (nameCtrl.text.trim().isEmpty) return;
                        Navigator.pop(
                          ctx,
                          _DeckForm(
                            name: nameCtrl.text.trim(),
                            icon: icon,
                            description: descCtrl.text.trim(),
                          ),
                        );
                      },
                      child: const Text('保存'),
                    ),
                  ),
                ],
              ),
            ),
      );
    },
  );

  if (result == null) return;
  if (deck == null) {
    state.addDeck(result.name, result.icon, result.description);
  } else {
    state.renameDeck(deck.id, result.name, result.icon, result.description);
  }
}

class _DeckForm {
  final String name;
  final String icon;
  final String description;
  const _DeckForm({
    required this.name,
    required this.icon,
    required this.description,
  });
}
