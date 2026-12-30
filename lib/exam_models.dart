/// Exam models: questions are derived from the existing card boxes, while
/// exam progress is stored separately from card study progress.
class ExamQuestion {
  final String id;

  /// One of: `single`, `multiple`, `judge`, `fill`.
  final String type;
  final String stem;
  final List<String> options;
  final List<String> answers;
  final String explanation;
  final String category;

  const ExamQuestion({
    required this.id,
    required this.type,
    required this.stem,
    required this.options,
    required this.answers,
    required this.explanation,
    required this.category,
  });

  factory ExamQuestion.fromJson(Map<String, dynamic> j) => ExamQuestion(
    id: j['id'] as String,
    type: j['type'] as String,
    stem: j['stem'] as String,
    options:
        ((j['options'] as List?) ?? const []).map((e) => e.toString()).toList(),
    answers:
        ((j['answers'] as List?) ?? const []).map((e) => e.toString()).toList(),
    explanation: j['explanation'] as String? ?? '',
    category: j['category'] as String? ?? '',
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type,
    'stem': stem,
    'options': options,
    'answers': answers,
    'explanation': explanation,
    'category': category,
  };

  String get typeLabel {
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
}

class ExamBank {
  final String id;
  final String title;
  final String date;
  final List<ExamQuestion> questions;
  Set<String> wrongIds;
  Set<String> doneIds;
  Set<String> favoriteIds;

  ExamBank({
    required this.id,
    required this.title,
    required this.date,
    required this.questions,
    Set<String>? wrongIds,
    Set<String>? doneIds,
    Set<String>? favoriteIds,
  }) : wrongIds = wrongIds ?? <String>{},
       doneIds = doneIds ?? <String>{},
       favoriteIds = favoriteIds ?? <String>{};

  factory ExamBank.fromJson(Map<String, dynamic> j) {
    Set<String> setOf(dynamic v) {
      if (v is List) return v.map((e) => e.toString()).toSet();
      return <String>{};
    }

    return ExamBank(
      id: j['id'] as String,
      title: j['title'] as String? ?? '题库',
      date: j['date'] as String? ?? '',
      questions:
          ((j['questions'] as List?) ?? const [])
              .map((e) => ExamQuestion.fromJson(e as Map<String, dynamic>))
              .toList(),
      wrongIds: setOf(j['wrongIds']),
      doneIds: setOf(j['doneIds']),
      favoriteIds: setOf(j['favoriteIds']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'date': date,
    'questions': questions.map((e) => e.toJson()).toList(),
    'wrongIds': wrongIds.toList(),
    'doneIds': doneIds.toList(),
    'favoriteIds': favoriteIds.toList(),
  };

  int get total => questions.length;
  int get wrongCount => wrongIds.length;
  int get favoriteCount => favoriteIds.length;
  int get badgeCount => <String>{...wrongIds, ...favoriteIds}.length;

  ExamQuestion? questionById(String id) {
    for (final q in questions) {
      if (q.id == id) return q;
    }
    return null;
  }

  int countType(String type) => questions.where((q) => q.type == type).length;
}

class MockConfig {
  final int questionCount;
  final int minutes;
  final int passPercent;

  const MockConfig({
    this.questionCount = 20,
    this.minutes = 15,
    this.passPercent = 60,
  });
}

/// Normalises a fill-in answer: trims, lower-cases, converts full-width
/// characters and strips whitespace/punctuation.
String normalizeAnswerText(String input) {
  final buffer = StringBuffer();
  for (final rune in input.trim().toLowerCase().runes) {
    if (rune == 0x3000) {
      buffer.write(' ');
    } else if (rune >= 0xFF01 && rune <= 0xFF5E) {
      buffer.writeCharCode(rune - 0xFEE0);
    } else {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString().replaceAll(
    RegExp(r'''[\s，。、；：,.!?！？；：（）()【】\[\]“”"'‘’《》<>—\-_/\\]'''),
    '',
  );
}

/// Whether [response] is a fully correct answer for [question].
/// For single/judge it must contain the one correct option; for multiple it
/// must contain exactly the set of correct options; for fill it must match
/// one of the accepted answers after normalisation.
bool isExamAnswerCorrect(ExamQuestion question, List<String> response) {
  if (question.type == 'fill') {
    if (response.isEmpty) return false;
    final given = normalizeAnswerText(response.first);
    if (given.isEmpty) return false;
    return question.answers.any((a) => normalizeAnswerText(a) == given);
  }
  final correct = question.answers.toSet();
  final chosen = response.toSet();
  return correct.length == chosen.length && correct.containsAll(chosen);
}

/// Persisted exam progress for one deck-derived question bank.
class ExamProgress {
  final Set<String> wrongIds;
  final Set<String> doneIds;
  final Set<String> favoriteIds;

  ExamProgress({
    Set<String>? wrongIds,
    Set<String>? doneIds,
    Set<String>? favoriteIds,
  }) : wrongIds = wrongIds ?? <String>{},
       doneIds = doneIds ?? <String>{},
       favoriteIds = favoriteIds ?? <String>{};

  factory ExamProgress.fromJson(Map<String, dynamic> j) {
    Set<String> setOf(dynamic v) {
      if (v is List) return v.map((e) => e.toString()).toSet();
      return <String>{};
    }

    return ExamProgress(
      wrongIds: setOf(j['wrongIds']),
      doneIds: setOf(j['doneIds']),
      favoriteIds: setOf(j['favoriteIds']),
    );
  }

  Map<String, dynamic> toJson() => {
    'wrongIds': wrongIds.toList(),
    'doneIds': doneIds.toList(),
    'favoriteIds': favoriteIds.toList(),
  };
}
