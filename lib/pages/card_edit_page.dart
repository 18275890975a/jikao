import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/cloze_text.dart';

class CardEditPage extends StatefulWidget {
  final String deckId;
  final FlashCard card;
  final bool isNew;
  const CardEditPage({
    super.key,
    required this.deckId,
    required this.card,
    this.isNew = false,
  });

  @override
  State<CardEditPage> createState() => _CardEditPageState();
}

class _CardEditPageState extends State<CardEditPage> {
  late final TextEditingController _questionCtrl;
  late final _ClozeController _answerCtrl;
  late List<ClozeRange> _clozes;
  late String _maskStyle;
  late Color _accent;
  bool _preview = false;
  bool _bold = false;
  bool _large = false;

  final List<_Snap> _history = [];
  int _histIndex = -1;
  bool _restoring = false;

  @override
  void initState() {
    super.initState();
    _questionCtrl = TextEditingController(text: widget.card.question);
    _answerCtrl = _ClozeController(text: widget.card.answer);
    _clozes = List.of(widget.card.clozeRanges);
    _maskStyle = widget.card.maskStyle;
    _accent =
        widget.card.accentColor != null
            ? Color(widget.card.accentColor!)
            : AppColors.accent;
    _answerCtrl.setClozes(_clozes);
    _pushHistory();
    _questionCtrl.addListener(_onChanged);
    _answerCtrl.addListener(_onChanged);
  }

  @override
  void dispose() {
    _questionCtrl.removeListener(_onChanged);
    _answerCtrl.removeListener(_onChanged);
    _questionCtrl.dispose();
    _answerCtrl.dispose();
    super.dispose();
  }

  void _onChanged() => _pushHistory();

  void _pushHistory() {
    if (_restoring) return;
    final snap = _Snap(
      question: _questionCtrl.text,
      answer: _answerCtrl.text,
      clozes: List.of(_clozes),
      maskStyle: _maskStyle,
      accent: _accent,
      bold: _bold,
      large: _large,
    );
    if (_histIndex >= 0 && _histIndex < _history.length - 1) {
      _history.removeRange(_histIndex + 1, _history.length);
    }
    _history.add(snap);
    if (_history.length > 60) _history.removeAt(0);
    _histIndex = _history.length - 1;
  }

  void _restore(_Snap s) {
    _restoring = true;
    _questionCtrl.text = s.question;
    _answerCtrl.text = s.answer;
    _clozes = List.of(s.clozes);
    _maskStyle = s.maskStyle;
    _accent = s.accent;
    _bold = s.bold;
    _large = s.large;
    _answerCtrl.setClozes(_clozes);
    _restoring = false;
    setState(() {});
  }

  void _undo() {
    if (_histIndex <= 0) return;
    _histIndex--;
    _restore(_history[_histIndex]);
  }

  void _redo() {
    if (_histIndex >= _history.length - 1) return;
    _histIndex++;
    _restore(_history[_histIndex]);
  }

  void _refreshAnswer() {
    _answerCtrl.setClozes(_clozes);
    _answerCtrl.refresh();
    setState(() {});
    _pushHistory();
  }

  void _toggleCloze() {
    final sel = _answerCtrl.selection;
    if (!sel.isValid || sel.isCollapsed) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请先在答案中选中要挖空的文字')));
      return;
    }
    final start = sel.start < sel.end ? sel.start : sel.end;
    final end = sel.start < sel.end ? sel.end : sel.start;
    if (start < 0 || end > _answerCtrl.text.length || start == end) return;

