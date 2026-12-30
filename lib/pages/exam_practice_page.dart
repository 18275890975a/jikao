import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../exam_models.dart';
import '../theme.dart';

class ExamPracticePage extends StatefulWidget {
  final String bankId;
  final String mode; // sequential, random, byType, wrong, favorite, mock
  final String? typeFilter;
  final MockConfig? mockConfig;

  const ExamPracticePage({
    super.key,
    required this.bankId,
    required this.mode,
    this.typeFilter,
    this.mockConfig,
  });

  @override
  State<ExamPracticePage> createState() => _ExamPracticePageState();
}

class _ExamPracticePageState extends State<ExamPracticePage> {
  late List<ExamQuestion> _questions;
  int _index = 0;

  /// User's current answer per question (option texts, or [fillText]).
  final Map<String, List<String>> _answers = {};

  /// Practice-mode judged results: questionId -> correct. Missing = not judged.
  final Map<String, bool> _judged = {};

  final TextEditingController _fillCtrl = TextEditingController();

  Timer? _timer;
  int _remainingSeconds = 0;
  int _totalSeconds = 0;
  bool _submitted = false;

  bool get _isMock => widget.mode == 'mock';

  MockConfig get _mockConfig => widget.mockConfig ?? const MockConfig();

  @override
  void initState() {
    super.initState();
    final bank = context.read<AppState>().examBankById(widget.bankId);
    _questions = _buildQueue(bank);
    if (_isMock) {
      final cfg = _mockConfig;
      _totalSeconds = cfg.minutes * 60;
      _remainingSeconds = _totalSeconds;
      _startTimer();
    }
    if (_questions.isNotEmpty) {
      final q = _questions[_index];
      if (q.type == 'fill') {
        _fillCtrl.text =
            (_answers[q.id]?.isNotEmpty ?? false) ? _answers[q.id]!.first : '';
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _fillCtrl.dispose();
    super.dispose();
  }

  List<ExamQuestion> _buildQueue(ExamBank? bank) {
    if (bank == null) return [];
    final rng = Random();
    switch (widget.mode) {
      case 'mock':
        final list = List.of(bank.questions)..shuffle(rng);
        final cfg = _mockConfig;
        final n = cfg.questionCount.clamp(1, list.length);
        return list.take(n).toList();
      case 'random':
        return List.of(bank.questions)..shuffle(rng);
      case 'byType':
        if (widget.typeFilter == null) return List.of(bank.questions);
        return bank.questions
            .where((q) => q.type == widget.typeFilter)
            .toList();
      case 'wrong':
        return bank.questions
            .where((q) => bank.wrongIds.contains(q.id))
            .toList();
      case 'favorite':
        return bank.questions
            .where((q) => bank.favoriteIds.contains(q.id))
            .toList();
      case 'sequential':
      default:
        final list = List.of(bank.questions);
        final first = list.indexWhere((q) => !bank.doneIds.contains(q.id));
        _index = first >= 0 ? first : 0;
        return list;
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_remainingSeconds <= 0) {
        t.cancel();
        return;
      }
      setState(() {
        _remainingSeconds--;
      });
      if (_remainingSeconds <= 0) {
        t.cancel();
        _finalizeSubmit();
      }
    });
  }

  String get _title {
    switch (widget.mode) {
      case 'sequential':
        return '顺序练习';
      case 'random':
        return '随机练习';
      case 'byType':
        return widget.typeFilter == null
            ? '题型练习'
            : '${_typeLabel(widget.typeFilter!)}练习';
      case 'wrong':
        return '错题练习';
      case 'favorite':
        return '收藏练习';
      case 'mock':
        return '模拟考试';
      default:
        return '练习';
    }
  }

  String _typeLabel(String type) {
    switch (type) {
      case 'single':
        return '单选题';
      case 'multiple':
        return '多选题';
      case 'judge':
        return '判断题';
      case 'fill':
        return '填空题';
      default:
        return '题目';
    }
  }

