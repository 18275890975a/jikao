import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/cloze_text.dart';
import 'card_edit_page.dart';

class StudyPage extends StatefulWidget {
  final String deckId;
  final String? initialCardId;
  const StudyPage({super.key, required this.deckId, this.initialCardId});

  @override
  State<StudyPage> createState() => _StudyPageState();
}

class _StudyPageState extends State<StudyPage> {
  int _index = 0;
  bool _answerVisible = true;
  final Set<int> _revealed = {};
  bool _quizMode = false;
  List<FlashCard> _queue = [];
  int _quizIndex = 0;
  double _fontScale = 1.0;

  @override
  void initState() {
    super.initState();
    final deck = context.read<AppState>().deckById(widget.deckId);
    if (deck != null && widget.initialCardId != null) {
      final i = deck.cards.indexWhere((c) => c.id == widget.initialCardId);
      if (i >= 0) _index = i;
    }
  }

  Set<int> _validClozes(FlashCard card) {
    final result = <int>{};
    for (var i = 0; i < card.clozeRanges.length; i++) {
      final r = card.clozeRanges[i];
      if (r.start >= 0 && r.end > r.start && r.end <= card.answer.length) {
        result.add(i);
      }
    }
    return result;
  }

  bool _isFullyRevealed(FlashCard card) {
    if (card.clozeRanges.isEmpty) return _answerVisible;
    final valid = _validClozes(card);
    return valid.isNotEmpty && _revealed.containsAll(valid);
  }

  void _resetReveal({required bool quiz}) {
    _revealed.clear();
    _answerVisible = !quiz;
  }

  void _toggleAll(FlashCard card) {
    setState(() {
      if (card.clozeRanges.isEmpty) {
        _answerVisible = !_answerVisible;
        return;
      }
      final valid = _validClozes(card);
      if (valid.isNotEmpty && _revealed.containsAll(valid)) {
        _revealed.clear();
      } else {
        _revealed.addAll(valid);
      }
    });
  }

