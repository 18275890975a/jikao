import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:an_gui_cardbox/exam_generator.dart';
import 'package:an_gui_cardbox/exam_models.dart';
import 'package:an_gui_cardbox/models.dart';

ExamQuestion _q(String type, List<String> answers) => ExamQuestion(
  id: 'q1',
  type: type,
  stem: 'stem',
  options: type == 'fill' ? const [] : const ['A', 'B', 'C', 'D'],
  answers: answers,
  explanation: 'explanation',
  category: 'cat',
);

void main() {
  test('single / judge / multiple answer checking', () {
    final single = _q('single', ['B']);
    expect(isExamAnswerCorrect(single, ['B']), isTrue);
    expect(isExamAnswerCorrect(single, ['A']), isFalse);
    expect(isExamAnswerCorrect(single, ['B', 'C']), isFalse);

    final multiple = _q('multiple', ['A', 'C']);
    expect(isExamAnswerCorrect(multiple, ['C', 'A']), isTrue);
    expect(isExamAnswerCorrect(multiple, ['A']), isFalse);
    expect(isExamAnswerCorrect(multiple, ['A', 'C', 'D']), isFalse);

    final judge = _q('judge', ['正确']);
    expect(isExamAnswerCorrect(judge, ['正确']), isTrue);
    expect(isExamAnswerCorrect(judge, ['错误']), isFalse);
  });

  test('fill answer is normalised for case, full-width and spacing', () {
    final fill = _q('fill', ['25kV']);
    expect(isExamAnswerCorrect(fill, ['25kV']), isTrue);
    expect(isExamAnswerCorrect(fill, [' 25KV ']), isTrue);
    expect(isExamAnswerCorrect(fill, ['２５ｋＶ']), isTrue);
    expect(isExamAnswerCorrect(fill, ['26kV']), isFalse);
    expect(isExamAnswerCorrect(fill, ['']), isFalse);
  });

  test('exam bank round-trips progress and counts the union badge', () {
    final bank = ExamBank.fromJson({
      'id': 'b1',
      'title': '题库',
      'date': '2026-12-12',
      'questions': [
        {
          'id': 'q1',
          'type': 'single',
          'stem': 's',
          'options': ['A', 'B'],
          'answers': ['A'],
          'explanation': 'e',
          'category': 'c',
        },
      ],
      'wrongIds': ['q1'],
      'doneIds': ['q1'],
      'favoriteIds': ['q1'],
    });
    expect(bank.total, 1);
    expect(bank.badgeCount, 1);
    expect(bank.wrongCount, 1);
    expect(bank.doneIds.contains('q1'), isTrue);

    final restored = ExamBank.fromJson(bank.toJson());
    expect(restored.favoriteIds, {'q1'});
    expect(restored.questions.first.answers, ['A']);
  });

  test('generator derives four question types from the 安规 deck cards', () {
    final raw =
        jsonDecode(File('assets/data/seed_data.json').readAsStringSync())
            as Map<String, dynamic>;
    final decks =
        (raw['decks'] as List)
            .map((e) => Deck.fromJson(e as Map<String, dynamic>))
            .toList();
    final deck = decks.firstWhere((d) => d.id == 'angui');
    final questions = ExamQuestionGenerator.fromDeck(deck);

    expect(questions.length, 116);
    final types = questions.map((q) => q.type).toSet();
    expect(types, containsAll(['single', 'multiple', 'fill', 'judge']));
    expect(questions.map((q) => q.id).toSet().length, questions.length);

    for (final q in questions) {
      expect(q.stem.isNotEmpty, isTrue);
      expect(q.answers.isNotEmpty, isTrue);
      if (q.type == 'single') {
        expect(q.options.length, 4);
        expect(q.options.toSet().length, 4);
        expect(q.options, contains(q.answers.first));
      } else if (q.type == 'multiple') {
        expect(q.answers.length, greaterThanOrEqualTo(2));
        expect(q.options.toSet().length, q.options.length);
        for (final a in q.answers) {
          expect(q.options, contains(a));
        }
      } else if (q.type == 'judge') {
        expect(q.options, ['正确', '错误']);
        expect(['正确', '错误'], contains(q.answers.first));
      } else if (q.type == 'fill') {
        expect(q.options, isEmpty);
        expect(q.answers.first.isNotEmpty, isTrue);
      }
    }
  });
}
