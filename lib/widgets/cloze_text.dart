import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';

/// Renders [text] with cloze ranges either underlined (revealed) or masked.
///
/// When [revealed] is provided, only those range indices are shown; all the
/// other ranges are masked with a green block. Otherwise [hidden] controls
/// every range at once.
///
/// If [onClozeTap] is set, each cloze (masked block or revealed text) is
/// tappable and reports its original index in [ranges].
class ClozeText extends StatefulWidget {
  final String text;
  final List<ClozeRange> ranges;
  final bool hidden;
  final Set<int>? revealed;
  final void Function(int index)? onClozeTap;
  final TextStyle? style;
  final Color? accent;
  final String maskStyle;
  final double? height;

  const ClozeText({
    super.key,
    required this.text,
    required this.ranges,
    this.hidden = false,
    this.revealed,
    this.onClozeTap,
    this.style,
    this.accent,
    this.maskStyle = 'underline',
    this.height,
  });

  @override
  State<ClozeText> createState() => _ClozeTextState();
}

class _ClozeTextState extends State<ClozeText> {
  final Map<int, TapGestureRecognizer> _recognizers = {};

  @override
  void dispose() {
    for (final r in _recognizers.values) {
      r.dispose();
    }
    super.dispose();
  }

  TapGestureRecognizer _recognizerFor(int index) {
    return _recognizers.putIfAbsent(index, () {
      final rec = TapGestureRecognizer();
      rec.onTap = () => widget.onClozeTap?.call(index);
      return rec;
    });
  }

  bool _isRevealed(int index) {
    final set = widget.revealed;
    if (set != null) return set.contains(index);
    return !widget.hidden;
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.accent ?? AppColors.accent;
    final base = (widget.style ?? const TextStyle(fontSize: 16, height: 1.5))
        .copyWith(color: AppColors.ink);

    final indexed = <(int, ClozeRange)>[
      for (var i = 0; i < widget.ranges.length; i++) (i, widget.ranges[i]),
    ]..sort((a, b) => a.$2.start.compareTo(b.$2.start));

    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final (index, r) in indexed) {
      final s = r.start.clamp(0, widget.text.length);
      final e = r.end.clamp(s, widget.text.length);
      if (s == e) continue;
      if (s > cursor) {
        spans.add(
          TextSpan(text: widget.text.substring(cursor, s), style: base),
        );
      }
      spans.add(
        _spanFor(
          widget.text.substring(s, e),
          index,
          color,
          base,
          _isRevealed(index),
        ),
      );
      cursor = e;
    }
    if (cursor < widget.text.length) {
      spans.add(TextSpan(text: widget.text.substring(cursor), style: base));
    }
    if (spans.isEmpty) {
      spans.add(TextSpan(text: widget.text, style: base));
    }
    return Text.rich(
      TextSpan(children: spans),
      style: base.copyWith(height: widget.height ?? base.height),
    );
  }

  InlineSpan _spanFor(
    String seg,
    int index,
    Color color,
    TextStyle base,
    bool revealed,
  ) {
    if (revealed) {
      return TextSpan(
        text: seg,
        recognizer: widget.onClozeTap == null ? null : _recognizerFor(index),
        style: base.copyWith(
          color: base.color ?? AppColors.ink,
          decoration: TextDecoration.underline,
          decorationColor: color,
          decorationThickness: 2,
        ),
      );
    }

    final fontSize = base.fontSize ?? 16;
    final width = (seg.length * fontSize * 0.95).clamp(
      fontSize * 2,
      fontSize * 10,
    );
    final height = fontSize * 1.15;
    final boxStyle = widget.maskStyle == 'box';
    const maskColor = AppColors.accent;

    Widget mask = Container(
      key: ValueKey('cloze-mask-$index'),
      width: width,
      height: height,
      decoration:
          boxStyle
              ? BoxDecoration(
                color: Colors.transparent,
                border: Border.all(color: maskColor, width: 2),
                borderRadius: BorderRadius.circular(4),
              )
              : BoxDecoration(
                color: maskColor,
                borderRadius: BorderRadius.circular(5),
              ),
    );

    if (widget.onClozeTap != null) {
      mask = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onClozeTap!.call(index),
        child: mask,
      );
    }

    return WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: mask,
      ),
    );
  }
}