  String _formatTime(int seconds) {
    final s = seconds < 0 ? 0 : seconds;
    final m = (s ~/ 60).toString().padLeft(2, '0');
    final r = (s % 60).toString().padLeft(2, '0');
    return '$m:$r';
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final bank = state.examBankById(widget.bankId);

    if (bank == null || _questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(_title)),
        body: const Center(
          child: Text('暂无可练习的题目', style: TextStyle(color: AppColors.ink2)),
        ),
      );
    }

    final q = _questions[_index];
    final judged = _judged[q.id];
    final answered = judged != null;
    final isFavorite = bank.favoriteIds.contains(q.id);

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(_title),
        actions: [
          IconButton(
            icon: Icon(
              isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
              color: isFavorite ? AppColors.star : AppColors.ink2,
            ),
            onPressed: () => state.toggleExamFavorite(widget.bankId, q.id),
          ),
          if (_isMock)
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.ink,
                textStyle: const TextStyle(fontWeight: FontWeight.w700),
              ),
              onPressed: _confirmSubmit,
              child: const Text('交卷'),
            ),
        ],
      ),
      body: Column(
        children: [
          _buildProgress(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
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
                child: _buildQuestion(q, answered, judged),
              ),
            ),
          ),
          _buildBottomBar(q, answered),
        ],
      ),
    );
  }

  Widget _buildProgress() {
    final lowTime = _isMock && _remainingSeconds <= 60;
    final timeColor = lowTime ? AppColors.danger : AppColors.blue;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
      child: Row(
        children: [
          Text(
            '${_index + 1}/${_questions.length}',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.ink2,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: (_index + 1) / _questions.length,
                minHeight: 3,
                backgroundColor: AppColors.line,
                color: AppColors.accent,
              ),
            ),
          ),
          if (_isMock) ...[
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: lowTime ? AppColors.dangerSoft : AppColors.blueSoft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.timer_outlined, size: 14, color: timeColor),
                  const SizedBox(width: 3),
                  Text(
                    _formatTime(_remainingSeconds),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: timeColor,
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

  Widget _buildQuestion(ExamQuestion q, bool answered, bool? judged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: AppColors.accentSoft,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            q.typeLabel,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.accentDark,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          q.stem,
          style: const TextStyle(
            fontSize: 17,
            height: 1.65,
            fontWeight: FontWeight.w600,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 18),
        if (q.type == 'fill')
          _buildFillInput(q, answered, judged)
        else
          ...List.generate(q.options.length, (i) {
            return _buildOption(q, i, answered, judged);
          }),
        if (answered) ...[
          const SizedBox(height: 6),
          _buildFeedback(q, judged ?? false),
        ],
      ],
    );
  }

  Widget _buildFillInput(ExamQuestion q, bool answered, bool? judged) {
    final editable = _isMock || !answered;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _fillCtrl,
          enabled: editable,
          maxLines: 1,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            hintText: '请输入答案',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
          ),
          onChanged: (v) {
            setState(() {
              _answers[q.id] = [v];
            });
          },
          onSubmitted: (_) {
            if (_isMock) {
              FocusScope.of(context).unfocus();
            } else if (!answered) {
              _judgeCurrent();
            }
          },
        ),
        if (!_isMock && !answered) ...[
          const SizedBox(height: 8),
          const Text(
            '输入后点击「确认答案」或按回车提交',
            style: TextStyle(fontSize: 12, color: AppColors.ink3),
          ),
        ],
      ],
    );
  }

  Widget _buildOption(ExamQuestion q, int i, bool answered, bool? judged) {
    final opt = q.options[i];
    final letter = String.fromCharCode(65 + i);
    final draft = _answers[q.id] ?? const <String>[];
    final selected = draft.contains(opt);
    final correctOpt = q.answers.contains(opt);

    Color bg;
    Color border;
    IconData? trailing;
    Color? trailingColor;

    if (answered && !_isMock) {
      if (correctOpt) {
        bg = AppColors.accentSoft;
        border = AppColors.accent;
        trailing = Icons.check_circle;
        trailingColor = AppColors.accent;
      } else if (selected) {
        bg = AppColors.dangerSoft;
        border = AppColors.danger;
        trailing = Icons.cancel;
        trailingColor = AppColors.danger;
      } else {
        bg = const Color(0xFFFAFBFD);
        border = AppColors.line;
      }
    } else if (selected) {
      bg = AppColors.accentSoft;
      border = AppColors.accent;
      trailing = Icons.check_circle_outline;
      trailingColor = AppColors.accent;
    } else {
      bg = Colors.white;
      border = AppColors.line;
    }

    final tappable = _isMock || !answered;

    return GestureDetector(
      onTap: tappable ? () => _selectOption(q, opt) : null,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border, width: 1.2),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color:
                    selected || (answered && correctOpt)
                        ? border.withValues(alpha: 0.15)
                        : AppColors.chip,
                shape: BoxShape.circle,
                border: Border.all(color: border.withValues(alpha: 0.6)),
              ),
              child: Text(
                letter,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color:
                      selected || (answered && correctOpt)
                          ? border
                          : AppColors.ink2,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  opt,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.45,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(trailing, size: 20, color: trailingColor),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFeedback(ExamQuestion q, bool correct) {
    final color = correct ? AppColors.accentDark : AppColors.danger;
    final correctAnswer = q.answers.join(' / ');
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: correct ? AppColors.accentSoft : AppColors.dangerSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                correct ? Icons.check_circle : Icons.cancel,
                size: 17,
                color: color,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  correct ? '回答正确' : '回答错误 · 正确答案：$correctAnswer',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: color,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
          if (q.explanation.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              q.explanation,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.55,
                color: AppColors.ink2,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBottomBar(ExamQuestion q, bool answered) {
    final isLast = _index == _questions.length - 1;
    final darkStyle = FilledButton.styleFrom(
      backgroundColor: AppColors.darkBtn,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
      minimumSize: const Size(0, 42),
    );
    final ghostStyle = TextButton.styleFrom(
      foregroundColor: AppColors.ink2,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      minimumSize: const Size(0, 42),
    );
    final accentStyle = FilledButton.styleFrom(
      backgroundColor: AppColors.accent,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
      minimumSize: const Size(0, 42),
    );

    final left = TextButton(
      style: ghostStyle,
      onPressed: _index > 0 ? () => _goTo(_index - 1) : null,
      child: const Text('上一题'),
    );

    final children = <Widget>[left, const Spacer()];
    if (_isMock) {
      children.add(
        FilledButton(
          style: darkStyle,
          onPressed: isLast ? _confirmSubmit : () => _goTo(_index + 1),
          child: Text(isLast ? '交卷' : '下一题'),
        ),
      );
    } else if (!answered && (q.type == 'multiple' || q.type == 'fill')) {
      final draft = _answers[q.id] ?? const <String>[];
      final ready = draft.isNotEmpty && draft.first.trim().isNotEmpty;
      children.add(
        TextButton(
          style: ghostStyle,
          onPressed: _goNext,
          child: const Text('下一题'),
        ),
      );
      children.add(const SizedBox(width: 4));
      children.add(
        FilledButton(
          style: accentStyle,
          onPressed: ready ? _judgeCurrent : null,
          child: const Text('确认答案'),
        ),
      );
    } else {
      children.add(
        FilledButton(
          style: darkStyle,
          onPressed: _goNext,
          child: Text(isLast ? '完成' : '下一题'),
        ),
      );
    }

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 8),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        padding: const EdgeInsets.fromLTRB(6, 6, 10, 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.line),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(children: children),
      ),
    );
  }

  void _goNext() {
    if (_index < _questions.length - 1) {
      _goTo(_index + 1);
    } else if (_isMock) {
      _confirmSubmit();
    } else {
      _finishPractice();
    }
  }

  void _selectOption(ExamQuestion q, String opt) {
    if (!_isMock && _judged.containsKey(q.id)) return;
    if (_isMock) {
      setState(() {
        if (q.type == 'multiple') {
          final cur = List<String>.from(_answers[q.id] ?? const []);
          if (cur.contains(opt)) {
            cur.remove(opt);
          } else {
            cur.add(opt);
          }
          _answers[q.id] = cur;
        } else {
          _answers[q.id] = [opt];
        }
      });
      return;
    }
    if (q.type == 'multiple') {
      setState(() {
        final cur = List<String>.from(_answers[q.id] ?? const []);
        if (cur.contains(opt)) {
          cur.remove(opt);
        } else {
          cur.add(opt);
        }
        _answers[q.id] = cur;
      });
      return;
    }
    setState(() => _answers[q.id] = [opt]);
    _judgeCurrent();
  }

  void _judgeCurrent() {
    if (_isMock) return;
    final q = _questions[_index];
    if (_judged.containsKey(q.id)) return;
    if (q.type == 'fill') {
      _answers[q.id] = [_fillCtrl.text.trim()];
    }
    final resp = _answers[q.id] ?? const <String>[];
    if (resp.isEmpty || (q.type == 'fill' && resp.first.trim().isEmpty)) {
      return;
    }
    final correct = isExamAnswerCorrect(q, resp);
    setState(() {
      _judged[q.id] = correct;
    });
    context.read<AppState>().recordExamAnswer(
      widget.bankId,
      q.id,
      correct,
      wrongMode: widget.mode == 'wrong',
    );
    if (correct && !_isMock) {
      _goNext();
    }
  }

  void _goTo(int i) {
    if (i < 0 || i >= _questions.length) return;
    setState(() {
      _index = i;
      final q = _questions[i];
      _fillCtrl.text =
          q.type == 'fill'
              ? ((_answers[q.id]?.isNotEmpty ?? false)
                  ? _answers[q.id]!.first
                  : '')
              : '';
    });
  }

  void _finishPractice() {
    final correct = _judged.values.where((v) => v).length;
    final answered = _judged.length;
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('练习完成'),
            content: Text(
              '本次共 ${_questions.length} 题，已答 $answered 题，答对 $correct 题。',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('继续查看'),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.pop(context);
                },
                child: const Text('返回考试首页'),
              ),
            ],
          ),
    );
  }

  int _unansweredCount() {
    var n = 0;
    for (final q in _questions) {
      final resp = _answers[q.id] ?? const <String>[];
      if (resp.isEmpty || resp.first.trim().isEmpty) n++;
    }
    return n;
  }

  void _confirmSubmit() {
    if (_submitted) return;
    final unanswered = _unansweredCount();
    if (unanswered > 0) {
      showDialog(
        context: context,
        builder:
            (ctx) => AlertDialog(
              title: const Text('确认交卷'),
              content: Text('还有 $unanswered 题未作答，未作答将按错误计分，确定交卷吗？'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('继续作答'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.darkBtn,
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _finalizeSubmit();
                  },
                  child: const Text('交卷'),
                ),
              ],
            ),
      );
      return;
    }
    _finalizeSubmit();
  }

  void _finalizeSubmit() {
    if (_submitted || !mounted) return;
    _submitted = true;
    _timer?.cancel();
    final results = <String, bool>{};
    for (final q in _questions) {
      final resp = _answers[q.id] ?? const <String>[];
      results[q.id] = isExamAnswerCorrect(q, resp);
    }
    final correct = results.values.where((v) => v).length;
    final score =
        _questions.isEmpty ? 0 : (correct / _questions.length * 100).round();
    final passPercent = _mockConfig.passPercent;
    final state = context.read<AppState>();
    state.recordExamResults(widget.bankId, results);
    final elapsed = _totalSeconds - _remainingSeconds;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder:
            (_) => ExamResultPage(
              questions: _questions,
              answers: Map<String, List<String>>.from(_answers),
              results: results,
              score: score,
              passPercent: passPercent,
              elapsedSeconds: elapsed,
            ),
      ),
    );
  }
}

