import 'dart:math';

import 'exam_models.dart';
import 'models.dart';

/// Turns the cards of a [Deck] into exam questions of four types:
/// single choice, multiple choice, true/false and fill-in-the-blank.
///
/// The questions are derived from the deck itself (no independent question
/// bank), with deterministic ids so practice progress stays stable.
class ExamQuestionGenerator {
  static const _placeholderPrefix = '（本条在本公开资料中为表格';

  static const _transformPairs = <(String, String)>[
    ('必须', '可以'),
    ('禁止', '允许'),
    ('严禁', '可以'),
    ('不得', '可以'),
    ('不应', '可以'),
    ('不准', '可以'),
    ('应当', '可以'),
    ('不少于', '不超过'),
    ('不超过', '不少于'),
    ('不小于', '不大于'),
    ('不大于', '不小于'),
    ('以上', '以下'),
    ('以下', '以上'),
    ('至少', '至多'),
    ('至多', '至少'),
    ('高于', '低于'),
    ('低于', '高于'),
  ];

  static List<ExamQuestion> fromDeck(Deck deck) {
    final cards =
        deck.cards
            .where(
              (c) =>
                  c.answer.trim().isNotEmpty &&
                  !c.answer.startsWith(_placeholderPrefix),
            )
            .toList();
    if (cards.isEmpty) return [];

    final groupNames = <String, DeckGroup>{
      for (final g in deck.groups) g.id: g,
    };

    String categoryOf(FlashCard card) {
      final g = groupNames[card.groupRef];
      if (g == null) return deck.name;
      if (g.parentId != null && groupNames[g.parentId!] != null) {
        return '${deck.name} · ${groupNames[g.parentId!]!.name}';
      }
      return '${deck.name} · ${g.name}';
    }

    final pool = <String>[];
    final poolSet = <String>{};
    for (final c in cards) {
      for (final s in _segments(c)) {
        final text = s.text;
        if (text.length >= 2 &&
            text.length <= 24 &&
            _plausible(text) &&
            poolSet.add(text)) {
          pool.add(text);
        }
      }
    }

    const preference = ['single', 'multiple', 'fill', 'judge'];
    final result = <ExamQuestion>[];
    for (final c in cards) {
      final h = _hash(c.id);
      final category = categoryOf(c);
      final explanation = '原文：${c.answer}（${deck.name} ${c.title}）';
      final preferred = preference[h % preference.length];
      final order = <String>[
        preferred,
        ...preference.where((t) => t != preferred),
      ];
      final id = '${c.id}-ex';
      for (final type in order) {
        final q = _build(c, type, pool, explanation, category, h, id);
        if (q != null) {
          result.add(q);
          break;
        }
      }
    }
    return result;
  }

  static List<_Seg> _segments(FlashCard c) {
    final list = <_Seg>[];
    for (final r in c.clozeRanges) {
      if (r.start < 0 || r.end <= r.start || r.end > c.answer.length) continue;
      final text = c.answer.substring(r.start, r.end).trim();
      if (text.isNotEmpty) list.add(_Seg(r, text));
    }
    return list;
  }

  static bool _plausible(String s) => !RegExp(r'\d{6,}').hasMatch(s);

  static bool _hasDigit(String s) => RegExp(r'\d').hasMatch(s);

