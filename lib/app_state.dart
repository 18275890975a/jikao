import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import 'exam_generator.dart';
import 'exam_models.dart';
import 'models.dart';

class AppState extends ChangeNotifier {
  static const _prefKey = 'an_gui_cardbox_state_v1';
  static const _srsIntervals = [1, 3, 7, 15, 30];

  List<Deck> decks = [];
  Map<String, ExamProgress> examProgress = {};
  final Map<String, List<ExamQuestion>> _examQuestionCache = {};
  int sessionSize = 4;
  String anchorDate = dateToStr(today());
  String? activeDeckId;
  bool loaded = false;

  Deck? deckById(String id) {
    for (final d in decks) {
      if (d.id == id) return d;
    }
    return null;
  }

  /// Question banks are derived from the existing card boxes; they are not
  /// stored as an independent question bank.
  List<ExamBank> get examBanks {
    final list = <ExamBank>[];
    for (final d in decks) {
      final b = examBankForDeck(d.id);
      if (b != null) list.add(b);
    }
    return list;
  }

  ExamBank? examBankById(String id) => examBankForDeck(id);

  ExamBank? examBankForDeck(String deckId) {
    final deck = deckById(deckId);
    if (deck == null) return null;
    final progress = examProgress.putIfAbsent(deckId, () => ExamProgress());
    final questions = _examQuestionCache.putIfAbsent(
      deckId,
      () => ExamQuestionGenerator.fromDeck(deck),
    );
    return ExamBank(
      id: deck.id,
      title: deck.name,
      date: dateToStr(today()),
      questions: questions,
      wrongIds: progress.wrongIds,
      doneIds: progress.doneIds,
      favoriteIds: progress.favoriteIds,
    );
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefKey);
    if (raw != null) {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        decks =
            (j['decks'] as List)
                .map((e) => Deck.fromJson(e as Map<String, dynamic>))
                .toList();
        sessionSize = (j['sessionSize'] as num?)?.toInt() ?? 4;
        anchorDate = j['anchorDate'] as String? ?? dateToStr(today());
        activeDeckId = j['activeDeckId'] as String?;
        examProgress = {};
        final rawExam = j['examProgress'];
        if (rawExam is Map) {
          rawExam.forEach((key, value) {
            if (value is Map<String, dynamic>) {
              examProgress[key.toString()] = ExamProgress.fromJson(value);
            } else if (value is Map) {
              examProgress[key.toString()] = ExamProgress.fromJson(
                Map<String, dynamic>.from(value),
              );
            }
          });
        }
        _examQuestionCache.clear();
        loaded = true;
        notifyListeners();
        return;
      } catch (_) {
        // fall through to seed
      }
    }
    await _loadSeed(prefs);
    loaded = true;
    notifyListeners();
  }

  Future<void> _loadSeed(SharedPreferences prefs) async {
    final raw = await rootBundle.loadString('assets/data/seed_data.json');
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final anchor = today();
    anchorDate = dateToStr(anchor);
    final seedDecks = <Deck>[];
    for (final dj in (j['decks'] as List)) {
      final d = dj as Map<String, dynamic>;
      final cards = <FlashCard>[];
      for (final cj in (d['cards'] as List)) {
        final cm = cj as Map<String, dynamic>;
        final card = FlashCard.fromJson(cm);
        final dueInDays = (cm['dueInDays'] as num?)?.toInt();
        if (dueInDays != null) {
          card.dueDate = addDays(anchor, dueInDays);
        }
        cards.add(card);
      }
      final deck = Deck(
        id: d['id'] as String,
        name: d['name'] as String,
        icon: d['icon'] as String? ?? '📦',
        description: d['description'] as String? ?? '',
        newLimit: (d['newLimit'] as num?)?.toInt() ?? 20,
        groups:
            ((d['groups'] as List?) ?? const [])
                .map((e) => DeckGroup.fromJson(e as Map<String, dynamic>))
                .toList(),
        cards: cards,
      );
      seedDecks.add(deck);
    }
    decks = seedDecks;
    examProgress = {};
    _examQuestionCache.clear();
    await _save(prefs);
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await _save(prefs);
  }

  Future<void> _save(SharedPreferences prefs) async {
    final j = {
      'decks': decks.map((e) => e.toJson()).toList(),
      'examProgress': examProgress.map(
        (key, value) => MapEntry(key, value.toJson()),
      ),
      'sessionSize': sessionSize,
      'anchorDate': anchorDate,
      'activeDeckId': activeDeckId,
    };
    await prefs.setString(_prefKey, jsonEncode(j));
  }

  // -- deck CRUD --------------------------------------------------------
  Deck addDeck(String name, String icon, String description) {
    final id = 'deck-${DateTime.now().millisecondsSinceEpoch}';
    final deck = Deck(
      id: id,
      name: name,
      icon: icon,
      description: description,
      newLimit: 20,
      groups: const [],
      cards: [],
    );
    decks.insert(0, deck);
    _examQuestionCache.remove(id);
    notifyListeners();
    save();
    return deck;
  }

  void renameDeck(String deckId, String name, String icon, String description) {
    final d = deckById(deckId);
    if (d == null) return;
    d.name = name;
    d.icon = icon;
    d.description = description;
    _examQuestionCache.remove(deckId);
    notifyListeners();
    save();
  }

  void deleteDeck(String deckId) {
    decks.removeWhere((d) => d.id == deckId);
    if (activeDeckId == deckId) activeDeckId = null;
    _examQuestionCache.remove(deckId);
    examProgress.remove(deckId);
    notifyListeners();
    save();
  }

  void resetDeckProgress(String deckId) {
    final d = deckById(deckId);
    if (d == null) return;
    for (final c in d.cards) {
      c.masteryLevel = 0;
      c.dueDate = null;
      c.lastReviewed = null;
      c.wrong = false;
      c.starred = false;
      c.note = '';
    }
    notifyListeners();
    save();
  }

  // -- card CRUD --------------------------------------------------------
  FlashCard addCard(String deckId, FlashCard card) {
    final d = deckById(deckId);
    if (d == null) return card;
    d.cards.add(card);
    _examQuestionCache.remove(deckId);
    notifyListeners();
    save();
    return card;
  }

  void addCards(String deckId, List<FlashCard> cards) {
    final d = deckById(deckId);
    if (d == null || cards.isEmpty) return;
    d.cards.addAll(cards);
    _examQuestionCache.remove(deckId);
    notifyListeners();
    save();
  }

  void updateCard(String deckId, FlashCard updated) {
    final d = deckById(deckId);
    if (d == null) return;
    final i = d.cards.indexWhere((c) => c.id == updated.id);
    if (i >= 0) {
      d.cards[i] = updated;
    } else {
      d.cards.add(updated);
    }
    _examQuestionCache.remove(deckId);
    notifyListeners();
    save();
  }

  void deleteCard(String deckId, String cardId) {
    final d = deckById(deckId);
    if (d == null) return;
    d.cards.removeWhere((c) => c.id == cardId);
    _examQuestionCache.remove(deckId);
    notifyListeners();
    save();
  }

  // -- study actions ----------------------------------------------------
  void toggleStar(String deckId, String cardId) {
    final c = deckById(deckId)?.cardById(cardId);
    if (c == null) return;
    c.starred = !c.starred;
    notifyListeners();
    save();
  }

  void toggleWrong(String deckId, String cardId) {
    final c = deckById(deckId)?.cardById(cardId);
    if (c == null) return;
    c.wrong = !c.wrong;
    notifyListeners();
    save();
  }

  void setNote(String deckId, String cardId, String note) {
    final c = deckById(deckId)?.cardById(cardId);
    if (c == null) return;
    c.note = note;
    notifyListeners();
    save();
  }

  /// rating: 0 = 忘记, 1 = 模糊, 2 = 记住
  void applyRating(String deckId, String cardId, int rating) {
    final c = deckById(deckId)?.cardById(cardId);
    if (c == null) return;
    final t = today();
    int interval;
    if (rating == 0) {
      c.masteryLevel = 0;
      c.wrong = true;
      interval = 1;
    } else if (rating == 1) {
      if (c.masteryLevel == 0) c.masteryLevel = 1;
      c.wrong = false;
      interval = 1;
    } else {
      c.masteryLevel = (c.masteryLevel + 1).clamp(0, 5);
      if (c.masteryLevel == 0) c.masteryLevel = 1;
      c.wrong = false;
      interval = _srsIntervals[(c.masteryLevel - 1).clamp(0, 4)];
    }
    c.dueDate = addDays(t, interval);
    c.lastReviewed = t;
    notifyListeners();
    save();
  }

  void setSessionSize(int n) {
    sessionSize = n;
    notifyListeners();
    save();
  }

  Future<bool> resetToSeed() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefKey);
    await _loadSeed(prefs);
    loaded = true;
    notifyListeners();
    return true;
  }

  // -- exam actions -----------------------------------------------------
  void recordExamAnswer(
    String bankId,
    String questionId,
    bool correct, {
    bool wrongMode = false,
  }) {
    if (deckById(bankId) == null) return;
    final progress = examProgress.putIfAbsent(bankId, () => ExamProgress());
    progress.doneIds.add(questionId);
    if (correct) {
      if (wrongMode) progress.wrongIds.remove(questionId);
    } else {
      progress.wrongIds.add(questionId);
    }
    notifyListeners();
    save();
  }

  /// Records the result of a mock exam in one batch.
  void recordExamResults(String bankId, Map<String, bool> results) {
    if (deckById(bankId) == null) return;
    final progress = examProgress.putIfAbsent(bankId, () => ExamProgress());
    results.forEach((qid, correct) {
      progress.doneIds.add(qid);
      if (!correct) progress.wrongIds.add(qid);
    });
    notifyListeners();
    save();
  }

  void toggleExamFavorite(String bankId, String questionId) {
    if (deckById(bankId) == null) return;
    final progress = examProgress.putIfAbsent(bankId, () => ExamProgress());
    if (!progress.favoriteIds.add(questionId)) {
      progress.favoriteIds.remove(questionId);
    }
    notifyListeners();
    save();
  }

  void removeExamWrong(String bankId, String questionId) {
    if (deckById(bankId) == null) return;
    final progress = examProgress.putIfAbsent(bankId, () => ExamProgress());
    if (progress.wrongIds.remove(questionId)) {
      notifyListeners();
      save();
    }
  }

  void clearExamWrong(String bankId) {
    if (deckById(bankId) == null) return;
    final progress = examProgress.putIfAbsent(bankId, () => ExamProgress());
    progress.wrongIds.clear();
    notifyListeners();
    save();
  }

  /// Clears practice progress (done questions) and optionally the wrong book.
  void resetExamProgress(String bankId, {bool clearWrong = false}) {
    if (deckById(bankId) == null) return;
    final progress = examProgress.putIfAbsent(bankId, () => ExamProgress());
    progress.doneIds.clear();
    if (clearWrong) progress.wrongIds.clear();
    notifyListeners();
    save();
  }

  /// Builds the study queue for a deck: due cards first, then new cards,
  /// capped by the session size (or all when [all] is true).
  List<FlashCard> buildQueue(Deck deck, {bool all = false}) {
    final t = today();
    final due = deck.dueCards(t);
    final fresh = deck.newCards;
    final result = <FlashCard>[];
    result.addAll(due);
    for (final c in fresh) {
      if (result.contains(c)) continue;
      result.add(c);
    }
    if (all) return result;
    final limit = result.length < sessionSize ? result.length : sessionSize;
    return result.take(limit).toList();
  }
}
