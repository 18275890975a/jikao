import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:an_gui_cardbox/models.dart';
import 'package:an_gui_cardbox/widgets/cloze_text.dart';

void main() {
  testWidgets('masked cloze is a green block; tap reveals, tap again masks', (
    tester,
  ) async {
    final revealed = <int>{0};
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder:
                (context, setState) => ClozeText(
                  text: 'AAA BBB',
                  ranges: const [ClozeRange(0, 3), ClozeRange(4, 7)],
                  revealed: revealed,
                  onClozeTap:
                      (i) => setState(() {
                        if (!revealed.add(i)) revealed.remove(i);
                      }),
                ),
          ),
        ),
      ),
    );

    // First cloze is revealed (text), second is a green mask block.
    expect(_revealedTexts(tester), ['AAA']);
    expect(find.byKey(const ValueKey('cloze-mask-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('cloze-mask-0')), findsNothing);

    // Tap the green mask -> reveal.
    await tester.tap(find.byKey(const ValueKey('cloze-mask-1')));
    await tester.pumpAndSettle();
    expect(_revealedTexts(tester), ['AAA', 'BBB']);
    expect(find.byKey(const ValueKey('cloze-mask-1')), findsNothing);

    // Tap the revealed text -> mask again.
    await tester.tapOnText(find.textRange.ofSubstring('BBB'));
    await tester.pumpAndSettle();
    expect(_revealedTexts(tester), ['AAA']);
    expect(find.byKey(const ValueKey('cloze-mask-1')), findsOneWidget);
  });
}

List<String> _revealedTexts(WidgetTester tester) {
  final richText = tester.widget<RichText>(
    find.descendant(
      of: find.byType(ClozeText),
      matching: find.byType(RichText),
    ),
  );
  final out = <String>[];
  void visit(InlineSpan span) {
    if (span is TextSpan) {
      if (span.recognizer != null) out.add(span.text ?? '');
      for (final child in span.children ?? const <InlineSpan>[]) {
        visit(child);
      }
    }
  }

  visit(richText.text);
  return out;
}
