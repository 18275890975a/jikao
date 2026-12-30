import 'dart:convert';

/// A cloze (blanked) span inside an answer string, measured in UTF-16 code
/// units so it maps directly onto a Dart `String` index.
class ClozeRange {
  final int start;
  final int end;

  const ClozeRange(this.start, this.end);

  factory ClozeRange.fromJson(Map<String, dynamic> j) =>
      ClozeRange((j['start'] as num).toInt(), (j['end'] as num).toInt());

  Map<String, dynamic> toJson() => {'start': start, 'end': end};

  bool overlaps(ClozeRange other) => start < other.end && end > other.start;
}

class DeckGroup {
  final String id;
  final String name;
  final String? parentId;
  final int order;

  const DeckGroup({
    required this.id,
    required this.name,
    this.parentId,
    required this.order,
  });

  factory DeckGroup.fromJson(Map<String, dynamic> j) => DeckGroup(
    id: j['id'] as String,
    name: j['name'] as String,
    parentId: j['parentId'] as String?,
    order: (j['order'] as num?)?.toInt() ?? 0,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'parentId': parentId,
    'order': order,
  };
}

class FlashCard {
  final String id;
  String title;
  String question;
  String answer;
  String groupRef;
  List<ClozeRange> clozeRanges;
  int masteryLevel; // 0..5
  bool starred;
  bool wrong;
  String note;
  DateTime? dueDate;
  DateTime? lastReviewed;
  String maskStyle; // underline | box | paren
  int? accentColor; // ARGB int, null => theme green

  FlashCard({
    required this.id,
    required this.title,
    required this.question,
    required this.answer,
    required this.groupRef,
    required this.clozeRanges,
    this.masteryLevel = 0,
    this.starred = false,
    this.wrong = false,
    this.note = '',
    this.dueDate,
    this.lastReviewed,
    this.maskStyle = 'underline',
    this.accentColor,
  });

  factory FlashCard.fromJson(Map<String, dynamic> j) => FlashCard(
    id: j['id'] as String,
    title: j['title'] as String,
    question: j['question'] as String? ?? j['title'] as String,
    answer: j['answer'] as String,
    groupRef: j['groupRef'] as String? ?? '',
    clozeRanges:
        ((j['clozeRanges'] as List?) ?? const [])
            .map((e) => ClozeRange.fromJson(e as Map<String, dynamic>))
            .toList(),
    masteryLevel: (j['masteryLevel'] as num?)?.toInt() ?? 0,
    starred: j['starred'] as bool? ?? false,
    wrong: j['wrong'] as bool? ?? false,
    note: j['note'] as String? ?? '',
    dueDate: _parseDate(j['dueDate']),
    lastReviewed: _parseDate(j['lastReviewed']),
    maskStyle: j['maskStyle'] as String? ?? 'underline',
    accentColor: (j['accentColor'] as num?)?.toInt(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'question': question,
    'answer': answer,
    'groupRef': groupRef,
    'clozeRanges': clozeRanges.map((e) => e.toJson()).toList(),
    'masteryLevel': masteryLevel,
    'starred': starred,
    'wrong': wrong,
    'note': note,
    'dueDate': _dateToStr(dueDate),
    'lastReviewed': _dateToStr(lastReviewed),
    'maskStyle': maskStyle,
    'accentColor': accentColor,
  };

  int get masteryPercent => (masteryLevel * 20).clamp(0, 100);

  FlashCard copy() => FlashCard.fromJson(jsonDecode(jsonEncode(toJson())));
}

class Deck {
  final String id;
  String name;
  String icon;
  String description;
  int newLimit;
  List<DeckGroup> groups;
  List<FlashCard> cards;

  Deck({
    required this.id,
    required this.name,
    required this.icon,
    required this.description,
    this.newLimit = 20,
    required this.groups,
    required this.cards,
  });

  factory Deck.fromJson(Map<String, dynamic> j) => Deck(
    id: j['id'] as String,
    name: j['name'] as String,
    icon: j['icon'] as String? ?? '📦',
    description: j['description'] as String? ?? '',
    newLimit: (j['newLimit'] as num?)?.toInt() ?? 20,
    groups:
        ((j['groups'] as List?) ?? const [])
            .map((e) => DeckGroup.fromJson(e as Map<String, dynamic>))
            .toList(),
    cards:
        ((j['cards'] as List?) ?? const [])
            .map((e) => FlashCard.fromJson(e as Map<String, dynamic>))
            .toList(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'icon': icon,
    'description': description,
    'newLimit': newLimit,
    'groups': groups.map((e) => e.toJson()).toList(),
    'cards': cards.map((e) => e.toJson()).toList(),
  };

  FlashCard? cardById(String id) {
    for (final c in cards) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<FlashCard> get newCards =>
      cards.where((c) => c.masteryLevel == 0).toList();

  List<FlashCard> dueCards(DateTime today) {
    final t = dateOnly(today);
    return cards
        .where(
          (c) =>
              c.masteryLevel > 0 &&
              c.dueDate != null &&
              !dateOnly(c.dueDate!).isAfter(t),
        )
        .toList();
  }

  int get newTodoCount {
    final n = newCards.length;
    return n < newLimit ? n : newLimit;
  }

  int pendingCount(DateTime today) => dueCards(today).length + newTodoCount;

  int get masteryPercent {
    if (cards.isEmpty) return 0;
    final total = cards.fold<int>(0, (s, c) => s + c.masteryLevel);
    return ((total / (cards.length * 5)) * 100).round();
  }

  int countWhere(bool Function(FlashCard) test) => cards.where(test).length;
}

/// Helpers ---------------------------------------------------------------

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

String dateToStr(DateTime d) {
  final y = d.year.toString().padLeft(4, '0');
  final m = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  return '$y-$m-$day';
}

DateTime today() => dateOnly(DateTime.now());

DateTime addDays(DateTime d, int days) => dateOnly(d.add(Duration(days: days)));

DateTime? _parseDate(dynamic v) {
  if (v == null) return null;
  final s = v as String;
  return DateTime.tryParse(s);
}

String? _dateToStr(DateTime? d) => d == null ? null : dateToStr(d);
