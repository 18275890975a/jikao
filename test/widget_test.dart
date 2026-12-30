import 'package:flutter_test/flutter_test.dart';
import 'package:an_gui_cardbox/models.dart';

void main() {
  test('card mastery percent maps level to 20% steps', () {
    final c = FlashCard(
      id: 'x',
      title: 't',
      question: 'q',
      answer: 'a',
      groupRef: 'g',
      clozeRanges: const [],
      masteryLevel: 3,
    );
    expect(c.masteryPercent, 60);
  });

  test('deck mastery is average level over five', () {
    final cards = [
      FlashCard(
        id: 'a',
        title: 'a',
        question: 'a',
        answer: 'a',
        groupRef: 'g',
        clozeRanges: const [],
        masteryLevel: 3,
      ),
      FlashCard(
        id: 'b',
        title: 'b',
        question: 'b',
        answer: 'b',
        groupRef: 'g',
        clozeRanges: const [],
        masteryLevel: 1,
      ),
    ];
    final deck = Deck(
      id: 'd',
      name: 'd',
      icon: '📦',
      description: '',
      groups: const [],
      cards: cards,
    );
    expect(deck.masteryPercent, 40); // (3+1)/(2*5) = 0.4
  });
}