    final inside =
        _clozes.where((c) => start >= c.start && end <= c.end).toList();
    if (inside.isNotEmpty) {
      _clozes.removeWhere((c) => inside.contains(c));
    } else {
      final merged = <ClozeRange>[];
      var ns = start;
      var ne = end;
      for (final c in _clozes) {
        if (c.overlaps(ClozeRange(ns, ne))) {
          if (c.start < ns) ns = c.start;
          if (c.end > ne) ne = c.end;
        } else {
          merged.add(c);
        }
      }
      merged.add(ClozeRange(ns, ne));
      merged.sort((a, b) => a.start.compareTo(b.start));
      _clozes = merged;
    }
    _refreshAnswer();
  }

  Future<void> _save() async {
    final q = _questionCtrl.text.trim();
    final a = _answerCtrl.text.trim();
    if (q.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请填写问题')));
      return;
    }
    if (a.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请填写答案')));
      return;
    }
    final updated = FlashCard(
      id: widget.card.id,
      title: q.split('\n').first,
      question: q,
      answer: a,
      groupRef: widget.card.groupRef,
      clozeRanges: List.of(_clozes),
      masteryLevel: widget.card.masteryLevel,
      starred: widget.card.starred,
      wrong: widget.card.wrong,
      note: widget.card.note,
      dueDate: widget.card.dueDate,
      lastReviewed: widget.card.lastReviewed,
      maskStyle: _maskStyle,
      accentColor: _accent.toARGB32(),
    );
    final state = context.read<AppState>();
    if (widget.isNew) {
      state.addCard(widget.deckId, updated);
    } else {
      state.updateCard(widget.deckId, updated);
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('已保存')));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: _SegmentedToggle(
          editing: !_preview,
          onChanged: (editing) => setState(() => _preview = !editing),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.undo),
            onPressed: _histIndex > 0 ? _undo : null,
          ),
          IconButton(
            icon: const Icon(Icons.redo),
            onPressed: _histIndex < _history.length - 1 ? _redo : null,
          ),
          IconButton(icon: const Icon(Icons.more_horiz), onPressed: _showMore),
          TextButton(
            onPressed: _save,
            child: const Text(
              '保存',
              style: TextStyle(
                color: AppColors.accentDark,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      body: _preview ? _buildPreview() : _buildEditor(),
      bottomNavigationBar: _preview ? null : _buildToolbar(),
    );
  }

  Widget _buildEditor() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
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
              TextField(
                controller: _questionCtrl,
                maxLines: 2,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
                decoration: const InputDecoration(
                  hintText: '问题（例如：第一条）',
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 12),
                ),
              ),
              const Divider(height: 1),
              const SizedBox(height: 6),
              TextField(
                controller: _answerCtrl,
                maxLines: null,
                minLines: 8,
                style: TextStyle(
                  fontSize: _large ? 19 : 16,
                  height: 1.7,
                  fontWeight: _bold ? FontWeight.w700 : FontWeight.w400,
                ),
                decoration: const InputDecoration(
                  hintText: '答案…选中文字后可点击下方“挖空”做成填空',
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPreview() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _questionCtrl.text.trim(),
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: 26,
                height: 3,
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              ClozeText(
                text: _answerCtrl.text,
                ranges: _clozes,
                accent: _accent,
                maskStyle: _maskStyle,
                style: TextStyle(fontSize: _large ? 19 : 16, height: 1.7),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildToolbar() {
    final items = [
      (Icons.auto_awesome_mosaic_outlined, '模板', _showTemplates),
      (Icons.image_outlined, '图片', _insertEmoji),
      (Icons.format_bold, '样式', _showStyle),
      (Icons.palette_outlined, '颜色', _showColor),
      (Icons.space_bar, '挖空', _toggleCloze),
      (Icons.more_horiz, '高级挖空', _showAdvancedCloze),
      (Icons.content_paste, '粘贴', _paste),
    ];
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            children: [
              for (final it in items)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: InkWell(
                    onTap: it.$3,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            it.$1,
                            size: 21,
                            color:
                                it.$2 == '挖空'
                                    ? AppColors.accentDark
                                    : AppColors.ink2,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            it.$2,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                              color:
                                  it.$2 == '挖空'
                                      ? AppColors.accentDark
                                      : AppColors.ink2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMore() {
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
                    context.read<AppState>().deleteCard(
                      widget.deckId,
                      widget.card.id,
                    );
                    Navigator.pop(context);
                  },
                ),
              ],
            ),
          ),
    );
  }

  void _showTemplates() {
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
                    '选择模板',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                ListTile(
                  title: const Text('挖空记忆卡'),
                  subtitle: const Text('填入一段文字，自动留出关键数字作为填空'),
                  onTap: () {
                    Navigator.pop(ctx);
                    if (_answerCtrl.text.isEmpty) {
                      _answerCtrl.text = '在接触网停电作业中，接地线应可靠安装。';
                    }
                    _refreshAnswer();
                  },
                ),
                ListTile(
                  title: const Text('定义卡'),
                  subtitle: const Text('“问题 — 定义”结构'),
                  onTap: () {
                    Navigator.pop(ctx);
                    if (_questionCtrl.text.isEmpty) _questionCtrl.text = '定义';
                    if (_answerCtrl.text.isEmpty) _answerCtrl.text = '定义内容…';
                    _refreshAnswer();
                  },
                ),
              ],
            ),
          ),
    );
  }

  void _insertEmoji() {
    const emojis = ['⚡', '🚆', '🛡️', '⚠️', '🔌', '🧰', '🔧', '🪜'];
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
              child: Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  for (final e in emojis)
                    GestureDetector(
                      onTap: () {
                        Navigator.pop(ctx);
                        _insertAtCursor(e);
                      },
                      child: Text(e, style: const TextStyle(fontSize: 30)),
                    ),
                ],
              ),
            ),
          ),
    );
  }

  void _insertAtCursor(String s) {
    final sel = _answerCtrl.selection;
    final pos = sel.isValid ? sel.start : _answerCtrl.text.length;
    final text = _answerCtrl.text;
    _answerCtrl.text = text.substring(0, pos) + s + text.substring(pos);
    _answerCtrl.selection = TextSelection.collapsed(offset: pos + s.length);
    _refreshAnswer();
  }

  void _showStyle() {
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
                SwitchListTile(
                  title: const Text('答案加粗'),
                  value: _bold,
                  onChanged: (v) {
                    setState(() => _bold = v);
                    _pushHistory();
                  },
                ),
                SwitchListTile(
                  title: const Text('答案大字号'),
                  value: _large,
                  onChanged: (v) {
                    setState(() => _large = v);
                    _pushHistory();
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
    );
  }

  void _showColor() {
    final colors = [
      (AppColors.accent, '绿色'),
      (const Color(0xFF5560EA), '蓝色'),
      (const Color(0xFFE8890C), '橙色'),
      (const Color(0xFFB05AE8), '紫色'),
    ];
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
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final c in colors)
                    GestureDetector(
                      onTap: () {
                        setState(() => _accent = c.$1);
                        _pushHistory();
                        Navigator.pop(ctx);
                      },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: c.$1,
                              shape: BoxShape.circle,
                              border:
                                  _accent == c.$1
                                      ? Border.all(
                                        color: AppColors.ink,
                                        width: 2,
                                      )
                                      : null,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(c.$2, style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
    );
  }

  void _showAdvancedCloze() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setSheet) => SafeArea(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          '挖空管理',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (_clozes.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                            '还没有挖空，请先选中文字后点“挖空”',
                            style: TextStyle(color: AppColors.ink2),
                          ),
                        )
                      else
                        Flexible(
                          child: ListView(
                            shrinkWrap: true,
                            children: [
                              for (var i = 0; i < _clozes.length; i++)
                                ListTile(
                                  dense: true,
                                  leading: const Icon(
                                    Icons.space_bar,
                                    color: AppColors.accent,
                                  ),
                                  title: Text(
                                    _answerCtrl.text.substring(
                                      _clozes[i].start.clamp(
                                        0,
                                        _answerCtrl.text.length,
                                      ),
                                      _clozes[i].end.clamp(
                                        0,
                                        _answerCtrl.text.length,
                                      ),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.close, size: 18),
                                    onPressed: () {
                                      _clozes.removeAt(i);
                                      setSheet(() {});
                                      _refreshAnswer();
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                      const Divider(),
                      ListTile(
                        title: const Text('显示方式'),
                        trailing: DropdownButton<String>(
                          value: _maskStyle,
                          items: const [
                            DropdownMenuItem(
                              value: 'underline',
                              child: Text('下划线'),
                            ),
                            DropdownMenuItem(value: 'box', child: Text('方框')),
                            DropdownMenuItem(value: 'paren', child: Text('括号')),
                          ],
                          onChanged: (v) {
                            if (v != null) {
                              _maskStyle = v;
                              setSheet(() {});
                              setState(() {});
                              _pushHistory();
                            }
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
          ),
    );
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null) {
      _insertAtCursor(data!.text!);
    }
  }
}

class _ClozeController extends TextEditingController {
  _ClozeController({super.text});

  List<ClozeRange> _clozes = [];

  void setClozes(List<ClozeRange> clozes) {
    _clozes = List.of(clozes);
  }

  void refresh() => notifyListeners();

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final base = style ?? const TextStyle(fontSize: 16);
    final spans = <TextSpan>[];
    final sorted = [..._clozes]..sort((a, b) => a.start.compareTo(b.start));
    var cursor = 0;
    final t = text;
    for (final r in sorted) {
      final s = r.start.clamp(0, t.length);
      final e = r.end.clamp(s, t.length);
      if (s == e) continue;
      if (s > cursor) {
        spans.add(TextSpan(text: t.substring(cursor, s)));
      }
      spans.add(
        TextSpan(
          text: t.substring(s, e),
          style: base.copyWith(
            decoration: TextDecoration.underline,
            decorationColor: AppColors.accent,
            decorationThickness: 2,
          ),
        ),
      );
      cursor = e;
    }
    if (cursor < t.length) {
      spans.add(TextSpan(text: t.substring(cursor)));
    }
    if (spans.isEmpty) {
      spans.add(TextSpan(text: t));
    }
    return TextSpan(style: base, children: spans);
  }
}

class _SegmentedToggle extends StatelessWidget {
  final bool editing;
  final ValueChanged<bool> onChanged;
  const _SegmentedToggle({required this.editing, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.chip,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _seg('编辑', editing, () => onChanged(true)),
          _seg('预览', !editing, () => onChanged(false)),
        ],
      ),
    );
  }

  Widget _seg(String label, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow:
              selected
                  ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                  : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: selected ? AppColors.ink : AppColors.ink2,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _Snap {
  final String question;
  final String answer;
  final List<ClozeRange> clozes;
  final String maskStyle;
  final Color accent;
  final bool bold;
  final bool large;
  const _Snap({
    required this.question,
    required this.answer,
    required this.clozes,
    required this.maskStyle,
    required this.accent,
    required this.bold,
    required this.large,
  });
}