class ExamResultPage extends StatelessWidget {
  final List<ExamQuestion> questions;
  final Map<String, List<String>> answers;
  final Map<String, bool> results;
  final int score;
  final int passPercent;
  final int elapsedSeconds;

  const ExamResultPage({
    super.key,
    required this.questions,
    required this.answers,
    required this.results,
    required this.score,
    required this.passPercent,
    required this.elapsedSeconds,
  });

  String _formatTime(int seconds) {
    final s = seconds < 0 ? 0 : seconds;
    final m = (s ~/ 60).toString().padLeft(2, '0');
    final r = (s % 60).toString().padLeft(2, '0');
    return '$m:$r';
  }

  String _userAnswer(ExamQuestion q) {
    final resp = answers[q.id] ?? const <String>[];
    if (resp.isEmpty || resp.first.trim().isEmpty) return '未作答';
    if (q.type == 'fill') return resp.first;
    return resp.join('、');
  }

  @override
  Widget build(BuildContext context) {
    final passed = score >= passPercent;
    final correctCount = results.values.where((v) => v).length;
    final wrongCount = questions.length - correctCount;
    var unanswered = 0;
    for (final q in questions) {
      final resp = answers[q.id] ?? const <String>[];
      if (resp.isEmpty || resp.first.trim().isEmpty) unanswered++;
    }
    final resultColor = passed ? AppColors.accent : AppColors.danger;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('考试结果'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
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
                Text(
                  passed ? '恭喜，考试通过！' : '很遗憾，未通过',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: resultColor,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  width: 112,
                  height: 112,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: resultColor.withValues(alpha: 0.08),
                    shape: BoxShape.circle,
                    border: Border.all(color: resultColor, width: 4),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$score',
                        style: TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w800,
                          color: resultColor,
                        ),
                      ),
                      Text(
                        '分',
                        style: TextStyle(fontSize: 12, color: resultColor),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '及格线 $passPercent 分 · 用时 ${_formatTime(elapsedSeconds)}',
                  style: const TextStyle(fontSize: 13, color: AppColors.ink2),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _stat('正确', '$correctCount', AppColors.accentDark),
                    _stat('错误', '$wrongCount', AppColors.danger),
                    _stat('未答', '$unanswered', AppColors.ink2),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.darkBtn,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('返回考试首页'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              '答题回顾',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ),
          for (var i = 0; i < questions.length; i++)
            _reviewTile(i + 1, questions[i]),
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
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppColors.ink2),
          ),
        ],
      ),
    );
  }

  Widget _reviewTile(int number, ExamQuestion q) {
    final correct = results[q.id] ?? false;
    final user = _userAnswer(q);
    final right = q.answers.join(' / ');
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.chip,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  q.typeLabel,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.ink2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '第$number题',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.ink2,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Icon(
                correct ? Icons.check_circle : Icons.cancel,
                size: 18,
                color: correct ? AppColors.accent : AppColors.danger,
              ),
              const SizedBox(width: 4),
              Text(
                correct ? '正确' : '错误',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: correct ? AppColors.accentDark : AppColors.danger,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            q.stem,
            style: const TextStyle(
              fontSize: 14,
              height: 1.55,
              fontWeight: FontWeight.w600,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '你的答案：$user',
            style: TextStyle(
              fontSize: 13,
              color: correct ? AppColors.accentDark : AppColors.danger,
            ),
          ),
          if (!correct) ...[
            const SizedBox(height: 3),
            Text(
              '正确答案：$right',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.accentDark,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (q.explanation.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              q.explanation,
              style: const TextStyle(
                fontSize: 12,
                height: 1.6,
                color: AppColors.ink2,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