  void _toggleCloze(FlashCard card, int index) {
    if (card.clozeRanges.isEmpty) return;
    setState(() {
      if (_revealed.contains(index)) {
        _revealed.remove(index);
      } else {
        _revealed.add(index);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final deck = state.deckById(widget.deckId);
    if (deck == null) {
      return const Scaffold(body: Center(child: Text('卡片盒不存在')));
    }
    final cards = deck.cards;
    if (cards.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('学习')),
        body: const Center(child: Text('暂无卡片')),
      );
    }

    final card = _quizMode ? _queue[_quizIndex] : cards[_index];
    final total = _quizMode ? _queue.length : cards.length;
    final pos = _quizMode ? _quizIndex + 1 : _index + 1;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
        title: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.line),
          ),
          child: Text(
            '$pos / $total',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.ink2,
            ),
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.text_fields_rounded),
            onPressed: _showFontSheet,
          ),
          IconButton(
            icon: const Icon(Icons.more_horiz_rounded),
            onPressed: () => _showMoreSheet(deck, card),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppColors.line),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        card.title,
                        style: TextStyle(
                          fontSize: 23 * _fontScale,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: 26,
                        height: 3,
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 18),
                      _buildAnswer(card),
                      if (card.clozeRanges.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        const Row(
                          children: [
                            Icon(
                              Icons.touch_app_outlined,
                              size: 14,
                              color: AppColors.ink3,
                            ),
                            SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                '点击绿色遮挡块显示，再点文字可重新遮挡',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.ink3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          _buildControls(deck, card, cards),
          _buildActionBar(deck, card),
        ],
      ),
    );
  }

  Widget _buildAnswer(FlashCard card) {
    if (card.clozeRanges.isNotEmpty) {
      return ClozeText(
        text: card.answer,
        ranges: card.clozeRanges,
        revealed: _revealed,
        onClozeTap: (index) => _toggleCloze(card, index),
        accent: _accent(card),
        maskStyle: card.maskStyle,
        style: TextStyle(fontSize: 17 * _fontScale, height: 1.7),
      );
    }
    if (!_answerVisible) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        decoration: BoxDecoration(
          color: AppColors.chip,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Text(
          '（答案已隐藏，点击下方“显示答案”查看）',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.ink2, fontSize: 14),
        ),
      );
    }
    return ClozeText(
      text: card.answer,
      ranges: card.clozeRanges,
      accent: _accent(card),
      maskStyle: card.maskStyle,
      style: TextStyle(fontSize: 17 * _fontScale, height: 1.7),
    );
  }

  Color _accent(FlashCard card) {
    if (card.accentColor != null) return Color(card.accentColor!);
    return AppColors.accent;
  }

  Widget _buildControls(Deck deck, FlashCard card, List<FlashCard> cards) {
    final maxIndex = (_quizMode ? _queue.length : cards.length) - 1;
    final curIndex = _quizMode ? _quizIndex : _index;
    final revealedAll = _isFullyRevealed(card);

    Widget pill = TextButton.icon(
      onPressed: () => _toggleAll(card),
      icon: Icon(
        revealedAll ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        size: 17,
        color: AppColors.ink2,
      ),
      label: Text(
        revealedAll ? '隐藏答案' : '显示答案',
        style: const TextStyle(
          color: AppColors.ink2,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );

    Widget center;
    if (_quizMode && revealedAll) {
      center = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ratingBtn('忘记', AppColors.danger, 0, deck),
          const SizedBox(width: 8),
          _ratingBtn('模糊', AppColors.warning, 1, deck),
          const SizedBox(width: 8),
          _ratingBtn('记住', AppColors.accent, 2, deck),
        ],
      );
    } else {
      final label =
          _quizMode
              ? '显示答案'
              : '开始学习 ${_queue.isEmpty ? _sessionSize(deck) : _queue.length}';
      center = FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.darkBtn,
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
        ),
        onPressed: () => _primaryTap(deck, card),
        child: Text(label),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          pill,
          Row(
            children: [
              IconButton(
                style: _arrowStyle(),
                onPressed:
                    curIndex > 0
                        ? () => setState(() {
                          if (_quizMode) {
                            _quizIndex--;
                          } else {
                            _index--;
                          }
                          _resetReveal(quiz: _quizMode);
                        })
                        : null,
                icon: const Icon(Icons.chevron_left_rounded, size: 26),
              ),
              Expanded(child: Center(child: center)),
              IconButton(
                style: _arrowStyle(),
                onPressed:
                    curIndex < maxIndex
                        ? () => setState(() {
                          if (_quizMode) {
                            _quizIndex++;
                          } else {
                            _index++;
                          }
                          _resetReveal(quiz: _quizMode);
                        })
                        : null,
                icon: const Icon(Icons.chevron_right_rounded, size: 26),
              ),
            ],
          ),
        ],
      ),
    );
  }

  ButtonStyle _arrowStyle() {
    return IconButton.styleFrom(
      backgroundColor: Colors.white,
      disabledBackgroundColor: Colors.white.withValues(alpha: 0.5),
      foregroundColor: AppColors.ink,
      disabledForegroundColor: AppColors.ink3,
      side: const BorderSide(color: AppColors.line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      minimumSize: const Size(42, 42),
      padding: EdgeInsets.zero,
    );
  }

  int _sessionSize(Deck deck) {
    final s = context.read<AppState>().sessionSize;
    return deck.cards.length < s ? deck.cards.length : s;
  }

  Widget _ratingBtn(String label, Color color, int rating, Deck deck) {
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: color,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      onPressed: () => _rate(deck, rating),
      child: Text(label, style: const TextStyle(fontSize: 13)),
    );
  }

  void _primaryTap(Deck deck, FlashCard card) {
    if (_quizMode) {
      setState(() {
        if (card.clozeRanges.isEmpty) {
          _answerVisible = true;
        } else {
          _revealed.addAll(_validClozes(card));
        }
      });
      return;
    }
    final queue = context.read<AppState>().buildQueue(deck);
    if (queue.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('没有需要学习的卡片')));
      return;
    }
    setState(() {
      _queue = queue;
      _quizMode = true;
      _quizIndex = 0;
      _resetReveal(quiz: true);
    });
  }

  void _rate(Deck deck, int rating) {
    final card = _queue[_quizIndex];
    context.read<AppState>().applyRating(deck.id, card.id, rating);
    setState(() {
      if (_quizIndex < _queue.length - 1) {
        _quizIndex++;
        _resetReveal(quiz: true);
      } else {
        _quizMode = false;
        _resetReveal(quiz: false);
        _showDoneDialog();
      }
    });
  }

  void _showDoneDialog() {
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('本轮完成 🎉'),
            content: const Text('已完成本轮学习，继续保持！'),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('好的'),
              ),
            ],
          ),
    );
  }

  Widget _buildActionBar(Deck deck, FlashCard card) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            _action(
              _isFullyRevealed(card)
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              _isFullyRevealed(card) ? '隐藏' : '显示',
              () => _toggleAll(card),
            ),
            _action(
              null,
              '${card.masteryPercent}%',
              () {},
              iconWidget: _progressRing(card),
            ),
            _action(
              Icons.lightbulb_outline,
              card.note.isEmpty ? '助记' : '已记',
              () => _editNote(deck, card),
            ),
            _action(
              card.starred ? Icons.star : Icons.star_border,
              '标星',
              () => context.read<AppState>().toggleStar(deck.id, card.id),
            ),
            _action(
              Icons.edit_outlined,
              '编辑',
              () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CardEditPage(deckId: deck.id, card: card),
                ),
              ),
            ),
            _action(Icons.more_horiz, '更多', () => _showMoreSheet(deck, card)),
          ],
        ),
      ),
    );
  }

  Widget _progressRing(FlashCard card) {
    final pct = card.masteryPercent / 100;
    return SizedBox(
      width: 22,
      height: 22,
      child: CircularProgressIndicator(
        value: pct,
        strokeWidth: 3,
        backgroundColor: AppColors.line,
        color: AppColors.accent,
      ),
    );
  }

  Widget _action(
    IconData? icon,
    String label,
    VoidCallback onTap, {
    Widget? iconWidget,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              iconWidget ?? Icon(icon, size: 22, color: AppColors.ink2),
              const SizedBox(height: 2),
              Text(
                label,
                style: const TextStyle(fontSize: 11, color: AppColors.ink2),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _editNote(Deck deck, FlashCard card) {
    final ctrl = TextEditingController(text: card.note);
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('助记'),
            content: TextField(
              controller: ctrl,
              autofocus: true,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: '写点帮助记忆的提示…',
                border: OutlineInputBorder(),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () {
                  context.read<AppState>().setNote(
                    deck.id,
                    card.id,
                    ctrl.text.trim(),
                  );
                  Navigator.pop(ctx);
                },
                child: const Text('保存'),
              ),
            ],
          ),
    );
  }

  void _showMoreSheet(Deck deck, FlashCard card) {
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
                  leading: const Icon(Icons.error_outline),
                  title: Text(card.wrong ? '取消错题标记' : '标记为错题'),
                  onTap: () {
                    state.toggleWrong(deck.id, card.id);
                    Navigator.pop(ctx);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.replay),
                  title: const Text('重置本卡学习进度'),
                  onTap: () {
                    card.masteryLevel = 0;
                    card.dueDate = null;
                    card.lastReviewed = null;
                    card.wrong = false;
                    state.save();
                    Navigator.pop(ctx);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.tune),
                  title: const Text('设置单轮学习数量'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showSessionSheet();
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline,
                    color: AppColors.danger,
                  ),
                  title: const Text(
                    '删除卡片',
                    style: TextStyle(color: AppColors.danger),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    state.deleteCard(deck.id, card.id);
                    if (_quizMode && _queue.isNotEmpty) {
                      _queue.removeWhere((c) => c.id == card.id);
                      if (_queue.isEmpty) setState(() => _quizMode = false);
                    }
                  },
                ),
              ],
            ),
          ),
    );
  }

  void _showSessionSheet() {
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
                    '单轮学习数量',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                for (final n in [4, 10, 20, 50])
                  ListTile(
                    title: Text('$n 张'),
                    trailing:
                        state.sessionSize == n
                            ? const Icon(Icons.check, color: AppColors.accent)
                            : null,
                    onTap: () {
                      state.setSessionSize(n);
                      Navigator.pop(ctx);
                    },
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
    );
  }

  void _showFontSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder:
          (ctx) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    '字号',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Text('A', style: TextStyle(fontSize: 14)),
                      Expanded(
                        child: Slider(
                          value: _fontScale,
                          min: 0.8,
                          max: 1.6,
                          divisions: 8,
                          onChanged: (v) => setState(() => _fontScale = v),
                        ),
                      ),
                      const Text('A', style: TextStyle(fontSize: 26)),
                    ],
                  ),
                ],
              ),
            ),
          ),
    );
  }
}
