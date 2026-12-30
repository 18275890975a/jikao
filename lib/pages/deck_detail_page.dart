import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import 'card_edit_page.dart';
import 'import_page.dart';
import 'study_page.dart';

enum _Filter { all, today, starred, wrong, note }

class DeckDetailPage extends StatefulWidget {
  final String deckId;
  const DeckDetailPage({super.key, required this.deckId});

  @override
  State<DeckDetailPage> createState() => _DeckDetailPageState();
}

class _DeckDetailPageState extends State<DeckDetailPage> {
  _Filter _filter = _Filter.all;
  String _query = '';
  bool _searching = false;
  final _expandedChapters = <String>{};
  final _expandedSections = <String>{};
  bool _inited = false;

  @override
  Widget build(BuildContext context) {
    final deck = context.watch<AppState>().deckById(widget.deckId);
    if (deck == null) {
      return const Scaffold(body: Center(child: Text('卡片盒不存在')));
    }
    if (!_inited && deck.groups.isNotEmpty) {
      final first = deck.groups.where((g) => g.parentId == null).toList();
      if (first.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => _expandedChapters.add(first.first.id));
        });
      }
      _inited = true;
    }

    final filtered = _applyFilter(deck);
    final pending = deck.pendingCount(today());

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title:
            _searching
                ? TextField(
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: '搜索卡片',
                    border: InputBorder.none,
                  ),
                  onChanged: (v) => setState(() => _query = v.trim()),
                )
                : Text(deck.name),
        actions: [
          IconButton(
            icon: Icon(_searching ? Icons.close : Icons.search),
            onPressed:
                () => setState(() {
                  _searching = !_searching;
                  if (!_searching) _query = '';
                }),
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              final state = context.read<AppState>();
              if (v == 'reset') {
                state.resetDeckProgress(deck.id);
              }
              if (v == 'new') _openNewCard(deck);
              if (v == 'import') {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ImportPage(initialDeckId: deck.id),
                  ),
                );
              }
            },
            itemBuilder:
                (_) => const [
                  PopupMenuItem(value: 'new', child: Text('新建卡片')),
                  PopupMenuItem(value: 'import', child: Text('导入卡片')),
                  PopupMenuItem(value: 'reset', child: Text('重置学习进度')),
                ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          _SummaryCard(deck: deck),
          const SizedBox(height: 16),
          _FilterChips(
            deck: deck,
            current: _filter,
            onChanged: (f) => setState(() => _filter = f),
          ),
          const SizedBox(height: 16),
          ..._buildGroups(deck, filtered),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: _StartBar(
        deck: deck,
        pending: pending,
        onStart:
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => StudyPage(deckId: deck.id)),
            ),
        onAdd: () => _openNewCard(deck),
      ),
    );
  }

  List<FlashCard> _applyFilter(Deck deck) {
    final t = today();
    var list = deck.cards;
    switch (_filter) {
      case _Filter.today:
        list =
            list
                .where(
                  (c) =>
                      (c.lastReviewed != null &&
                          !dateOnly(c.lastReviewed!).isBefore(t)) ||
                      (c.masteryLevel > 0 &&
                          c.dueDate != null &&
                          !dateOnly(c.dueDate!).isAfter(t)),
                )
                .toList();
        break;
      case _Filter.starred:
        list = list.where((c) => c.starred).toList();
        break;
      case _Filter.wrong:
        list = list.where((c) => c.wrong).toList();
        break;
      case _Filter.note:
        list = list.where((c) => c.note.isNotEmpty).toList();
        break;
      case _Filter.all:
        break;
    }
    if (_query.isNotEmpty) {
      list =
          list
              .where(
                (c) =>
                    c.title.contains(_query) ||
                    c.question.contains(_query) ||
                    c.answer.contains(_query),
              )
              .toList();
    }
    return list;
  }

  List<Widget> _buildGroups(Deck deck, List<FlashCard> filtered) {
    final chapters =
        deck.groups.where((g) => g.parentId == null).toList()
          ..sort((a, b) => a.order.compareTo(b.order));
    final widgets = <Widget>[];
    for (final ch in chapters) {
      final sections =
          deck.groups.where((g) => g.parentId == ch.id).toList()
            ..sort((a, b) => a.order.compareTo(b.order));
      final childIds = sections.map((s) => s.id).toSet();

      int chapterCount() {
        if (sections.isEmpty) {
          return filtered.where((c) => c.groupRef == ch.id).length;
        }
        return filtered.where((c) => childIds.contains(c.groupRef)).length;
      }

      final count = chapterCount();
      if (count == 0 && _query.isNotEmpty) continue;
      widgets.add(
        _GroupHeader(
          name: ch.name,
          count: count,
          expanded: _expandedChapters.contains(ch.id),
          onTap:
              () => setState(() {
                if (!_expandedChapters.remove(ch.id)) {
                  _expandedChapters.add(ch.id);
                }
              }),
        ),
      );

      if (_expandedChapters.contains(ch.id)) {
        if (sections.isEmpty) {
          widgets.add(
            _cardGrid(
              deck,
              filtered.where((c) => c.groupRef == ch.id).toList(),
            ),
          );
        } else {
          for (final s in sections) {
            final scount = filtered.where((c) => c.groupRef == s.id).length;
            if (scount == 0 && _query.isNotEmpty) {
              continue;
            }
            widgets.add(
              _SectionHeader(
                name: s.name,
                count: scount,
                expanded: _expandedSections.contains(s.id),
                onTap:
                    () => setState(() {
                      if (!_expandedSections.remove(s.id)) {
                        _expandedSections.add(s.id);
                      }
                    }),
              ),
            );
            if (_expandedSections.contains(s.id)) {
              widgets.add(
                _cardGrid(
                  deck,
                  filtered.where((c) => c.groupRef == s.id).toList(),
                ),
              );
            }
          }
        }
      }
    }
    if (widgets.isEmpty) {
      widgets.add(
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: Center(
            child: Text('没有匹配的卡片', style: TextStyle(color: AppColors.ink2)),
          ),
        ),
      );
    }
    return widgets;
  }

  Widget _cardGrid(Deck deck, List<FlashCard> cards) {
    if (cards.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: Text('暂无卡片', style: TextStyle(color: AppColors.ink2)),
        ),
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: cards.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.92,
      ),
      itemBuilder: (context, i) => _CardTile(deck: deck, card: cards[i]),
    );
  }

  void _openNewCard(Deck deck) {
    final groupRef = deck.groups.isNotEmpty ? deck.groups.first.id : '';
    final id = '${deck.id}-${DateTime.now().millisecondsSinceEpoch}';
    final card = FlashCard(
      id: id,
      title: '新卡片',
      question: '',
      answer: '',
      groupRef: groupRef,
      clozeRanges: const [],
    );
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CardEditPage(deckId: deck.id, card: card, isNew: true),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final Deck deck;
  const _SummaryCard({required this.deck});

  @override
  Widget build(BuildContext context) {
    final t = today();
    final due = deck.dueCards(t).length;
    final newTodo = deck.newTodoCount;
    final pct = deck.masteryPercent;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.chip,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(deck.icon, style: const TextStyle(fontSize: 22)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  deck.name,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const Icon(
                Icons.cloud_done_outlined,
                color: AppColors.accent,
                size: 18,
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              _stat('待复习', '$due', AppColors.warning),
              _divider(),
              _stat('待新学', '$newTodo', AppColors.accentDark),
              _divider(),
              _stat('掌握度', '$pct%', AppColors.ink),
              _divider(),
              _stat('总卡片', '${deck.cards.length}', AppColors.ink2),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: pct / 100,
              minHeight: 5,
              backgroundColor: AppColors.line,
              color: AppColors.accent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(String label, String value, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: color,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              color: AppColors.ink2,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider() {
    return Container(width: 1, height: 28, color: AppColors.line);
  }
}

class _FilterChips extends StatelessWidget {
  final Deck deck;
  final _Filter current;
  final ValueChanged<_Filter> onChanged;
  const _FilterChips({
    required this.deck,
    required this.current,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final t = today();
    final items = [
      (_Filter.all, '全部 ${deck.cards.length}'),
      (
        _Filter.today,
        '今日 ${deck.cards.where((c) => c.lastReviewed != null && !dateOnly(c.lastReviewed!).isBefore(t)).length}',
      ),
      (_Filter.starred, '标星 ${deck.countWhere((c) => c.starred)}'),
      (_Filter.wrong, '错题 ${deck.countWhere((c) => c.wrong)}'),
      (_Filter.note, '助记 ${deck.countWhere((c) => c.note.isNotEmpty)}'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final it in items)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InkWell(
                onTap: () => onChanged(it.$1),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: current == it.$1 ? AppColors.ink : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: current == it.$1 ? AppColors.ink : AppColors.line,
                    ),
                  ),
                  child: Text(
                    it.$2,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: current == it.$1 ? Colors.white : AppColors.ink2,
                      fontWeight:
                          current == it.$1 ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  final String name;
  final int count;
  final bool expanded;
  final VoidCallback onTap;
  const _GroupHeader({
    required this.name,
    required this.count,
    required this.expanded,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Icon(
              expanded
                  ? Icons.expand_more_rounded
                  : Icons.chevron_right_rounded,
              color: expanded ? AppColors.ink : AppColors.ink2,
              size: 20,
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                name,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.chip,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$count',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String name;
  final int count;
  final bool expanded;
  final VoidCallback onTap;
  const _SectionHeader({
    required this.name,
    required this.count,
    required this.expanded,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(left: 20, top: 6, bottom: 6),
        child: Row(
          children: [
            Icon(
              expanded
                  ? Icons.expand_more_rounded
                  : Icons.chevron_right_rounded,
              color: AppColors.ink2,
              size: 18,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                name,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.ink2,
                ),
              ),
            ),
            Text(
              '$count',
              style: const TextStyle(fontSize: 11.5, color: AppColors.ink3),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardTile extends StatelessWidget {
  final Deck deck;
  final FlashCard card;
  const _CardTile({required this.deck, required this.card});

  @override
  Widget build(BuildContext context) {
    final pct = card.masteryPercent;
    return GestureDetector(
      onTap:
          () => Navigator.push(
            context,
            MaterialPageRoute(
              builder:
                  (_) => StudyPage(deckId: deck.id, initialCardId: card.id),
            ),
          ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.line),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    card.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  icon: const Icon(
                    Icons.more_horiz_rounded,
                    size: 17,
                    color: AppColors.ink3,
                  ),
                  onSelected: (v) {
                    final state = context.read<AppState>();
                    if (v == 'edit') {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (_) => CardEditPage(deckId: deck.id, card: card),
                        ),
                      );
                    } else if (v == 'star') {
                      state.toggleStar(deck.id, card.id);
                    } else if (v == 'wrong') {
                      state.toggleWrong(deck.id, card.id);
                    } else if (v == 'delete') {
                      state.deleteCard(deck.id, card.id);
                    }
                  },
                  itemBuilder:
                      (_) => [
                        const PopupMenuItem(value: 'edit', child: Text('编辑')),
                        PopupMenuItem(
                          value: 'star',
                          child: Text(card.starred ? '取消标星' : '标星'),
                        ),
                        PopupMenuItem(
                          value: 'wrong',
                          child: Text(card.wrong ? '取消错题' : '标记错题'),
                        ),
                        const PopupMenuItem(value: 'delete', child: Text('删除')),
                      ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Text(
                card.answer,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.5,
                  color: AppColors.ink2,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                if (card.starred)
                  const Icon(Icons.star, size: 14, color: AppColors.star),
                if (card.starred) const SizedBox(width: 4),
                if (card.note.isNotEmpty)
                  const Icon(
                    Icons.lightbulb_outline,
                    size: 14,
                    color: AppColors.accent,
                  ),
                if (card.note.isNotEmpty) const SizedBox(width: 4),
                Text(
                  pct == 0 ? '未学习' : '$pct%',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: pct == 0 ? AppColors.ink3 : AppColors.accentDark,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StartBar extends StatelessWidget {
  final Deck deck;
  final int pending;
  final VoidCallback onStart;
  final VoidCallback onAdd;
  const _StartBar({
    required this.deck,
    required this.pending,
    required this.onStart,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.fromLTRB(18, 8, 8, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppColors.line),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.07),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(
            Icons.play_circle_outline_rounded,
            color: AppColors.ink2,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.darkBtn,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              onPressed: onStart,
              child: Text('开始学习 · $pending 张'),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            onPressed: onAdd,
            icon: const Icon(Icons.add_rounded, color: AppColors.ink, size: 22),
          ),
        ],
      ),
    );
  }
}