  static int _hash(String s) {
    var h = 0;
    for (final c in s.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return h;
  }

  static String _blankOut(
    FlashCard c,
    List<ClozeRange> ranges,
    String placeholder,
  ) {
    final sorted = [...ranges]..sort((a, b) => b.start.compareTo(a.start));
    var text = c.answer;
    for (final r in sorted) {
      text = text.substring(0, r.start) + placeholder + text.substring(r.end);
    }
    return text;
  }

  static bool _appearsElsewhere(
    FlashCard c,
    List<ClozeRange> ranges,
    String text,
  ) {
    final sorted = [...ranges]..sort((a, b) => b.start.compareTo(a.start));
    var remaining = c.answer;
    for (final r in sorted) {
      remaining = remaining.substring(0, r.start) + remaining.substring(r.end);
    }
    return remaining.contains(text);
  }

  static String? _unitOf(String s) {
    final m = RegExp(r'^[\d.]+\s*(.*)$').firstMatch(s.trim());
    return m?.group(1)?.trim();
  }

  static List<String>? _pickDistractors(
    List<String> correct,
    int k,
    List<String> pool, {
    String? refText,
    String? avoidIn,
  }) {
    final correctSet = correct.toSet();
    final cand = <String>[];
    final seen = <String>{};
    for (final s in pool) {
      if (correctSet.contains(s) || !seen.add(s)) continue;
      if (s.length < 2 || s.length > 24 || !_plausible(s)) continue;
      if (avoidIn != null && avoidIn.contains(s)) continue;
      cand.add(s);
    }
    if (cand.length < k) return null;

    if (refText != null) {
      final refNum = _hasDigit(refText);
      final refLen = refText.length;
      final refUnit = _unitOf(refText);
      int score(String s) {
        var sc = 0;
        if (refUnit != null && refUnit.isNotEmpty) {
          if (_unitOf(s) == refUnit) {
            sc -= 100;
          } else if (_hasDigit(s)) {
            sc -= 10;
          }
        }
        if (_hasDigit(s) == refNum) sc -= 3;
        sc += (s.length - refLen).abs();
        return sc;
      }

      cand.sort((a, b) {
        final c = score(a).compareTo(score(b));
        return c != 0 ? c : a.compareTo(b);
      });
    } else {
      cand.sort();
    }
    return cand.take(k).toList();
  }

  static _Seg _pickBestCloze(List<_Seg> list, int h) {
    final sorted = [...list]..sort((a, b) {
      final sa = a.text.contains(' ') ? 1 : 0;
      final sb = b.text.contains(' ') ? 1 : 0;
      if (sa != sb) return sa.compareTo(sb);
      return a.text.length.compareTo(b.text.length);
    });
    final top = sorted.take(3).toList();
    return top[h % top.length];
  }

  static String _firstSentence(String answer) {
    final a = answer.trim();
    final idx = a.indexOf('。');
    if (idx >= 0 && idx <= 80) return a.substring(0, idx + 1);
    return a;
  }

  static String? _transformFalse(String s, int seed) {
    final present = _transformPairs.where((p) => s.contains(p.$1)).toList();
    if (present.isNotEmpty) {
      final p = present[seed % present.length];
      final replaced = s.replaceFirst(p.$1, p.$2);
      if (replaced != s) return replaced;
    }
    final matches = RegExp(r'\d+(?:\.\d+)?').allMatches(s).toList();
    if (matches.isEmpty) return null;
    final m = matches[seed % matches.length];
    final raw = m.group(0)!;
    String next;
    if (raw.contains('.')) {
      final v = double.parse(raw) + 1.0;
      next = v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
      if (next.isEmpty) next = v.toString();
    } else {
      next = (int.parse(raw) + 1).toString();
    }
    if (next == raw) return null;
    return s.replaceRange(m.start, m.end, next);
  }

  static ExamQuestion? _build(
    FlashCard c,
    String type,
    List<String> pool,
    String explanation,
    String category,
    int h,
    String id,
  ) {
    final valid = _segments(c);
    switch (type) {
      case 'single':
        var candidates =
            valid
                .where(
                  (s) =>
                      s.text.length >= 2 &&
                      s.text.length <= 20 &&
                      _plausible(s.text) &&
                      !_appearsElsewhere(c, [s.range], s.text),
                )
                .toList();
        if (candidates.isEmpty) return null;
        final noSpace = candidates.where((s) => !s.text.contains(' ')).toList();
        if (noSpace.isNotEmpty) candidates = noSpace;
        final best = _pickBestCloze(candidates, h);
        final correct = best.text;
        final stem = _blankOut(c, [best.range], '（　　）');
        final wrong = _pickDistractors(
          [correct],
          3,
          pool,
          refText: correct,
          avoidIn: stem,
        );
        if (wrong == null) return null;
        final options = [correct, ...wrong]..shuffle(Random(h));
        return ExamQuestion(
          id: id,
          type: 'single',
          stem: stem,
          options: options,
          answers: [correct],
          explanation: explanation,
          category: category,
        );

      case 'multiple':
        final chosen = <_Seg>[];
        final seen = <String>{};
        for (final s in valid) {
          if (s.text.length >= 2 &&
              s.text.length <= 20 &&
              _plausible(s.text) &&
              !seen.contains(s.text) &&
              !_appearsElsewhere(c, [s.range], s.text)) {
            seen.add(s.text);
            chosen.add(s);
          }
          if (chosen.length >= 3) break;
        }
        if (chosen.length < 2) return null;
        final correct = chosen.map((e) => e.text).toList();
        final stem =
            '下列哪些属于条文空缺处的内容？（多选）\n${_blankOut(c, chosen.map((e) => e.range).toList(), '（　）')}';
        final wrong = _pickDistractors(
          correct,
          2,
          pool,
          refText: correct.first,
          avoidIn: stem,
        );
        if (wrong == null) return null;
        final options = [...correct, ...wrong]..shuffle(Random(h));
        return ExamQuestion(
          id: id,
          type: 'multiple',
          stem: stem,
          options: options,
          answers: correct,
          explanation: explanation,
          category: category,
        );

      case 'fill':
        final candidates =
            valid
                .where(
                  (s) =>
                      s.text.isNotEmpty &&
                      s.text.length <= 10 &&
                      _plausible(s.text) &&
                      !_appearsElsewhere(c, [s.range], s.text),
                )
                .toList();
        final noSpace = candidates.where((s) => !s.text.contains(' ')).toList();
        final list = noSpace.isNotEmpty ? noSpace : candidates;
        if (list.isEmpty) return null;
        final best = _pickBestCloze(list, h);
        return ExamQuestion(
          id: id,
          type: 'fill',
          stem: _blankOut(c, [best.range], '（　　　　）'),
          options: const [],
          answers: [best.text],
          explanation: explanation,
          category: category,
        );

      case 'judge':
        final stmt = _firstSentence(c.answer);
        if (stmt.length < 2) return null;
        if (h % 2 == 0) {
          final f = _transformFalse(stmt, h);
          if (f != null && f != stmt) {
            return ExamQuestion(
              id: id,
              type: 'judge',
              stem: f,
              options: const ['正确', '错误'],
              answers: const ['错误'],
              explanation: explanation,
              category: category,
            );
          }
        }
        return ExamQuestion(
          id: id,
          type: 'judge',
          stem: stmt,
          options: const ['正确', '错误'],
          answers: const ['正确'],
          explanation: explanation,
          category: category,
        );
    }
    return null;
  }
}

class _Seg {
  final ClozeRange range;
  final String text;
  const _Seg(this.range, this.text);
}
